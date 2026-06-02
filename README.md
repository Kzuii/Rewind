# Rewind

Lag-compensated hitboxes for Roblox. Server records snapshots, rewinds targets when a shot comes in, runs the spatial query, puts everyone back.

## Setup

```bash
aftman install
wally install
rojo serve
```

Sync into Studio, hit play. For lag comp you need two clients — Studio alone won't show you much.

Demo controls: **left click** rifle, **F** melee.

## Using it in your game

Copy `src/shared/Rewind/` into ReplicatedStorage. Put `RewindServer.luau` in ServerScriptService.

```lua
RewindServer.init()
RewindServer.start()

-- on character spawn
CollectionService:AddTag(character, "Combatant")
RewindServer.trackModel(character, { "HumanoidRootPart", "Head" })
```

Client builds a request and fires your remote:

```lua
local root = character.HumanoidRootPart
local query = RewindClient.buildRayQuery(origin, direction)
local request = RewindClient.buildShotRequest("rifle", root.Position, root.CFrame.LookVector, query)
remote:FireServer(request)
```

Server side:

```lua
local result = RewindServer.query(player, request)
if result.ok then
	for _, hit in result.hits do
		-- damage from your weapon defs, not the client
	end
end
```

Timestamps use `Workspace:GetServerTimeNow()` on both sides. Tune numbers in `Config.luau`. Delete the demo services and remotes when you're wired up.

## Layout

```
src/shared/Rewind/   core (copy this)
src/server/          RewindServer + demo
src/client/          RewindClient + demo
```

MIT. @kzui
