-- Combat.lua - The rules of a fight, in real time. It draws nothing and plays nothing: it leaves in
-- `events` what happened in the tick, and the Battle screen turns it into effects and sound.

local BD = require("/Scripts/Core/BD.lua")
local Ship = require("/Scripts/Game/Ship.lua")

local R = BD.COMBAT

local Combat = {}
Combat.__index = Combat

-- Where the enemies are, by how many there are (left side of each 32 px sprite)
local PLACES = {{80}, {46, 114}, {32, 80, 128}}
local TOP = 6
local ESCORTS = {22, 138}                           -- where the ships that a boss launches go
local MUZZLES = {52, 96, 140}                       -- x of the player's weapons, under the window

-- An enemy with its left side at x
local function Arrive(self, name, x)
    local enemy = Ship:NewEnemy(name, self.level)
    enemy.x, enemy.y = x, TOP
    enemy.phase = #self.enemies * 2.1
    enemy.alive = true
    enemy.summonTimer = 0
    for _, weapon in ipairs(enemy.weapons) do
        weapon.load = math.random() * 0.3
        weapon.wait, weapon.burst = 0, 0
    end
    table.insert(self.enemies, enemy)
    return enemy
end

-- level: factors of the enemies (see Run:Level)
function Combat:new(ship, names, extraAmmo, level)
    local self = setmetatable({
        ship = ship, enemies = {}, shots = {}, events = {},
        state = "intro", timer = 0,
        time = 0,                                   -- s of fight, for the bonus
        target = nil, god = false, level = level
    }, Combat)
    ship:Prepare(R.START_AMMO + (extraAmmo or 0))
    for i, name in ipairs(names) do
        local def = BD.ENEMIES[name]
        Arrive(self, name, def.boss and 96 - def.w / 2 or PLACES[#names][i])
    end
    self.target = self:Targets()[1]
    return self
end

function Combat:Event(name, a, b)
    table.insert(self.events, {name = name, a = a, b = b})
end

---------------------------------------------------------------------------
-- TARGETS: each part of each living enemy

local function PartPosition(enemy, part)
    local at = enemy.def.core
    if part.kind == "weapon" then
        local slot = enemy.def.weapons[part.index]
        at = {slot[2], slot[3]}
    elseif part.kind == "system" then
        at = {enemy.def.system[2], enemy.def.system[3]}
    end
    return enemy.x + at[1], enemy.y + at[2]
end

function Combat:TargetPosition(target)
    return PartPosition(target.enemy, target.part)
end

function Combat:Targets()
    local list = {}
    for _, enemy in ipairs(self.enemies) do
        if enemy.alive then
            if not enemy.parts then
                enemy.parts = {{enemy = enemy, part = {kind = "hull"}}}
                for i in ipairs(enemy.weapons) do
                    table.insert(enemy.parts, {enemy = enemy, part = {kind = "weapon", index = i}})
                end
                if enemy.system then table.insert(enemy.parts, {enemy = enemy, part = {kind = "system"}}) end
            end
            for _, target in ipairs(enemy.parts) do table.insert(list, target) end
        end
    end
    return list
end

function Combat:TargetDevice(target)
    if target.part.kind == "weapon" then return target.enemy.weapons[target.part.index] end
    if target.part.kind == "system" then return target.enemy.system end
    return nil
end

-- Moves the aim to the nearest part in that direction. True if it changed.
function Combat:Aim(dx, dy)
    if not self.target then return false end
    local x, y = self:TargetPosition(self.target)
    local best, bestScore = nil, math.huge
    for _, target in ipairs(self:Targets()) do
        if target ~= self.target then
            local tx, ty = self:TargetPosition(target)
            local along = (tx - x) * dx + (ty - y) * dy
            local across = math.abs((tx - x) * dy) + math.abs((ty - y) * dx)
            if along > 1 and along + across * 0.8 < bestScore then
                best, bestScore = target, along + across * 0.8
            end
        end
    end
    if best then self.target = best end
    return best ~= nil
end

-- Next target of the list
function Combat:NextTarget()
    local list = self:Targets()
    for i, target in ipairs(list) do
        if target == self.target then
            self.target = list[i % #list + 1]
            return
        end
    end
    self.target = list[1]
end

-- def: a weapon, or the gun of a drone
function Combat:HitChance(def, from, target)
    local evasion = def.homing and 0 or target:Evasion()
    return math.max(R.MIN_HIT, math.min(R.MAX_HIT, (def.accuracy + from:Accuracy()) * (1 - evasion)))
end

-- Where the drone of a ship flies
function Combat:DronePosition(ship)
    local sway = math.sin(self.time * 1.7) * 3
    if ship == self.ship then return 150 + sway, 30 + math.sin(self.time * 2.3) * 1.5 end
    return ship.x + ship.def.w + 3 + sway / 2, ship.y + 6 + sway
end

---------------------------------------------------------------------------
-- SHOTS

local function Launch(self, shot, def)
    shot.def, shot.flight = def, def.flight
    for i = 1, def.shots or 1 do
        local copy = {}
        for k, v in pairs(shot) do copy[k] = v end
        copy.t = -(i - 1) * 0.12
        if i > 1 then
            copy.x2 = copy.x2 + math.random(-6, 6)
            copy.y2 = copy.y2 + math.random(-4, 4)
        end
        table.insert(self.shots, copy)
    end
end

-- A shot of the player at the current target
local function PlayerShot(self, def, x, y)
    local tx, ty = self:TargetPosition(self.target)
    Launch(self, {from = self.ship, target = self.target, x1 = x, y1 = y, x2 = tx, y2 = ty,
        chance = self:HitChance(def, self.ship, self.target.enemy)}, def)
    self:Event("fire", def.shot)
end

-- The player fires weapon i. Returns true, or false and why not ("empty", "off", "broken").
function Combat:Fire(i)
    local weapon = self.ship.weapons[i]
    if not weapon or self.state ~= "fight" or not self.target then return false, "none" end
    if weapon.broken then return false, "broken" end
    if not weapon.on then return false, "off" end
    if weapon.ammo < 1 then return false, "empty" end
    local system = self.ship.system
    if system and math.random() < system:Bonus("recycle", 0) then self:Event("recycled", i)
    else weapon.ammo = weapon.ammo - 1 end
    PlayerShot(self, weapon.def, MUZZLES[i], 50)
    return true
end

-- A part of the player's ship, by the weights of the enemy's behaviour
local function ChoosePart(ship, aim)
    local options = {{w = aim.hull, part = {kind = "hull"}}, {w = aim.reactor, part = {kind = "reactor"}}}
    for i, weapon in ipairs(ship.weapons) do
        if not weapon.broken then
            table.insert(options, {w = aim.weapon / #ship.weapons, part = {kind = "weapon", index = i}})
        end
    end
    if ship.system and not ship.system.broken then
        table.insert(options, {w = aim.system, part = {kind = "system"}})
    end
    local total = 0
    for _, option in ipairs(options) do total = total + option.w end
    local roll = math.random() * total
    for _, option in ipairs(options) do
        roll = roll - option.w
        if roll < 0 then return option.part end
    end
    return options[1].part
end

local function EnemyShot(self, enemy, def, x, y)
    Launch(self, {from = enemy, part = ChoosePart(self.ship, BD.BEHAVIOURS[enemy.def.behaviour].aim),
        x1 = x, y1 = y, x2 = math.random(56, 136), y2 = 48,
        chance = self:HitChance(def, enemy, self.ship)}, def)
    self:Event("enemyFire", def.shot)
end

-- The drone of a ship, if it has one and it works, fires alone
local function UpdateDrone(self, ship, dt)
    local drone = ship.system and ship.system:Bonus("drone", nil)
    if not drone then
        ship.droneTimer = 0
        return
    end
    ship.droneTimer = ship.droneTimer + dt
    if ship.droneTimer < drone.every then return end
    ship.droneTimer = 0
    local x, y = self:DronePosition(ship)
    if ship.enemy then EnemyShot(self, ship, drone, x, y) elseif self.target then PlayerShot(self, drone, x, y) end
end

-- Delays the guns of the other side every few seconds
local function UpdateJammer(self, ship, targets, dt)
    local jammer = ship.system and ship.system:Bonus("jammer", nil)
    ship.jamTimer = jammer and ship.jamTimer + dt or 0
    if not jammer or ship.jamTimer < jammer.every then return end
    ship.jamTimer = 0
    for _, target in ipairs(targets) do
        for _, weapon in ipairs(target.weapons) do weapon.load = math.max(0, weapon.load - jammer.jam) end
    end
    self:Event("jam", ship)
end

-- What only the final bosses do: get angry with little hull, and launch fighters
local function UpdateBoss(self, enemy, dt)
    local rage, summon = enemy.def.rage, enemy.def.summon
    if rage and not enemy.angry and enemy.hull < enemy.hullMax * rage.below then
        enemy.angry = true
        enemy.loadFactor = enemy.loadFactor * rage.load
        self:Event("rage", enemy)
    end
    if not summon then return end
    enemy.summonTimer = enemy.summonTimer + dt
    if enemy.summonTimer < summon.every then return end
    local busy, count = {}, 0
    for _, other in ipairs(self.enemies) do
        if other.escort and other.alive then busy[other.x], count = true, count + 1 end
    end
    if count >= math.min(summon.max, #ESCORTS) then return end
    enemy.summonTimer = 0
    for _, x in ipairs(ESCORTS) do
        if not busy[x] then
            local escort = Arrive(self, summon.name, x)
            escort.escort, escort.arriving = true, R.INTRO
            self:Event("summon", escort)
            return
        end
    end
end

local function UpdateEnemy(self, enemy, dt)
    enemy:Update(dt, function(name, device) self:Event("enemy_" .. name, enemy, device) end)
    if enemy.hull <= 0 then                         -- the fire finished it
        self:Destroy(enemy)
        return
    end
    UpdateBoss(self, enemy, dt)
    UpdateDrone(self, enemy, dt)
    UpdateJammer(self, enemy, {self.ship}, dt)
    local hold = BD.BEHAVIOURS[enemy.def.behaviour].hold
    for i, weapon in ipairs(enemy.weapons) do
        if weapon.burst == 0 and weapon.ammo >= math.min(hold, weapon.def.ammoMax) then
            weapon.burst, weapon.wait = weapon.ammo, 0.2 + math.random() * 1.2
            if weapon.def.windup then
                weapon.wait = weapon.def.windup
                self:Event("charge", enemy, i)
            end
        end
        if not weapon:Works() then
            weapon.burst = 0
        elseif weapon.burst > 0 then
            weapon.wait = weapon.wait - dt
            if weapon.wait <= 0 then
                weapon.burst, weapon.wait = weapon.burst - 1, 0.4
                weapon.ammo = weapon.ammo - 1
                local x, y = PartPosition(enemy, {kind = "weapon", index = i})
                EnemyShot(self, enemy, weapon.def, x, y)
            end
        end
    end
end

function Combat:Destroy(enemy)
    enemy.alive = false
    self:Event("destroyed", enemy)
    if enemy.def.summon then                        -- its fighters fall with it
        for _, other in ipairs(self.enemies) do
            if other.escort and other.alive then self:Destroy(other) end
        end
    end
    if self.state == "won" then return end          -- the last of those fighters ended the fight
    if self.target and self.target.enemy == enemy then self.target = self:Targets()[1] end
    if #self:Targets() == 0 then
        self.state, self.timer = "won", 0
        self:Event("won")
    end
end

function Combat:Lose()
    self.state, self.timer = "lost", 0
    self:Event("lost")
end

-- A shot arrives: miss, stopped in the air, shield or hit. The events of the enemies start with "enemy_".
local function Land(self, shot)
    local enemy = shot.target and shot.target.enemy
    local ship, prefix = enemy or self.ship, enemy and "enemy_" or ""
    if enemy and not enemy.alive or not enemy and self.state ~= "fight" then return end
    if ship:Hidden() or math.random() >= shot.chance or (self.god and not enemy) then
        self:Event(prefix .. "miss", shot)
        return
    end
    if ship:Intercept() then
        self:Event(prefix .. "flak", shot)
        return
    end

    local damage, broke, shielded = ship:Hit(enemy and shot.target.part or shot.part, shot.def)
    self:Event(prefix .. (shielded and "shield" or "hit"), shot, damage)
    if broke then self:Event(prefix .. "broken", broke, shot) end
    if not shielded and shot.def.leech and shot.from.hull > 0 then shot.from:Repair(shot.def.leech) end
    if enemy then
        if shot.def.splash then
            for _, other in ipairs(self.enemies) do
                if other ~= enemy and other.alive then
                    self:Event("enemy_splash", other, (other:Hit({kind = "hull"}, {damage = shot.def.splash})))
                    if other.hull <= 0 then self:Destroy(other) end
                end
            end
        end
        if enemy.alive and enemy.hull <= 0 then self:Destroy(enemy) end
        return
    end
    local off = ship:Trim()
    if off then self:Event("powerLost", off) end
    if ship.hull <= 0 then self:Lose() end
end

---------------------------------------------------------------------------

function Combat:Update(dt)
    self.timer = self.timer + dt
    for _, enemy in ipairs(self.enemies) do
        enemy.phase = enemy.phase + dt
        local arrive = self.state == "intro" and (1 - self.timer / R.INTRO) or 0
        if enemy.arriving then
            enemy.arriving = enemy.arriving - dt
            arrive = enemy.arriving / R.INTRO
            if enemy.arriving <= 0 then enemy.arriving = nil end
        end
        enemy.y = TOP + math.floor(math.sin(enemy.phase * 1.3) * 1.5 + 0.5) - math.floor(math.max(0, arrive) ^ 2 * 50)
    end
    if self.state == "intro" then
        if self.timer >= R.INTRO then self.state, self.timer = "fight", 0 end
        return
    end

    if self.state == "fight" then
        self.time = self.time + dt
        self.ship:Update(dt, function(name, device) self:Event(name, device) end)
        UpdateDrone(self, self.ship, dt)
        UpdateJammer(self, self.ship, self.enemies, dt)
        for _, enemy in ipairs(self.enemies) do
            if enemy.alive then UpdateEnemy(self, enemy, dt) end
        end
        if self.ship.hull <= 0 and self.state == "fight" then self:Lose() end
    elseif self.timer >= R.OUTRO then
        self.done = true
    end

    for i = #self.shots, 1, -1 do
        local shot = self.shots[i]
        shot.t = shot.t + dt
        if shot.t >= shot.flight then
            table.remove(self.shots, i)
            Land(self, shot)
        end
    end
end

-- Credits, points, tech points and number of enemies of a fight won. The ships launched by a boss do not pay.
function Combat:Reward()
    local credits, points, tech, count = 0, 0, BD.RUN.TECH_FIGHT, 0
    for _, enemy in ipairs(self.enemies) do
        if not enemy.escort then
            credits, points, count = credits + enemy.def.credits, points + enemy.def.points, count + 1
            if enemy.def.boss then tech = BD.RUN.TECH_BOSS end
        end
    end
    local system = self.ship.system
    credits = math.floor(credits * (system and system:Bonus("credits", 1) or 1))
    points = points + math.max(0, math.floor(BD.RUN.TIME_BONUS - self.time)) * BD.RUN.TIME_POINTS
    return credits, points, tech, count
end

return Combat
