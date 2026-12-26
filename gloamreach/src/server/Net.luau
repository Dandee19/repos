--!strict
-- Two remotes carry all traffic:
--   ClientAction (client -> server): (action: string, payload: table?)
--   ServerPush   (server -> client): (kind: string, payload: any)
-- Net also lets server code wait for a specific reply from one player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local folder = Instance.new("Folder")
folder.Name = "Remotes"
local clientAction = Instance.new("RemoteEvent")
clientAction.Name = "ClientAction"
clientAction.Parent = folder
local serverPush = Instance.new("RemoteEvent")
serverPush.Name = "ServerPush"
serverPush.Parent = folder
folder.Parent = ReplicatedStorage

local Net = {}

type Handler = (player: Player, payload: { [string]: any }) -> ()
local handlers: { [string]: Handler } = {}

type Waiter = { thread: thread, done: boolean }
local waiters: { [Player]: { [string]: Waiter } } = {}

function Net.on(action: string, handler: Handler)
	handlers[action] = handler
end

function Net.push(player: Player, kind: string, payload: any?)
	serverPush:FireClient(player, kind, payload)
end

function Net.pushAll(kind: string, payload: any?)
	serverPush:FireAllClients(kind, payload)
end

function Net.toast(player: Player, text: string)
	serverPush:FireClient(player, "toast", text)
end

-- Yields until `player` sends `action`, or `timeout` seconds pass (returns nil).
function Net.await(player: Player, action: string, timeout: number): { [string]: any }?
	local entry: Waiter = { thread = coroutine.running(), done = false }
	waiters[player] = waiters[player] or {}
	waiters[player][action] = entry
	task.delay(timeout, function()
		if not entry.done then
			entry.done = true
			local forPlayer = waiters[player]
			if forPlayer and forPlayer[action] == entry then
				forPlayer[action] = nil
			end
			task.spawn(entry.thread, nil)
		end
	end)
	return coroutine.yield()
end

-- Cancels a pending wait early (for example when the player leaves).
function Net.cancel(player: Player, action: string)
	local entry = waiters[player] and waiters[player][action]
	if entry and not entry.done then
		entry.done = true
		waiters[player][action] = nil
		task.spawn(entry.thread, nil)
	end
end

clientAction.OnServerEvent:Connect(function(player: Player, action: unknown, payload: unknown)
	if typeof(action) ~= "string" then
		return
	end
	local body: { [string]: any } = if typeof(payload) == "table" then payload :: any else {}
	local forPlayer = waiters[player]
	local entry = forPlayer and forPlayer[action]
	if entry and not entry.done then
		entry.done = true
		forPlayer[action] = nil
		task.spawn(entry.thread, body)
		return
	end
	local handler = handlers[action]
	if handler then
		handler(player, body)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local forPlayer = waiters[player]
	if forPlayer then
		for action in forPlayer do
			Net.cancel(player, action)
		end
	end
	waiters[player] = nil
end)

return Net
