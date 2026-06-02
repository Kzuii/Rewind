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
	lookVector = t.intersection(t.Vector3, function(v: Vector3)
		local mag = v.Magnitude
		return mag > 0.9 and mag < 1.1, "lookVector must be a unit vector"
	end),
	query = t.union(queryBox, queryRay),
})

return Validator
