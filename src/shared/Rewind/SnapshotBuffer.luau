--!strict
--[[
	SnapshotBuffer
	@kzui
]]

local SnapshotBuffer = {}
SnapshotBuffer.__index = SnapshotBuffer

export type SnapshotBuffer = typeof(setmetatable({} :: SnapshotBufferData, SnapshotBuffer))

type SnapshotBufferData = {
	_capacity: number,
	_writeIndex: number,
	_count: number,
	_samples: { { time: number, parts: { [string]: CFrame } } },
}

function SnapshotBuffer.new(historySeconds: number, sampleHz: number): SnapshotBuffer
	local capacity = math.max(2, math.ceil(historySeconds * sampleHz))
	local samples = table.create(capacity)

	for i = 1, capacity do
		samples[i] = { time = 0, parts = {} }
	end

	return setmetatable({
		_capacity = capacity,
		_writeIndex = 0,
		_count = 0,
		_samples = samples,
	}, SnapshotBuffer)
end

function SnapshotBuffer.push(self: SnapshotBuffer, time: number, parts: { [string]: CFrame })
	self._writeIndex = (self._writeIndex % self._capacity) + 1
	local slot = self._samples[self._writeIndex]
	slot.time = time
	table.clear(slot.parts)
	for name, cf in parts do
		slot.parts[name] = cf
	end
	self._count = math.min(self._count + 1, self._capacity)
end

function SnapshotBuffer.getInterpolatedParts(self: SnapshotBuffer, targetTime: number): { [string]: CFrame }?
	if self._count == 0 then
		return nil
	end

	local newestIndex = self._writeIndex
	local oldestIndex = if self._count < self._capacity
		then 1
		else (newestIndex % self._capacity) + 1

	local beforeSample: { time: number, parts: { [string]: CFrame } }? = nil
	local afterSample: { time: number, parts: { [string]: CFrame } }? = nil

	local index = oldestIndex
	for _ = 1, self._count do
		local sample = self._samples[index]
		if sample.time <= targetTime then
			beforeSample = sample
		end
		if sample.time >= targetTime then
			afterSample = sample
			break
		end
		index = (index % self._capacity) + 1
	end

	if not beforeSample and not afterSample then
		return nil
	end

	if not beforeSample then
		return afterSample and afterSample.parts
	end

	if not afterSample or beforeSample == afterSample then
		return beforeSample.parts
	end

	local span = afterSample.time - beforeSample.time
	if span <= 0 then
		return beforeSample.parts
	end

	local alpha = (targetTime - beforeSample.time) / span
	local result: { [string]: CFrame } = {}

	for partName, beforeCf in beforeSample.parts do
		local afterCf = afterSample.parts[partName]
		if afterCf then
			result[partName] = beforeCf:Lerp(afterCf, alpha)
		else
			result[partName] = beforeCf
		end
	end

	return result
end

return SnapshotBuffer
