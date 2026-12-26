--!strict
-- Saved progress: chosen class and lineage, per-class level/xp/subclass, and
-- the highest Gloom tier unlocked. Falls back to memory-only in Studio when
-- DataStores aren't enabled.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Classes = require(Shared.Data.Classes)
local Lineages = require(Shared.Data.Lineages)
local Net = require(script.Parent.Net)

export type ClassProgress = { level: number, xp: number, subclass: string? }
export type Profile = {
	classId: string,
	lineageId: string,
	classes: { [string]: ClassProgress },
	gloomUnlocked: number,
	runsWon: number,
}

local Profiles = {}
local profiles: { [Player]: Profile } = {}

local store: DataStore? = nil
local ok = pcall(function()
	store = DataStoreService:GetDataStore(Config.ProfileStore)
end)
if not ok then
	warn("[Profiles] DataStore unavailable; progress will not save (enable Studio API access to test saving).")
end

local function default(): Profile
	local classes = {}
	for _, c in Classes.list do
		classes[c.id] = { level = 1, xp = 0, subclass = nil }
	end
	return { classId = "vanguard", lineageId = "human", classes = classes, gloomUnlocked = 0, runsWon = 0 }
end

local function sanitize(data: any): Profile
	local p = default()
	if typeof(data) ~= "table" then
		return p
	end
	if Classes.byId[data.classId] then
		p.classId = data.classId
	end
	if Lineages.byId[data.lineageId] then
		p.lineageId = data.lineageId
	end
	if typeof(data.classes) == "table" then
		for id, prog in data.classes do
			if p.classes[id] and typeof(prog) == "table" then
				p.classes[id].level = math.clamp(tonumber(prog.level) or 1, 1, Config.LevelCap)
				p.classes[id].xp = math.max(0, tonumber(prog.xp) or 0)
				p.classes[id].subclass = if typeof(prog.subclass) == "string" then prog.subclass else nil
			end
		end
	end
	p.gloomUnlocked = math.clamp(tonumber(data.gloomUnlocked) or 0, 0, Config.MaxGloom)
	p.runsWon = math.max(0, tonumber(data.runsWon) or 0)
	return p
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

function Profiles.get(player: Player): Profile?
	return profiles[player]
end

function Profiles.progress(player: Player): ClassProgress?
	local p = profiles[player]
	return p and p.classes[p.classId]
end

function Profiles.push(player: Player)
	local p = profiles[player]
	if p then
		Net.push(player, "profile", p)
	end
end

function Profiles.save(player: Player)
	local p = profiles[player]
	local s = store
	if not p or not s then
		return
	end
	local saved, err = pcall(function()
		s:SetAsync(key(player), p)
	end)
	if not saved then
		warn("[Profiles] save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

-- Adds xp to the player's current class. Returns the number of levels gained.
function Profiles.addXp(player: Player, amount: number): number
	local prog = Profiles.progress(player)
	if not prog then
		return 0
	end
	local gained = 0
	prog.xp += amount
	while prog.level < Config.LevelCap and prog.xp >= Config.xpToNext(prog.level) do
		prog.xp -= Config.xpToNext(prog.level)
		prog.level += 1
		gained += 1
	end
	if prog.level >= Config.LevelCap then
		prog.xp = 0
	end
	return gained
end

local function load(player: Player)
	local data = nil
	local s = store
	if s then
		local loaded, result = pcall(function()
			return s:GetAsync(key(player))
		end)
		if loaded then
			data = result
		else
			warn("[Profiles] load failed for " .. player.Name .. ": " .. tostring(result))
		end
	end
	profiles[player] = sanitize(data)
	Profiles.push(player)
end

function Profiles.init()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		Profiles.save(player)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			Profiles.save(player)
		end
	end)

	Net.on("selectClass", function(player, payload)
		local p = profiles[player]
		if p and Classes.byId[payload.classId] and not player:GetAttribute("InRun") then
			p.classId = payload.classId
			Profiles.push(player)
		end
	end)
	Net.on("selectLineage", function(player, payload)
		local p = profiles[player]
		if p and Lineages.byId[payload.lineageId] and not player:GetAttribute("InRun") then
			p.lineageId = payload.lineageId
			Profiles.push(player)
		end
	end)
	Net.on("selectSubclass", function(player, payload)
		local p = profiles[player]
		local prog = Profiles.progress(player)
		if not p or not prog or player:GetAttribute("InRun") then
			return
		end
		if prog.level < Config.SubclassLevel then
			Net.toast(player, string.format("Subclasses unlock at level %d.", Config.SubclassLevel))
			return
		end
		for _, sub in Classes.byId[p.classId].subclasses do
			if sub.id == payload.subclassId then
				prog.subclass = sub.id
				Profiles.push(player)
				Net.toast(player, "You are now a " .. sub.name .. ".")
			end
		end
	end)
end

return Profiles
