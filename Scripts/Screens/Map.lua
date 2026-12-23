-- Map.lua - The star's planets, column by column: choose the next one and travel to it.
-- On arrival: event (if it has one) -> fight -> results.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")
local Combat = require("/Scripts/Game/Combat.lua")

local C = BD.C
local video = gdt.VideoChip0

local COLUMN_X = {24, 54, 88, 120}
local TRAVEL = 1.4

local Map = {music = "calm"}

function Map:Enter()
    local run = Game.run
    self.row, self.travel, self.time = 1, nil, 0
    Game.battle = nil
    run:Store()
end

local function StartFight(planet, extra, ammo)
    local names = {}
    for _, name in ipairs(planet.fight) do table.insert(names, name) end
    if extra then names[math.min(#names + 1, 3)] = extra end     -- three ships fit: it takes the last place
    Game.battle = Combat:new(Game.run.ship, names, ammo, Game.run:Level())
    Game:Go("battle")
end

-- One outcome by weight
local function Roll(outcomes)
    local total = 0
    for _, outcome in ipairs(outcomes) do total = total + outcome.weight end
    local roll = math.random() * total
    for _, outcome in ipairs(outcomes) do
        roll = roll - outcome.weight
        if roll < 0 then return outcome end
    end
    return outcomes[#outcomes]
end

local function Resolve(planet, outcome)
    local run = Game.run
    local text = Lang:T(outcome.text)
    local function Add(amount, what) text = text .. "\n" .. Lang:F(what, (amount > 0 and "+" or "") .. amount) end
    if outcome.credits then
        run:Earn(outcome.credits)
        Add(outcome.credits, "%s credits")
        Sound:Play("coin")
    end
    if outcome.hull then
        run.ship:Repair(outcome.hull)
        Add(outcome.hull, "%s hull")
        Sound:Play(outcome.hull > 0 and "repaired" or "hurt")
    end
    if outcome.energy then
        run.ship:AddEnergy(outcome.energy)
        Add(outcome.energy, "%s energy")
        Sound:Play("powerOn")
    end
    if outcome.tech then
        run.tech = run.tech + outcome.tech
        Add(outcome.tech, "%s tech point")
        Sound:Play("powerOn")
    end
    if outcome.item then
        text = text .. "\n" .. run:Find(run:AnyItem(outcome.item))
        Sound:Play("coin")
    end
    Game:Go("message", {text = text, planet = planet, next = function()
        if outcome.noFight then
            run.shop = planet.def.trader == true
            Game:Go(run.shop and "shop" or "map")
        else
            StartFight(planet, outcome.extra, outcome.ammo)
        end
    end})
end

local function Arrive()
    local planet = Game.run:Planet()
    local boss = BD.ENEMIES[planet.fight[1]]
    if boss.info then                       -- a big boss introduces itself
        Sound:Play("alarm")
        Game:Go("message", {text = Lang:Upper(planet.fight[1]) .. "\n" .. Lang:T(boss.info), planet = planet,
            next = function() StartFight(planet) end})
        return
    end
    if not planet.event then
        StartFight(planet)
        return
    end
    local event = BD.EVENTS[planet.event]
    local options = {}
    for i, option in ipairs(event.options) do
        options[i] = {text = option.text, action = function() Resolve(planet, Roll(option.outcomes)) end}
    end
    Game:Go("message", {text = event.text, planet = planet, options = options})
end

function Map:Update(dt)
    local run = Game.run
    self.time = self.time + dt
    if self.travel then
        self.travel = self.travel + dt / TRAVEL
        if self.travel >= 1 then
            run.column, run.row, run.shop = run.column + 1, self.row, false
            run.stock = nil
            Arrive()
        end
        return
    end
    local column = run.star.columns[run.column + 1]
    local move = Input:Vertical()
    if move ~= 0 and #column > 1 then
        self.row = (self.row - 1 + move) % #column + 1
        Sound:Play("move")
    end
    if Input:Take("z") then
        self.travel = 0
        Sound:Play("rocket")
    elseif Input:Take("x") and run.shop then
        Sound:Play("ok")
        Game:Go("shop")
    elseif Input:Take("c") then
        Sound:Play("ok")
        Game:Go("cargo", "map")
    end
end

local function Panel(i, line1, line2, c)
    Utils:Text(150, 5 + (i - 1) * 20, string.sub(Lang:T(line1), 1, 9))
    Utils:Box(149, 12 + (i - 1) * 20, 187, 18 + (i - 1) * 20, C.dark)
    Utils:Text(150, 12 + (i - 1) * 20, string.sub(Lang:T(line2), 1, 9), c)
end

function Map:Draw()
    local run = Game.run
    local star = run.star
    Utils:Box(0, 0, 191, 63, C.black)
    Utils:Space(self.time * 2)
    Utils:Sprite(Assets.maps[run.ship.def.index], 0, 0)
    Utils:Sprite(Assets.starMini, 10, 9, star.def.icon)
    local count = run.starNumber .. "/" .. #BD.STARS
    Utils:Box(20, 10, 33, 17, C.black)
    Utils:Text(21, 10, count, star.def.final and C.broken or C.off)

    -- Routes: all lead from each column to the next one
    for c = 1, #star.columns - 1 do
        for _, a in ipairs(star.columns[c]) do
            for _, b in ipairs(star.columns[c + 1]) do
                video:DrawLine(vec2(COLUMN_X[c], a.def.y), vec2(COLUMN_X[c + 1], b.def.y), C.panel)
            end
        end
    end
    local here = run:Planet()
    local goal = star:Planet(run.column + 1, self.row)
    local x1, y1 = COLUMN_X[run.column], here.def.y
    local x2, y2 = COLUMN_X[run.column + 1], goal.def.y
    video:DrawLine(vec2(x1, y1), vec2(x2, y2), C.on)

    for c, column in ipairs(star.columns) do
        for _, planet in ipairs(column) do
            local past = c < run.column or (c == run.column and planet ~= here)
            Utils:Sprite(Assets.planetMini, COLUMN_X[c] - 5, planet.def.y - 5, planet.def.mini, 0, past and C.dim or C.white)
        end
    end
    if self.travel or Game:Blink(2) then Utils:Sprite(Assets.planetMini, x2 - 5, y2 - 5, 0) end

    -- The ship: a small arrow over the current planet, or on its way
    local k = self.travel or 0
    local sx, sy = math.floor(x1 + (x2 - x1) * k), math.floor(y1 + (y2 - y1) * k)
    if not self.travel then sy = sy - 8 end
    Utils:Box(sx - 3, sy - 2, sx - 2, sy + 2, C.on)
    Utils:Box(sx - 2, sy - 1, sx + 1, sy + 1, C.white)
    Utils:Box(sx + 2, sy, sx + 3, sy, C.white)

    Panel(1, goal.name, goal:Label(), goal.def.kind == "boss" and C.broken or C.off)
    Panel(2, "Threat", string.rep("!", goal.def.threat), C.broken)
    Panel(3, goal.def.trader and "+ trader" or "Reward", goal:Reward() .. "c", C.good)

    if self.travel then return end
    Board:Light("z")
    if #star.columns[run.column + 1] > 1 then
        Board:Light("up")
        Board:Light("down")
    end
    if run.shop then Board:Light("x", C.off) end
    -- The help sits on the lower edge of the frame, on its own dark label
    Board:Light("c", run.tech > 0 and Game:Blink(1) and C.good or C.white)
    local help = Lang:T(run.shop and "Z go  X shop  C ship" or "Z go  C ship")
    if run.tech > 0 then help = help .. "+" end
    local half = #help * 2 + 2
    Utils:Box(71 - half, 52, 71 + half, 60, C.black)
    Utils:TextCenter(71, 53, help, C.white)
end

return Map
