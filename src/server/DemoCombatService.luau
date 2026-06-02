--!strict
--[[
	DemoCombatService
	@kzui
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RewindServer = require(script.Parent.RewindServer)
local Types = require(ReplicatedStorage.Shared.Rewind.Types)
local Validator = require(ReplicatedStorage.Shared.Rewind.Validator)

local RIFLE_DAMAGE = 25
local SWORD_DAMAGE = 40

local fireRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DemoFire") :: RemoteEvent
local resultRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DemoHitResult") :: RemoteEvent

local _lastFire: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player)
	_lastFire[player] = nil
end)

local function applyHit(attacker: Player, victim: Model, weaponId: string)
	local humanoid = victim:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local damage = if weaponId == "sword" then SWORD_DAMAGE else RIFLE_DAMAGE
	humanoid:TakeDamage(damage)
	resultRemote:FireClient(attacker, victim.Name, damage)
end

fireRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
	local now = os.clock()
	if (now - (_lastFire[player] or 0)) < 0.05 then
		return
	end
	_lastFire[player] = now

	if not Validator.isShotRequest(payload) then
		return
	end

	local request = payload :: Types.ShotRequest
	local result = RewindServer.query(player, request)
	if not result.ok then
		return
	end

	for _, hit in result.hits do
		if Players:GetPlayerFromCharacter(hit.model) == player then
			continue
		end
		applyHit(player, hit.model, request.weaponId)
	end
end)
