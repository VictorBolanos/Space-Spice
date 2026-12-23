-- Upgrades.lua - What the crew has learned: five skills with five levels, paid with the tech points of the fights.
-- X or C go back to the hold.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C

local Upgrades = {music = "calm"}

-- back: the screen under the hold
function Upgrades:Enter(back)
    self.back, self.index, self.time = back, 1, 0
    self.note, self.noteTime = nil, 0
end

-- Tech points of the next level, or nil at the maximum
local function Cost(ship, upgrade)
    local level = ship:Level(upgrade.key)
    return level < BD.UPGRADE_MAX and level + 1 or nil
end

function Upgrades:Buy()
    local run, upgrade = Game.run, BD.UPGRADES[self.index]
    local cost = Cost(run.ship, upgrade)
    self.noteTime = 1.6
    if not cost or cost > run.tech then
        self.note = cost and "Win fights to get more tech points" or "At its maximum"
        Sound:Play("denied")
        return
    end
    run.tech = run.tech - cost
    run.ship:Upgrade(upgrade.key)
    run:Store()
    self.note = Lang:F("%s: level %s", upgrade.name, run.ship:Level(upgrade.key))
    Sound:Play("powerOn")
end

function Upgrades:Update(dt)
    self.time, self.noteTime = self.time + dt, self.noteTime - dt
    local move = Input:Vertical()
    if move ~= 0 then
        self.index = (self.index - 1 + move) % #BD.UPGRADES + 1
        self.noteTime = 0
        Sound:Play("move")
    end
    if Input:Take("z") then
        self:Buy()
    elseif Input:Take("x") or Input:Take("c") then
        Sound:Play("ok")
        Game:Go("cargo", self.back)
    end
end

local function Amount(upgrade, level)
    local value = upgrade.step * level
    return "+" .. math.floor(upgrade.unit == "%" and value * 100 + 0.5 or value) .. upgrade.unit
end

function Upgrades:Draw()
    local run = Game.run
    local ship = run.ship
    Utils:Space(self.time * 2)
    Utils:Sprite(Assets.window, 0, 0)
    Utils:Text(27, 6, "UPGRADES", C.off)
    Utils:TextRight(178, 6, Lang:F("Tech points %s", run.tech), run.tech > 0 and C.good or C.dim)
    for i, upgrade in ipairs(BD.UPGRADES) do
        local on, y = i == self.index, 6 + i * 7
        local level, cost = ship:Level(upgrade.key), Cost(ship, upgrade)
        if on then Utils:Box(26, y, 178, y + 6, C.dark) end
        Utils:Text(28, y, (on and "> " or "  ") .. Lang:T(upgrade.name), on and C.on or C.white)
        for k = 1, BD.UPGRADE_MAX do
            Utils:Box(84 + k * 6, y + 1, 88 + k * 6, y + 5, k <= level and C.good or C.panel)
        end
        Utils:Text(123, y, level > 0 and Amount(upgrade, level) or "-", C.off)
        Utils:TextRight(178, y, cost and Lang:F("cost %s", cost) or "MAX", cost and cost <= run.tech and C.good or C.dim)
    end
    local upgrade = BD.UPGRADES[self.index]
    if self.noteTime > 0 then
        Utils:Text(28, 49, self.note, C.off)
    else
        Utils:Text(28, 49, Lang:F("Each level: %s %s", Amount(upgrade, 1), upgrade.info))
    end
    local cost = Cost(ship, upgrade)
    Board:Light("z", cost and cost <= run.tech and C.good or C.dim)
    for _, name in ipairs({"x", "c", "up", "down"}) do Board:Light(name) end
end

return Upgrades
