local planet = require("Planet.lua")

--////////////////////////////////////////////////////////////////////

local Star = {}

function Star:new(starNumber)
  local star = {
		starNumber = starNumber,
		planets = GeneratePlanets()
	}
  setmetatable(star, { __index = Star })
  return star
end

function GeneratePlanets(star)
	
	local planets = {}
	
	for i = 1, 7 do
    
		planets[1] = planet:new()
		
	end
	
	return planets
	
end

return Star
	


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

