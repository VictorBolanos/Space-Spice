-- Utils.lua - Text, sprites and bars on the VideoChip, digits on the segment displays.
-- The text functions translate what they get (see Lang): give them the English text.

local BD = require("/Scripts/Core/BD.lua")
local Assets = require("/Scripts/Core/Assets.lua")
local Lang = require("/Scripts/Core/Lang.lua")

local video = gdt.VideoChip0
local C = BD.C

local Utils = {}

Utils.CHAR_W, Utils.LINE_H = 4, 7       -- advance of the 5x8 font

local floor = math.floor

function Utils:Clamp(v, a, b)
    return math.max(a, math.min(b, v))
end

function Utils:Sprite(sheet, x, y, col, row, tint)
    video:DrawSprite(vec2(floor(x), floor(y)), sheet, col or 0, row or 0, tint or C.white, C.clear)
end

-- Icon of a weapon or a system in a place of 18 x 18 pixels
local ICONS = {weapon = {"weapons", 18, 0}, system = {"systems", 16, 1}}

function Utils:Icon(kind, icon, x, y, tint)
    local sheet, size, margin = Assets[ICONS[kind][1]], ICONS[kind][2], ICONS[kind][3]
    local columns = floor(256 / size)
    self:Sprite(sheet, x + margin, y + margin, icon % columns, floor(icon / columns), tint)
end

-- The same icon coming back to life: dark, with its colours rising from the bottom up to `k` (0-1)
function Utils:IconFill(kind, icon, x, y, k, dark)
    self:Icon(kind, icon, x, y, dark)
    local sheet, size, margin = Assets[ICONS[kind][1]], ICONS[kind][2], ICONS[kind][3]
    local columns = floor(256 / size)
    local rows = floor(self:Clamp(k, 0, 1) * size)
    if rows < 1 then return end
    local top = size - rows
    video:DrawCustomSprite(vec2(floor(x) + margin, floor(y) + margin + top), sheet,
        vec2(icon % columns * size, floor(icon / columns) * size + top), vec2(size, rows), C.white, C.clear)
end

function Utils:Box(x1, y1, x2, y2, c)
    video:FillRect(vec2(floor(x1), floor(y1)), vec2(floor(x2), floor(y2)), c)
end

-- Text of one or more lines ("\n") from the top left corner
function Utils:Text(x, y, text, tint)
    text, tint = Lang:T(text), tint or C.white
    local cx, cy = floor(x), floor(y)
    for i = 1, #text do
        local b = string.byte(text, i)
        if b == 10 then
            cx, cy = floor(x), cy + self.LINE_H
        else
            if b > 32 then
                video:DrawSprite(vec2(cx, cy), Assets.font, b % 32, floor(b / 32), tint, C.clear)
            end
            cx = cx + self.CHAR_W
        end
    end
end

function Utils:TextCenter(x, y, text, tint)
    text = Lang:T(text)
    self:Text(x - #text * self.CHAR_W / 2, y, text, tint)
end

function Utils:TextRight(x, y, text, tint)
    text = Lang:T(text)
    self:Text(x - #text * self.CHAR_W, y, text, tint)
end

local wrapped = {}          -- cache: cols .. text -> text with the line breaks

-- Breaks the text in lines of at most `cols` characters, by words
function Utils:Wrap(text, cols)
    text = Lang:T(text)
    local key = cols .. "|" .. text
    if wrapped[key] then return wrapped[key] end
    local out = {}
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        local cur = ""
        for word in string.gmatch(line, "%S+") do
            if #cur > 0 and #cur + 1 + #word > cols then
                table.insert(out, cur)
                cur = word
            else
                cur = #cur > 0 and (cur .. " " .. word) or word
            end
        end
        table.insert(out, cur)
    end
    local res = table.concat(out, "\n")
    wrapped[key] = res
    return res
end

function Utils:Lines(text)
    local _, n = string.gsub(text, "\n", "")
    return n + 1
end

-- Horizontal bar of w x h pixels, filled to `k` (0-1)
function Utils:Bar(x, y, w, h, k, c)
    self:Box(x, y, x + w - 1, y + h - 1, C.dark)
    local n = floor(self:Clamp(k, 0, 1) * w + 0.5)
    if n > 0 then self:Box(x, y, x + n - 1, y + h - 1, c) end
end

-- Stars that move slowly behind everything (two copies of the 192 px background)
function Utils:Space(scroll)
    local x = floor(scroll or 0) % 192
    self:Sprite(Assets.space, x, 0)
    if x > 0 then self:Sprite(Assets.space, x - 192, 0) end
end

---------------------------------------------------------------------------
-- SEGMENT DISPLAYS

-- Number right-aligned in a display of `digits` digits. Without a colour, it keeps the one it had.
function Utils:Digits(display, digits, number, c)
    local n = floor(self:Clamp(number, 0, 10 ^ digits - 1))
    for i = digits, 1, -1 do
        display:ShowDigit(i, n % 10)
        if c then display:SetDigitColor(i, c) end
        n = floor(n / 10)
    end
end

-- mm:ss. Group 3 of the display is the colon.
function Utils:Clock(display, time)
    local s = floor(time)
    local m = math.min(99, floor(s / 60))
    display:ShowDigit(1, floor(m / 10))
    display:ShowDigit(2, m % 10)
    display:ShowDigit(4, floor(s % 60 / 10))
    display:ShowDigit(5, s % 10)
    local on = time % 1 < 0.5
    display.States[3][1] = on
    display.States[3][2] = on
end

return Utils
