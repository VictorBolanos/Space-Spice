
--////////////////////////////////////////////////////////////////////

local ShipSystem = {}

function ShipSystem:new(name, energy, price)
    local obj = {
        name = name,
        energy = energy,
        health = 4,
        on = false,
        price = price
    }
    setmetatable(obj, { __index = ShipSystem })
    return obj
end

function ShipSystem:GenerateSystem(name)
	
	local shipSystem
	
	if(name == "Shield Generator") then
		shipSystem = ShipSystem:new("Shield Generator", 2, 200)
		
	elseif(name == "Big Nozzle") then
		shipSystem = ShipSystem:new("Big Nozzle", 1, 150)
		
	end
	
	return shipSystem
	
end

return ShipSystem