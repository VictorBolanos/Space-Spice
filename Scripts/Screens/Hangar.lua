-- Hangar.lua - Ship selector: five places, and the list moves sideways to show the rest.
-- The board shows the ship under the cursor.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Save = require("/Scripts/Core/Save.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")
local Ship = require("/Scripts/Game/Ship.lua")
local Run = require("/Scripts/Game/Run.lua")

local C = BD.C

local SLOTS, SLOT_X, SLOT_W, SLOT_Y = 5, 18, 34, 8

local Hangar = {music = "calm"}

-- slot: where the trip will be saved (nil = the one of the last time, coming back from the next window)
function Hangar:Enter(slot)
    self.slot = slot or self.slot
    self.index = self.index or 1            -- coming back from the next window keeps the ship
    self.first = self.first or 1            -- ship in the first place
    self:Show()
end

function Hangar:Show()
    local name = BD.PLAYER_SHIPS[self.index]
    self.first = Utils:Clamp(self.first, self.index - SLOTS + 1, self.index)
    Game.preview = Ship:new(name)
end

local function Depart(difficulty)
    Save.difficulty = difficulty
    Game.run, Game.preview = Run:new(Game.preview.name, difficulty, Hangar.slot), nil
    Game.run:Store()
    Game:Go("message", {text = Game.run.star.def.intro, planet = Game.run:Planet(), next = "shop"})
end

function Hangar:Update()
    local move = Input:Horizontal()
    if move ~= 0 then
        self.index = (self.index - 1 + move) % #BD.PLAYER_SHIPS + 1
        Sound:Play("move")
        self:Show()
    end
    if Input:Take("z") then
        Sound:Play("ok")
        local options = {}
        for i, level in ipairs(BD.DIFFICULTIES) do
            options[i] = {text = level.name, info = level.info, action = function() Depart(i) end}
        end
        Game:Go("message", {text = "How hard will this trip be?", options = options, index = Save.difficulty,
            back = "hangar"})
    elseif Input:Take("x") then
        Sound:Play("ok")
        Game:Go("slots")
    end
end

-- Triangle over the edge of the list: there are more ships on that side
local function More(x, side)
    for i = 0, 4 do Utils:Box(x + side * i, 24 - (4 - i), x + side * i, 24 + (4 - i), Game:Blink(1.5) and C.off or C.white) end
end

function Hangar:Draw()
    Utils:Space(0)
    Utils:Sprite(Assets.hangar, 0, 0)
    for i = 1, SLOTS do
        local x = SLOT_X + (i - 1) * SLOT_W
        local number = self.first + i - 1
        local name = BD.PLAYER_SHIPS[number]
        if name then
            Utils:Sprite(Assets.sides, x, SLOT_Y, BD.SHIPS[name].index, 0, number == self.index and C.white or C.dim)
        end
    end
    Utils:Sprite(Assets.sides, SLOT_X + (self.index - self.first) * SLOT_W, SLOT_Y, 0, 0)
    if self.first > 1 then More(20, -1) end
    if self.first + SLOTS - 1 < #BD.PLAYER_SHIPS then More(183, 1) end
    Utils:Text(4, 6, self.index .. "/" .. #BD.PLAYER_SHIPS, C.off)
    local ship = Game.preview
    Utils:Text(20, 49, ship.name, C.on)
    Utils:Text(24 + #ship.name * Utils.CHAR_W, 49, ship.def.info)
    Board:Light("z")
    Board:Light("x")
    Board:Light("left")
    Board:Light("right")
end

return Hangar
