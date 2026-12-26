--!strict
-- Bundles the shared data tables the pure modules (UnitFactory, RunGenerator) take as input.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared

return {
	Config = require(Shared.Config),
	Classes = require(Shared.Data.Classes),
	Lineages = require(Shared.Data.Lineages),
	Relics = require(Shared.Data.Relics),
	Enemies = require(Shared.Data.Enemies),
}
