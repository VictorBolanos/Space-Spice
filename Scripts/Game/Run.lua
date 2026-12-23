-- Run.lua - The trip in progress: nine stars in a row, each one with its boss. It has the ship, the credits,
-- the tech points, the score and where it is. Saved in its slot of the Flash at each stop.

local BD = require("/Scripts/Core/BD.lua")
local Save = require("/Scripts/Core/Save.lua")
local Lang = require("/Scripts/Core/Lang.lua")
local Ship = require("/Scripts/Game/Ship.lua")
local Star = require("/Scripts/Game/Star.lua")

local Run = {}
Run.__index = Run

-- The list in another order, without `except`
local function Shuffle(list, except)
    local out = {}
    for _, name in ipairs(list) do
        if name ~= except then table.insert(out, math.random(1, #out + 1), name) end
    end
    return out
end

-- The boss of each star: the big ones close the sectors, and in the others wait the ships nobody chose
local function ChooseBosses(shipName)
    local chiefs, finals, bosses = {}, Shuffle(BD.FINAL_BOSSES), {}
    for i, star in ipairs(BD.STARS) do
        if #chiefs == 0 then chiefs = Shuffle(BD.PLAYER_SHIPS, shipName) end
        if #finals == 0 then finals = Shuffle(BD.FINAL_BOSSES) end
        bosses[i] = table.remove(star.final and finals or chiefs)
    end
    return bosses
end

-- difficulty: number in BD.DIFFICULTIES. slot: where it is saved.
function Run:new(shipName, difficulty, slot)
    local bosses = ChooseBosses(shipName)
    return setmetatable({
        slot = slot or 1, ship = Ship:new(shipName), difficulty = difficulty, credits = BD.RUN.CREDITS, tech = 0,
        points = 0, time = 0, kills = 0,
        bosses = bosses, starNumber = 1, star = Star:new(1, bosses[1]),
        column = 1, row = 1,
        shop = true,                -- there is a shop at this stop
        stock = nil                 -- what it sells (see Shop)
    }, Run)
end

-- What the difficulty and the star do to the enemies, and the points of the difficulty
function Run:Level()
    local level, star = BD.DIFFICULTIES[self.difficulty], self.star.def
    return {hull = level.hull * star.hull, load = level.load * star.load, points = level.points}
end

function Run:Planet()
    return self.star:Planet(self.column, self.row)
end

function Run:Earn(credits)
    self.credits = math.max(0, math.min(BD.RUN.CREDITS_MAX, self.credits + credits))
end

function Run:IsLastPlanet()
    return self.column == #self.star.columns
end

function Run:IsLastStar()
    return self.starNumber == #BD.STARS
end

-- To the first planet of the next star
function Run:Jump()
    self.starNumber = self.starNumber + 1
    self.star = Star:new(self.starNumber, self.bosses[self.starNumber])
    self.column, self.row, self.shop, self.stock = 1, 1, true, nil
    self.ship:Repair(BD.RUN.JUMP_REPAIR)
end

---------------------------------------------------------------------------
-- PARTS: buying, selling and finding

function Run:Def(item)
    return item.kind == "weapon" and BD.WEAPONS[item.name] or BD.SYSTEMS[item.name]
end

-- What a part does, in lines of 21 characters
function Run:Describe(item)
    local def = self:Def(item)
    if item.kind == "system" then return Lang:F("Uses %s energy. %s", def.energy, def.info) end
    return Lang:F("Dmg %s %s%% %ss\n%s", def.damage .. (def.shots and "x" .. def.shots or ""),
        math.floor(def.accuracy * 100 + 0.5), string.format("%.1f", def.load), def.info)
end

function Run:SellPrice(item)
    return math.floor(self:Def(item).price * BD.SHOP.SELL)
end

-- A part that was found. Without room for it, its price. Returns what to tell.
function Run:Find(item)
    local where = self.ship:Receive(item)
    if where then return Lang:F(where == "fitted" and "%s: fitted" or "%s: in the hold", item.name) end
    local price = self:SellPrice(item)
    self:Earn(price)
    return Lang:F("%s: hold full, +%sc", item.name, price)
end

-- Any weapon or system ("weapon" or "system") that can be sold, at random
function Run:AnyItem(kind)
    local names = {}
    for name, def in pairs(kind == "weapon" and BD.WEAPONS or BD.SYSTEMS) do
        if not def.enemyOnly then table.insert(names, name) end
    end
    table.sort(names)
    return {kind = kind, name = names[math.random(1, #names)]}
end

-- One of the parts of a boss
function Run:Loot(enemy)
    local list = {}
    for _, device in ipairs(enemy:Devices()) do
        if not device.def.enemyOnly then table.insert(list, {kind = device.kind, name = device.name}) end
    end
    return list[math.random(1, #list)]
end

---------------------------------------------------------------------------

-- Points for what is left when the trip is finished
function Run:FinalBonus()
    return self.ship.hull * BD.RUN.HULL_POINTS + self.credits * BD.RUN.CREDIT_POINTS
end

---------------------------------------------------------------------------
-- SAVING: the trip as one line of text, fields between ";" and lists between ",".
-- Another order or other fields: another BD.VERSION.

local LETTER = {weapon = "w", system = "s", repair = "r", energy = "e"}
local KIND = {w = "weapon", s = "system", r = "repair", e = "energy"}

-- An item is its letter, its name and "!" if the trader has already sold it
local function PackItems(items)
    local out = {}
    for i, item in ipairs(items) do out[i] = LETTER[item.kind] .. (item.name or "") .. (item.sold and "!" or "") end
    return table.concat(out, ",")
end

local function Split(text, separator)
    local out = {}
    if text == "" then return out end
    for part in string.gmatch(text .. separator, "([^" .. separator .. "]*)" .. separator) do table.insert(out, part) end
    return out
end

local function UnpackItems(text)
    local out = {}
    for i, part in ipairs(Split(text, ",")) do
        local sold = string.sub(part, -1) == "!"
        local name = string.sub(part, 2, sold and -2 or -1)
        out[i] = {kind = KIND[string.sub(part, 1, 1)], name = name ~= "" and name or nil, sold = sold or nil}
    end
    return out
end

-- One digit for each number
local function Digits(text)
    local out = {}
    for i = 1, #text do out[i] = tonumber(string.sub(text, i, i)) end
    return out
end

function Run:Pack()
    local ship, levels = self.ship:Export(), {}
    for i, upgrade in ipairs(BD.UPGRADES) do levels[i] = ship.upgrades[upgrade.key] or 0 end
    return table.concat({
        "T", ship.name, ship.hull, ship.energy, ship.system or "", table.concat(ship.weapons, ","),
        PackItems(ship.cargo), table.concat(levels), self.credits, self.tech, self.points, math.floor(self.time),
        self.kills, table.concat(self.bosses, ","), self.starNumber, self.column, self.row, self.shop and 1 or 0,
        self.difficulty, table.concat(self.star.picks.fights), table.concat(self.star.picks.events),
        self.stock and PackItems(self.stock) or ""
    }, ";")
end

function Run:Store()
    Save.last = self.slot
    Save:SetSlot(self.slot, self:Pack())
end

-- The trip of a slot, or nil if it is empty
function Run:Restore(slot)
    local text = Save:Slot(slot)
    if not text then return nil end
    local f = Split(text, ";")
    local upgrades, bosses, number = {}, Split(f[14], ","), tonumber(f[15])
    for i, level in ipairs(Digits(f[8])) do upgrades[BD.UPGRADES[i].key] = level > 0 and level or nil end
    return setmetatable({
        slot = slot,
        ship = Ship:Import({
            name = f[2], hull = tonumber(f[3]), energy = tonumber(f[4]), system = f[5] ~= "" and f[5] or nil,
            weapons = Split(f[6], ","), cargo = UnpackItems(f[7]), upgrades = upgrades
        }),
        credits = tonumber(f[9]), tech = tonumber(f[10]), points = tonumber(f[11]), time = tonumber(f[12]),
        kills = tonumber(f[13]), bosses = bosses, starNumber = number,
        star = Star:new(number, bosses[number], {fights = Digits(f[20]), events = Digits(f[21])}),
        column = tonumber(f[16]), row = tonumber(f[17]), shop = f[18] == "1", difficulty = tonumber(f[19]),
        stock = f[22] ~= "" and UnpackItems(f[22]) or nil
    }, Run)
end

-- End of the trip: its slot is empty again and the best score is kept. True if it is a new record.
function Run:Finish()
    local record = self.points > Save.best
    if record then Save.best = self.points end
    Save:SetSlot(self.slot, nil)
    return record
end

return Run
