--!strict
-- Party board at the camp gate: create, join, leave, pick Gloom, embark.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)
local Profiles = require(script.Parent.Profiles)
local RunManager = require(script.Parent.RunManager)

type Party = { leader: Player, members: { Player }, gloom: number, inRun: boolean }

local Parties = {}
local parties: { Party } = {}
local memberOf: { [Player]: Party } = {}

local function broadcast()
	local list = {}
	for _, party in parties do
		local names, ids = {}, {}
		for _, m in party.members do
			table.insert(names, m.DisplayName)
			table.insert(ids, m.UserId)
		end
		table.insert(list, {
			leaderId = party.leader.UserId,
			leaderName = party.leader.DisplayName,
			members = names,
			memberIds = ids,
			gloom = party.gloom,
			inRun = party.inRun,
			full = #party.members >= Config.MaxPartySize,
		})
	end
	Net.pushAll("parties", list)
end

local function removeParty(party: Party)
	local i = table.find(parties, party)
	if i then
		table.remove(parties, i)
	end
	for _, m in party.members do
		if memberOf[m] == party then
			memberOf[m] = nil
		end
	end
end

local function leave(player: Player)
	local party = memberOf[player]
	if not party then
		return
	end
	memberOf[player] = nil
	local i = table.find(party.members, player)
	if i then
		table.remove(party.members, i)
	end
	if #party.members == 0 then
		removeParty(party)
	elseif party.leader == player then
		party.leader = party.members[1]
	end
	broadcast()
end

-- Sends the current party list to everyone (used when a client finishes loading).
Parties.broadcast = broadcast

function Parties.init()
	Net.on("createParty", function(player)
		if memberOf[player] or player:GetAttribute("InRun") then
			return
		end
		local party: Party = { leader = player, members = { player }, gloom = 0, inRun = false }
		table.insert(parties, party)
		memberOf[player] = party
		broadcast()
	end)

	Net.on("joinParty", function(player, payload)
		if memberOf[player] or player:GetAttribute("InRun") then
			return
		end
		for _, party in parties do
			if party.leader.UserId == payload.leaderId and not party.inRun and #party.members < Config.MaxPartySize then
				table.insert(party.members, player)
				memberOf[player] = party
				broadcast()
				return
			end
		end
		Net.toast(player, "That party can't take you right now.")
	end)

	Net.on("leaveParty", function(player)
		local party = memberOf[player]
		if party and not party.inRun then
			leave(player)
		end
	end)

	Net.on("setGloom", function(player, payload)
		local party = memberOf[player]
		local profile = Profiles.get(player)
		local gloom = tonumber(payload.gloom)
		if party and profile and gloom and party.leader == player and not party.inRun then
			party.gloom = math.clamp(math.floor(gloom), 0, profile.gloomUnlocked)
			broadcast()
		end
	end)

	Net.on("startRun", function(player)
		local party = memberOf[player]
		if not party or party.leader ~= player or party.inRun then
			return
		end
		party.inRun = true
		broadcast()
		for _, m in party.members do
			Net.push(m, "closePanels")
		end
		task.spawn(RunManager.run, party.members, party.gloom, function()
			-- Party disbands after the run so players can regroup at camp
			removeParty(party)
			broadcast()
		end)
	end)

	Players.PlayerAdded:Connect(function()
		task.wait(1)
		broadcast()
	end)
	Players.PlayerRemoving:Connect(function(player)
		local party = memberOf[player]
		if party and not party.inRun then
			leave(player)
		else
			memberOf[player] = nil
		end
	end)
end

return Parties
