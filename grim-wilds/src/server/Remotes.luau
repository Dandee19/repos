--!strict
-- Creates the RemoteEvents the client uses. Server-only module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local function make(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

local Remotes = {
	Craft = make("Craft"), -- client -> server: recipe name
	Eat = make("Eat"), -- client -> server: eat one berry
	Notify = make("Notify"), -- server -> client: short message
}

folder.Parent = ReplicatedStorage

return Remotes
