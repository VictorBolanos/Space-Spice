-- Star.lua - One of the nine stars of the trip: 4 columns of planets, and one is chosen in each column

local BD = require("/Scripts/Core/BD.lua")
local Planet = require("/Scripts/Game/Planet.lua")

local Star = {}
Star.__index = Star

local function Any(list)
    return list and math.random(1, #list) or 0
end

-- boss: who waits in its last planet.
-- picks: what was chosen in a saved trip (nil = at random): two numbers for each planet
function Star:new(number, boss, picks)
    local def = BD.STARS[number]
    if not picks then
        picks = {fights = {}, events = {}}
        for _, column in ipairs(def.columns) do
            for _, planet in ipairs(column) do
                table.insert(picks.fights, Any(planet.fights))
                table.insert(picks.events, Any(planet.events))
            end
        end
    end
    local columns, n = {}, 0
    for c, column in ipairs(def.columns) do
        columns[c] = {}
        for r, planet in ipairs(column) do
            n = n + 1
            columns[c][r] = Planet:new(planet, boss, {picks.fights[n], picks.events[n]})
        end
    end
    return setmetatable({number = number, def = def, boss = boss, picks = picks, columns = columns}, Star)
end

function Star:Planet(column, row)
    return self.columns[column][row]
end

return Star
