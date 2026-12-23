
--////////////////////////////////////////////////////////////////////

local Weapon = {}

function Weapon:new(name, energy, maxAmmo, loadTime, damage, accuracy, price, sprIndex)
  local obj = {
		name = name,
		energy = energy,
		health = 5,
		damage = damage,
		accuracy = accuracy,
		ammo = 0,
		maxAmmo = maxAmmo,
		load = 0,
		loadTime =loadTime,
    price = price,
		button = "Q",
		on = false ,
		sprIndex = sprIndex
	}
  setmetatable(obj, { __index = Weapon })
  return obj
end

function Weapon:GenerateWeapon(name)
	
	local weapon
	
	if(name == "Turbo Bullet") then
		weapon = Weapon:new("Turbo Bullet", 1, 5, 1.5, 1, 0.6, 100, 1)
		
	elseif(name == "Neutron Beam") then
		weapon = Weapon:new("Neutron Beam", 2, 4, 3.5, 1, 0.8, 150, 2)
		
	elseif(name == "Laser Punch") then
		weapon = Weapon:new("Laser Punch", 2, 2, 3, 2, 0.9, 200, 3)
		
	elseif(name == "Slow Launcher") then
		weapon = Weapon:new("Slow Launcher", 3, 2, 4, 2, 0.6, 250, 4)
		
	end
	
	return weapon
	
end

return Weapon