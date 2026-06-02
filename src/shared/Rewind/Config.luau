--!strict
--[[
	Config
	@kzui
]]

export type WeaponConfig = {
	rateLimit: number,
	originTolerance: number,
	range: number?,
	maxTargets: number?,
	hitboxSize: Vector3?,
	hitboxForwardOffset: number?,
}

local Config = {
	sampleHz = 30,
	historySeconds = 1.0,
	maxRewindSeconds = 0.5,
	interpolationBufferSeconds = 0.1,
	maxFutureSkewSeconds = 0.25,
	maxStaleSeconds = 1.0,
	maxOriginDistance = 12,
	maxPlayerSpeed = 60,
	maxQueryParts = 32,
	charactersCollisionGroup = "Default",
	combatantTag = "Combatant",
	shotIdMemory = 64,

	weapons = {
		rifle = {
			rateLimit = 0.1,
			range = 500,
			originTolerance = 12,
		},
		sword = {
			rateLimit = 0.5,
			hitboxSize = Vector3.new(5, 5, 7),
			hitboxForwardOffset = 3.5,
			originTolerance = 8,
			maxTargets = 5,
		},
	} :: { [string]: WeaponConfig },
}

return Config
