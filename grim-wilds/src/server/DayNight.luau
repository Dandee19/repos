--!strict
-- Advances Lighting.ClockTime and announces dusk/dawn.
-- Publishes ReplicatedStorage attributes "IsNight" and "NightNumber" for the HUD.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)

local DayNight = {}

local duskEvent = Instance.new("BindableEvent")
local dawnEvent = Instance.new("BindableEvent")
DayNight.Dusk = duskEvent.Event
DayNight.Dawn = dawnEvent.Event

local function computeIsNight(clock: number): boolean
	return clock >= Config.NightStartsAt or clock < Config.NightEndsAt
end

function DayNight.isNight(): boolean
	return ReplicatedStorage:GetAttribute("IsNight") == true
end

function DayNight.start()
	ReplicatedStorage:SetAttribute("IsNight", computeIsNight(Lighting.ClockTime))
	ReplicatedStorage:SetAttribute("NightNumber", 0)

	local hoursPerSecond = 24 / Config.DayLengthSeconds
	RunService.Heartbeat:Connect(function(dt)
		Lighting.ClockTime = (Lighting.ClockTime + dt * hoursPerSecond) % 24
		local nowNight = computeIsNight(Lighting.ClockTime)
		if nowNight ~= DayNight.isNight() then
			ReplicatedStorage:SetAttribute("IsNight", nowNight)
			if nowNight then
				local n = ((ReplicatedStorage:GetAttribute("NightNumber") :: number?) or 0) + 1
				ReplicatedStorage:SetAttribute("NightNumber", n)
				Lighting.FogEnd = 120
				duskEvent:Fire(n)
			else
				Lighting.FogEnd = 220
				dawnEvent:Fire()
			end
		end
	end)
end

return DayNight
