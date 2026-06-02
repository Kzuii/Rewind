--!strict
--[[
	Types
	@kzui
]]

local SnapshotBuffer = require(script.Parent.SnapshotBuffer)

export type TrackedEntity = {
	model: Model,
	partNames: { string },
	buffer: SnapshotBuffer.SnapshotBuffer,
	lastRootPosition: Vector3?,
	lastSampleTime: number?,
	_cleanup: { Destroy: (self: any) -> (), Connect: (self: any, ...any) -> any },
}

export type HitQueryBox = {
	kind: "Box",
	cframe: CFrame,
	size: Vector3,
}

export type HitQueryRay = {
	kind: "Ray",
	origin: Vector3,
	direction: Vector3,
}

export type HitQuery = HitQueryBox | HitQueryRay

export type ShotRequest = {
	weaponId: string,
	shotId: string,
	clientTimestamp: number,
	origin: Vector3,
	lookVector: Vector3,
	query: HitQuery,
}

export type HitResult = {
	model: Model,
	part: BasePart,
	position: Vector3,
	normal: Vector3,
}

export type RewindRejectReason =
	"bad_payload"
	| "unknown_weapon"
	| "duplicate_shot"
	| "rate_limited"
	| "no_character"
	| "dead"
	| "origin_drift"
	| "facing_drift"
	| "timestamp_future"
	| "timestamp_stale"
	| "no_samples"
	| "internal_error"

export type RewindQueryResult = {
	ok: boolean,
	reason: RewindRejectReason?,
	hits: { HitResult },
	rewindSeconds: number?,
}

return {}
