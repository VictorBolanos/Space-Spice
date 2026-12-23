-- Ending.lua - End of the trip: home at last or ship lost, points and record

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C

local Ending = {music = "calm"}

function Ending:Enter(won)
    local run = Game.run
    self.won, self.time = won, 0
    self.bonus = won and run:FinalBonus() or 0
    run.points = run.points + self.bonus
    self.record = run:Finish()
    Game.battle = nil
    if won then Sound:Play("win") end
end

function Ending:Update(dt)
    self.time = self.time + dt
    if self.time > 0.8 and Input:Take("z") then
        Sound:Play("ok")
        Game:Go("title")
    end
end

function Ending:Draw()
    local run = Game.run
    Utils:Space(self.time * (self.won and 20 or 2))
    Utils:Sprite(Assets.window, 0, 0)
    Utils:Text(27, 9, self.won and "HOME AT LAST" or "GAME OVER", self.won and C.good or C.broken)
    Utils:TextRight(178, 9, math.floor(run.time / 60) .. "m " .. math.floor(run.time % 60) .. "s", C.white)
    local star = run.star.def
    local text = Utils:Wrap(self.won and star.outro or Lang:F("Your ship is now part of the %s.", star.name), 37)
    Utils:Text(27, 17, text)
    local y = 17 + Utils:Lines(text) * 7 + 2
    Utils:Text(27, y, Lang:F(self.won and "Star %s/%s   Enemies %s   Bonus %s" or "Star %s/%s   Enemies %s",
        run.starNumber, #BD.STARS, run.kills, self.bonus), C.off)
    Utils:Text(27, y + 7, Lang:F("Points %s", run.points), C.on)
    if self.record and Game:Blink(2) then Utils:TextRight(178, y + 7, "NEW RECORD!", C.good) end
    if self.time > 0.8 then Board:Light("z", Game:Blink(1) and C.on or C.white) end
end

return Ending
