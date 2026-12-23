-- GameController.lua - Entry point (CPU0). Registers the screens and runs the loop:
-- read the buttons -> update the screen on top -> draw it -> write the board.

local BD = require("/Scripts/Core/BD.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Save = require("/Scripts/Core/Save.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")
local Debuger = require("/Scripts/Debug/Debuger.lua")

Game.screens = {
    title = require("/Scripts/Screens/Title.lua"),
    slots = require("/Scripts/Screens/Slots.lua"),
    hangar = require("/Scripts/Screens/Hangar.lua"),
    message = require("/Scripts/Screens/Message.lua"),
    map = require("/Scripts/Screens/Map.lua"),
    battle = require("/Scripts/Screens/Battle.lua"),
    shop = require("/Scripts/Screens/Shop.lua"),
    cargo = require("/Scripts/Screens/Cargo.lua"),
    upgrades = require("/Scripts/Screens/Upgrades.lua"),
    ending = require("/Scripts/Screens/Ending.lua"),
    options = require("/Scripts/Screens/Options.lua")
}

local video = gdt.VideoChip0
local MAX_DT = 0.1                          -- a slow frame never makes a jump longer than this
local started = false

local function Start()
    started = true
    BD:InitColors()
    Save:Load()
    Sound.music, Sound.sfx = Save.music, Save.sfx
    Lang:Set(Save.language)
    Game:Go("title")
end

local function Tick(dt)
    Game.clock = Game.clock + dt
    if Game.name ~= "options" then
        if Input:Take("options") then
            Sound:Play("ok")
            Game:OpenOptions()
        elseif Game.name ~= "ending" then
            Game:Power(dt)
            if Game.run and not Game.screen.paused then Game.run.time = Game.run.time + dt end
        end
    end
    Game.screen:Update(dt)
end

function update()
    if not started then Start() end
    local dt = math.min(MAX_DT, gdt.CPU0.DeltaTime)
    Input:Read()
    Debuger:Update()
    for _ = 1, Game.speed do Tick(dt) end

    video:Clear(BD.C.black)
    Game.screen:Draw()
    Board:Update()
    Debuger:Draw(dt)
    if Game.screen.music then Sound:Music(Game.screen.music) end
    Sound:Update(dt)
end
