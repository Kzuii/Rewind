--!strict
--[[
	RewindClient
	@kzui
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Rewind.Types)

local RewindClient = {}

function RewindClient.clientNow(): number
	return Workspace:GetServerTimeNow()
end

function RewindClient.newShotId(): string
	return HttpService:GenerateGUID(false)
end

function RewindClient.buildRayQuery(origin: Vector3, direction: Vector3): Types.HitQuery
	return {
		kind = "Ray",
		origin = origin,
		direction = direction,
	}
end

function RewindClient.buildMeleeBox(root: BasePart, size: Vector3, forwardOffset: number): Types.HitQuery
	local cf = root.CFrame * CFrame.new(0, 0, -forwardOffset)
	return {
		kind = "Box",
		cframe = cf,
		size = size,
	}
end

function RewindClient.buildShotRequest(
	weaponId: string,
	origin: Vector3,
	lookVector: Vector3,
	query: Types.HitQuery
): Types.ShotRequest
	return {
		weaponId = weaponId,
		shotId = RewindClient.newShotId(),
		clientTimestamp = RewindClient.clientNow(),
		origin = origin,
		lookVector = lookVector,
		query = query,
	}
end

return RewindClient
