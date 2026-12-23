-- Lang.lua - Languages. The English text is the key: T("Reactor") gives its Spanish, or the same text if
-- there is none. Utils translates all it draws, so a plain text needs nothing else. Texts with data
-- go through F("Price %sc", 80), which translates the format and also the words put in it.

local Spanish = require("/Scripts/Core/Spanish.lua")

local Lang = {code = "en"}

Lang.CODES = {"en", "es"}
Lang.NAMES = {en = "English", es = "Castellano"}    -- each one in its own language: never translated

-- The Spanish file is UTF-8 (two bytes for each accent). Here each letter becomes one byte, the number of
-- its cell in the font (Latin-1), so that #text is still the width of the text.
local function Glyphs(text)
    return (string.gsub(text, "[\194\195][\128-\191]", function(pair)
        local first, second = string.byte(pair, 1, 2)
        return string.char(first == 195 and second + 64 or second)
    end))
end

local dictionaries = {es = {}}
for english, text in pairs(Spanish) do dictionaries.es[english] = Glyphs(text) end

function Lang:T(text)
    local dictionary = dictionaries[self.code]
    return dictionary and dictionary[text] or text
end

function Lang:F(format, ...)
    local values = {...}
    for i, value in ipairs(values) do
        if type(value) == "string" then values[i] = self:T(value) end
    end
    return string.format(self:T(format), table.unpack(values))
end

-- In capitals, accents included
function Lang:Upper(text)
    return (string.gsub(string.upper(self:T(text)), "[\224-\254]", function(letter)
        return string.char(string.byte(letter) - 32)
    end))
end

function Lang:Set(code)
    self.code = self.NAMES[code] and code or "en"
end

-- The language after this one (or before it, with move = -1)
function Lang:Next(move)
    for i, code in ipairs(self.CODES) do
        if code == self.code then return self.CODES[(i - 1 + (move or 1)) % #self.CODES + 1] end
    end
end

return Lang
