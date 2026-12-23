-- ShipSystem.lua - The extra system of a ship (shield, nozzle, drone...).
-- What it does is in its data (BD.SYSTEMS); Ship reads the fields.

local BD = require("/Scripts/Core/BD.lua")

local ShipSystem = {}
ShipSystem.__index = ShipSystem

function ShipSystem:new(name)
    local def = BD.SYSTEMS[name]
    assert(def, "unknown system: " .. tostring(name))
    return setmetatable({
        kind = "system", name = name, def = def,
        healthMax = BD.COMBAT.SYSTEM_HEALTH, health = BD.COMBAT.SYSTEM_HEALTH,
        broken = false, on = false, tripped = false
    }, ShipSystem)
end

function ShipSystem:Works()
    return self.on and not self.broken
end

-- A field of the system if it is working; otherwise, `default`
function ShipSystem:Bonus(field, default)
    return self:Works() and self.def[field] or default
end

return ShipSystem
