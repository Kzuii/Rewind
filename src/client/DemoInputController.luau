--!strict
--[[
	DemoInputController
	@kzui
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RewindClient = require(script.Parent.RewindClient)
local Config = require(ReplicatedStorage.Shared.Rewind.Config)

local localPlayer = Players.LocalPlayer
local fireRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DemoFire") :: RemoteEvent
local resultRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DemoHitResult") :: RemoteEvent

local function getRoot(): BasePart?
	local character = localPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function fireRifle()
	local root = getRoot()
	local camera = Workspace.CurrentCamera
	if not root or not camera then
		return
	end

	local query = RewindClient.buildRayQuery(camera.CFrame.Position, camera.CFrame.LookVector * 500)
	local request = RewindClient.buildShotRequest("rifle", root.Position, root.CFrame.LookVector, query)
	fireRemote:FireServer(request)
end

local function fireSword()
	local root = getRoot()
	if not root then
		return
	end

	local sword = Config.weapons.sword
	if not sword.hitboxSize or not sword.hitboxForwardOffset then
		return
	end

	local query = RewindClient.buildMeleeBox(root, sword.hitboxSize, sword.hitboxForwardOffset)
	local request = RewindClient.buildShotRequest("sword", root.Position, root.CFrame.LookVector, query)
	fireRemote:FireServer(request)
end

resultRemote.OnClientEvent:Connect(function(victimName: unknown, damage: unknown)
	if typeof(victimName) ~= "string" or typeof(damage) ~= "number" then
		return
	end
	print(`hit {victimName} ({damage})`)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		fireRifle()
	elseif input.KeyCode == Enum.KeyCode.F then
		fireSword()
	end
end)
