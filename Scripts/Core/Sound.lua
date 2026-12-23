-- Sound.lua - Music on channel 0 with fades, effects on the rest.
-- If a sample is missing it just does not play: it never errors.

local BD = require("/Scripts/Core/BD.lua")

local chip = gdt.AudioChip0
local samples = gdt.ROM.User.AudioSamples

local Sound = {music = 70, sfx = 100}       -- options, 0-100

local FOLDERS = {"", "Audio/", "Audio/Music/", "Audio/Sfx/"}
local FADE = 1.2                            -- change of level per second
local cache = {}                            -- sample name -> sample, or false
local started = {}                          -- channel -> moment its effect began
local last = {}                             -- effect -> last moment it played
local clock, current, level, lastVolume = 0, nil, 0, -1
local wanted = nil

local function Sample(name)
    if cache[name] == nil then
        cache[name] = false
        for _, folder in ipairs(FOLDERS) do
            -- Protected: asking the ROM for a sample that is not there may be an error
            local ok, found = pcall(function() return samples[folder .. name] end)
            if ok and found then
                cache[name] = found
                break
            end
        end
    end
    return cache[name] or nil
end

local function FreeChannel()
    local best, time = 1, math.huge
    for ch = 1, chip.ChannelsCount - 1 do
        if not chip:IsPlaying(ch) then return ch end
        if (started[ch] or 0) < time then best, time = ch, started[ch] or 0 end
    end
    return best
end

function Sound:Play(name)
    local def = BD.SFX[name]
    if self.sfx <= 0 or (last[name] and clock - last[name] < 0.06) then return end
    local sample = Sample(def[1])
    if not sample then return end
    local ch = FreeChannel()
    last[name], started[ch] = clock, clock
    chip:SetChannelVolume(def[2] * self.sfx / 100, ch)
    chip:Play(sample, ch)
end

-- The track due now (BD.MUSIC key); the change is made with a fade in Update
function Sound:Music(name)
    wanted = name
end

function Sound:Update(dt)
    clock = clock + dt
    chip.Volume = math.max(0, math.min(100, (gdt.Knob0.Value + 100) / 2))
    if current ~= wanted then
        level = level - FADE * dt
        if level <= 0 or not current then
            level, current = 0, wanted
            chip:Stop(0)
            local sample = current and Sample(BD.MUSIC[current][1])
            if sample then chip:PlayLoop(sample, 0) end
        end
    else
        level = math.min(1, level + FADE * dt)
    end
    local volume = current and math.floor(BD.MUSIC[current][2] * self.music / 100 * level) or 0
    if volume ~= lastVolume then
        lastVolume = volume
        chip:SetChannelVolume(volume, 0)
    end
end

return Sound
