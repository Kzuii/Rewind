--!strict
--[[
	init.server
	@kzui
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Rewind.Config)
local RewindServer = require(script.Parent.RewindServer)

local function onCharacter(player: Player, character: Model)
	CollectionService:AddTag(character, Config.combatantTag)
	RewindServer.trackPlayerCharacter(player, character)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

RewindServer.init()
RewindServer.start()
if RunService:IsStudio() then
	RewindServer.setDebugDraw(true)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end

require(script.Parent.DemoCombatService)
