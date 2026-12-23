
--////////////////////////////////////////////////////////////////////

local Planet = {}

function Planet:new()
  local obj = {}
  setmetatable(obj, { __index = Planet })
  return obj
end

return Planet
	

