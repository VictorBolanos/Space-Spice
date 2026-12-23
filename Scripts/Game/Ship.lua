-- Ship.lua - A ship, of the player or enemy: hull, energy, weapons, system and shield.
-- Energy: the reactor gives as many points as its health. Each device that is on uses its own.
-- Enemies have no reactor: everything they have is always on.
-- The player's ship also has a hold (cargo) with spare weapons and systems, and the upgrades of the crew.

local BD = require("/Scripts/Core/BD.lua")
local Weapon = require("/Scripts/Game/Weapon.lua")
local ShipSystem = require("/Scripts/Game/ShipSystem.lua")

local R = BD.COMBAT

local Ship = {}
Ship.__index = Ship

local function Base(name, def)
    return setmetatable({
        name = name, def = def,
        hullMax = def.hull, hull = def.hull,
        weapons = {}, system = nil,
        loadFactor = def.loadFactor or 1,
        shield = 0, shieldTimer = 0, hullTimer = 0,
        burn = 0, burnTimer = 0,            -- hull points the fire still has to take
        flakTimer = 0, droneTimer = 0,      -- s until the next interception, s since the last drone shot
        jamTimer = 0, cloakTimer = 0,       -- s since the last jam, s in the cycle of the cloak
        stun = 0, weaken = 0,               -- s left without loading, s left taking more damage
        upgrades = {}                       -- key of BD.UPGRADES -> level
    }, Ship)
end

function Ship:new(name)
    local ship = Base(name, BD.SHIPS[name])
    ship.energyMax = ship.def.energy
    ship.reactor = ship.energyMax           -- health of the reactor, with decimals while it repairs
    ship.cargo = {}                         -- spare parts: plain data, {kind, name}
    for i, weapon in ipairs(ship.def.weapons) do ship.weapons[i] = Weapon:new(weapon) end
    ship.system = ShipSystem:new(ship.def.system)
    ship:PowerUp()
    return ship
end

-- level = {hull, load}: factors of the difficulty and the star (Run:Level), or nil for the plain numbers
function Ship:NewEnemy(name, level)
    local ship = Base(name, BD.ENEMIES[name])
    ship.enemy = true
    if level then
        ship.hullMax = math.max(1, math.floor(ship.def.hull * level.hull + 0.5))
        ship.hull = ship.hullMax
        ship.loadFactor = ship.loadFactor * level.load
    end
    for i, slot in ipairs(ship.def.weapons) do
        ship.weapons[i] = Weapon:new(slot[1])
        ship.weapons[i].on = true
    end
    if ship.def.system then
        ship.system = ShipSystem:new(ship.def.system[1])
        ship.system.on = true
        ship.shield = ship.system:Bonus("shield", 0)
    end
    if ship.def.boss then
        for _, device in ipairs(ship:Devices()) do
            device.healthMax = device.healthMax * R.BOSS_PARTS
            device.health = device.healthMax
        end
    end
    return ship
end

---------------------------------------------------------------------------
-- ENERGY

function Ship:Capacity()
    return math.floor(self.reactor + 0.001)
end

function Ship:Used()
    local n = 0
    for _, device in ipairs(self:Devices()) do
        if device.on then n = n + device.def.energy end
    end
    return n
end

function Ship:Free()
    return self:Capacity() - self:Used()
end

-- Weapons and system, in the order in which they are switched off when energy is missing: from the end
function Ship:Devices()
    local list = {}
    for _, weapon in ipairs(self.weapons) do table.insert(list, weapon) end
    if self.system then table.insert(list, self.system) end
    return list
end

-- Switches a device. Returns "on", "off", or nil if there is not enough energy.
function Ship:Toggle(device)
    device.tripped = false
    if device.on then
        device.on = false
        return "off"
    end
    if device.def.energy > self:Free() then return nil end
    device.on = true
    return "on"
end

-- Switches on everything that fits, weapons first
function Ship:PowerUp()
    for _, device in ipairs(self:Devices()) do
        if not device.on then self:Toggle(device) end
    end
end

-- With the reactor damaged, switches off what does not fit. It comes back by itself with the energy.
-- Returns the last device switched off, or nil.
function Ship:Trim()
    local off = nil
    local devices = self:Devices()
    for i = #devices, 1, -1 do
        if self:Free() >= 0 then break end
        if devices[i].on then
            devices[i].on, devices[i].tripped = false, true
            off = devices[i]
        end
    end
    return off
end

-- More reactor for the rest of the trip, up to the leds of the board
function Ship:AddEnergy(points)
    self.energyMax = math.min(R.ENERGY_MAX, self.energyMax + points)
    self.reactor = self.energyMax
    self:PowerUp()
end

---------------------------------------------------------------------------
-- HOLD: what is fitted in the ship (3 weapons and 1 system) and the spare parts

local function Make(item)
    return item.kind == "weapon" and Weapon:new(item.name) or ShipSystem:new(item.name)
end

function Ship:HoldFull()
    return #self.cargo >= BD.RUN.CARGO
end

-- A free place to fit something of that kind: number of the weapon, 1 for the system, or nil
function Ship:FreeSlot(kind)
    if kind == "weapon" then return #self.weapons < R.WEAPON_SLOTS and #self.weapons + 1 or nil end
    return not self.system and 1 or nil
end

local function Fit(ship, item, slot)
    local device = Make(item)
    if item.kind == "weapon" then ship.weapons[slot] = device else ship.system = device end
    if device.def.energy <= ship:Free() then device.on = true end
end

-- A new part: to a free slot or, if there is none, to the hold. Returns "fitted", "stored" or nil (full).
function Ship:Receive(item)
    local slot = self:FreeSlot(item.kind)
    if slot then
        Fit(self, item, slot)
        return "fitted"
    end
    if self:HoldFull() then return nil end
    table.insert(self.cargo, {kind = item.kind, name = item.name})
    return "stored"
end

-- Fits a part of the hold in a slot. What was there takes its place in the hold.
function Ship:Equip(place, slot)
    local item = table.remove(self.cargo, place)
    local old = self.system
    if item.kind == "weapon" then
        slot = math.min(slot, #self.weapons + 1)
        old = self.weapons[slot]
    end
    if old then
        table.insert(self.cargo, place, {kind = old.kind, name = old.name})
        old.on = false                      -- its energy is free for the new one
    end
    Fit(self, item, slot)
end

-- Takes a fitted part out of the ship and returns it as an item, or nil: one weapon has to stay
function Ship:Remove(kind, slot)
    local device = self.system
    if kind == "weapon" then
        if #self.weapons <= 1 then return nil end
        device = table.remove(self.weapons, slot)
    else
        self.system = nil
    end
    return {kind = kind, name = device.name}
end

---------------------------------------------------------------------------
-- UPGRADES of the crew

function Ship:Level(key)
    return self.upgrades[key] or 0
end

-- What the levels of an upgrade add (0.5 = 50 %)
function Ship:Stat(key)
    if not self.upgrades[key] then return 0 end
    for _, upgrade in ipairs(BD.UPGRADES) do
        if upgrade.key == key then return upgrade.step * self.upgrades[key] end
    end
    return 0
end

function Ship:Upgrade(key)
    local before = self:Stat("hull")
    self.upgrades[key] = self:Level(key) + 1
    local more = self:Stat("hull") - before
    self.hullMax, self.hull = self.hullMax + more, self.hull + more
end

---------------------------------------------------------------------------
-- TIME

function Ship:Evasion()
    local system = self.system and self.system:Bonus("evasion", 0) or 0
    return math.min(R.MAX_EVASION, self.def.evasion + system + self:Stat("evasion"))
end

-- Accuracy the ship adds to that of its weapons
function Ship:Accuracy()
    return (self.system and self.system:Bonus("accuracy", 0) or 0) + self:Stat("accuracy")
end

-- Under the cloak nothing hits it
function Ship:Hidden()
    local cloak = self.system and self.system:Bonus("cloak", nil)
    return cloak ~= nil and self.cloakTimer < cloak.time
end

-- Health per second that its broken parts recover
function Ship:RepairRate()
    return R.REPAIR * (self.def.repair or self.def.boss and R.BOSS_REPAIR or R.ENEMY_REPAIR) * (self.system and self.system:Bonus("repair", 1) or 1)
        * (1 + self:Stat("repair"))
end

function Ship:ReactorRate()
    return R.REACTOR_REPAIR * self.def.repair * (1 + self:Stat("repair"))
end

-- A device that will come back by itself: how much is done (0-1) and the seconds left. Otherwise, nil.
function Ship:Recovery(device)
    if device.broken then
        return device.health / device.healthMax, (device.healthMax - device.health) / self:RepairRate()
    end
    if not device.tripped then return nil end
    local need = self:Used()
    for _, other in ipairs(self:Devices()) do
        if other.tripped then need = need + other.def.energy end
        if other == device then break end
    end
    if need > self.energyMax then return nil end        -- its energy is now used by something else
    local left = math.max(0, need - self.reactor)
    return math.max(0, 1 - left / device.def.energy), left / self:ReactorRate()
end

-- What was switched off by a hit on the reactor comes back, weapons first
local function Restart(ship, event)
    for _, device in ipairs(ship:Devices()) do
        if device.tripped then
            if device.def.energy > ship:Free() then return end
            device.on, device.tripped = true, false
            event("powerBack", device)
        end
    end
end

local function UpdateCloak(ship, dt, event)
    local def = ship.system and ship.system.def.cloak
    if not def then return end
    if not ship.system:Works() then
        ship.cloakTimer = def.time                      -- switching it off and on does not hide it again
        return
    end
    local hidden = ship:Hidden()
    ship.cloakTimer = (ship.cloakTimer + dt) % def.every
    if ship:Hidden() and not hidden then event("cloak", ship.system) end
end

-- Advances loads, repairs, shield and fire. Calls event(name, device) for what happens.
function Ship:Update(dt, event)
    local system = self.system
    local repair = self:RepairRate()
    for _, device in ipairs(self:Devices()) do
        if device.health < device.healthMax then
            device.health = math.min(device.healthMax, device.health + repair * dt)
            if device.broken and device.health >= device.healthMax then
                device.broken = false
                event("repaired", device)
            end
        end
    end
    self.stun, self.weaken = math.max(0, self.stun - dt), math.max(0, self.weaken - dt)
    local factor = self.loadFactor * (system and system:Bonus("loading", 1) or 1) * (1 - self:Stat("loading"))
    for _, weapon in ipairs(self.weapons) do
        if self.stun <= 0 and weapon:Load(dt, factor) then event("ready", weapon) end
    end
    if self.reactor then
        if self.reactor < self.energyMax then
            self.reactor = math.min(self.energyMax, self.reactor + self:ReactorRate() * dt)
        end
        Restart(self, event)
    end
    UpdateCloak(self, dt, event)

    local layers = system and system:Bonus("shield", 0) or 0
    if layers == 0 then
        self.shield, self.shieldTimer = 0, 0
    elseif self.shield < layers then
        self.shieldTimer = self.shieldTimer + dt
        if self.shieldTimer >= system.def.charge then
            self.shieldTimer = 0
            self.shield = self.shield + 1
            event("shieldUp", system)
        end
    end

    local every = system and system:Bonus("hullRepair", nil)
    if every and self.hull < self.hullMax and self.hull > 0 then
        self.hullTimer = self.hullTimer + dt
        if self.hullTimer >= every then
            self.hullTimer = 0
            self.hull = self.hull + 1
        end
    end

    self.flakTimer = math.max(0, self.flakTimer - dt)
    if self.burn > 0 then
        self.burnTimer = self.burnTimer + dt
        if self.burnTimer >= R.BURN then
            self.burnTimer, self.burn = 0, self.burn - 1
            self.hull = math.max(0, self.hull - 1)
            event("burn", self)
        end
    end
end

-- Leaves the ship ready for a fight: everything repaired and just the starting ammo
function Ship:Prepare(ammo)
    for _, device in ipairs(self:Devices()) do
        device.health, device.broken = device.healthMax, false
        if device.tripped then device.on, device.tripped = true, false end
    end
    for _, weapon in ipairs(self.weapons) do
        weapon.ammo, weapon.load = math.min(ammo, weapon.def.ammoMax), 0
    end
    if self.energyMax then self.reactor = self.energyMax end
    self.shield = self.system and self.system:Bonus("shield", 0) or 0
    self.shieldTimer, self.hullTimer = 0, 0
    self.burn, self.burnTimer, self.flakTimer, self.droneTimer = 0, 0, 0, 0
    self.jamTimer, self.cloakTimer, self.stun, self.weaken = 0, 0, 0, 0
end

---------------------------------------------------------------------------
-- DAMAGE

-- True if the system can stop a shot in the air, and it does
function Ship:Intercept()
    local every = self.system and self.system:Bonus("intercept", nil)
    if not every or self.flakTimer > 0 then return false end
    self.flakTimer = every
    return true
end

-- A shot that hits. part = {kind = "hull"|"weapon"|"system"|"reactor", index}.
-- The shield goes first. A whole part takes the hit instead of the hull; a broken one does not protect it.
-- Returns hull damage, the device that has just broken (or nil), and if the shield stopped everything.
function Ship:Hit(part, def)
    local damage = def.damage + (self.weaken > 0 and 1 or 0)
    if damage > 1 and self.system then damage = math.max(1, damage - self.system:Bonus("armor", 0)) end
    if self.shield > 0 and not def.pierce then
        local stopped = math.min(self.shield, damage)
        self.shield = math.max(0, self.shield - (def.shieldDamage or damage))
        self.shieldTimer = 0
        damage = damage - stopped
        if damage <= 0 then return 0, nil, true end
    end
    if def.jam then
        for _, weapon in ipairs(self.weapons) do weapon.load = math.max(0, weapon.load - def.jam) end
    end
    if def.burn then self.burn = self.burn + def.burn end
    if def.stun then self.stun = math.max(self.stun, def.stun) end
    if def.weaken then self.weaken = math.max(self.weaken, def.weaken) end

    local device = nil
    if part.kind == "weapon" then device = self.weapons[part.index]
    elseif part.kind == "system" then device = self.system
    elseif part.kind == "reactor" then
        self.reactor = math.max(1, self.reactor - damage)
        return 0, nil, false
    end
    if device and not device.broken then
        device.health = device.health - damage * R.PART_DAMAGE * (def.partBonus or 1)
        if device.health > 0 then return 0, nil, false end
        device.health, device.broken = 0, true
        if device.load then device.load = 0 end
        if device.def.windup then device.ammo = 0 end       -- breaking a big gun also stops its shot
        -- The parts of an enemy are bolted to its hull: tearing one off hurts
        local torn = self.enemy and math.min(R.BREAK_HULL, self.hull) or 0
        self.hull = self.hull - torn
        return torn, device, false
    end

    damage = math.min(damage, self.hull)
    self.hull = self.hull - damage
    return damage, nil, false
end

function Ship:Repair(points)
    self.hull = math.max(1, math.min(self.hullMax, self.hull + points))
end

---------------------------------------------------------------------------
-- SAVE (plain data)

function Ship:Export()
    local data = {name = self.name, hull = self.hull, energy = self.energyMax, system = self.system and self.system.name,
        weapons = {}, cargo = {}, upgrades = {}}
    for i, weapon in ipairs(self.weapons) do data.weapons[i] = weapon.name end
    for i, item in ipairs(self.cargo) do data.cargo[i] = {kind = item.kind, name = item.name} end
    for key, level in pairs(self.upgrades) do data.upgrades[key] = level end
    return data
end

function Ship:Import(data)
    local ship = Ship:new(data.name)
    ship.upgrades, ship.cargo = data.upgrades, data.cargo
    ship.hullMax = ship.def.hull + ship:Stat("hull")
    ship.hull, ship.energyMax, ship.reactor = data.hull, data.energy, data.energy
    ship.weapons = {}
    for i, weapon in ipairs(data.weapons) do ship.weapons[i] = Weapon:new(weapon) end
    ship.system = data.system and ShipSystem:new(data.system) or nil
    ship:PowerUp()
    return ship
end

return Ship
