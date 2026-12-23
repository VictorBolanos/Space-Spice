-- Input.lua - All the buttons of the board, read once per tick.
-- A press is true for a single tick; Take() consumes it, so that one press never does two things.
-- The keys (arrows, Z X C, Q W E, A S D, G, Tab, Escape) are already bound inside the gadget.

local Input = {}

local MODULES = {
    z = gdt.LedButton0, x = gdt.LedButton1, c = gdt.LedButton2,
    options = gdt.LedButton3, pause = gdt.LedButton4,
    a = gdt.LedButton5, s = gdt.LedButton6, d = gdt.LedButton7,         -- weapons on/off
    up = gdt.LedButton8, right = gdt.LedButton9, down = gdt.LedButton10, left = gdt.LedButton11,
    q = gdt.ScreenButton0, w = gdt.ScreenButton1, e = gdt.ScreenButton2,    -- fire
    g = gdt.ScreenButton4,                                              -- system on/off
}

Input.FIRE = {"q", "w", "e"}
Input.POWER = {"a", "s", "d"}

local down = {}

function Input:Read()
    for name, module in pairs(MODULES) do
        down[name] = module.ButtonDown
    end
end

-- True if the button was pressed in this tick; nobody else will see that press
function Input:Take(name)
    local was = down[name] == true
    down[name] = false
    return was
end

-- Changing screen discards the presses left: the Z that opens a window must not close it
function Input:Clear()
    for name in pairs(MODULES) do down[name] = false end
end

function Input:Held(name)
    return MODULES[name].ButtonState == true
end

-- -1, 0 or 1
function Input:Horizontal()
    return (self:Take("right") and 1 or 0) - (self:Take("left") and 1 or 0)
end

function Input:Vertical()
    return (self:Take("down") and 1 or 0) - (self:Take("up") and 1 or 0)
end

return Input
