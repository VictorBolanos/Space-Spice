-- Options.lua - Window over any screen: language, music, effects, hints, board lights, and leaving the trip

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

local Options = {}

local function Level(field)
    return {
        value = function() return Save[field] > 0 and Save[field] .. "%" or "off" end,
        change = function(move)
            Save[field] = Utils:Clamp(Save[field] + move * 10, 0, 100)
            Sound[field] = Save[field]
        end
    }
end

local function Switch(field)
    return {
        value = function() return Save[field] and "on" or "off" end,
        change = function() Save[field] = not Save[field] end
    }
end

-- Screens where leaving loses nothing: in the others, the trip goes back to its last stop
local STOPS = {map = true, shop = true, cargo = true, upgrades = true}

-- back: the screen under this one
function Options:Enter(back)
    self.index, self.sure = 1, false
    local music, sfx, hints, lights = Level("music"), Level("sfx"), Switch("hints"), Switch("lights")
    self.rows = {
        {name = "Language", value = function() return Lang.NAMES[Lang.code] end, change = function(move)
            Lang:Set(Lang:Next(move))
            Save.language = Lang.code
        end},
        {name = "Music", value = music.value, change = music.change},
        {name = "Effects", value = sfx.value, change = sfx.change},
        {name = "Hints", value = hints.value, change = hints.change},
        {name = "Board lights", value = lights.value, change = lights.change}
    }
    if not Game.run or back == "ending" then return end
    local stop = STOPS[back]
    table.insert(self.rows, {name = stop and "Save and exit" or "Exit: back to the last stop", action = function()
        if stop then Game.run:Store() else Save:Write() end
        if stop and Save.failed and not self.sure then
            self.sure = true
            return
        end
        Game:Go("title")
    end})
    table.insert(self.rows, {name = "Give up the trip", action = function()
        if not self.sure then
            self.sure = true
            return
        end
        Game.run:Finish()
        Game:Go("title")
    end})
end

function Options:Close()
    Save:Write()
    Game:CloseOptions()
end

function Options:Update()
    if Input:Take("options") or Input:Take("x") or Input:Take("pause") then
        Sound:Play("ok")
        self:Close()
        return
    end
    local up = Input:Vertical()
    if up ~= 0 then
        self.index, self.sure = (self.index - 1 + up) % #self.rows + 1, false
        Sound:Play("move")
    end
    local row, side = self.rows[self.index], Input:Horizontal()
    if row.change and side ~= 0 then
        row.change(side)
        Sound:Play("move")
    end
    if Input:Take("z") then
        Sound:Play("ok")
        if row.action then row.action() else row.change(1) end
    end
end

function Options:Draw()
    Utils:Space(0)
    Utils:Sprite(Assets.window, 0, 0)
    for i, row in ipairs(self.rows) do
        local on, y = i == self.index, 1 + i * 7
        if on then Utils:Box(26, y, 178, y + 6, C.dark) end
        Utils:Text(28, y, (on and "> " or "  ") .. Lang:T(row.name), on and C.on or C.white)
        if row.value then
            Utils:TextRight(174, y, (on and "< " or "") .. Lang:T(row.value()) .. (on and " >" or ""), C.off)
        elseif on and self.sure then
            Utils:TextRight(174, y, "Z again: sure", C.broken)
        end
    end
    if Save.failed and not self.sure then Utils:TextRight(174, 50, "Could not save", C.broken) end
    for _, name in ipairs({"z", "up", "down", "left", "right"}) do Board:Light(name) end
    Board:Light("options", C.off)
end

return Options
