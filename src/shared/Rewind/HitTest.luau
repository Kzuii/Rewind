--!strict
--[[
	HitTest
	@kzui
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local HitTest = {}

local _filterBuffer: { Instance } = table.create(1)

-- [ CollisionGroup ] Engine bug: CollisionGroup is sometimes ignored by
-- GetPartBoundsInBox. resolveCharacter is the authoritative filter. --
local _boxParams = OverlapParams.new()
_boxParams.FilterType = Enum.RaycastFilterType.Exclude
_boxParams.MaxParts = Config.maxQueryParts
_boxParams.CollisionGroup = Config.charactersCollisionGroup

local _rayParams = RaycastParams.new()
_rayParams.FilterType = Enum.RaycastFilterType.Exclude
_rayParams.IgnoreWater = true
_rayParams.RespectCanCollide = false
_rayParams.CollisionGroup = Config.charactersCollisionGroup

local function resolveCharacter(part: BasePart): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	if not CollectionService:HasTag(model, Config.combatantTag) then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return model
end

function HitTest.queryBox(
	attacker: Model,
	query: Types.HitQueryBox,
	maxTargets: number
): { Types.HitResult }
	_filterBuffer[1] = attacker
	_boxParams.FilterDescendantsInstances = _filterBuffer

	local parts = Workspace:GetPartBoundsInBox(query.cframe, query.size, _boxParams)
	local seen: { [Model]: true } = {}
	local hits: { Types.HitResult } = {}

	for _, part in parts do
		if not part:IsA("BasePart") then
			continue
		end

		local character = resolveCharacter(part)
		if not character or seen[character] then
			continue
		end

		seen[character] = true
		table.insert(hits, {
			model = character,
			part = part,
			position = part.Position,
			normal = query.cframe.LookVector,
		})

		if #hits >= maxTargets then
			break
		end
	end

	return hits
end

function HitTest.queryRay(
	attacker: Model,
	query: Types.HitQueryRay,
	maxDistance: number
): { Types.HitResult }
	_filterBuffer[1] = attacker
	_rayParams.FilterDescendantsInstances = _filterBuffer

	local direction = query.direction
	if direction.Magnitude <= 0 then
		return {}
	end
	direction = direction.Unit

	local result = Workspace:Raycast(query.origin, direction * maxDistance, _rayParams)
	if not result then
		return {}
	end

	local character = resolveCharacter(result.Instance)
	if not character then
		return {}
	end

	return {
		{
			model = character,
			part = result.Instance,
			position = result.Position,
			normal = result.Normal,
		},
	}
end

return HitTest
