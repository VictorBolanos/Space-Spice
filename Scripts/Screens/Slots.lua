-- Slots.lua - The three saved trips. Z goes on with one, or starts a new one in an empty slot; C twice erases.
-- The board shows the ship of the trip under the cursor.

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

local Slots = {music = "calm"}

function Slots:Enter()
    self.time, self.index, self.runs = 0, Save.last, {}
    for n = 1, Save.SLOTS do self.runs[n] = Run:Restore(n) end
    self:Show()
end

function Slots:Show()
    self.sure = false                       -- C was pressed once
    local run = self.runs[self.index]
    Game.preview = run and run.ship
end

function Slots:Update(dt)
    self.time = self.time + dt
    local move = Input:Vertical()
    if move ~= 0 then
        self.index = (self.index - 1 + move) % Save.SLOTS + 1
        Sound:Play("move")
        self:Show()
    end
    local run = self.runs[self.index]
    if Input:Take("z") then
        Sound:Play("ok")
        if run then Game:Continue(run) else Game:Go("hangar", self.index) end
    elseif Input:Take("x") then
        Sound:Play("ok")
        Game:Go("title")
    elseif run and Input:Take("c") then
        if self.sure then
            Sound:Play("powerOff")
            Save:SetSlot(self.index, nil)
            self.runs[self.index] = nil
            self:Show()
        else
            Sound:Play("denied")
            self.sure = true
        end
    end
end

function Slots:Draw()
    Utils:Space(self.time * 2)
    Utils:Sprite(Assets.window, 0, 0)
    Utils:Text(27, 7, "YOUR TRIPS", C.off)
    if self.runs[self.index] then
        Utils:TextRight(178, 7, self.sure and "C again: sure" or "C: erase", self.sure and C.broken or C.white)
        Board:Light("c", self.sure and C.broken or C.white)
    end
    for n = 1, Save.SLOTS do
        local run, on, y = self.runs[n], n == self.index, n * 14
        if on then Utils:Box(26, y, 178, y + 13, C.dark) end
        local tint = on and C.on or C.white
        Utils:Text(28, y, (on and "> " or "  ") .. n, tint)
        if run then
            local ship, detail = run.ship, on and C.dim or C.white     -- dim cannot be read on the window
            Utils:Text(44, y, ship.name, tint)
            Utils:TextRight(178, y, Lang:F("Star %s/%s", run.starNumber, #BD.STARS), C.off)
            Utils:Text(44, y + 7, string.format("%s  %dm  %dc", Lang:T(BD.DIFFICULTIES[run.difficulty].name),
                math.floor(run.time / 60), run.credits), detail)
            Utils:TextRight(178, y + 7, Lang:F("Hull %s/%s", ship.hull, ship.hullMax), detail)
        else
            Utils:Text(44, y, "Empty: new trip", tint)
        end
    end
    for _, name in ipairs({"x", "up", "down"}) do Board:Light(name) end
    Board:Light("z", Game:Blink(1) and C.on or C.white)
end

return Slots
