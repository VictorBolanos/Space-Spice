-- Battle.lua - The fight seen from the cabin. The rules are in Combat; here are the controls,
-- the drawing, and the effects and sounds of each event.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Save = require("/Scripts/Core/Save.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C
local video = gdt.VideoChip0
local floor = math.floor

local HINT_Y = 34                           -- text over the bottom of the window
local LEARNING = 2                          -- hints only up to this planet of the first star

-- Cells of impacts.png: first column, row and seconds of the 4 frames
local EFFECTS = {
    spark = {0, 0, 0.3}, blast = {4, 0, 0.45}, debris = {0, 1, 0.5}, flash = {4, 1, 0.3}
}

local Battle = {music = "battle"}

function Battle:Enter()
    self.time, self.paused, self.shake, self.alarm = 0, false, 0, 0
    self.auto = nil                         -- s until the next volley, while Z is held
    self.effects, self.texts = {}, {}
    self.note, self.noteTime = nil, 0
end

function Battle:Effect(name, x, y, delay)
    table.insert(self.effects, {def = EFFECTS[name], x = x, y = y, t = -(delay or 0)})
end

function Battle:Float(x, y, text, c)
    table.insert(self.texts, {x = Utils:Clamp(x, 34, 158), y = Utils:Clamp(y, 6, 34), text = text, c = c, t = 0})
end

function Battle:Note(text)
    self.note, self.noteTime = text, 1.4
end

---------------------------------------------------------------------------
-- EVENTS of the combat: what is seen and heard

-- The text for a weapon or the one for a system
local function Either(device, weapon, system)
    return device.kind == "weapon" and weapon or system
end

-- A hit that did not take hull points
local HIT = {hull = "hull hit", reactor = "reactor hit", weapon = "weapon hit", system = "system hit"}

-- Until it works again
local function Seconds(device)
    local _, left = Game.run.ship:Recovery(device)
    return math.ceil(left or 0)
end

local EVENTS = {
    fire = function(_, shot) Sound:Play(shot) end,
    enemyFire = function(_, shot) Sound:Play(shot) end,
    recycled = function(self, i) self:Float(8 + i * 44, 34, "free shot", C.good) end,
    powerBack = function(self, device) Sound:Play("powerOn") self:Note(Either(device, "Weapon has power again", "System has power again")) end,
    cloak = function(self) Sound:Play("cloak") self:Float(96, 28, "hidden", C.violet) end,
    jam = function(self, ship)
        Sound:Play("jam")
        self:Float(ship.enemy and 96 or 150, 26, ship.enemy and "guns jammed" or "jammed", ship.enemy and C.broken or C.good)
    end,
    charge = function(self) Sound:Play("charge") self:Note("BIG GUN CHARGING: break it!") end,
    rage = function(self, enemy)
        Sound:Play("alarm")
        self.shake = 0.4
        self:Note(Lang:F("%s fires faster!", enemy.name))
    end,
    summon = function(self) Sound:Play("rocket") self:Note("A fighter comes out") end,
    enemy_splash = function(self, enemy, damage)
        self:Effect("blast", enemy.x + enemy.def.w / 2, enemy.y + 16)
        if damage > 0 then self:Float(enemy.x + enemy.def.w / 2, enemy.y + 12, "-" .. damage, C.white) end
    end,
    ready = function() Sound:Play("ready") end,
    repaired = function(self, device) Sound:Play("repaired") self:Note(Either(device, "Weapon repaired", "System repaired")) end,
    shieldUp = function() Sound:Play("shield") end,
    burn = function(self) Sound:Play("burn") self:Float(96, 30, "-1 fire", C.orange) end,
    enemy_burn = function(self, enemy)
        self:Float(enemy.x + enemy.def.w / 2, enemy.y + 12, "-1", C.orange)
    end,
    enemy_miss = function(self, shot) Sound:Play("miss") self:Float(shot.x2, shot.y2, "miss", C.dim) end,
    enemy_flak = function(self, shot)
        Sound:Play("flak")
        self:Effect("flash", shot.x2, shot.y2 + 6)
        self:Float(shot.x2, shot.y2, "stopped", C.dim)
    end,
    enemy_shield = function(self, shot)
        Sound:Play("shield")
        self:Effect("flash", shot.x2, shot.y2)
        self:Float(shot.x2, shot.y2, "shield", C.shield)
    end,
    enemy_hit = function(self, shot, damage)
        Sound:Play("hit")
        self:Effect(damage > 1 and "blast" or "spark", shot.x2, shot.y2)
        if damage > 0 then self:Float(shot.x2, shot.y2, "-" .. damage, C.white) end
    end,
    enemy_broken = function(self, _, shot)
        Sound:Play("broken")
        self:Effect("debris", shot.x2, shot.y2)
        self:Float(shot.x2, shot.y2, "BROKEN", C.off)
    end,
    destroyed = function(self, enemy)
        Sound:Play("destroyed")
        local w, h = enemy.def.w, enemy.def.h
        for i = 1, enemy.def.boss and 9 or 4 do
            self:Effect(i % 2 == 0 and "debris" or "blast", enemy.x + math.random(6, w - 6),
                enemy.y + math.random(6, h - 6), (i - 1) * 0.12)
        end
        self.shake = 0.3
    end,
    won = function() Sound:Play("win") end,
    miss = function(self, shot) Sound:Play("miss") self:Float(shot.x2, 32, "dodged", C.good) end,
    flak = function(self, shot)
        Sound:Play("flak")
        self:Effect("spark", shot.x2, 34)
        self:Float(shot.x2, 30, "stopped", C.good)
    end,
    shield = function(self, shot)
        Sound:Play("shield")
        self:Float(shot.x2, 32, "shield", C.shield)
    end,
    hit = function(self, shot, damage)
        Sound:Play("hurt")
        self:Effect("flash", shot.x2, 36)
        self:Float(shot.x2, 30, damage > 0 and "-" .. damage or HIT[shot.part.kind], C.broken)
        self.shake = 0.25
    end,
    broken = function(self, device)
        Sound:Play("broken")
        self:Note(Lang:F(Either(device, "Weapon broken: %s s", "System broken: %s s"), Seconds(device)))
    end,
    powerLost = function(self, device)
        Sound:Play("powerOff")
        self:Note(Lang:F("Reactor hit: power back in %s s", Seconds(device)))
    end,
    lost = function(self) Sound:Play("destroyed") self.shake = 2 end
}

---------------------------------------------------------------------------

function Battle:Fire(i)
    local ok, reason = Game.battle:Fire(i)
    if ok or reason == "none" then return ok end
    Sound:Play("denied")
    self:Note(reason == "empty" and "Still loading" or reason == "off" and "That weapon is off"
        or Lang:F("Repairing: %s s", Seconds(Game.run.ship.weapons[i])))
    return false
end

-- Everything that is loaded, at once. False if there was nothing.
local function Volley(battle)
    local any = false
    for i, weapon in ipairs(battle.ship.weapons) do
        if weapon:Works() and weapon.ammo > 0 then any = battle:Fire(i) or any end
    end
    return any
end

function Battle:Controls(dt)
    local battle = Game.battle
    if Input:Take("pause") then
        self.paused = not self.paused
        Sound:Play("move")
    end
    local dx, dy = Input:Horizontal(), Input:Vertical()
    if (dx ~= 0 or dy ~= 0) and battle:Aim(dx, dy) then Sound:Play("move") end
    if Input:Take("c") then
        battle:NextTarget()
        Sound:Play("move")
    end
    if self.paused then return end
    for i, key in ipairs(Input.FIRE) do
        if Input:Take(key) then self:Fire(i) end
    end
    -- Z: everything that is loaded. Held, it goes on as the ammo arrives.
    if Input:Take("z") then
        self.auto = BD.COMBAT.AUTO_FIRE
        if not Volley(battle) then Sound:Play("denied") end
    elseif not Input:Held("z") then
        self.auto = nil
    elseif self.auto then
        self.auto = self.auto - dt
        if self.auto <= 0 then
            self.auto = BD.COMBAT.AUTO_FIRE
            Volley(battle)
        end
    end
end

-- The boss leaves one of its parts, and the way to the next star is open
local function BossDefeated(run, battle, text)
    if run:IsLastStar() then
        Game:Go("ending", true)
        return
    end
    Sound:Play("win")
    Game:Go("message", {text = text .. "\n" .. run:Find(run:Loot(battle.enemies[1])), planet = run:Planet(), next = function()
        local outro = run.star.def.outro
        run:Jump()
        Game:Go("message", {text = Lang:T(outro) .. "\n" .. Lang:F("The crew repairs up to %s hull points on the way.", BD.RUN.JUMP_REPAIR),
            next = function()
                Game:Go("message", {text = run.star.def.intro, planet = run:Planet(), next = "shop"})
            end})
    end})
end

local function Finish()
    local run, battle = Game.run, Game.battle
    if battle.state == "lost" then
        Game:Go("ending", false)
        return
    end
    local credits, points, tech, count = battle:Reward()
    run:Earn(credits)
    points = floor(points * run:Level().points)
    run.points, run.kills, run.tech = run.points + points, run.kills + count, run.tech + tech
    local text = table.concat({Lang:T("VICTORY"), Lang:F("+%s credits", credits), Lang:F("+%s points", points),
        Lang:F(tech > 1 and "+%s tech points" or "+%s tech point (map: C)", tech)}, "\n")
    if run:IsLastPlanet() then
        BossDefeated(run, battle, text)
        return
    end
    run.shop = run:Planet().def.trader == true
    Sound:Play("coin")
    Game:Go("message", {
        text = text .. (run.shop and "\n" .. Lang:T("A trader comes to the noise.") or ""),
        planet = run:Planet(), next = run.shop and "shop" or "map"
    })
end

function Battle:Update(dt)
    local battle = Game.battle
    self:Controls(dt)
    self.noteTime = self.noteTime - dt
    if self.paused then return end
    self.time = self.time + dt
    self.shake = self.shake - dt
    battle:Update(dt)
    for _, event in ipairs(battle.events) do
        local handler = EVENTS[event.name]
        if handler then handler(self, event.a, event.b) end
    end
    battle.events = {}

    if Board.alarm and battle.state == "fight" then
        self.alarm = self.alarm - dt
        if self.alarm <= 0 then
            self.alarm = 1.5
            Sound:Play("alarm")
        end
    end
    for i = #self.effects, 1, -1 do
        local effect = self.effects[i]
        effect.t = effect.t + dt
        if effect.t >= effect.def[3] then table.remove(self.effects, i) end
    end
    for i = #self.texts, 1, -1 do
        local text = self.texts[i]
        text.t = text.t + dt
        if text.t >= 0.9 then table.remove(self.texts, i) end
    end
    if battle.done then Finish() end
end

---------------------------------------------------------------------------
-- DRAWING

local function Line(x1, y1, x2, y2, c)
    video:DrawLine(vec2(floor(x1), floor(y1)), vec2(floor(x2), floor(y2)), c)
end

-- Each look gets the point (x, y), a point behind it (tx, ty), its size (1 near the player, 0 far) and the shot
local SHOTS = {
    bullet = function(x, y, tx, ty, near)
        Line(tx, ty, x, y, C.orange)
        Utils:Box(x, y, x + floor(near * 1.5 + 0.5), y + 1, C.off)
    end,
    neutron = function(x, y, _, _, near)
        local r = 1 + floor(near * 2 + 0.5)
        video:FillCircle(vec2(floor(x), floor(y)), r, C.plasma)
        video:DrawCircle(vec2(floor(x), floor(y)), r + 1, C.good)
    end,
    laser = function(_, _, _, _, _, shot)
        Line(shot.x1, shot.y1, shot.x2, shot.y2, C.broken)
        Line(shot.x1 + 1, shot.y1, shot.x2, shot.y2, C.white)
    end,
    rocket = function(x, y, tx, ty, near)
        Line(tx, ty, x, y, C.dim)
        local r = 1 + floor(near + 0.5)
        Utils:Box(x - r, y - r, x + r, y + r, C.white)
        Utils:Box(x - r + 1, y + r, x + r - 1, y + r + 1, Game:Blink(12) and C.orange or C.off)
    end,
    debris = function(x, y, _, _, near)
        local r = floor(near * 2 + 0.5)
        Utils:Box(x - r, y - 1, x + r, y + r, C.rust)
        Utils:Box(x, y, x, y, C.panel)
    end,
    shock = function(_, _, _, _, _, shot)
        -- A broken line that changes in each frame
        local x, y = shot.x1, shot.y1
        for i = 1, 6 do
            local jag = i < 6 and 4 or 0
            local nx = shot.x1 + (shot.x2 - shot.x1) * i / 6 + math.random(-jag, jag)
            local ny = shot.y1 + (shot.y2 - shot.y1) * i / 6 + math.random(-jag, jag) / 2
            Line(x, y, nx, ny, i % 2 == 0 and C.white or C.shield)
            x, y = nx, ny
        end
    end,
    seeker = function(x, y, tx, ty, near, shot)
        local sway = math.sin(shot.t * 14 + shot.x2) * 5
        Line(tx + sway, ty, x + sway, y, C.dim)
        Utils:Box(x + sway - 1, y - 1, x + sway + floor(near + 0.5), y, Game:Blink(10) and C.off or C.jade)
    end,
    siphon = function(_, _, _, _, _, shot)
        Line(shot.x1, shot.y1, shot.x2, shot.y2, C.violet)
        Line(shot.x1 - 1, shot.y1, shot.x2 - 1, shot.y2, C.hull)
    end,
    magma = function(x, y, tx, ty, near, shot)
        -- It flies in an arc
        local k = Utils:Clamp(shot.t / shot.flight, 0, 1)
        local up, r = math.sin(k * math.pi) * 10, 1 + floor(near * 2 + 0.5)
        Line(tx, ty - up, x, y - up, C.broken)
        video:FillCircle(vec2(floor(x), floor(y - up)), r, C.orange)
        Utils:Box(x, y - up, x, y - up, C.off)
    end,
    rail = function(_, _, _, _, _, shot)
        Line(shot.x1 - 1, shot.y1, shot.x2, shot.y2, C.on)
        Line(shot.x1, shot.y1, shot.x2, shot.y2, C.white)
        Line(shot.x1 + 1, shot.y1, shot.x2, shot.y2, C.on)
    end,
    ion = function(_, _, _, _, _, shot)
        -- A straight beam with rings along it
        Line(shot.x1, shot.y1, shot.x2, shot.y2, C.shield)
        for i = 1, 4 do
            local k = (i / 5 + shot.t * 2) % 1
            video:DrawCircle(vec2(floor(shot.x1 + (shot.x2 - shot.x1) * k), floor(shot.y1 + (shot.y2 - shot.y1) * k)), 2, C.white)
        end
    end,
    cluster = function(x, y, tx, ty, near, shot)
        -- One shell that opens near the end
        if shot.t < shot.flight * 0.65 then
            Line(tx, ty, x, y, C.dim)
            Utils:Box(x - 1, y - 1, x + 1 + floor(near), y + 1 + floor(near), C.off)
            return
        end
        local open = (shot.t / shot.flight - 0.65) * 60
        for i = -2, 2 do Utils:Box(x + i * open / 2, y - math.abs(i), x + i * open / 2 + 1, y - math.abs(i) + 1, C.orange) end
    end,
    acid = function(x, y, tx, ty, near, shot)
        for i = 0, 3 do
            local k = i / 3
            local dx = math.sin(shot.t * 20 + i * 2) * 2
            Utils:Box(x + (tx - x) * k + dx, y + (ty - y) * k, x + (tx - x) * k + dx + floor(near + 0.5), y + (ty - y) * k + 1,
                i % 2 == 0 and C.good or C.off)
        end
    end,
    plasma = function(x, y, tx, ty, near)
        Line(tx, ty, x, y, C.violet)
        video:FillCircle(vec2(floor(x), floor(y)), 1 + floor(near * 2 + 0.5), C.violet)
        Utils:Box(x, y, x + 1, y + 1, C.white)
    end,
    sun = function(_, _, _, _, _, shot)
        for i = -3, 3 do
            Line(shot.x1 + i, shot.y1, shot.x2 + i * 2, shot.y2, math.abs(i) < 2 and C.white or math.abs(i) < 3 and C.off or C.orange)
        end
    end
}

local function DrawShot(shot)
    if shot.t < 0 then return end
    local k = Utils:Clamp(shot.t / shot.flight, 0, 1)
    local b = math.max(0, k - 0.15)
    local dx, dy = shot.x2 - shot.x1, shot.y2 - shot.y1
    SHOTS[shot.def.shot](shot.x1 + dx * k, shot.y1 + dy * k, shot.x1 + dx * b, shot.y1 + dy * b,
        shot.target and 1 - k or k, shot)
end

-- A small drone, if the ship has a system of that kind and it works
local function DrawDrone(battle, ship)
    local system = ship.system
    if not system or not (system:Bonus("drone", nil) or system:Bonus("intercept", nil)) then return end
    local x, y = battle:DronePosition(ship)
    Utils:Box(x - 2, y - 1, x + 2, y + 1, C.dim)
    Utils:Box(x - 1, y - 2, x + 1, y - 2, C.white)
    local ready = not system.def.intercept or ship.flakTimer <= 0
    Utils:Box(x, y, x, y, ready and Game:Blink(2) and (ship.enemy and C.broken or C.on) or C.black)
end

-- How far each gun of an enemy is from firing: a thin bar that turns red just before
local function DrawThreat(enemy, x, w)
    local hold = BD.BEHAVIOURS[enemy.def.behaviour].hold
    local each = w / #enemy.weapons
    for i, weapon in ipairs(enemy.weapons) do
        local firing = weapon.burst > 0
        local k = firing and 1 or (weapon.ammo + weapon.load) / math.min(hold, weapon.def.ammoMax)
        if not weapon.broken then
            Utils:Bar(x + (i - 1) * each, 5, each - (i < #enemy.weapons and 2 or 0), 1, k,
                firing and C.broken or enemy.stun > 0 and C.shield or C.orange)
        end
        -- A big gun warns: the light at its mouth grows until it fires
        if firing and weapon.def.windup and weapon.wait > 0 then
            local slot, r = enemy.def.weapons[i], floor((1 - weapon.wait / weapon.def.windup) * 6 + 0.5) + 1
            local at = vec2(enemy.x + slot[2], enemy.y + slot[3] + 3)
            video:FillCircle(at, r, C.orange)
            video:FillCircle(at, math.max(0, r - 2), Game:Blink(8) and C.white or C.off)
        end
    end
end

local function DrawEnemy(battle, enemy)
    local def = enemy.def
    Utils:Sprite(Assets[def.sheet], enemy.x, enemy.y, 0, 0)
    if enemy.shield > 0 then
        -- Ellipse of dots around the ship, one ring per layer
        for layer = 1, enemy.shield do
            for i = 0, 23 do
                local a = i / 24 * math.pi * 2 + Game.clock * 0.6 * (layer * 2 - 3)
                video:SetPixel(vec2(floor(enemy.x + def.w / 2 + math.cos(a) * (def.w / 2 + layer * 2)),
                    floor(enemy.y + def.h / 2 + math.sin(a) * (def.h / 2 + layer))), C.shield)
            end
        end
    end
    local w = def.boss and 60 or 24
    local x0 = enemy.x + (def.w - w) / 2
    local c = enemy.burn > 0 and Game:Blink(4) and C.orange or enemy.weaken > 0 and C.good or C.hull
    Utils:Bar(x0, 2, w, 2, enemy.hull / enemy.hullMax, c)
    DrawThreat(enemy, x0, w)
    DrawDrone(battle, enemy)

    -- Smoke on the broken parts, and how far their repair is
    for _, target in ipairs(enemy.parts or {}) do
        local device = battle:TargetDevice(target)
        if device and device.broken then
            local x, y = battle:TargetPosition(target)
            Utils:Box(x - 1, y - 1, x + 1, y + 1, Game:Blink(5) and C.broken or C.black)
            if target ~= battle.target then Utils:Bar(x - 4, y + 3, 9, 1, device.health / device.healthMax, C.broken) end
        end
    end
end

local function DrawTarget(battle)
    local target = battle.target
    if not target or battle.state ~= "fight" then return end
    local x, y = battle:TargetPosition(target)
    local device = battle:TargetDevice(target)
    Utils:Sprite(Assets.arrow, x - 5, y + 4 + (Game:Blink(2) and 1 or 0), 0, 0)
    if device then Utils:Bar(x - 5, y - 6, 11, 2, device.health / device.healthMax, C.off) end
end

-- What to do now, for who is learning
local function Hint(battle)
    local ship = battle.ship
    local on, loaded = false, false
    for _, weapon in ipairs(ship.weapons) do
        on = on or weapon.on
        loaded = loaded or (weapon:Works() and weapon.ammo > 0)
    end
    if not on then return BD.HINTS.power end
    if Game.run.starNumber > 1 or Game.run.column > LEARNING then return nil end
    if ship.system and not ship.system.on and ship.system.def.energy <= ship:Free() then return BD.HINTS.system end
    if battle.time > 25 then return nil end
    if loaded then return battle.time > 12 and BD.HINTS.aim or BD.HINTS.fire end
    return BD.HINTS.wait
end

-- What is aimed at: with a weapon on, and with none
local AIM = {
    hull = {"%s%% to hit hull", "Aim: hull"},
    weapon = {"%s%% to hit gun", "Aim: gun"},
    system = {"%s%% to hit system", "Aim: system"}
}

function Battle:Draw()
    local run, battle = Game.run, Game.battle
    local def = run.ship.def
    Utils:Space(self.time * 3)
    local art = run:Planet().def.art
    Utils:Sprite(Assets.planets, 140 - self.time * 0.15, 10, art % 8, floor(art / 8))

    for _, enemy in ipairs(battle.enemies) do
        if enemy.alive then DrawEnemy(battle, enemy) end
    end
    DrawDrone(battle, battle.ship)
    for _, shot in ipairs(battle.shots) do DrawShot(shot) end
    for _, effect in ipairs(self.effects) do
        if effect.t >= 0 then
            local frame = math.min(3, floor(effect.t / effect.def[3] * 4))
            Utils:Sprite(Assets.impacts, effect.x - 16, effect.y - 16, effect.def[1] + frame, effect.def[2])
        end
    end
    DrawTarget(battle)
    for _, text in ipairs(self.texts) do Utils:TextCenter(text.x, text.y - text.t * 8, text.text, text.c) end
    if run.ship.shield > 0 then
        for layer = 1, run.ship.shield do Line(24, 42 - layer * 2, 168, 42 - layer * 2, C.shield) end
    end
    if run.ship:Hidden() then               -- the cloak: a grid over the glass
        for x = 22, 170, 6 do Line(x, 0, x, 48, C.violet) end
    end

    local jolt = self.shake > 0 and floor(self.time * 30) % 2 or 0
    Utils:Sprite(Assets.cabins[def.index], 0, jolt)

    -- Dashboard: what is aimed at, and the chance of the best weapon
    local r = def.readout
    local text, c = "", C.on
    if battle.state == "intro" then
        text, c = "ENEMIES!", C.broken
    elseif battle.state == "won" then
        text, c = "VICTORY", C.good
    elseif battle.state == "lost" then
        text, c = "SHIP LOST", C.broken
    elseif battle.target then
        local best = 0
        for _, weapon in ipairs(run.ship.weapons) do
            if weapon.on then best = math.max(best, battle:HitChance(weapon.def, battle.ship, battle.target.enemy)) end
        end
        local aim = AIM[battle.target.part.kind]
        text = best > 0 and Lang:F(aim[1], floor(best * 100 + 0.5)) or aim[2]
    end
    Utils:Box(r[1], r[2] - 1 + jolt, r[1] + r[3] - 1, r[2] + 6 + jolt, C.dark)
    Utils:TextCenter(r[1] + r[3] / 2, r[2] + jolt, text, c)

    local hint, tint = nil, C.white
    if self.paused then hint, tint = "PAUSED", C.off
    elseif battle.state ~= "fight" then hint = nil
    elseif Game.noEnergy > 0 then hint, tint = BD.HINTS.noEnergy, C.broken
    elseif self.noteTime > 0 then hint, tint = self.note, C.off
    elseif Save.hints then hint = Hint(battle) end
    if hint then
        hint = Lang:T(hint)
        local w = #hint * Utils.CHAR_W / 2
        Utils:Box(96 - w - 2, HINT_Y - 1, 96 + w, HINT_Y + 6, C.black)
        Utils:TextCenter(96, HINT_Y, hint, tint)
    end

    Board:Light("pause", self.paused and (Game:Blink(2) and C.off or C.black) or C.white)
    Board:Light("options")
    if battle.state ~= "fight" then return end
    for _, name in ipairs({"up", "down", "left", "right", "c"}) do Board:Light(name) end
    for _, weapon in ipairs(run.ship.weapons) do
        if weapon:Works() and weapon.ammo > 0 then Board:Light("z", C.on) end
    end
end

return Battle
