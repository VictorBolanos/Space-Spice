-- Board.lua - Every output of the board that is not the big screen: led strips, digits, button lights,
-- small screens and the decorative leds. Everything is written from zero each tick from the state of
-- the ship, so nothing stays lit by mistake.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Utils = require("/Scripts/Core/Utils.lua")
local Save = require("/Scripts/Core/Save.lua")
local Game = require("/Scripts/Core/Game.lua")

local C = BD.C
local video = gdt.VideoChip0

local Board = {}

local HULL = {gdt.LedStrip2, gdt.LedStrip5, gdt.LedStrip6, gdt.LedStrip7, gdt.LedStrip8}    -- 5 x 5
local LOAD = {gdt.LedStrip9, gdt.LedStrip10, gdt.LedStrip11}
local AMMO = {gdt.SegmentDisplay1, gdt.SegmentDisplay2, gdt.SegmentDisplay3}
local FIRE = {gdt.ScreenButton0, gdt.ScreenButton1, gdt.ScreenButton2}
local POWER = {gdt.LedButton5, gdt.LedButton6, gdt.LedButton7}
local LIGHTS = {
    z = gdt.LedButton0, x = gdt.LedButton1, c = gdt.LedButton2, options = gdt.LedButton3, pause = gdt.LedButton4,
    up = gdt.LedButton8, right = gdt.LedButton9, down = gdt.LedButton10, left = gdt.LedButton11
}
-- Decorative leds: steady, all on or all off (options). They never blink nor change with the game.
-- Led0 and Led1 are not here: they show the reactor and the system. There is no Led34.
local DECORATION = {gdt.Led35}
for n = 2, 33 do table.insert(DECORATION, gdt["Led" .. n]) end

local lit = {}              -- buttons the current screen lights in this tick: name -> colour
Board.alarm = false         -- the hull is low in a fight

-- The screens call this in Draw() for each button that does something now
function Board:Light(name, c)
    lit[name] = c or C.white
end

local function Strip(strip, count, colorAt)
    for i = 1, count do
        local c = colorAt(i)
        strip.States[i] = c ~= nil
        if c then strip.Colors[i] = c end
    end
end

local function Led(led, c)
    led.State = c ~= nil
    if c then led.Color = c end
end

-- Blue: working. Yellow: off. Red: broken.
local function StateColor(device)
    return device.broken and C.broken or device.on and C.on or C.off
end

---------------------------------------------------------------------------

-- The icon of a device. If it is broken or without energy, it fills up from the bottom while it comes back,
-- with the seconds left on top. Returns those seconds, or nil.
local function DrawIcon(device, ship, x, y)
    local done, left = ship:Recovery(device)
    if not done then
        Utils:Icon(device.kind, device.def.icon, x, y, device:Works() and C.white or C.dim)
        return nil
    end
    left = math.ceil(left)
    Utils:IconFill(device.kind, device.def.icon, x, y, done, device.broken and C.burnt or C.dim)
    local text = tostring(left)
    local w = #text * Utils.CHAR_W
    Utils:Box(x + 9 - w / 2 - 1, y + 9, x + 8 + w / 2, y + 16, C.black)
    Utils:Text(x + 9 - w / 2, y + 9, text, device.broken and C.broken or C.off)
    return left
end

local function DrawWeapon(i, weapon, ship)
    local button = FIRE[i]
    local x, y = button.Offset.X, button.Offset.Y
    Utils:Box(x, y, x + 15, y + 15, C.black)
    if not weapon then
        Strip(LOAD[i], 5, function() return nil end)
        for s = 1, 8 do AMMO[i].States[1][s] = false end
        POWER[i].LedState = false
        return
    end
    local c = StateColor(weapon)
    local left = DrawIcon(weapon, ship, x - 1, y - 1)
    if Game.battle and weapon:Works() and weapon.ammo > 0 and Game:Blink(2) then
        video:DrawRect(vec2(x, y), vec2(x + 15, y + 15), C.on)
    end
    Utils:Digits(AMMO[i], 1, left or weapon.ammo, c)

    -- The load strip shows the next ammo or, if the weapon is damaged, its repair (one led per health point)
    local full = weapon.ammo >= weapon.def.ammoMax
    local n = weapon.broken and weapon.health or full and 5 or weapon.load * 5
    Strip(LOAD[i], 5, function(k)
        if k <= math.floor(n + 0.001) then return c end
        if not weapon.broken and k > math.ceil(weapon.health - 0.001) then return C.nightRed end
        return nil
    end)
    POWER[i].LedState = true
    POWER[i].LedColor = c
end

local function DrawSystem(system, ship)
    local button = gdt.ScreenButton4
    local x, y = button.Offset.X, button.Offset.Y
    Utils:Box(x, y, x + 15, y + 15, C.black)
    if system then
        DrawIcon(system, ship, x - 1, y - 1)
        -- A flak drone ready to stop a shot, or the cloak hiding the ship
        if Game.battle and (system:Bonus("intercept", nil) and ship.flakTimer <= 0 or ship:Hidden()) then
            video:DrawRect(vec2(x, y), vec2(x + 15, y + 15), C.good)
        end
    end
    local whole = system and math.ceil(system.health - 0.001) or 0
    Strip(gdt.LedStrip1, 4, function(i)
        if not system then return nil end
        return i > whole and C.broken or StateColor(system)
    end)
    Led(gdt.Led1, system and StateColor(system))
end

-- Energy strip: blue in use, yellow free, red damaged, off = not owned.
local function DrawEnergy(ship)
    local max = ship and ship.energyMax or 0
    local capacity, used = ship and ship:Capacity() or 0, ship and ship:Used() or 0
    Strip(gdt.LedStrip0, BD.COMBAT.ENERGY_MAX, function(i)
        if i > max then return nil end
        return i > capacity and C.broken or i <= used and C.on or C.off
    end)
    Led(gdt.Led0, ship and (capacity < max and C.broken or used >= capacity and C.on or C.off))

    -- Small screen over the system button: the state of the reactor
    local screen = gdt.Screen3
    local x, y = screen.Offset.X, screen.Offset.Y
    Utils:Box(x, y, x + screen.Width - 1, y + screen.Height - 1, C.black)
    if ship then
        local cell = capacity >= max and 4 or math.min(3, math.floor(capacity / max * 4))
        Utils:Sprite(Assets.reactor, x + (screen.Width - 16) / 2, y + (screen.Height - 16) / 2, cell, 3)
    end
end

function Board:Update()
    local ship, run = Game:Ship(), Game.run
    self.alarm = Game.battle ~= nil and ship ~= nil and ship.hull <= ship.hullMax * BD.COMBAT.LOW_HULL

    for i = 1, 5 do
        Strip(HULL[i], 5, function(k)
            local n = (i - 1) * 5 + k
            if not ship or n > ship.hull or self.alarm and not Game:Blink(3) then return nil end
            return n <= ship.hull - 25 and C.violet or C.hull       -- the plating is a second layer over the first
        end)
    end
    for i = 1, 3 do DrawWeapon(i, ship and ship.weapons[i], ship) end
    DrawSystem(ship and ship.system, ship)
    DrawEnergy(ship)

    Strip(gdt.LedStrip3, 4, function(i) return run and i <= run.column and C.good or nil end)
    -- Stars: one led for each one of the sector, in the colour of the sector. The last led: a big boss waits here
    local sector = run and math.floor((run.starNumber - 1) / BD.SECTOR) + 1
    local sectorColor = run and (sector == 1 and C.good or sector == 2 and C.off or C.violet)
    Strip(gdt.LedStrip4, 4, function(i)
        if not run then return nil end
        if i == 4 then return run.star.def.final and C.broken or nil end
        return i <= run.starNumber - (sector - 1) * BD.SECTOR and sectorColor or nil
    end)
    Utils:Digits(gdt.SegmentDisplay4, 4, run and run.credits or 0, C.on)
    Utils:Clock(gdt.SegmentDisplay0, run and run.time or 0)

    for name, button in pairs(LIGHTS) do
        button.LedState = lit[name] ~= nil
        if lit[name] then button.LedColor = lit[name] end
    end
    lit = {}
    for _, led in ipairs(DECORATION) do Led(led, Save.lights and C.on or nil) end
end

return Board
