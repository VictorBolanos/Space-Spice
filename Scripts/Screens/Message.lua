-- Message.lua - Window with a text and, if there are any, options to choose from.
-- Enter{text, planet, options = {{text, info, action}}, index = option marked at first,
-- next = screen or function, back = screen for X}

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C

local COLS_PLANET, COLS = 28, 37            -- characters per line, with and without a planet
local SPEED = 60                            -- characters per second

local Message = {music = "calm"}

function Message:Enter(data)
    self.data = data
    self.shown, self.index, self.time = 0, data.index or 1, 0
end

-- Not kept, because the language can change while the window is open
function Message:Text()
    return Utils:Wrap(self.data.text, self.data.planet and COLS_PLANET or COLS)
end

function Message:Update(dt)
    local options, length = self.data.options, #self:Text()
    self.time = self.time + dt
    self.shown = self.shown + dt * SPEED
    local whole = self.shown >= length
    if options and whole then
        local move = Input:Vertical()
        if move ~= 0 then
            self.index = (self.index - 1 + move) % #options + 1
            Sound:Play("move")
        end
    end
    if self.data.back and Input:Take("x") then
        Sound:Play("ok")
        Game:Go(self.data.back)
    elseif Input:Take("z") then
        if not whole then
            self.shown = length
            return
        end
        Sound:Play("ok")
        if options then
            options[self.index].action()
        elseif type(self.data.next) == "function" then
            self.data.next()
        else
            Game:Go(self.data.next)
        end
    end
end

function Message:Draw()
    local text = self:Text()
    Utils:Space(self.time * 4)
    Utils:Sprite(Assets.window, 0, 0)
    local planet, options = self.data.planet, self.data.options
    Utils:Text(27, 9, string.sub(text, 1, math.floor(self.shown)))
    if planet then Utils:Sprite(Assets.planets, 145, 13, planet.def.art % 8, math.floor(planet.def.art / 8)) end
    if self.data.back then Board:Light("x") end
    if self.shown < #text then
        Board:Light("z", C.dim)
        return
    end
    if options then
        for i, option in ipairs(options) do
            local y = 57 - (#options - i + 1) * 8
            local on = i == self.index
            if on then Utils:Box(26, y - 1, 178, y + 6, C.dark) end
            local line = option.info and Lang:F("%s: %s", option.text, option.info) or Lang:T(option.text)
            Utils:Text(28, y, (on and "> " or "  ") .. line, on and C.on or C.white)
        end
        Board:Light("up")
        Board:Light("down")
    end
    Board:Light("z", Game:Blink(1) and C.on or C.white)
end

return Message
