-- Shop.lua - Hull repair, energy, weapons and systems. Z buys, X goes on, C opens the hold, where things
-- are sold. What is bought goes to a free slot of the ship or, if there is none, to the hold.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C

local COLS, X0, Y0, CELL = 4, 20, 7, 17     -- grid of the layout
local INFO_X, INFO_COLS = 103, 21

local Shop = {music = "calm"}

-- `count` different names of the table, at random. With `cheap`, the first one costs that at most.
local function Pick(data, count, except, cheap)
    local list, out = {}, {}
    for name, def in pairs(data) do
        if name ~= except and not def.enemyOnly then table.insert(list, name) end
    end
    table.sort(list)
    while #out < count and #list > 0 do
        local i = math.random(1, #list)
        if #out > 0 or not cheap or data[list[i]].price <= cheap then table.insert(out, table.remove(list, i)) end
    end
    return out
end

-- Plain data, because it is saved with the trip: {kind, name, sold}
local function NewStock(ship)
    local items = {{kind = "repair"}, {kind = "energy"}}
    for _, name in ipairs(Pick(BD.WEAPONS, BD.SHOP.WEAPONS, nil, BD.SHOP.CHEAP)) do
        table.insert(items, {kind = "weapon", name = name})
    end
    for _, name in ipairs(Pick(BD.SYSTEMS, BD.SHOP.SYSTEMS, ship.system and ship.system.name)) do
        table.insert(items, {kind = "system", name = name})
    end
    return items
end

function Shop:Enter()
    local ship = Game.run.ship
    self.index, self.time, self.note, self.noteTime = 1, 0, nil, 0
    Game.battle = nil
    -- The stock lasts while the ship is docked, even if the console is switched off
    Game.run.stock = Game.run.stock or NewStock(ship)
    self.items = Game.run.stock
    Game.run:Store()
end

-- What it really costs now, and why it cannot be bought (or nil)
function Shop:Price(item)
    local ship = Game.run.ship
    if item.sold then return 0, "Sold" end
    if item.kind == "repair" then
        return BD.SHOP.REPAIR_PRICE, ship.hull >= ship.hullMax and "Hull is whole" or nil
    elseif item.kind == "energy" then
        local extra = ship.energyMax - ship.def.energy
        return BD.SHOP.ENERGY_PRICE + extra * BD.SHOP.ENERGY_STEP,
            ship.energyMax >= BD.COMBAT.ENERGY_MAX and "Reactor at maximum" or nil
    end
    return Game.run:Def(item).price, not ship:FreeSlot(item.kind) and ship:HoldFull() and "Hold full: C, sell" or nil
end

function Shop:Say(text, sound)
    self.note, self.noteTime = text, 1.6
    Sound:Play(sound)
end

function Shop:Buy()
    local run = Game.run
    local ship, item = run.ship, self.items[self.index]
    local price, problem = self:Price(item)
    if problem then self:Say(problem, "denied") return end
    if run.credits < price then self:Say("Not enough credits", "denied") return end

    run:Earn(-price)
    local text = "Thank you!"
    if item.kind == "repair" then
        ship:Repair(BD.SHOP.REPAIR)
    elseif item.kind == "energy" then
        ship:AddEnergy(1)
    else
        text = ship:Receive(item) == "fitted" and "Fitted in your ship" or "Stored in your hold"
        item.sold = true
    end
    run:Store()
    self:Say(text, "coin")
end

function Shop:Update(dt)
    self.time, self.noteTime = self.time + dt, self.noteTime - dt
    local dx, dy = Input:Horizontal(), Input:Vertical()
    if dx ~= 0 or dy ~= 0 then
        local col, row = (self.index - 1) % COLS, math.floor((self.index - 1) / COLS)
        self.index = (row + dy) % 2 * COLS + (col + dx) % COLS + 1
        self.noteTime = 0
        Sound:Play("move")
    end
    if Input:Take("z") then
        self:Buy()
    elseif Input:Take("c") then
        Sound:Play("ok")
        Game:Go("cargo", "shop")
    elseif Input:Take("x") then
        Sound:Play("ok")
        Game:Go("map")
    end
end

local function Icon(item, x, y, tint)
    if item.kind == "repair" then Utils:Sprite(Assets.items, x + 1, y + 1, 0, 0, tint)
    elseif item.kind == "energy" then Utils:Sprite(Assets.items, x + 1, y + 1, 1, 0, tint)
    else Utils:Icon(item.kind, Game.run:Def(item).icon, x, y, tint) end
end

local function Describe(item)
    if item.kind == "repair" then return "Hull repair", Lang:F("+%s hull points.", BD.SHOP.REPAIR) end
    if item.kind == "energy" then return "Reactor", "+1 energy, for good." end
    return item.name, Game.run:Describe(item)
end

function Shop:Draw()
    local run = Game.run
    Utils:Space(self.time * 2)
    Utils:Sprite(Assets.shop, 0, 0)
    for i, item in ipairs(self.items) do
        local x, y = X0 + (i - 1) % COLS * CELL, Y0 + math.floor((i - 1) / COLS) * CELL
        local _, problem = self:Price(item)
        Icon(item, x, y, problem and C.dim or C.white)
        if item.sold then Utils:Sprite(Assets.items, x + 1, y + 1, 2) end
    end
    Utils:Sprite(Assets.slot, X0 + (self.index - 1) % COLS * CELL, Y0 + math.floor((self.index - 1) / COLS) * CELL)
    Utils:TextRight(79, 47, tostring(run.credits), C.off)

    local item = self.items[self.index]
    local title, text = Describe(item)
    local price, problem = self:Price(item)
    Utils:Text(INFO_X, 8, title, C.on)
    Utils:Text(INFO_X, 16, Utils:Wrap(text, INFO_COLS))
    if self.noteTime > 0 then
        Utils:Text(INFO_X, 44, self.note, C.off)
    elseif problem then
        Utils:Text(INFO_X, 44, problem, C.off)
    else
        Utils:Text(INFO_X, 44, Lang:F("Price %sc", price), price <= run.credits and C.good or C.broken)
    end
    Utils:Text(INFO_X, 51, "C: hold and sell", Game:Blink(0.5) and C.off or C.white)
    Board:Light("c", C.off)
    Board:Light("z", not problem and price <= run.credits and C.good or C.dim)
    Board:Light("x")
    for _, name in ipairs({"up", "down", "left", "right"}) do Board:Light(name) end
end

return Shop
