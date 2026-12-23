
local Ship = require("Ship.lua")

Ship = Ship:new()

--////////////////////////////////////////////////////////////////////

local Debuger = {}

function Debuger:new()
  local obj = {}
  setmetatable(obj, { __index = Debuger })
  return obj
end

--////////////////////////////////////////

function Debuger:substractShipHealth(playerShip, quantity)
	
	playerShip["health"] = playerShip["health"] - quantity
	
end

function Debuger:substractShipEnergyHealth(playerShip, quantity)
	
	playerShip["energyHealth"] = playerShip["energyHealth"] - quantity
	
end

function Debuger:substractShipSystemHealth(playerShip, quantity)
	
	playerShip["system"]["health"] = playerShip["system"]["health"] - quantity
	
end

function Debuger:substractWeaponHealth(weapon, quantity)
	
	weapon["health"] = weapon["health"] - quantity
	
end

--/////

function Debuger:addShipHealth(playerShip, quantity)
	
	playerShip["health"] = playerShip["health"] + quantity
	
end

function Debuger:addShipEnergyHealth(playerShip, quantity)
	
	playerShip["energyHealth"] = playerShip["energyHealth"] + quantity
	
end

function Debuger:addShipSystemHealth(playerShip, quantity)
	
	playerShip["system"]["health"] = playerShip["system"]["health"] + quantity
	
end

function Debuger:addWeaponHealth(weapon, quantity)
	
	weapon["health"] = weapon["health"] + quantity
	
end

return Debuger
	

