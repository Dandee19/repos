--!strict
-- Client side of the two remotes. Panels subscribe to server pushes by kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local clientAction = remotes:WaitForChild("ClientAction") :: RemoteEvent
local serverPush = remotes:WaitForChild("ServerPush") :: RemoteEvent

local Net = {}
local listeners: { [string]: { (any) -> () } } = {}

function Net.send(action: string, payload: { [string]: any }?)
	clientAction:FireServer(action, payload or {})
end

function Net.on(kind: string, fn: (any) -> ())
	listeners[kind] = listeners[kind] or {}
	table.insert(listeners[kind], fn)
end

serverPush.OnClientEvent:Connect(function(kind: string, payload: any)
	for _, fn in listeners[kind] or {} do
		task.spawn(fn, payload)
	end
end)

return Net
