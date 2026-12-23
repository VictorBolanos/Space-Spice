-- Cargo.lua - What the ship carries. First row: the three weapons (Q W E) and the system (G) that are fitted.
-- The other two: the hold, with the spare parts. Z opens what can be done with each thing; a trader also buys it.
-- C goes to the upgrades and X goes back to the screen it was opened from ("map" or "shop").

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Input = require("/Scripts/Core/Input.lua")
local Sound = require("/Scripts/Core/Sound.lua")
local Board = require("/Scripts/Core/Board.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C

local COLS, ROWS, X0, Y0, CELL = 4, 3, 20, 7, 17
local INFO_X, INFO_COLS = 103, 21
local SYSTEM = 4                            -- place of the system; before it, the weapons; after it, the hold
local KEYS = {"Q", "W", "E", "G"}

local Cargo = {music = "calm"}

function Cargo:Enter(back)
    self.back, self.index, self.time = back, 1, 0
    self.menu, self.choice = nil, 1         -- actions for the thing chosen: {text, action, slot}
    self.note, self.noteTime = nil, 0
end

function Cargo:Say(text, sound)
    self.note, self.noteTime = text, 1.6
    Sound:Play(sound)
end

-- What there is in a place, as an item ({kind, name}), or nil
local function ItemAt(index)
    local ship = Game.run.ship
    if index > SYSTEM then return ship.cargo[index - SYSTEM] end
    if index == SYSTEM then return ship.system end
    return ship.weapons[index]
end

function Cargo:Fit(place, slot)
    Game.run.ship:Equip(place, slot)
    self:Say("Fitted", "powerOn")
end

-- Takes the thing of this place out of the ship or the hold. Nil if it is the last weapon.
local function TakeOut(index)
    local ship = Game.run.ship
    if index > SYSTEM then return table.remove(ship.cargo, index - SYSTEM) end
    return ship:Remove(index == SYSTEM and "system" or "weapon", index)
end

function Cargo:Store(index)
    local ship = Game.run.ship
    if ship:HoldFull() then self:Say("The hold is full", "denied") return end
    local item = TakeOut(index)
    if not item then self:Say("Keep one weapon", "denied") return end
    table.insert(ship.cargo, item)
    self:Say("Stored in the hold", "powerOff")
end

function Cargo:Sell(index)
    local item = TakeOut(index)
    if not item then self:Say("Keep one weapon", "denied") return end
    local price = Game.run:SellPrice(item)
    Game.run:Earn(price)
    self:Say(Lang:F("Sold: +%sc", price), "coin")
end

-- The actions for the thing under the cursor
function Cargo:Open()
    local run, index, item = Game.run, self.index, ItemAt(self.index)
    local ship, place, menu = run.ship, index - SYSTEM, {}
    if index <= SYSTEM then
        table.insert(menu, {text = "Move to the hold", action = function() self:Store(index) end})
    elseif item.kind == "system" then
        table.insert(menu, {text = Lang:F(ship.system and "Swap with %s" or "Fit in %s", KEYS[SYSTEM]), slot = SYSTEM,
            action = function() self:Fit(place, 1) end})
    else
        for slot = 1, math.min(BD.COMBAT.WEAPON_SLOTS, #ship.weapons + 1) do
            table.insert(menu, {text = Lang:F(ship.weapons[slot] and "Swap with %s" or "Fit in %s", KEYS[slot]), slot = slot,
                action = function() self:Fit(place, slot) end})
        end
    end
    if run.shop then
        table.insert(menu, {text = Lang:F("Sell: +%sc", run:SellPrice(item)), action = function() self:Sell(index) end})
    end
    table.insert(menu, {text = "Cancel", action = function() end})
    self.menu, self.choice = menu, 1
end

function Cargo:UpdateMenu()
    local move = Input:Vertical()
    if move ~= 0 then
        self.choice = (self.choice - 1 + move) % #self.menu + 1
        Sound:Play("move")
    end
    if Input:Take("x") then
        self.menu = nil
        Sound:Play("move")
    elseif Input:Take("z") then
        Sound:Play("ok")
        local action = self.menu[self.choice].action
        self.menu = nil
        action()
        Game.run:Store()
    end
end

function Cargo:Update(dt)
    self.time, self.noteTime = self.time + dt, self.noteTime - dt
    if self.menu then self:UpdateMenu() return end
    local dx, dy = Input:Horizontal(), Input:Vertical()
    if dx ~= 0 or dy ~= 0 then
        local col, row = (self.index - 1) % COLS, math.floor((self.index - 1) / COLS)
        self.index = (row + dy) % ROWS * COLS + (col + dx) % COLS + 1
        self.noteTime = 0
        Sound:Play("move")
    end
    -- Shortcut: Q W E fit there the weapon under the cursor
    local item = ItemAt(self.index)
    for slot, key in ipairs(Input.FIRE) do
        if Input:Take(key) and self.index > SYSTEM and item and item.kind == "weapon" then
            self:Fit(self.index - SYSTEM, slot)
            Game.run:Store()
            return
        end
    end
    if Input:Take("z") then
        if item then
            Sound:Play("ok")
            self:Open()
        else
            self:Say("Nothing here", "denied")
        end
    elseif Input:Take("c") then
        Sound:Play("ok")
        Game:Go("upgrades", self.back)
    elseif Input:Take("x") then
        Sound:Play("ok")
        Game:Go(self.back)
    end
end

local function Place(index)
    return X0 + (index - 1) % COLS * CELL, Y0 + math.floor((index - 1) / COLS) * CELL
end

function Cargo:Draw()
    local run = Game.run
    Utils:Space(self.time * 2)
    Utils:Sprite(Assets.cargo, 0, 0)
    for index = 1, COLS * ROWS do
        local x, y = Place(index)
        local item = ItemAt(index)
        if item then
            Utils:Icon(item.kind, run:Def(item).icon, x, y)
        elseif index <= SYSTEM then
            Utils:TextCenter(x + 9, y + 6, KEYS[index], C.dim)
        end
    end
    local chosen = self.menu and self.menu[self.choice].slot
    if chosen and Game:Blink(3) then Utils:Sprite(Assets.slot, Place(chosen)) end
    Utils:Sprite(Assets.slot, Place(self.index))

    local item = ItemAt(self.index)
    if not item then
        Utils:Text(INFO_X, 8, self.index > SYSTEM and "Hold: empty" or Lang:F("Slot %s: empty", KEYS[self.index]), C.dim)
        Utils:Text(INFO_X, 16, Utils:Wrap(self.index > SYSTEM and "Spare weapons and systems go here."
            or "Fit here something of the hold.", INFO_COLS))
    else
        Utils:Text(INFO_X, 8, item.name, C.on)
        if self.menu then
            for i, option in ipairs(self.menu) do
                local on = i == self.choice
                if on then Utils:Box(INFO_X - 1, 9 + i * 7, 185, 15 + i * 7, C.dark) end
                Utils:Text(INFO_X, 9 + i * 7, (on and "> " or "  ") .. Lang:T(option.text), on and C.on or C.white)
            end
        else
            Utils:Text(INFO_X, 16, Utils:Wrap(run:Describe(item), INFO_COLS))
        end
    end
    if self.noteTime > 0 then
        Utils:Text(INFO_X, 51, self.note, C.off)
    elseif not self.menu then
        Utils:Text(INFO_X, 44, run.shop and item and Lang:F("Z: menu, sell +%s", run:SellPrice(item))
            or item and "Z: change" or "", C.good)
        Utils:Text(INFO_X, 51, Lang:F("%sc  C: upgrades", run.credits) .. (run.tech > 0 and "!" or ""), C.off)
    end
    for _, name in ipairs({"z", "x", "up", "down", "left", "right"}) do Board:Light(name) end
    if not self.menu then Board:Light("c", C.off) end
end

return Cargo
