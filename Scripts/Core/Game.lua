-- Game.lua - What all the screens share: the trip, the fight, the screen change and the power buttons.
-- The screens are registered by GameController, so that they can call each other without a circular require.
-- A screen is a table with Enter(...), Update(dt) and Draw(). Optional: music (nil = no change).

local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")

local Game = {
    screens = {},
    name = "", screen = nil,
    back = nil,             -- name of the screen under the options
    run = nil,              -- Run in progress
    battle = nil,           -- Combat in progress
    preview = nil,          -- ship shown on the board when there is no trip (hangar)
    clock = 0,              -- s since power on, for blinks
    noEnergy = 0,           -- s left of the "not enough energy" warning
    speed = 1               -- debug board
}

function Game:Go(name, ...)
    self.name, self.screen, self.back = name, self.screens[name], nil
    Input:Clear()
    self.screen:Enter(...)
end

-- The options open over any screen and close without entering it again: they also pause a fight
function Game:OpenOptions()
    local back = self.name
    self:Go("options", back)
    self.back = back
end

function Game:CloseOptions()
    self.name, self.screen, self.back = self.back, self.screens[self.back], nil
    Input:Clear()
end

-- To the stop where a saved trip was left
function Game:Continue(run)
    self.run, self.preview = run, nil
    self:Go(run.shop and "shop" or "map")
end

function Game:Ship()
    return self.run and self.run.ship or self.preview
end

-- True half of the time, `rate` times per second
function Game:Blink(rate)
    return self.clock * rate % 1 < 0.5
end

local function Toggle(ship, device)
    local result = ship:Toggle(device)
    if not result then Game.noEnergy = 1.5 end
    Sound:Play(result == "on" and "powerOn" or result == "off" and "powerOff" or "denied")
end

-- A S D: weapons. G: system. They work at any moment of a trip.
function Game:Power(dt)
    self.noEnergy = self.noEnergy - dt
    if not self.run then return end
    local ship = self.run.ship
    for i, key in ipairs(Input.POWER) do
        if ship.weapons[i] and Input:Take(key) then Toggle(ship, ship.weapons[i]) end
    end
    if ship.system and Input:Take("g") then Toggle(ship, ship.system) end
end

return Game
