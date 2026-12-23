local ShipSystem = require("ShipSystem.lua")
local Weapon = require("Weapon.lua")

--////////////////////////////////////////////////////////////////////

local Ship = {}

function Ship:new(name, healthMax, energyHealthMax, system, weapons)
  local obj = {
		name = name,
		healthMax = healthMax,
		health = healthMax,
		energyHealthMax = energyHealthMax,
		energyHealth = energyHealthMax,
		usedEnergy = 0,
		evasion = 15,
		system = system,
		weapons = weapons
	}
  setmetatable(obj, { __index = Ship })
  return obj
end

function Ship:GenerateShip(name, isPlayer)
	
	local ship
	local system
	local weapons = {}
	if(isPlayer) then
		
		if(name == "Blue Marbel") then
			system = ShipSystem:GenerateSystem("Shield Generator")
			weapons[1] = Weapon:GenerateWeapon("Turbo Bullet")
			weapons[2] = Weapon:GenerateWeapon("Turbo Bullet")
			weapons[3] = Weapon:GenerateWeapon("Laser Punch")
			ship = Ship:new("Blue Marbel", 25, 6, system, weapons)
		
		elseif(name == "Vine Sanguine") then
			system = ShipSystem:GenerateSystem("Shield Generator")
			weapons[1] = Weapon:GenerateWeapon("Laser Punch")
			ship = Ship:new("Vine Sanguine", 25, 4, system, weapons)
		
		elseif(name == "Avil Predator") then
			system = ShipSystem:GenerateSystem("Big Nozzle")
			weapons[1] = Weapon:GenerateWeapon("Debris Launcher")
			ship = Ship:new("Avil Predator", 25, 4, system, weapons)
			
		end
			
	elseif(isPlayer ~= false) then
	
		if(name == "Garbax Col") then
			weapons[1] = Weapon:GenerateWeapon("Turbo Bullet")
			ship = Ship:new("Garbax Col", 5, 3, weapons)
		
		elseif(name == "Poison Slave") then
			weapons[1] = Weapon:GenerateWeapon("Neutron Beam")
			ship = Ship:new("Poison Slave", 5, 3, weapons)
			
		end
		
	end
	
	return ship
	
end

return Ship
	

