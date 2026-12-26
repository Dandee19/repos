--!strict
-- Server entry point.
local World = require(script.Parent.World)
local Profiles = require(script.Parent.Profiles)
local Parties = require(script.Parent.Parties)
local Net = require(script.Parent.Net)

World.build()
Profiles.init()
Parties.init()

-- A client says hello once its listeners are connected; send it the current state.
Net.on("hello", function(player)
	Profiles.push(player)
	Parties.broadcast()
end)

print("[Gloamreach] Camp is ready.")
