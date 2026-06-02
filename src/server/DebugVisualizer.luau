--!strict
--[[
	DebugVisualizer
	@kzui
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local IS_STUDIO = RunService:IsStudio()

local DebugVisualizer = {}

local GHOST_LIFETIME = 0.35
local _folder: Folder? = nil
local _enabled = true

local function getFolder(): Folder
	if _folder and _folder.Parent then
		return _folder
	end

	local folder = Instance.new("Folder")
	folder.Name = "RewindDebug"
	folder.Parent = Workspace
	_folder = folder
	return folder
end

function DebugVisualizer.setEnabled(enabled: boolean)
	_enabled = enabled
	if not enabled and _folder then
		_folder:ClearAllChildren()
	end
end

function DebugVisualizer.drawPart(name: string, cf: CFrame, size: Vector3, color: Color3)
	if not _enabled or not IS_STUDIO then
		return
	end

	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.45
	part.Size = size
	part.CFrame = cf
	part.Parent = getFolder()

	task.delay(GHOST_LIFETIME, function()
		part:Destroy()
	end)
end

function DebugVisualizer.drawRewoundRoot(model: Model, cf: CFrame)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	DebugVisualizer.drawPart(`Rewind_{model.Name}`, cf, root.Size, Color3.fromRGB(255, 90, 90))
end

return DebugVisualizer
