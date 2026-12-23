-- Planet.lua - A stop of the trip: what is there, who waits and what it pays

local BD = require("/Scripts/Core/BD.lua")

local Planet = {}
Planet.__index = Planet

Planet.LABELS = {port = "PORT", fight = "PIRATES", signal = "SIGNAL", boss = "CHIEF"}

-- boss: name of the star's boss. pick = {fight, event}: which one of each list of the data waits here
function Planet:new(def, boss, pick)
    local fight = {}
    for i, name in ipairs(def.fights and def.fights[pick[1]] or {}) do
        fight[i] = name == "boss" and boss or name
    end
    return setmetatable({def = def, name = def.name, fight = fight, event = def.events and def.events[pick[2]]}, Planet)
end

function Planet:Label()
    if self.def.kind == "boss" and BD.ENEMIES[self.fight[1]].final then return "BIG BOSS" end
    return self.LABELS[self.def.kind]
end

function Planet:Reward()
    local total = 0
    for _, name in ipairs(self.fight) do total = total + BD.ENEMIES[name].credits end
    return total
end

return Planet
