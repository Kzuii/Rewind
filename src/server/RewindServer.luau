--!strict
--[[
	RewindServer
	@kzui
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)

local Config = require(ReplicatedStorage.Shared.Rewind.Config)
local HitTest = require(ReplicatedStorage.Shared.Rewind.HitTest)
local SnapshotBuffer = require(ReplicatedStorage.Shared.Rewind.SnapshotBuffer)
local Types = require(ReplicatedStorage.Shared.Rewind.Types)
local Validator = require(ReplicatedStorage.Shared.Rewind.Validator)

type WeaponConfig = Config.WeaponConfig

local DEFAULT_PARTS = { "HumanoidRootPart", "Head" }
local FACING_TOLERANCE = 0.35

type PlayerState = {
	shotIds: { [string]: true },
	shotIdQueue: { string },
	lastFireAt: { [string]: number },
}

local RewindServer = {}

RewindServer.ShotRejected = Signal.new() :: Signal.Signal<Player, Types.RewindRejectReason, Types.ShotRequest>
RewindServer.ShotResolved = Signal.new() :: Signal.Signal<Player, Types.ShotRequest, { Types.HitResult }>

local _entities: { [Model]: Types.TrackedEntity } = {}
local _playerState: { [Player]: PlayerState } = {}
local _restoreMap: { [BasePart]: CFrame } = {}

local _sampleInterval = 1 / Config.sampleHz
local _lastSampleAt = 0
local _rewindActive = false
local _initialized = false
local _started = false
local _debugVisualizer: { drawRewoundRoot: (Model, CFrame) -> () }? = nil
local _debugDraw = false
local _trove = Trove.new()

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function newPlayerState(): PlayerState
	return {
		shotIds = {},
		shotIdQueue = {},
		lastFireAt = {},
	}
end

local function reject(player: Player, reason: Types.RewindRejectReason, request: Types.ShotRequest)
	RewindServer.ShotRejected:Fire(player, reason, request)
	return { ok = false, reason = reason, hits = {} } :: Types.RewindQueryResult
end

local function getRoot(model: Model): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function captureParts(model: Model, partNames: { string }): { [string]: CFrame }
	local snapshot: { [string]: CFrame } = {}
	for _, name in partNames do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			snapshot[name] = part.CFrame
		end
	end
	return snapshot
end

local function sampleEntity(entity: Types.TrackedEntity, now: number)
	local parts = captureParts(entity.model, entity.partNames)
	if next(parts) == nil then
		return
	end

	local rootPart = parts["HumanoidRootPart"] or parts[entity.partNames[1]]
	if rootPart and entity.lastRootPosition and entity.lastSampleTime then
		local dt = now - entity.lastSampleTime
		if dt > 0 then
			local speed = (rootPart.Position - entity.lastRootPosition).Magnitude / dt
			if speed > Config.maxPlayerSpeed then
				return
			end
		end
	end

	if rootPart then
		entity.lastRootPosition = rootPart.Position
		entity.lastSampleTime = now
	end

	entity.buffer:push(now, parts)
end

local function rewindToTime(targetTime: number): boolean
	table.clear(_restoreMap)

	for _, entity in _entities do
		if not entity.model.Parent then
			continue
		end

		local rewound = entity.buffer:getInterpolatedParts(targetTime)
		if not rewound then
			continue
		end

		for partName, cf in rewound do
			local part = entity.model:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				_restoreMap[part] = part.CFrame
				part.CFrame = cf
			end
		end
	end

	_rewindActive = true
	return next(_restoreMap) ~= nil
end

local function restoreRewind()
	if not _rewindActive then
		return
	end

	for part, cf in _restoreMap do
		if part.Parent then
			part.CFrame = cf
		end
	end

	table.clear(_restoreMap)
	_rewindActive = false
end

local function computeRewindTime(clientTimestamp: number): (number?, Types.RewindRejectReason?)
	local now = serverNow()

	if clientTimestamp > now + Config.maxFutureSkewSeconds then
		return nil, "timestamp_future"
	end

	if now - clientTimestamp > Config.maxStaleSeconds then
		return nil, "timestamp_stale"
	end

	local latency = now - clientTimestamp
	local rewindSeconds = math.clamp(latency + Config.interpolationBufferSeconds, 0, Config.maxRewindSeconds)
	return now - rewindSeconds, nil
end

local function rememberShot(player: Player, shotId: string)
	local state = _playerState[player]
	if not state or state.shotIds[shotId] then
		return
	end

	state.shotIds[shotId] = true
	table.insert(state.shotIdQueue, shotId)

	while #state.shotIdQueue > Config.shotIdMemory do
		local evicted = table.remove(state.shotIdQueue, 1)
		if evicted then
			state.shotIds[evicted] = nil
		end
	end
end

local function isDuplicateShot(player: Player, shotId: string): boolean
	local state = _playerState[player]
	return state ~= nil and state.shotIds[shotId] == true
end

local function isRateLimited(player: Player, weaponId: string, rateLimit: number): boolean
	local state = _playerState[player]
	if not state then
		return true
	end

	local now = os.clock()
	local last = state.lastFireAt[weaponId] or 0
	if now - last < rateLimit then
		return true
	end

	state.lastFireAt[weaponId] = now
	return false
end

local function validateAttacker(
	player: Player,
	request: Types.ShotRequest,
	originTolerance: number,
	targetTime: number
): Types.RewindRejectReason?
	local character = player.Character
	if not character then
		return "no_character"
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return "dead"
	end

	local root = getRoot(character)
	if not root then
		return "no_character"
	end

	local originPosition = root.Position
	local entity = _entities[character]
	if entity then
		local rewound = entity.buffer:getInterpolatedParts(targetTime)
		local rootCf = rewound and rewound["HumanoidRootPart"]
		if rootCf then
			originPosition = rootCf.Position
		end
	end

	if (originPosition - request.origin).Magnitude > originTolerance then
		return "origin_drift"
	end

	if root.CFrame.LookVector:Dot(request.lookVector) < FACING_TOLERANCE then
		return "facing_drift"
	end

	return nil
end

local function runQuery(attacker: Model, request: Types.ShotRequest, weapon: WeaponConfig): { Types.HitResult }
	if request.query.kind == "Box" then
		return HitTest.queryBox(attacker, request.query, weapon.maxTargets or 5)
	end

	return HitTest.queryRay(attacker, request.query, weapon.range or 500)
end

function RewindServer.init()
	if _initialized then
		return
	end
	_initialized = true

	_trove:Connect(Players.PlayerAdded, function(player)
		_playerState[player] = newPlayerState()
	end)

	_trove:Connect(Players.PlayerRemoving, function(player)
		_playerState[player] = nil
	end)

	for _, player in Players:GetPlayers() do
		_playerState[player] = newPlayerState()
	end
end

function RewindServer.start()
	if _started then
		return
	end
	_started = true

	_trove:Connect(RunService.PostSimulation, function()
		local now = serverNow()
		if now - _lastSampleAt < _sampleInterval then
			return
		end
		_lastSampleAt = now

		for _, entity in _entities do
			if entity.model.Parent then
				sampleEntity(entity, now)
			end
		end
	end)
end

function RewindServer.trackModel(model: Model, partNames: { string }?)
	if _entities[model] then
		return
	end

	local entity: Types.TrackedEntity = {
		model = model,
		partNames = partNames or DEFAULT_PARTS,
		buffer = SnapshotBuffer.new(Config.historySeconds, Config.sampleHz),
		lastRootPosition = nil,
		lastSampleTime = nil,
		_cleanup = Trove.new(),
	}
	entity._cleanup:Connect(model.AncestryChanged, function()
		if not model:IsDescendantOf(game) then
			RewindServer.untrackModel(model)
		end
	end)
	_entities[model] = entity
end

function RewindServer.untrackModel(model: Model)
	local entity = _entities[model]
	if entity then
		entity._cleanup:Destroy()
	end
	_entities[model] = nil
end

function RewindServer.trackPlayerCharacter(_player: Player, character: Model)
	RewindServer.trackModel(character)
end

function RewindServer.query(player: Player, request: Types.ShotRequest): Types.RewindQueryResult
	if not Validator.isShotRequest(request) then
		return reject(player, "bad_payload", request)
	end

	local weapon = Config.weapons[request.weaponId]
	if not weapon then
		return reject(player, "unknown_weapon", request)
	end

	if isDuplicateShot(player, request.shotId) then
		return reject(player, "duplicate_shot", request)
	end

	if isRateLimited(player, request.weaponId, weapon.rateLimit) then
		return reject(player, "rate_limited", request)
	end

	local targetTime, timeError = computeRewindTime(request.clientTimestamp)
	if not targetTime or timeError then
		return reject(player, timeError or "timestamp_stale", request)
	end

	local attackerError = validateAttacker(
		player,
		request,
		weapon.originTolerance or Config.maxOriginDistance,
		targetTime
	)
	if attackerError then
		return reject(player, attackerError, request)
	end

	local character = player.Character
	if not character then
		return reject(player, "no_character", request)
	end

	local rewindSeconds = serverNow() - targetTime

	if not rewindToTime(targetTime) then
		restoreRewind()
		return reject(player, "no_samples", request)
	end

	if _debugDraw and _debugVisualizer then
		local viz = _debugVisualizer
		for _, entity in _entities do
			local parts = entity.buffer:getInterpolatedParts(targetTime)
			local rootCf = parts and parts["HumanoidRootPart"]
			if rootCf then
				viz.drawRewoundRoot(entity.model, rootCf)
			end
		end
	end

	local ok, hits = pcall(runQuery, character, request, weapon)
	restoreRewind()
	if not ok then
		warn(`[Rewind] runQuery threw: {hits}`)
		return reject(player, "internal_error", request)
	end

	rememberShot(player, request.shotId)
	RewindServer.ShotResolved:Fire(player, request, hits)

	return {
		ok = true,
		hits = hits,
		rewindSeconds = rewindSeconds,
	}
end

function RewindServer.setDebugDraw(enabled: boolean)
	_debugDraw = enabled
	if enabled and not _debugVisualizer then
		local ok, viz = pcall(require, script.Parent.DebugVisualizer)
		if ok then
			_debugVisualizer = viz :: { drawRewoundRoot: (Model, CFrame) -> () }
		end
	end
end

function RewindServer.destroy()
	for _, entity in _entities do
		entity._cleanup:Destroy()
	end
	_trove:Destroy()
	_trove = Trove.new()
	table.clear(_entities)
	table.clear(_playerState)
	table.clear(_restoreMap)
	_initialized = false
	_started = false
end

return RewindServer
