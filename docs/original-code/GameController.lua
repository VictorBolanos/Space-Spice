-- inits
-- imports
local Utils = require("Utils.lua")
local Ship = require("Ship.lua")
local Star = require("Star.lua")

local Debuger = require("Debuger.lua")

-- class instances
Utils = Utils:new()
Debuger = Debuger:new()

-- chip inits
local rom: ROM = gdt.ROM
local video: VideoChip = gdt.VideoChip0
local audio: AudioChip = gdt.AudioChip0
local cpu: CPU = gdt.CPU0

-- audio inits
local audioThemes = {rom.User.AudioSamples["theme.mp3"]
	}
local audioSounds = {rom.User.AudioSamples["intro.mp3"]
	}

-- spr inits
local bgs = {rom.User.SpriteSheets["title.png"], rom.User.SpriteSheets["bg0.png"]
	}
	-- fonts
	local gameFont = rom.User.SpriteSheets["font.png"]
	
	-- GUI
	local shopLayout = rom.User.SpriteSheets["shop.png"]
	local shipSelectorLayout = rom.User.SpriteSheets["shipSelector.png"]
	local windowLayout = rom.User.SpriteSheets["window.png"]
	
	-- ships
	local cabins = {
	rom.User.SpriteSheets["cabin0.png"]
	}
	local mapDevices = {
	rom.User.SpriteSheets["mapDevice0.png"] 
	}
	local shipEnemies = {
	rom.User.SpriteSheets["FrontGC.png"]
	}
	local shipMinis = rom.User.SpriteSheets["UISides.png"]
	
	-- weapons
	local weaponIcons = {
	rom.User.SpriteSheets["weaponIcons.png"]
	}
	
-- texts variables
local windowMessages = {
"You encounter a desolated planet, \n bunch of debris, spaceship cementery, \n you must scape from pirates!"
}

-- output
local debugLcd1: LcdDisplay = gdt.Lcd0
local debugLcd2: LcdDisplay = gdt.Lcd1
local debugLcd3: LcdDisplay = gdt.Lcd2
local debugLcd4: LcdDisplay = gdt.Lcd3

local timeDisplay: SegmentDisplay = gdt.SegmentDisplay0
local creditsDisplay: SegmentDisplay = gdt.SegmentDisplay4

local planetLedStrip: LedStrip = gdt.LedStrip3
local starLedStrip: LedStrip = gdt.LedStrip4

local hullHealth = {
gdt.LedStrip2, gdt.LedStrip5, gdt.LedStrip6, gdt.LedStrip7, gdt.LedStrip8
}

local ammoQDisplay: SegmentDisplay = gdt.SegmentDisplay1
local ammoWDisplay: SegmentDisplay = gdt.SegmentDisplay2
local ammoEDisplay: SegmentDisplay = gdt.SegmentDisplay3

local ammoQLoad: LedStrip = gdt.LedStrip9
local ammoWLoad: LedStrip = gdt.LedStrip10
local ammoELoad: LedStrip = gdt.LedStrip11

local energyLedStrip: LedStrip = gdt.LedStrip0
local systemLedStrip: LedStrip = gdt.LedStrip1

-- input
local debugKeyPad: Keypad = gdt.Keypad0

local buttonOnQ: LedButton = gdt.LedButton5
local buttonOnW: LedButton = gdt.LedButton6
local buttonOnE: LedButton = gdt.LedButton7

local screenButtonQ: ScreenButton = gdt.ScreenButton0
local screenButtonW: ScreenButton = gdt.ScreenButton1
local screenButtonE: ScreenButton = gdt.ScreenButton2

local screenButtonSystem: ScreenButton = gdt.ScreenButton4

local buttonZ: LedButton = gdt.LedButton0
local buttonX: LedButton = gdt.LedButton1
local buttonC: LedButton = gdt.LedButton2

local buttonPause: LedButton = gdt.LedButton4
local buttonOptions: LedButton = gdt.LedButton3

local upArrow: LedButton = gdt.LedButton8
local rightArrow: LedButton = gdt.LedButton9
local downArrow: LedButton = gdt.LedButton10
local leftArrow: LedButton = gdt.LedButton11

--//////////////////////////////////////////////////

-- game locals
local gameTimeSeconds = 0

local systemColors = {
Color(0,255,255), Color(255,255,0), Color(255,0,0)
}

local shipSelector1Pos:vec2 = vec2(18, 8)
local shipSelector2Pos:vec2 = vec2(52, 8)
local shipSelector3Pos:vec2 = vec2(86, 8)
local shipSelector4Pos:vec2 = vec2(120, 8)
local shipSelector5Pos:vec2 = vec2(154, 8)
local shipSelectorPos:vec2 = shipSelector1Pos

local gameStage = 0
	
local playerShip
	
local credits = 0

local gameAdvance: vec2 = vec2(1, 1)

--//////////////////////////////////////////////////

-- debugies

function debuggies()
	
	if(playerShip ~= nil) then
		
		--[[
		
		
		
		
		
		
		
		
		
		]]--
		
		if(debugKeyPad.ButtonsDown[1][1] == true) then
		
			Debuger:substractShipHealth(playerShip, 1)
			
			debugLcd1.Text = playerShip["health"]
		
		end
		
		if(debugKeyPad.ButtonsDown[2][1] == true) then
		
			Debuger:substractShipEnergyHealth(playerShip, 1)
		
			debugLcd2.Text = playerShip["energyHealth"]
		
		end
		
		if(debugKeyPad.ButtonsDown[3][1] == true) then
		
			Debuger:substractShipSystemHealth(playerShip, 1)
		
			debugLcd3.Text = playerShip["system"]["health"]
		
		end
		
		if(debugKeyPad.ButtonsDown[4][1] == true) then
			
			Debuger:substractShipHealth(playerShip["weapons"][1], 1)
		
			debugLcd4.Text = playerShip["weapons"][1]["health"]
		
		end
		
		--/////
		
		if(debugKeyPad.ButtonsDown[1][2] == true) then
		
			Debuger:addShipHealth(playerShip, 1)
			
			debugLcd1.Text = playerShip["health"]
		
		end
		
		if(debugKeyPad.ButtonsDown[2][2] == true) then
		
			Debuger:addShipEnergyHealth(playerShip, 1)
		
			debugLcd2.Text = playerShip["energyHealth"]
		
		end
		
		if(debugKeyPad.ButtonsDown[3][2] == true) then
		
			Debuger:addShipSystemHealth(playerShip, 1)
		
			debugLcd3.Text = playerShip["system"]["health"]
		
		end
		
		if(debugKeyPad.ButtonsDown[4][2] == true) then
		
			Debuger:addShipHealth(playerShip["weapons"][1], 1)
		
			debugLcd4.Text = playerShip["weapons"][1]["health"]
		
		end
		
	end
	
end

--//////////////////////////////////////////////////

-- functions
function Init()
	
	audio.Volume = (gdt.Knob0.Value + 100)/2
	
	Utils:PlayAudio(audioSounds[1],1, false)
	Utils:PlayAudio(audioThemes[1],0, true)

	video:DrawSprite(vec2(0, 0), bgs[2], 0, 0, color.white, color.clear)
	video:DrawSprite(vec2(6,20), bgs[1], 0, 0, color.white, color.clear)
	
	Utils:Tprint (video, vec2(70,48), gameFont, "By {BOLAS}")

	-- utils:Wait(3)
	--sleep(2.9)
	sleep(0.2)

end

--/////////////////////////

function ShipSelector()
	
	video:DrawSprite(vec2(0, 0), bgs[2], 0, 0, color.white, color.clear)
	video:DrawSprite(vec2(0, 0), shipSelectorLayout, 0, 0, color.white, color.clear)
	
	-- init ship mini positions
	video:DrawSprite(shipSelector1Pos, shipMinis, 1, 0, color.white, color.clear)
	video:DrawSprite(shipSelector2Pos, shipMinis, 2, 0, color.white, color.clear)
	video:DrawSprite(shipSelector3Pos, shipMinis, 3, 0, color.white, color.clear)
			
	-- add/substract 34 x axis pos to navigate
	if(rightArrow.ButtonDown and shipSelectorPos.X < 154) then
		shipSelectorPos = vec2(shipSelectorPos.X + 34, shipSelectorPos.Y)
	elseif(leftArrow.ButtonDown and shipSelectorPos.X > 18) then
		shipSelectorPos = vec2(shipSelectorPos.X - 34, shipSelectorPos.Y)
	end
	
	video:DrawSprite(shipSelectorPos, shipMinis, 0, 0, color.white, color.clear)
	
	Utils:Tprint (video, vec2(19,48), gameFont, "Choose spaceship")
	
	-- ship selection
		
	if(buttonZ.ButtonDown) then
			
		if(shipSelectorPos == shipSelector1Pos) then
			playerShip = Ship:GenerateShip("Blue Marbel", true)
				
			gameStage = 1
		elseif(shipSelectorPos == shipSelector2Pos) then
			playerShip = Ship:GenerateShip("Vine Sanguine", true)
				
			gameStage = 1
		elseif(shipSelectorPos == shipSelector3Pos) then
			playerShip = Ship:GenerateShip("Avil Predator", true)
				
			gameStage = 1
				
		end
			
	end
	
end

--/////////////////////////

function UpdateGadgetInfoOutputs(playerShip)
	
	if(playerShip ~= nil) then
		
		-- game advance strips
		for i = 1, gameAdvance.X do
    	planetLedStrip.States[i] = true
		end
		
		for i = 1, gameAdvance.Y do
    	starLedStrip.States[i] = true
		end
		
		-- hull strips
		-- turn off reset
		local hullHealthSection = 1
		local excessQuantity = 0
		for i = 1, 25 do
			
				hullHealth[hullHealthSection].States[i - excessQuantity] = false
				
				if(i % 5 == 0) then
					
					excessQuantity = excessQuantity + 5
					hullHealthSection = hullHealthSection + 1
					
				end
		
		end
		-- turn on
		local hullHealthSection = 1
		local excessQuantity = 0
		for i = 1, playerShip["health"] do
			
				hullHealth[hullHealthSection].States[i - excessQuantity] = true
				
				if(i % 5 == 0) then
					
					excessQuantity = excessQuantity + 5
					hullHealthSection = hullHealthSection + 1
					
				end
		
		end
		
		-- weapons

		local actualWeaponPos:vec2 = vec2(36, 81) -- add + 44
		
		for i = 1, Utils:ListSize(playerShip["weapons"]) do
			
			local actualWeapon = playerShip["weapons"][i]
			
    	video:DrawSprite(actualWeaponPos, weaponIcons[1], actualWeapon["sprIndex"] -1, 0, color.white, color.clear)
			
			actualWeaponPos = vec2(actualWeaponPos.X + 44, actualWeaponPos.Y)
			
			local weaponStateColor = systemColors[1] -- blue
			
			if(actualWeapon["health"] > 0 and actualWeapon["on"] == false) then
				
				weaponStateColor = systemColors[2] -- yellow
			
			elseif(actualWeapon["health"] <= 0) then
			
				weaponStateColor = systemColors[3] -- red
				
			end
			
			local actualWeaponSystemColor
			
			if(actualWeapon["on"]) then
				
				actualWeaponSystemColor = systemColors[1]
				
			elseif(actualWeapon["on"] == false) then
				
				actualWeaponSystemColor = systemColors[2]
				
			elseif(actualWeapon["on"] == false and actualWeapon["health"] <= 0) then
				
				actualWeaponSystemColor = systemColors[3]
				
			end
			
			if(i == 1) then
				Utils:DrawDigits(ammoQDisplay, actualWeapon["ammo"], weaponStateColor)
				
				for i = 1, actualWeapon["load"] do
					
					ammoQLoad.States[i] = true
					ammoQLoad.Colors[i] = weaponStateColor
					
				end
						
				ammoQDisplay:SetDigitColor(1, weaponStateColor)
				
				for i = 1, 5 do
					
					ammoQLoad.Colors[i] = weaponStateColor
					
				end
					
				actualWeapon["button"] = "Q"
				
			elseif(i == 2) then
				
				Utils:DrawDigits(ammoWDisplay, playerShip["weapons"][i]["ammo"], weaponStateColor)
				
				for i = 1, actualWeapon["load"] do
					
					ammoWLoad.States[i] = true
					ammoWLoad.Colors[i] = weaponStateColor
					
				end
						
				ammoWDisplay:SetDigitColor(1, weaponStateColor)
				
				for i = 1, 5 do
					
					ammoWLoad.Colors[i] = weaponStateColor
					
				end
				
				actualWeapon["button"] = "W"
				
			elseif(i == 3) then
				Utils:DrawDigits(ammoEDisplay, playerShip["weapons"][i]["ammo"], weaponStateColor)
				
				for i = 1, actualWeapon["load"] do
					
					ammoELoad.States[i] = true
					ammoELoad.Colors[i] = weaponStateColor
					
				end
						
				ammoEDisplay:SetDigitColor(1, weaponStateColor)
				
				for i = 1, 5 do
					
					ammoELoad.Colors[i] = weaponStateColor
					
				end	
				
				actualWeapon["button"] = "E"
				
			end
			
		end
		
		-- tenemos que calcular DESDE CERO la enertgia total de las armas y del sistema
		local usedShipEnergy = 0
		local usedWeaponEnergy = 0
		local usedSystemEnergy = 0
		
		for i = 1, Utils:ListSize(playerShip["weapons"]) do
			
			if(playerShip["weapons"][i] ~= nil) then
			
				if(playerShip["weapons"][i]["on"]) then
				
					usedWeaponEnergy = usedWeaponEnergy + playerShip["weapons"][i]["energy"]
			
				end
				
			end
		
		end
		
		if(playerShip["system"]["on"]) then
			
			usedShipEnergy = usedWeaponEnergy + playerShip["system"]["energy"]
			
			usedSystemEnergy = playerShip["system"]["energy"]
			
		end
		
		local energySystemDown = 4 - playerShip["system"]["health"]
		local energySystemActive = usedSystemEnergy
		local energySystemOff = 4 - energySystemActive - energySystemDown
		
		local energyDown = playerShip["energyHealthMax"] - playerShip["energyHealth"]
		local energyActive = usedShipEnergy
		local energyOff = playerShip["energyHealthMax"] - usedShipEnergy - energyDown
		
		
		-- system, energy and credits
		
		-- system
		
		

			--[[
			
			
			
			
			
			--/////////////////////////////
			
			
			
			
			
			]]--

		-- energy
		
		

			--[[
			
			
			
			
			
			--/////////////////////////////
			
			
			
			
			
			]]--
		
		
		Utils:DrawDigits(creditsDisplay, credits, Color(0,255,255))
		
	end
	
	function ButtonEventController()
		
		
		-- weapon on/off (a, s, d)
		if(playerShip ~= nil) then
		
			if(buttonOnQ.ButtonDown and playerShip["weapons"][1] ~= nil and playerShip["weapons"][1]["on"] == false) then
			
				playerShip["weapons"][1]["on"] = true
				
			elseif(buttonOnQ.ButtonDown and playerShip["weapons"][1] ~= nil and playerShip["weapons"][1]["on"] == true) then
				
				playerShip["weapons"][1]["on"] = false
			
			elseif(buttonOnW.ButtonDown and playerShip["weapons"][2] ~= nil and playerShip["weapons"][2]["on"] == false) then
			
				playerShip["weapons"][2]["on"] = true
				
			elseif(buttonOnW.ButtonDown and playerShip["weapons"][2] ~= nil and playerShip["weapons"][2]["on"] == true) then
				
				playerShip["weapons"][2]["on"] = false
			
			elseif(buttonOnE.ButtonDown and playerShip["weapons"][3] ~= nil and playerShip["weapons"][3]["on"] == false) then
			
				playerShip["weapons"][3]["on"] = true
				
			elseif(buttonOnE.ButtonDown and playerShip["weapons"][3] ~= nil and playerShip["weapons"][3]["on"] == true) then
				
				playerShip["weapons"][3]["on"] = false
			
			end
			
		end
		
		-- system on/off
		if(screenButtonSystem.ButtonDown and playerShip["system"] ~= nil and playerShip["system"]["on"] == false) then
			
			playerShip["system"]["on"] = true
				
		elseif(screenButtonSystem.ButtonDown and playerShip["system"] ~= nil and playerShip["system"]["on"] == true) then
				
			playerShip["system"]["on"] = false
			
		end
			
			--[[
			
			

			
			
			
			--/////----/////----/////----/////----/////----/////----/////--
			
			
			
			
			
			
			]]--
		
	end
	
end

--//////////////////////////////////////////////////////////////////////////////////////////
--//////////////////////////////////////////////////////////////////////////////////////////
--//////////////////////////////////////////////////////////////////////////////////////////
--//////////////////////////////////////////////////////////////////////////////////////////
-- pre-update
Init()

-- update
function update()
	
	-- update call functions
	
	Utils:MuteAudio()
	
	Utils:ClockOnDisplay(timeDisplay, gameTimeSeconds)
	
	UpdateGadgetInfoOutputs(playerShip)
	
	ButtonEventController()
	
	debuggies()
	
	--/////////////////////////

	-- game stages:
	
	if(gameStage == 0) then -- ship selector
	
		ShipSelector()
	
	end
	
--//////////
	if(gameStage > 0) then
		
		gameTimeSeconds = gameTimeSeconds + gdt.CPU0.DeltaTime

	end

	if(gameStage == 1) then -- no options window message
		
		
		
		Utils:WPrint(windowMessages[1])
		
		if(buttonZ.ButtonDown) then
			
			gameStage = 2
			
		end
		
	end
	
--//////////

	if(gameStage == 2) then -- planet/Star MapDevice Screen
		
		
		
		
		
		
		
	end
	
--//////////

	if(gameStage == 3) then -- all-in combat
		
		
		
		
		
		
		
	end
	
--//////////

	if(gameStage == 4) then -- shop screen
		
		
		
		
		
		
		
	end
	
--//////////
	
	
	
	
	
	
	
	

	
end






-- chuletitas
--[[

-- CLASS CREATION

local PlayerController = {}

function PlayerController.new()
	
	local inst = {
		scrollX = 0,
		scrollY = 0,
		playerSpeed = 1,
		isAttacking = false,
		isInteracting = false,
		isInside = false
	}

]]--

--[[



]]--

--[[



]]--

--[[



]]--


