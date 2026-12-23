local audio:AudioChip = gdt.AudioChip0
local video:VideoChip = gdt.VideoChip0

local mute = false

--////////////////////////////////////////////////////////////////////

local Utils = {}

function Utils:new()
  local obj = {}
  setmetatable(obj, { __index = Utils })
  return obj
end


function Utils:PlayAudio(snd, channel, isLoop)
	
	if(isLoop) then
  audio:PlayLoop(snd, channel)
	else
  audio:Play(snd, channel)
	end
	
end


function Utils:MuteAudio()
	
	audio.Volume = (gdt.Knob0.Value + 100)/2
	
end

function Utils:Tprint(chip, pos, font, txt)
  local line = 0
  local cur = 0
  for i = 1, #txt do
    if txt:sub(i, i) == "\n" then
      line = line + 1
      cur = -1
    end
    local char = txt:sub(i, i):byte()
    local x = char % 32
    local y = math.floor(char / 32)
    chip:DrawSprite(pos + vec2(4, 0) * cur + vec2(0, 7) * line, font, x, y, color.white, color.clear)
    cur = cur + 1
  end
	
end


function Utils:WPrint(message)
	
	video:DrawSprite(vec2(0, 0), gdt.ROM.User.SpriteSheets["bg0.png"], 0, 0, color.white, color.clear)
	video:DrawSprite(vec2(0, 0), gdt.ROM.User.SpriteSheets["window.png"], 0, 0, color.white, color.clear)
		
	Utils:Tprint (video, vec2(26,11), gdt.ROM.User.SpriteSheets["font.png"], message)
	
end


function Utils:DrawDigits(display, number, color)
	
	if(number >= 1000 and number <= 9999) then
		display:ShowDigit(1, tonumber(tostring(number):sub(1, 1)))
		display:ShowDigit(2, tonumber(tostring(number):sub(2, 2)))
		display:ShowDigit(3, tonumber(tostring(number):sub(3, 3)))
		display:ShowDigit(4, tonumber(tostring(number):sub(4, 4)))
		
	elseif(number >= 100 and number <= 999) then
		display:ShowDigit(1, 0)
		display:ShowDigit(2, tonumber(tostring(number):sub(1, 1)))
		display:ShowDigit(3, tonumber(tostring(number):sub(2, 2)))
		display:ShowDigit(4, tonumber(tostring(number):sub(3, 3)))
		
	elseif(number >= 10 and number <= 99) then
		display:ShowDigit(1, 0)
		display:ShowDigit(2, 0)
		display:ShowDigit(3, tonumber(tostring(number):sub(1, 1)))
		display:ShowDigit(4, tonumber(tostring(number):sub(2, 2)))
		
	elseif(number >= 1 and number <= 9) then
		display:ShowDigit(1, 0)
		display:ShowDigit(2, 0)
		display:ShowDigit(3, 0)
		display:ShowDigit(4, tonumber(tostring(number):sub(1, 1)))
		
	elseif(number <= 0) then
		display:ShowDigit(1, 0)
		display:ShowDigit(2, 0)
		display:ShowDigit(3, 0)
		display:ShowDigit(4, 0)
		
	end
		
	display:SetDigitColor(1, color)
		
end


function Utils:Wait(seconds)
	
	

end


function Utils:ListSize(list)

	local size = 0
	for item in pairs(list) do
  	size = size + 1
	end
	return size
	
end


		--display:ShowDigit(2, 0)

function Utils:ClockOnDisplay(display, time)
	
	local secondsInit = math.floor(time)
	
	local minutes = math.floor(secondsInit / 60)
		
	local seconds = secondsInit % 60
	
	if(minutes > 0) then
			
		if(minutes >= 10 and minutes < 100) then
			display:ShowDigit(1, tonumber(tostring(minutes):sub(1, 1)))
			display:ShowDigit(2, tonumber(tostring(minutes):sub(2, 2)))
		
		elseif(minutes >= 0 and minutes < 10) then
			display:ShowDigit(1, 0)
			display:ShowDigit(2, minutes)
			
		end
	
	end
	
	if(seconds >= 10 and minutes < 100) then
		display:ShowDigit(4, tonumber(tostring(seconds):sub(1, 1)))
		display:ShowDigit(5, tonumber(tostring(seconds):sub(2, 2)))
		
	elseif(seconds >= 0 and seconds < 10) then
		display:ShowDigit(4, 0)
		display:ShowDigit(5, seconds)
			
	end
	
	if(seconds % 2 == 0) then
		
		display.States[3][1] = false
		display.States[3][2] = false
		
	elseif(seconds % 2 == 1) then
		
		display.States[3][1] = true
		display.States[3][2] = true
		
	end
	
end

return Utils
	

