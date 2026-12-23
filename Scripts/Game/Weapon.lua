-- Weapon.lua - A weapon of any ship: it loads ammo while it is on, breaks and repairs itself

local BD = require("/Scripts/Core/BD.lua")

local Weapon = {}
Weapon.__index = Weapon

function Weapon:new(name)
    local def = BD.WEAPONS[name]
    assert(def, "unknown weapon: " .. tostring(name))
    return setmetatable({
        kind = "weapon", name = name, def = def,
        healthMax = BD.COMBAT.WEAPON_HEALTH, health = BD.COMBAT.WEAPON_HEALTH,
        broken = false,             -- at 0 health; it works again when it is whole
        on = false,
        tripped = false,            -- switched off by a hit on the reactor; it comes back by itself
        ammo = 0, load = 0          -- load: 0-1 of the next ammo
    }, Weapon)
end

-- Working: on, and not broken
function Weapon:Works()
    return self.on and not self.broken
end

-- Loads. True when it gets a new ammo.
function Weapon:Load(dt, factor)
    if not self:Works() or self.ammo >= self.def.ammoMax then return false end
    self.load = self.load + dt / (self.def.load * factor)
    if self.load < 1 then return false end
    self.ammo = self.ammo + 1
    self.load = self.ammo < self.def.ammoMax and self.load - 1 or 0
    return true
end

return Weapon
