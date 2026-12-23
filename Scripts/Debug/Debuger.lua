-- Debuger.lua - The debug board: keypad 4x4 with cheats and four LCDs with the state.
-- Without that board (retail version) it does nothing.
--   1 2 3 4    damage: hull, reactor, system, weapon 1
--   A B C D    repair the same
--   < ^ > v    kill the enemies, +100 credits and 1 tech point, next column or star, break the enemy weapons
--   [] O * #   god mode, full ammo, erase the save, speed x4

local BD = require("/Scripts/Core/BD.lua")
local Save = require("/Scripts/Core/Save.lua")
local Game = require("/Scripts/Core/Game.lua")

local keypad = gdt.Keypad0

local Debuger = {last = "ready", god = false, fps = 60}

local function Break(device)
    if not device then return end
    device.health = math.max(0, device.health - 1)
    device.broken = device.health <= 0
end

local function Mend(device)
    if device then device.health, device.broken = device.healthMax, false end
end

-- Keys by [row][column]: name, what it needs ("ship", "battle" or nil) and action
local KEYS = {
    {
        {"-1 hull", "ship", function(ship) ship.hull = math.max(1, ship.hull - 1) end},
        {"-1 reactor", "ship", function(ship) ship.reactor = math.max(1, ship.reactor - 1) ship:Trim() end},
        {"-1 system", "ship", function(ship) Break(ship.system) end},
        {"-1 weapon 1", "ship", function(ship) Break(ship.weapons[1]) end}
    }, {
        {"+1 hull", "ship", function(ship) ship:Repair(1) end},
        {"reactor ok", "ship", function(ship) ship.reactor = ship.energyMax end},
        {"system ok", "ship", function(ship) Mend(ship.system) end},
        {"weapon 1 ok", "ship", function(ship) Mend(ship.weapons[1]) end}
    }, {
        {"kill enemies", "battle", function(_, battle)
            for _, enemy in ipairs(battle.enemies) do
                if enemy.alive then battle:Destroy(enemy) end
            end
        end},
        {"+credits +tech", "ship", function()
            Game.run:Earn(100)
            Game.run.tech = Game.run.tech + 1
        end},
        {"next column", "ship", function()
            local run = Game.run
            if Game.name ~= "map" or Game.screen.travel then return end
            if run.column < #run.star.columns - 1 then
                run.column, run.row, run.shop, run.stock = run.column + 1, 1, true, nil
            elseif not run:IsLastStar() then
                run:Jump()
            end
            Game:Go("map")
        end},
        {"enemy guns out", "battle", function(_, battle)
            for _, enemy in ipairs(battle.enemies) do
                for _, weapon in ipairs(enemy.weapons) do weapon.health, weapon.broken = 0, true end
            end
        end}
    }, {
        {"god mode", nil, function() Debuger.god = not Debuger.god end},
        {"full ammo", "ship", function(ship)
            for _, weapon in ipairs(ship.weapons) do weapon.ammo = weapon.def.ammoMax end
        end},
        {"save erased", nil, function() Save:Reset() end},
        {"speed", nil, function() Game.speed = Game.speed == 1 and 4 or 1 end}
    }
}

function Debuger:Update()
    if not keypad then return end
    local ship, battle = Game.run and Game.run.ship, Game.battle
    for row = 1, 4 do
        for column = 1, 4 do
            if keypad.ButtonsDown[column][row] then
                local key = KEYS[row][column]
                if (key[2] == "ship" and not ship) or (key[2] == "battle" and not battle) then
                    self.last = "not now"
                else
                    self.last = key[1]
                    key[3](ship, battle)
                end
            end
        end
    end
    if Game.battle then Game.battle.god = self.god end
end

-- Two lines of 16 characters
local function Write(lcd, line1, line2)
    line1, line2 = string.sub(line1, 1, 16), string.sub(line2, 1, 16)
    lcd.Text = line1 .. string.rep(" ", 16 - #line1) .. line2
    lcd.BgColor, lcd.TextColor = BD.C.dark, BD.C.on
end

function Debuger:Draw(dt)
    if not keypad then return end
    local ship, battle = Game.run and Game.run.ship, Game.battle
    if dt > 0 then self.fps = self.fps * 0.95 + 0.05 / dt end
    Write(gdt.Lcd0, Game.name .. (Game.speed > 1 and " x4" or "") .. (self.god and " GOD" or ""),
        math.floor(self.fps + 0.5) .. " fps")
    if ship then
        Write(gdt.Lcd1, "Hull " .. ship.hull .. "/" .. ship.hullMax .. " sh " .. ship.shield,
            "En " .. ship:Used() .. "/" .. ship:Capacity() .. "/" .. ship.energyMax)
    else
        Write(gdt.Lcd1, "No ship", "")
    end
    local enemy = battle and battle.target and battle.target.enemy
    if enemy then
        Write(gdt.Lcd2, enemy.name, "Hull " .. enemy.hull .. "/" .. enemy.hullMax .. " sh " .. enemy.shield)
    else
        Write(gdt.Lcd2, "No target", "")
    end
    Write(gdt.Lcd3, "Last key:", self.last)
end

return Debuger
