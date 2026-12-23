-- Title.lua - Title: to the saved trips, straight on with the last one, or change the language

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Save = require("/Scripts/Core/Save.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")
local Run = require("/Scripts/Game/Run.lua")

local C = BD.C

local Title = {music = "calm"}

function Title:Enter()
    self.time = 0
    Game.run, Game.battle, Game.preview = nil, nil, nil
    Sound:Play("intro")
end

function Title:Update(dt)
    self.time = self.time + dt
    if Input:Take("z") then
        Sound:Play("ok")
        Game:Go("slots")
    elseif Input:Take("x") and Save:Last() then
        Sound:Play("ok")
        Game:Continue(Run:Restore(Save:Last()))
    elseif Input:Take("c") then
        Sound:Play("ok")
        Lang:Set(Lang:Next())
        Save.language = Lang.code
        Save:Write()
    end
end

function Title:Draw()
    local saved = Save:Last() ~= nil
    Utils:Space(self.time * 8)
    Utils:Sprite(Assets.ringed, 122, 26, 0)
    Utils:Sprite(Assets.title, 6, 6 + math.floor(math.sin(self.time * 1.5) * 1.5 + 0.5))
    Utils:Text(8, 40, "Z play", Game:Blink(1) and C.on or C.white)
    Utils:Text(8, 48, saved and "X continue" or "By {BOLAS}", saved and C.good or C.dim)
    Utils:Text(64, 40, "C " .. Lang.NAMES[Lang:Next()])
    Utils:Text(64, 48, Lang:F("Best %s", Save.best), C.off)
    Board:Light("z")
    Board:Light("c")
    if saved then Board:Light("x", C.good) end
    Board:Light("options")
end

return Title
