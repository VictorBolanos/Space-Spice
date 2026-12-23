-- Save.lua - FlashMemory0: options, best score and the three saved trips.
-- Only plain data. Flash turns strings that look like numbers into numbers: a trip is one string that starts
-- with a letter (see Run:Pack), so it takes little room and stays a string.

local BD = require("/Scripts/Core/BD.lua")

local flash = gdt.FlashMemory0

local Save = {
    SLOTS = 3,
    best = 0, hints = true, music = 70, sfx = 100, lights = true, difficulty = 2, language = "en",
    last = 1,                   -- slot of the last trip played
    failed = false              -- the last time, the memory did not take it
}

local FIELDS = {"best", "hints", "music", "sfx", "lights", "difficulty", "language", "last", "slot1", "slot2", "slot3"}

function Save:Load()
    local data = flash:Load()
    if type(data) ~= "table" then return end
    for _, field in ipairs(FIELDS) do
        if data[field] ~= nil then self[field] = data[field] end
    end
    -- The trips of another version may not fit the data of this one; the rest is still good
    if data.version ~= BD.VERSION then self:Erase() end
end

function Save:Write()
    local data = {version = BD.VERSION}
    for _, field in ipairs(FIELDS) do data[field] = self[field] end
    self.failed = not flash:Save(data)
end

-- The trip of a slot as text, or nil if it is empty
function Save:Slot(n)
    return self["slot" .. n]
end

function Save:SetSlot(n, trip)
    self["slot" .. n] = trip
    self:Write()
end

-- The slot to go on with: the last one played or, if it is empty, the first one with a trip
function Save:Last()
    if self:Slot(self.last) then return self.last end
    for n = 1, self.SLOTS do
        if self:Slot(n) then return n end
    end
end

function Save:Erase()
    for n = 1, self.SLOTS do self["slot" .. n] = nil end
end

function Save:Reset()
    self.best = 0
    self:Erase()
    self:Write()
end

return Save
