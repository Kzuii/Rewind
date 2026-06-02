--!strict
--[[
	Validator
	@kzui
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local t = require(ReplicatedStorage.Packages.t)

local Validator = {}

local queryBox = t.strictInterface({
	kind = t.literal("Box"),
	cframe = t.CFrame,
	size = t.Vector3,
})

local queryRay = t.strictInterface({
	kind = t.literal("Ray"),
	origin = t.Vector3,
	direction = t.Vector3,
})

Validator.isShotRequest = t.strictInterface({
	weaponId = t.string,
	shotId = t.string,
	clientTimestamp = t.number,
	origin = t.Vector3,
	lookVector = t.Vector3,
	query = t.union(queryBox, queryRay),
})

return Validator
