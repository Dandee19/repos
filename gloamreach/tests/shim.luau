-- Minimal stand-in for Roblox's Random class so the engine runs in the luau CLI.
local Random = {}
Random.__index = Random

function Random.new(seed: number?)
	local self = setmetatable({}, Random)
	self.state = (seed or os.time()) % 2147483647
	if self.state <= 0 then
		self.state += 2147483646
	end
	return self
end

function Random:_next(): number
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end

function Random:NextNumber(min: number?, max: number?): number
	local lo, hi = min or 0, max or 1
	return lo + (hi - lo) * self:_next()
end

function Random:NextInteger(min: number, max: number): number
	return math.floor(min + (max - min + 1) * self:_next())
end

return { Random = Random }
