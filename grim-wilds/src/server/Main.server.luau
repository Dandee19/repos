--!strict
-- Grim Wilds server entry point.
local Remotes = require(script.Parent.Remotes)
local WorldGen = require(script.Parent.WorldGen)
local DayNight = require(script.Parent.DayNight)
local Gathering = require(script.Parent.Gathering)
local Campfires = require(script.Parent.Campfires)
local Survival = require(script.Parent.Survival)
local Wraiths = require(script.Parent.Wraiths)
local Crafting = require(script.Parent.Crafting)

local _ = Remotes -- created on require

local world = WorldGen.build()
Campfires.init(world)
Gathering.init(world)
Survival.init()
Wraiths.init(world)
Crafting.init()
DayNight.start()

print("[Grim Wilds] The forest is awake.")
