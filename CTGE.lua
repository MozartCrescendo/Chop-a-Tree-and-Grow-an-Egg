-- v2.6: Chop a Tree and Grow an Egg (PlaceId: 86473586185495)
-- Updates: Strict per-config whitelist enforcement, no unwanted Chocolate fruit banking, 25s chop budget for high-HP Zone 15+ trees, full multi-tree cycle completion, 0.1s live Farm Status & continuous loop until toggled off

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local GuiService = game:GetService("GuiService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Always-On Anti Gameplay Paused (No UI Toggle)
local function destroyNetworkPauseGui()
	pcall(function()
		local robloxGui = CoreGui:FindFirstChild("RobloxGui")
		local netPause = robloxGui and robloxGui:FindFirstChild("CoreScripts/NetworkPause")
		if netPause then
			netPause:Destroy()
		end
	end)
end

local function enforceAntiGameplayPaused()
	pcall(function()
		GuiService:SetGameplayPausedNotificationEnabled(false)
	end)
	destroyNetworkPauseGui()
	pcall(function()
		if LocalPlayer and LocalPlayer.GameplayPaused then
			LocalPlayer.GameplayPaused = false
		end
	end)
end

enforceAntiGameplayPaused()

task.spawn(function()
	while true do
		enforceAntiGameplayPaused()
		task.wait(0.25)
	end
end)

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local CONFIG_FOLDER = "MozartCrescendo_ChopGrow"
local STATE_FILE = CONFIG_FOLDER .. "/SavedState.json"
local LEGACY_STATE_FILES = {
	CONFIG_FOLDER .. "/v1_9_State.json",
	CONFIG_FOLDER .. "/v1_8_State.json",
}

local Window = Rayfield:CreateWindow({
	Name = "Chop & Grow | Auto Farm v2.6",
	LoadingTitle = "Chop a Tree and Grow an Egg",
	LoadingSubtitle = "Strict Whitelist Auto Chop, Fruit & Train v2.6",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = CONFIG_FOLDER,
		FileName = "SavedConfig"
	},
	KeySystem = false
})

local FarmTab = Window:CreateTab("Auto Farm", 4483362458)
local Config1Tab = Window:CreateTab("Config 1", 4483362458)
local Config2Tab = Window:CreateTab("Config 2", 4483362458)
local PlayerTab = Window:CreateTab("Player", 4483362458)

-- Game Data
local ZONE_OPTIONS = {
	"All Zones",
	"Zone 1 - Apple Orchard",
	"Zone 2 - Banana Beach",
	"Zone 3 - Strawberry Garden",
	"Zone 4 - Grape Vineyard",
	"Zone 5 - Bramble Woods",
	"Zone 6 - Zen Garden",
	"Zone 7 - Mango Jungle",
	"Zone 8 - Pepper Canyon",
	"Zone 9 - Pineapple Island",
	"Zone 10 - Watermelon Farm",
	"Zone 11 - Dragon Volcano",
	"Zone 12 - Golden Temple",
	"Zone 13 - Sky Kingdom",
	"Zone 14 - Starfall Orchard",
	"Zone 15 - Celestial Palace",
	"Zone 16 - Crystal Roots",
	"Zone 17 - Spirit Forest",
}

local MUTATIONS = {
	"Shiny",
	"Wet",
	"Electric",
	"Chocolate",
	"Gold",
	"Toxic",
	"Diamond",
	"Rainbow",
	"Volcanic",
	"Dark Matter",
	"Frozen",
	"Void",
	"Divine",
	"Giant",
}

local NON_FRUIT_TOOLS = {
	Axe = true,
	Bat = true,
	Trap = true,
}

local FIXED_HIT_DELAY = 0.01
local SAFE_ZONE_Z = 200
local IDLE_TRAIN_DELAY = 3.0
local MAX_TREE_CHOP_SECONDS = 25.0

local OriginalWorldValues = {
	WalkSpeed = 16,
	JumpPower = 50,
	MaxZoom = math.clamp(LocalPlayer.CameraMaxZoomDistance or 128, 10, 5000),
}

local function createDefaultProfile()
	return {
		SelectedZones = {"All Zones"},
		MutationMode = "Any Tree",
		SelectedMutations = {},
		MinGiantPercent = 0,
	}
end

local Defaults = {
	Config1Enabled = false,
	Config2Enabled = false,
	Config1 = createDefaultProfile(),
	Config2 = createDefaultProfile(),
	AutoChopChocolate = false,
	AutoTrainEnabled = false,
	ReturnToSafeAfterFruit = true,
	ReturnToLastPosition = true,

	WalkSpeedEnabled = false,
	WalkSpeed = OriginalWorldValues.WalkSpeed,
	JumpPowerEnabled = false,
	JumpPower = OriginalWorldValues.JumpPower,
	InfJumpEnabled = false,
	NoClipEnabled = false,
	MaxZoomEnabled = false,
	MaxZoom = OriginalWorldValues.MaxZoom,
	InstantPromptEnabled = false,
	AntiAFKEnabled = false,
	PlayerESPEnabled = false,
}

-- Runtime State
local State = {
	Config1Enabled = Defaults.Config1Enabled,
	Config2Enabled = Defaults.Config2Enabled,
	Config1 = createDefaultProfile(),
	Config2 = createDefaultProfile(),
	AutoChopChocolate = Defaults.AutoChopChocolate,
	AutoTrainEnabled = Defaults.AutoTrainEnabled,
	ReturnToSafeAfterFruit = true,
	ReturnToLastPosition = true,
	LastPositionCFrame = nil,
	FruitsCollectedSession = 0,
	ChocolateTreesChopped = 0,
	SafeCFrame = nil,
	ActiveConfigLabel = "None",
	DetectedText = "None",
	StatusText = "Idle",
	LastHeartbeatClock = os.clock(),

	WalkSpeedEnabled = Defaults.WalkSpeedEnabled,
	WalkSpeed = Defaults.WalkSpeed,
	JumpPowerEnabled = Defaults.JumpPowerEnabled,
	JumpPower = Defaults.JumpPower,
	InfJumpEnabled = Defaults.InfJumpEnabled,
	NoClipEnabled = Defaults.NoClipEnabled,
	MaxZoomEnabled = Defaults.MaxZoomEnabled,
	MaxZoom = Defaults.MaxZoom,
	InstantPromptEnabled = Defaults.InstantPromptEnabled,
	AntiAFKEnabled = Defaults.AntiAFKEnabled,
	PlayerESPEnabled = Defaults.PlayerESPEnabled,
}

local isHydratingUI = false
local UIControls = {}
local SavedPromptDurations = setmetatable({}, { __mode = "k" })

local function isAnyFarmEnabled()
	return State.Config1Enabled or State.Config2Enabled or State.AutoChopChocolate
end

local function cloneStringArray(arr)
	local copy = {}
	if type(arr) == "table" then
		for _, v in ipairs(arr) do
			table.insert(copy, v)
		end
	end
	return copy
end

local function serializeProfile(cfg)
	return {
		SelectedZones = cloneStringArray(cfg.SelectedZones),
		MutationMode = cfg.MutationMode,
		SelectedMutations = cloneStringArray(cfg.SelectedMutations),
		MinGiantPercent = cfg.MinGiantPercent,
	}
end

local function applyProfileData(targetCfg, rawData)
	if type(rawData) ~= "table" then return end
	if type(rawData.SelectedZones) == "table" and #rawData.SelectedZones > 0 then
		targetCfg.SelectedZones = cloneStringArray(rawData.SelectedZones)
	end
	if type(rawData.MutationMode) == "string" then
		targetCfg.MutationMode = rawData.MutationMode
	end
	if type(rawData.SelectedMutations) == "table" then
		targetCfg.SelectedMutations = cloneStringArray(rawData.SelectedMutations)
	end
	if type(rawData.MinGiantPercent) == "number" then
		targetCfg.MinGiantPercent = math.clamp(rawData.MinGiantPercent, 0, 1000)
	end
end

-- Persistence Helpers
local function ensureFolderExists()
	if type(isfolder) == "function" and type(makefolder) == "function" then
		pcall(function()
			if not isfolder(CONFIG_FOLDER) then
				makefolder(CONFIG_FOLDER)
			end
		end)
	end
end

local function serializeCFrame(cf)
	if not cf then return nil end
	return { cf:GetComponents() }
end

local function deserializeCFrame(tbl)
	if type(tbl) == "table" and #tbl == 12 then
		local ok, cf = pcall(CFrame.new, table.unpack(tbl))
		if ok then return cf end
	end
	return nil
end

local function saveStateToDisk()
	if isHydratingUI then return end
	if type(writefile) ~= "function" then return end
	ensureFolderExists()

	local payload = {
		Config1Enabled = State.Config1Enabled,
		Config2Enabled = State.Config2Enabled,
		Config1 = serializeProfile(State.Config1),
		Config2 = serializeProfile(State.Config2),
		AutoChopChocolate = State.AutoChopChocolate,
		AutoTrainEnabled = State.AutoTrainEnabled,
		ReturnToSafeAfterFruit = true,
		ReturnToLastPosition = true,
		SafeCFrame = serializeCFrame(State.SafeCFrame),

		WalkSpeedEnabled = State.WalkSpeedEnabled,
		WalkSpeed = State.WalkSpeed,
		JumpPowerEnabled = State.JumpPowerEnabled,
		JumpPower = State.JumpPower,
		InfJumpEnabled = State.InfJumpEnabled,
		NoClipEnabled = State.NoClipEnabled,
		MaxZoomEnabled = State.MaxZoomEnabled,
		MaxZoom = State.MaxZoom,
		InstantPromptEnabled = State.InstantPromptEnabled,
		AntiAFKEnabled = State.AntiAFKEnabled,
		PlayerESPEnabled = State.PlayerESPEnabled,
	}

	pcall(function()
		writefile(STATE_FILE, HttpService:JSONEncode(payload))
	end)
end

local function applyDecodedState(data)
	if type(data) ~= "table" then return end

	if type(data.Config1Enabled) == "boolean" then State.Config1Enabled = data.Config1Enabled end
	if type(data.Config2Enabled) == "boolean" then State.Config2Enabled = data.Config2Enabled end

	if data.Config1Enabled == nil and data.Config2Enabled == nil and type(data.Enabled) == "boolean" then
		State.Config1Enabled = data.Enabled
	end

	if type(data.Config1) == "table" then
		applyProfileData(State.Config1, data.Config1)
	else
		applyProfileData(State.Config1, data)
	end

	if type(data.Config2) == "table" then
		applyProfileData(State.Config2, data.Config2)
	end

	if type(data.AutoChopChocolate) == "boolean" then State.AutoChopChocolate = data.AutoChopChocolate end
	if type(data.AutoTrainEnabled) == "boolean" then State.AutoTrainEnabled = data.AutoTrainEnabled end

	State.ReturnToSafeAfterFruit = true
	State.ReturnToLastPosition = true

	local loadedCF = deserializeCFrame(data.SafeCFrame)
	if loadedCF then
		State.SafeCFrame = loadedCF
	end

	if type(data.WalkSpeedEnabled) == "boolean" then State.WalkSpeedEnabled = data.WalkSpeedEnabled end
	if type(data.WalkSpeed) == "number" then State.WalkSpeed = math.clamp(data.WalkSpeed, 16, 250) end
	if type(data.JumpPowerEnabled) == "boolean" then State.JumpPowerEnabled = data.JumpPowerEnabled end
	if type(data.JumpPower) == "number" then State.JumpPower = math.clamp(data.JumpPower, 50, 350) end
	if type(data.InfJumpEnabled) == "boolean" then State.InfJumpEnabled = data.InfJumpEnabled end
	if type(data.NoClipEnabled) == "boolean" then State.NoClipEnabled = data.NoClipEnabled end
	if type(data.MaxZoomEnabled) == "boolean" then State.MaxZoomEnabled = data.MaxZoomEnabled end
	if type(data.MaxZoom) == "number" then State.MaxZoom = math.clamp(data.MaxZoom, 10, 5000) end
	if type(data.InstantPromptEnabled) == "boolean" then State.InstantPromptEnabled = data.InstantPromptEnabled end
	if type(data.AntiAFKEnabled) == "boolean" then State.AntiAFKEnabled = data.AntiAFKEnabled end
	if type(data.PlayerESPEnabled) == "boolean" then State.PlayerESPEnabled = data.PlayerESPEnabled end
end

local function readJsonFile(path)
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
	local okExists, exists = pcall(isfile, path)
	if not okExists or not exists then return nil end

	local okRead, raw = pcall(readfile, path)
	if not okRead or type(raw) ~= "string" or raw == "" then return nil end

	local okDecode, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if okDecode and type(data) == "table" then
		return data
	end
	return nil
end

local function loadStateFromDisk()
	local data = readJsonFile(STATE_FILE)
	if not data then
		for _, legacyPath in ipairs(LEGACY_STATE_FILES) do
			data = readJsonFile(legacyPath)
			if data then
				break
			end
		end
	end
	if data then
		applyDecodedState(data)
	end
end

loadStateFromDisk()

-- Resolve Remotes & Folders safely
local function getRemotesFolder()
	local eggGame = ReplicatedStorage:FindFirstChild("EggGame")
	return eggGame and eggGame:FindFirstChild("Remotes") or nil
end

local function getTreeChopRemote()
	local remotes = getRemotesFolder()
	return remotes and remotes:FindFirstChild("TreeChop") or nil
end

local function getTreeHitRemote()
	local remotes = getRemotesFolder()
	return remotes and remotes:FindFirstChild("TreeHit") or nil
end

local function getTrainHitRemote()
	local remotes = getRemotesFolder()
	return remotes and remotes:FindFirstChild("TrainHit") or nil
end

local function getTreeZonesFolder()
	local lobby = Workspace:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("TreeZones") or nil
end

local function getGroundFruitsFolder()
	return Workspace:FindFirstChild("GroundFruits")
end

-- Streaming & Far-Zone Helpers
local function requestStreamPosition(pos)
	if typeof(pos) ~= "Vector3" then return end
	if type(LocalPlayer.RequestStreamAroundAsync) == "function" then
		pcall(function()
			LocalPlayer:RequestStreamAroundAsync(pos, 1)
		end)
	end
end

local function getZoneFallbackPosition(zoneNum)
	local treeZones = getTreeZonesFolder()
	local zoneFolder = treeZones and treeZones:FindFirstChild("Zone" .. tostring(zoneNum))
	if zoneFolder then
		if zoneFolder:IsA("Model") then
			local ok, cf = pcall(function() return zoneFolder:GetPivot() end)
			if ok and cf then return cf.Position end
		end
		local part = zoneFolder:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.Position
		end
	end
	return nil
end

-- Character, Fruit Tool & Axe Helpers
local function getCharacter()
	return LocalPlayer.Character
end

local function getHumanoid()
	local char = getCharacter()
	return char and char:FindFirstChildWhichIsA("Humanoid") or nil
end

local function getRootPart()
	local char = getCharacter()
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
end

local function isAxeTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	if tool.Name == "Axe" then return true end
	if tostring(tool.Name):lower():find("axe") then return true end
	return false
end

local function getHeldFruitTool()
	local char = getCharacter()
	if not char then return nil end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") and not NON_FRUIT_TOOLS[item.Name] and not isAxeTool(item) then
			return item
		end
	end
	return nil
end

local function isHoldingFruit()
	return getHeldFruitTool() ~= nil
end

local function unequipOrDropTool(tool)
	if not tool or not tool:IsA("Tool") then return end
	local char = getCharacter()
	local hum = getHumanoid()
	local backpack = LocalPlayer:FindFirstChild("Backpack")

	pcall(function()
		if hum and tool.Parent == char then
			hum:UnequipTools()
		end
		if tool.Parent == char and backpack then
			tool.Parent = backpack
		end
	end)
end

local function unequipHeldFruit()
	local heldFruit = getHeldFruitTool()
	if not heldFruit then
		return true
	end

	unequipOrDropTool(heldFruit)

	local deadline = os.clock() + 0.35
	while getHeldFruitTool() ~= nil and os.clock() < deadline do
		unequipOrDropTool(getHeldFruitTool())
		task.wait(0.02)
	end

	return getHeldFruitTool() == nil
end

local function strictlyUnholdFruitBeforeAxe()
	if isHoldingFruit() then
		unequipHeldFruit()
	end
	return not isHoldingFruit()
end

local function isAxeEquipped()
	local char = getCharacter()
	if not char then return false end
	for _, item in ipairs(char:GetChildren()) do
		if isAxeTool(item) then
			return true
		end
	end
	return false
end

local function findAxeInBackpack()
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack then return nil end
	local exact = backpack:FindFirstChild("Axe")
	if isAxeTool(exact) then return exact end
	for _, item in ipairs(backpack:GetChildren()) do
		if isAxeTool(item) then
			return item
		end
	end
	return nil
end

local function ensureAxeEquipped()
	if not isAnyFarmEnabled() then return false end

	strictlyUnholdFruitBeforeAxe()

	if isAxeEquipped() and not isHoldingFruit() then
		return true
	end

	local humanoid = getHumanoid()
	local axeTool = findAxeInBackpack()
	if humanoid and axeTool then
		pcall(function()
			humanoid:EquipTool(axeTool)
		end)
		task.wait(0.02)
		if isHoldingFruit() then
			unequipHeldFruit()
		end
	end

	return isAxeEquipped() and not isHoldingFruit()
end

-- Streamlined Teleportation
local function reliableTeleport(cf, yOffset)
	local char = getCharacter()
	local root = getRootPart()
	local hum = getHumanoid()
	if not char or not root or not cf then return false end

	local offsetY = (type(yOffset) == "number") and yOffset or 3.5
	local _, yaw, _ = cf:ToOrientation()
	local destination = CFrame.new(cf.Position + Vector3.new(0, offsetY, 0)) * CFrame.Angles(0, yaw, 0)

	requestStreamPosition(destination.Position)

	pcall(function()
		if hum and hum.SeatPart then
			hum.Sit = false
		end
		if hum then
			hum.PlatformStand = false
		end
		char:PivotTo(destination)
		root.CFrame = destination
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	task.wait(0.025)

	root = getRootPart()
	if root and (root.Position - destination.Position).Magnitude <= 18 then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
		return true
	end

	char = getCharacter()
	root = getRootPart()
	if char and root then
		pcall(function()
			char:PivotTo(destination)
			root.CFrame = destination
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
		task.wait(0.025)
	end

	root = getRootPart()
	return root ~= nil and (root.Position - destination.Position).Magnitude <= 24
end

local function getSafeZoneCFrame()
	local root = getRootPart()
	if root then
		local pos = root.Position
		local _, yaw, _ = root.CFrame:ToOrientation()
		return CFrame.new(pos.X, math.max(pos.Y, 3.5), SAFE_ZONE_Z) * CFrame.Angles(0, yaw, 0)
	end
	if State.SafeCFrame then
		return State.SafeCFrame
	end
	return CFrame.new(0, 4, SAFE_ZONE_Z)
end

local function isInSafeZone(root)
	root = root or getRootPart()
	if not root then return false end
	return math.abs(root.Position.Z - SAFE_ZONE_Z) <= 15
end

local function returnToSafeZone(unequipAfterArrival)
	local safeCF = getSafeZoneCFrame()
	if safeCF then
		State.StatusText = string.format("Banking Fruit -> Safe Zone (Z=%d)...", SAFE_ZONE_Z)
		reliableTeleport(safeCF, 3.5)
		task.wait(0.08)
		if unequipAfterArrival then
			unequipHeldFruit()
		end
	end
end

local function captureLastPositionIfNeeded()
	if not State.ReturnToLastPosition then return end
	local root = getRootPart()
	if not root then return end
	if isInSafeZone(root) then return end
	State.LastPositionCFrame = root.CFrame
end

local function returnToLastPosition()
	if not State.ReturnToLastPosition or not State.LastPositionCFrame then
		return false
	end
	State.StatusText = "Returning to Last Position..."
	reliableTeleport(State.LastPositionCFrame, 3.5)
	task.wait(0.06)
	return true
end

local function findTrainingAreaCFrame()
	local plotsFolder = Workspace:FindFirstChild("Plots")
	local plotId = LocalPlayer:GetAttribute("PlotId")

	if plotsFolder then
		local orderedPlots = {}
		if plotId ~= nil then
			local preferred = plotsFolder:FindFirstChild("Plot" .. tostring(plotId))
			if preferred then
				table.insert(orderedPlots, preferred)
			end
		end
		for _, p in ipairs(plotsFolder:GetChildren()) do
			if not table.find(orderedPlots, p) then
				table.insert(orderedPlots, p)
			end
		end

		for _, plot in ipairs(orderedPlots) do
			local baseFolder = plot:FindFirstChild("Base")
			local training = baseFolder and baseFolder:FindFirstChild("Training")
			if training then
				local okPivot, pivotCF = pcall(function() return training:GetPivot() end)
				if okPivot and pivotCF then
					return pivotCF * CFrame.new(0, 0, 5)
				end
				local part = training:FindFirstChildWhichIsA("BasePart", true)
				if part then
					return part.CFrame * CFrame.new(0, 0, 5)
				end
			end
		end
	end

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc.Name:lower():find("train") then
			if desc:IsA("Model") then
				local ok, cf = pcall(function() return desc:GetPivot() end)
				if ok and cf then return cf * CFrame.new(0, 0, 4) end
			elseif desc:IsA("BasePart") then
				return desc.CFrame * CFrame.new(0, 0, 4)
			end
		end
	end

	return nil
end

local function performAutoTrainStep()
	strictlyUnholdFruitBeforeAxe()

	local trainCF = findTrainingAreaCFrame()
	local root = getRootPart()
	if trainCF and root and (root.Position - trainCF.Position).Magnitude > 14 then
		State.StatusText = "Teleporting to Training Area..."
		reliableTeleport(trainCF, 3.5)
	else
		State.StatusText = "Auto Training..."
	end

	local trainRemote = getTrainHitRemote()
	if trainRemote and trainRemote:IsA("RemoteEvent") then
		pcall(function()
			trainRemote:FireServer()
		end)
	end
end

-- Zone & Mutation Filtering Helpers
local function isZoneWhitelisted(cfg, zoneNum)
	local selList = cfg and cfg.SelectedZones
	if type(selList) ~= "table" or #selList == 0 then
		return false
	end
	for _, entry in ipairs(selList) do
		if entry == "All Zones" then
			return true
		end
		local numStr = tostring(entry):match("^Zone%s+(%d+)")
		if numStr and tonumber(numStr) == zoneNum then
			return true
		end
	end
	return false
end

local function getGiantPercentValue(inst)
	if not inst then return nil end

	local attrCandidates = {
		"GiantPercent",
		"GiantPct",
		"GiantScale",
		"GiantBonus",
		"GiantMultiplier",
		"GiantMult",
		"SizePercent",
		"Giant",
	}

	for _, key in ipairs(attrCandidates) do
		local val = inst:GetAttribute(key)
		if type(val) == "number" then
			if key == "Giant" and val <= 1 then
				return nil
			end
			if val > 25 then
				return val
			elseif val >= 1 and val <= 25 and (key:lower():find("mult") or key:lower():find("scale")) then
				return val * 100
			elseif val > 1 then
				return val
			end
		elseif type(val) == "string" then
			local num = tonumber(val:match("([%d%.]+)"))
			if num then
				return num > 25 and num or (num * 100)
			end
		end
	end

	return nil
end

local function passesGiantThreshold(cfg, inst, mutName)
	if mutName ~= "Giant" then
		return true
	end
	local minReq = cfg and tonumber(cfg.MinGiantPercent) or 0
	if minReq <= 0 then
		return true
	end
	local pct = getGiantPercentValue(inst)
	if pct == nil then
		return true
	end
	return pct >= minReq
end

local function extractMutationFromInstance(inst)
	if not inst then return "Normal" end
	local mut = inst:GetAttribute("Mutation")
	if type(mut) == "string" and mut ~= "" and mut ~= "Normal" then
		return mut
	end
	local giant = inst:GetAttribute("Giant")
	if giant == true or (type(giant) == "number" and giant > 0) then
		return "Giant"
	end
	if tostring(inst.Name):lower():find("giant") then
		return "Giant"
	end
	for _, m in ipairs(MUTATIONS) do
		if tostring(inst.Name):lower():find(m:lower(), 1, true) then
			return m
		end
	end
	return "Normal"
end

-- Strict Mutation Checker:
-- allowEmptySelection = true ONLY for Trees in "Selected Mutations" mode when no mutation is picked yet
-- allowEmptySelection = false for Fruits & Banking so non-whitelisted mutations are NEVER collected/banked
local function isMutationAllowedByConfig(cfg, mutName, inst, allowEmptySelection)
	if not cfg then return false end
	local mode = cfg.MutationMode or "Any Tree"
	local selectedMuts = (type(cfg.SelectedMutations) == "table") and cfg.SelectedMutations or {}

	if mode == "Any Tree" then
		return passesGiantThreshold(cfg, inst, mutName)
	elseif mode == "Mutated Only" then
		return (mutName ~= "Normal") and passesGiantThreshold(cfg, inst, mutName)
	elseif mode == "Selected Mutations" then
		if #selectedMuts == 0 then
			return allowEmptySelection and passesGiantThreshold(cfg, inst, mutName) or false
		end
		for _, wanted in ipairs(selectedMuts) do
			if mutName == wanted then
				return passesGiantThreshold(cfg, inst, mutName)
			end
		end
		return false
	end

	return false
end

local function isTreeChopable(treeModel)
	if not treeModel or not treeModel.Parent then return false end
	local stateAttr = treeModel:GetAttribute("State")
	if type(stateAttr) == "string" then
		local lowerState = stateAttr:lower()
		if lowerState == "chopped" or lowerState == "grown" or lowerState == "broken" or lowerState == "cut" or lowerState == "fallen" then
			return false
		end
	end
	local health = treeModel:GetAttribute("Health")
	if type(health) == "number" and health <= 0 then
		return false
	end
	return true
end

local function getTreePivotCFrame(treeModel)
	if not treeModel then return nil end
	if treeModel:IsA("Model") then
		local ok, cf = pcall(function()
			return treeModel:GetPivot()
		end)
		if ok and cf then return cf end
	elseif treeModel:IsA("BasePart") then
		return treeModel.CFrame
	end
	local hitbox = treeModel:FindFirstChild("Hitbox") or treeModel:FindFirstChildWhichIsA("BasePart", true)
	return hitbox and hitbox.CFrame or nil
end

local function scanZoneForTree(zNum, root, predicateFn)
	local zoneFolder = getTreeZonesFolder()
	zoneFolder = zoneFolder and zoneFolder:FindFirstChild("Zone" .. tostring(zNum)) or nil
	local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees") or nil

	if not treesFolder then
		local fallbackPos = getZoneFallbackPosition(zNum)
		if fallbackPos then
			requestStreamPosition(fallbackPos)
			task.wait(0.03)
			zoneFolder = getTreeZonesFolder()
			zoneFolder = zoneFolder and zoneFolder:FindFirstChild("Zone" .. tostring(zNum)) or nil
			treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees") or nil
		end
	end

	if not treesFolder then
		return nil, math.huge, "Normal"
	end

	local bestTree, bestDist, bestMut = nil, math.huge, "Normal"
	for _, treeModel in ipairs(treesFolder:GetChildren()) do
		if (treeModel:IsA("Model") or treeModel:IsA("BasePart")) and isTreeChopable(treeModel) then
			local attrZone = treeModel:GetAttribute("Zone")
			local effectiveZone = (type(attrZone) == "number") and attrZone or zNum
			if effectiveZone == zNum then
				local mutName = extractMutationFromInstance(treeModel)
				if predicateFn(treeModel, mutName, zNum) then
					local tCF = getTreePivotCFrame(treeModel)
					local dist = (root and tCF) and (root.Position - tCF.Position).Magnitude or (zNum * 50)
					if dist < bestDist then
						bestDist = dist
						bestTree = treeModel
						bestMut = mutName
					end
				end
			end
		end
	end

	return bestTree, bestDist, bestMut
end

local function findNextTreeForConfig(cfg)
	if not cfg then return nil, nil, nil end
	local treeZones = getTreeZonesFolder()
	if not treeZones then return nil, nil, nil end

	local root = getRootPart()
	local bestTree, bestScore, bestMut, bestZone = nil, math.huge, "Normal", nil

	for zNum = 1, 17 do
		if isZoneWhitelisted(cfg, zNum) then
			local treeModel, dist, mutName = scanZoneForTree(zNum, root, function(tModel, mName)
				return isMutationAllowedByConfig(cfg, mName, tModel, true)
			end)
			if treeModel then
				local score = (dist < math.huge) and dist or (zNum * 100)
				if score < bestScore then
					bestScore = score
					bestTree = treeModel
					bestMut = mutName
					bestZone = zNum
				end
			end
		end
	end

	return bestTree, bestMut, bestZone
end

local function findNextChocolateTree()
	local treeZones = getTreeZonesFolder()
	if not treeZones then return nil, nil, nil end

	local root = getRootPart()
	local bestTree, bestScore, bestZone = nil, math.huge, nil

	for zNum = 1, 17 do
		local treeModel, dist, mutName = scanZoneForTree(zNum, root, function(_, mName)
			return mName == "Chocolate"
		end)
		if treeModel then
			local score = (dist < math.huge) and dist or (zNum * 100)
			if score < bestScore then
				bestScore = score
				bestTree = treeModel
				bestZone = zNum
			end
		end
	end

	return bestTree, "Chocolate", bestZone
end

-- Fruit Pickup & Strict Whitelist Helpers
local function findFruitPrompt(fruitInst)
	for _, desc in ipairs(fruitInst:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			return desc
		end
	end
	return nil
end

local function getFruitPosition(fruitInst, prompt)
	if prompt and prompt.Parent then
		if prompt.Parent:IsA("BasePart") then
			return prompt.Parent.CFrame
		elseif prompt.Parent:IsA("Attachment") then
			return prompt.Parent.WorldCFrame
		end
	end
	if fruitInst:IsA("Model") then
		local ok, cf = pcall(function() return fruitInst:GetPivot() end)
		if ok and cf then return cf end
	elseif fruitInst:IsA("BasePart") then
		return fruitInst.CFrame
	end
	local part = fruitInst:FindFirstChildWhichIsA("BasePart", true)
	return part and part.CFrame or nil
end

local function triggerPromptSafe(prompt)
	if not prompt or not prompt.Parent then return false end
	pcall(function()
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 30)
	end)
	if type(fireproximityprompt) == "function" then
		local ok = pcall(fireproximityprompt, prompt)
		if ok then return true end
	end
	return false
end

local function isGiantFruitItem(fruitItem)
	if not fruitItem then return false end
	local mutAttr = fruitItem:GetAttribute("Mutation")
	if type(mutAttr) == "string" and mutAttr:lower():find("giant") then
		return true
	end
	local giantAttr = fruitItem:GetAttribute("Giant")
	if giantAttr == true or (type(giantAttr) == "number" and giantAttr > 0) then
		return true
	end
	if tostring(fruitItem.Name):lower():find("giant") then
		return true
	end
	return false
end

-- Strict Fruit Whitelisting for a SPECIFIC config:
-- Never collects Giant fruits from ground; never allows empty SelectedMutations;
-- requires explicit mutation match for that exact config.
local function isFruitAllowedForConfig(cfg, fruitItem)
	if not cfg or not fruitItem or isGiantFruitItem(fruitItem) then
		return false
	end

	local fruitMut = extractMutationFromInstance(fruitItem)
	if fruitMut == "Giant" then
		return false
	end

	return isMutationAllowedByConfig(cfg, fruitMut, fruitItem, false)
end

local function isFruitAllowedInAnyActiveConfig(fruitItem)
	if not fruitItem then return false end
	if State.Config1Enabled and isFruitAllowedForConfig(State.Config1, fruitItem) then
		return true
	end
	if State.Config2Enabled and isFruitAllowedForConfig(State.Config2, fruitItem) then
		return true
	end
	return false
end

local function findPriorityFruitForConfig(cfg)
	if not cfg then return nil, nil end
	local gf = getGroundFruitsFolder()
	if not gf then return nil, nil end

	local root = getRootPart()
	local bestFruit, bestDist, bestPrompt = nil, math.huge, nil

	for _, fruitItem in ipairs(gf:GetChildren()) do
		if fruitItem and fruitItem.Parent and isFruitAllowedForConfig(cfg, fruitItem) then
			local prompt = findFruitPrompt(fruitItem)
			local fCF = getFruitPosition(fruitItem, prompt)
			if fCF then
				local dist = root and (root.Position - fCF.Position).Magnitude or 0
				if dist < bestDist then
					bestDist = dist
					bestFruit = fruitItem
					bestPrompt = prompt
				end
			end
		end
	end

	return bestFruit, bestPrompt
end

-- Immediately unequip any held fruit that is NOT whitelisted in an active config.
-- Only bank to Safe Zone if held fruit IS explicitly allowed in an active config.
local function enforceHeldFruitWhitelist()
	local held = getHeldFruitTool()
	if not held then return false end

	if isAnyFarmEnabled() and isFruitAllowedInAnyActiveConfig(held) then
		if State.ReturnToSafeAfterFruit then
			captureLastPositionIfNeeded()
			returnToSafeZone(true)
			return true
		end
	else
		unequipHeldFruit()
	end
	return false
end

local function collectOneFruitForConfig(cfg, configName)
	if not cfg then return false end

	if enforceHeldFruitWhitelist() then
		return true
	end

	local fruitItem, prompt = findPriorityFruitForConfig(cfg)
	if not fruitItem then
		return false
	end

	local gf = getGroundFruitsFolder()
	local fCF = getFruitPosition(fruitItem, prompt)
	if not fCF then return false end

	captureLastPositionIfNeeded()

	local mutName = extractMutationFromInstance(fruitItem)
	State.DetectedText = string.format("[%s] Fruit: %s [%s]", configName, fruitItem.Name, mutName)
	State.StatusText = string.format("[%s] Banking Whitelisted Fruit: %s", configName, fruitItem.Name)
	State.LastHeartbeatClock = os.clock()
	reliableTeleport(fCF, 3.5)

	local deadline = os.clock() + 1.4
	while fruitItem.Parent and (not gf or fruitItem.Parent == gf) and not isHoldingFruit() and os.clock() < deadline and isAnyFarmEnabled() do
		State.LastHeartbeatClock = os.clock()
		reliableTeleport(fCF, 3.5)
		if not prompt or not prompt.Parent then
			prompt = findFruitPrompt(fruitItem)
		end
		if prompt then
			triggerPromptSafe(prompt)
		end
		task.wait(0.05)
	end

	local removedFromGround = (fruitItem.Parent == nil) or (gf and fruitItem.Parent ~= gf)
	local held = getHeldFruitTool()

	if held and not isFruitAllowedForConfig(cfg, held) and not isFruitAllowedInAnyActiveConfig(held) then
		unequipHeldFruit()
		return false
	end

	if removedFromGround or held ~= nil then
		State.FruitsCollectedSession += 1
		if State.ReturnToSafeAfterFruit then
			returnToSafeZone(true)
		elseif State.ReturnToLastPosition then
			returnToLastPosition()
		end
		return true
	end

	return false
end

-- Chop a single tree until broken/chopped (up to 25s for tough Zone 15+ trees).
-- allowFruitPickup = true ONLY for Config 1 / Config 2; FALSE for Chocolate trees so Chocolate fruits aren't banked unless whitelisted.
local function chopSingleTreeForConfig(cfg, configName, treeModel, mutName, zoneNum, allowFruitPickup)
	local chopRemote = getTreeChopRemote()
	local hitRemote = getTreeHitRemote()
	if not chopRemote then
		State.StatusText = "TreeChop remote missing"
		task.wait(0.25)
		return false
	end

	captureLastPositionIfNeeded()
	strictlyUnholdFruitBeforeAxe()
	ensureAxeEquipped()

	local tCF = getTreePivotCFrame(treeModel)
	if not tCF then
		local fbPos = getZoneFallbackPosition(zoneNum or 1)
		if fbPos then
			tCF = CFrame.new(fbPos)
		end
	end

	if tCF then
		State.StatusText = string.format("[%s] Teleporting to Z%d %s...", configName, zoneNum or 0, treeModel.Name)
		State.LastHeartbeatClock = os.clock()
		reliableTeleport(tCF * CFrame.new(0, 0, 4.5), 3.5)
	end

	local startTime = os.clock()

	while isAnyFarmEnabled() and isTreeChopable(treeModel) and (os.clock() - startTime) < MAX_TREE_CHOP_SECONDS do
		State.LastHeartbeatClock = os.clock()
		strictlyUnholdFruitBeforeAxe()
		ensureAxeEquipped()

		local currentCF = getTreePivotCFrame(treeModel)
		if currentCF then
			local root = getRootPart()
			if root and (root.Position - currentCF.Position).Magnitude > 14 then
				reliableTeleport(currentCF * CFrame.new(0, 0, 4.5), 3.5)
			else
				requestStreamPosition(currentCF.Position)
			end
		end

		State.DetectedText = string.format("[%s] Z%d %s [%s]", configName, zoneNum or 0, treeModel.Name, mutName)
		State.StatusText = string.format("[%s] Chopping Z%d %s [%s] (%.1fs)",
			configName, zoneNum or 0, treeModel.Name, mutName, os.clock() - startTime)

		pcall(function()
			chopRemote:FireServer(treeModel)
			if hitRemote then
				hitRemote:FireServer(treeModel)
			end
		end)

		task.wait(FIXED_HIT_DELAY)
	end

	if mutName == "Chocolate" then
		State.ChocolateTreesChopped += 1
	end

	strictlyUnholdFruitBeforeAxe()

	if allowFruitPickup and cfg then
		local collectedAfterChop = collectOneFruitForConfig(cfg, configName)
		if not collectedAfterChop and State.ReturnToLastPosition then
			returnToLastPosition()
		end
	elseif State.ReturnToLastPosition then
		returnToLastPosition()
	end

	return true
end

-- Player Tab Helpers
local ESPFolder = Instance.new("Folder")
ESPFolder.Name = "CTGE_PlayerESP"
pcall(function()
	ESPFolder.Parent = CoreGui
end)
if not ESPFolder.Parent then
	ESPFolder.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function clearESP()
	for _, child in ipairs(ESPFolder:GetChildren()) do
		pcall(function()
			child:Destroy()
		end)
	end
end

local function attachESPToPlayer(plr)
	if not State.PlayerESPEnabled or plr == LocalPlayer or not plr.Character then return end
	local root = plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	pcall(function()
		local oldH = ESPFolder:FindFirstChild(plr.Name .. "_Highlight")
		if oldH then oldH:Destroy() end
		local oldT = ESPFolder:FindFirstChild(plr.Name .. "_Tag")
		if oldT then oldT:Destroy() end
	end)

	local highlight = Instance.new("Highlight")
	highlight.Name = plr.Name .. "_Highlight"
	highlight.Adornee = plr.Character
	highlight.FillColor = Color3.fromRGB(56, 189, 248)
	highlight.OutlineColor = Color3.fromRGB(248, 250, 252)
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.Parent = ESPFolder

	local billboard = Instance.new("BillboardGui")
	billboard.Name = plr.Name .. "_Tag"
	billboard.Adornee = root
	billboard.Size = UDim2.new(0, 150, 0, 26)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = ESPFolder

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(248, 250, 252)
	label.TextStrokeTransparency = 0.35
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.Text = plr.DisplayName
	label.Parent = billboard
end

local function applyPlayerESPOnce()
	clearESP()
	if not State.PlayerESPEnabled then return end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			attachESPToPlayer(plr)
		end
	end
end

local function applyInstantPromptToInstance(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") then return end
	if SavedPromptDurations[prompt] == nil then
		SavedPromptDurations[prompt] = prompt.HoldDuration
	end
	pcall(function()
		prompt.HoldDuration = 0
	end)
end

local function applyInstantPromptsOnce()
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			applyInstantPromptToInstance(desc)
		end
	end
end

local function restorePromptDurations()
	for prompt, origDuration in pairs(SavedPromptDurations) do
		if prompt and prompt.Parent then
			pcall(function()
				prompt.HoldDuration = origDuration
			end)
		end
	end
end

local function restoreCharacterCollision()
	local char = getCharacter()
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			pcall(function()
				part.CanCollide = true
			end)
		end
	end
end

local function respawnCharacter()
	local char = getCharacter()
	if char then
		pcall(function()
			char:BreakJoints()
		end)
	end
end

local function registerControl(defaultValue, element, setterFn)
	table.insert(UIControls, {
		Default = defaultValue,
		Element = element,
		Set = setterFn,
	})
end

-- Strict Detection Snapshot (Only Whitelisted Targets)
local function refreshDetectedSnapshot()
	if not isAnyFarmEnabled() then
		State.DetectedText = "None"
		return
	end

	if State.Config1Enabled then
		local f1 = findPriorityFruitForConfig(State.Config1)
		if f1 then
			State.DetectedText = string.format("[Config 1] Fruit: %s [%s]", f1.Name, extractMutationFromInstance(f1))
			return
		end
		local t1, m1, z1 = findNextTreeForConfig(State.Config1)
		if t1 then
			State.DetectedText = string.format("[Config 1] Z%d %s [%s]", z1 or 0, t1.Name, m1)
			return
		end
	end

	if State.Config2Enabled then
		local f2 = findPriorityFruitForConfig(State.Config2)
		if f2 then
			State.DetectedText = string.format("[Config 2] Fruit: %s [%s]", f2.Name, extractMutationFromInstance(f2))
			return
		end
		local t2, m2, z2 = findNextTreeForConfig(State.Config2)
		if t2 then
			State.DetectedText = string.format("[Config 2] Z%d %s [%s]", z2 or 0, t2.Name, m2)
			return
		end
	end

	if State.AutoChopChocolate then
		local ct, cm, cz = findNextChocolateTree()
		if ct then
			State.DetectedText = string.format("[Chocolate] Z%d %s [%s]", cz or 0, ct.Name, cm)
			return
		end
	end

	State.DetectedText = "None"
end

-- Auto Farm Tab UI (Updated Every 0.1s)
local StatusParagraph = FarmTab:CreateParagraph({
	Title = "Farm Status",
	Content = "Detected: None | Status: Idle | Tool: Not Equipped | Fruits: 0 | Choc Trees: 0"
})

task.spawn(function()
	while task.wait(0.1) do
		pcall(function()
			refreshDetectedSnapshot()
			local equippedStr = isAxeEquipped() and "Equipped" or (isHoldingFruit() and "Holding Fruit" or "Not Equipped")
			StatusParagraph:Set({
				Title = "Farm Status",
				Content = string.format("Detected: %s | Status: %s | Tool: %s | Fruits: %d | Choc Trees: %d",
					State.DetectedText, State.StatusText, equippedStr, State.FruitsCollectedSession, State.ChocolateTreesChopped)
			})
		end)
	end
end)

isHydratingUI = true

local Config1FarmToggle = FarmTab:CreateToggle({
	Name = "Auto Chop & Collect Fruits (Config 1)",
	CurrentValue = State.Config1Enabled,
	Flag = "Config1FarmToggle",
	Callback = function(Value)
		State.Config1Enabled = Value
		if Value then
			if not enforceHeldFruitWhitelist() then
				captureLastPositionIfNeeded()
				ensureAxeEquipped()
			end
		elseif not isAnyFarmEnabled() then
			State.StatusText = "Stopped"
			State.DetectedText = "None"
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.Config1Enabled, Config1FarmToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local Config2FarmToggle = FarmTab:CreateToggle({
	Name = "Auto Chop & Collect Fruits (Config 2)",
	CurrentValue = State.Config2Enabled,
	Flag = "Config2FarmToggle",
	Callback = function(Value)
		State.Config2Enabled = Value
		if Value then
			if not enforceHeldFruitWhitelist() then
				captureLastPositionIfNeeded()
				ensureAxeEquipped()
			end
		elseif not isAnyFarmEnabled() then
			State.StatusText = "Stopped"
			State.DetectedText = "None"
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.Config2Enabled, Config2FarmToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local ChocolateToggle = FarmTab:CreateToggle({
	Name = "Auto Chop Chocolate Trees (Christmas Event)",
	CurrentValue = State.AutoChopChocolate,
	Flag = "AutoChopChocolateToggle",
	Callback = function(Value)
		State.AutoChopChocolate = Value
		if not Value and not isAnyFarmEnabled() then
			State.StatusText = "Stopped"
			State.DetectedText = "None"
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.AutoChopChocolate, ChocolateToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local AutoTrainToggle = FarmTab:CreateToggle({
	Name = "Auto Train (3s Idle)",
	CurrentValue = State.AutoTrainEnabled,
	Flag = "AutoTrainToggle",
	Callback = function(Value)
		State.AutoTrainEnabled = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.AutoTrainEnabled, AutoTrainToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

-- Helper to build identical Config 1 & Config 2 tabs
local function buildConfigTab(tab, cfgState, cfgDefaults, prefix)
	local zoneDropdown = tab:CreateDropdown({
		Name = "Whitelist Zones",
		Options = ZONE_OPTIONS,
		CurrentOption = cfgState.SelectedZones,
		MultipleOptions = true,
		Flag = prefix .. "_WhitelistZones",
		Callback = function(Options)
			cfgState.SelectedZones = type(Options) == "table" and Options or {"All Zones"}
			saveStateToDisk()
		end,
	})
	registerControl(cloneStringArray(cfgDefaults.SelectedZones), zoneDropdown, function(self, v)
		if self.Element and self.Element.Set then self.Element:Set(v) end
	end)

	local filterModeDropdown = tab:CreateDropdown({
		Name = "Filter Mode",
		Options = {"Any Tree", "Mutated Only", "Selected Mutations"},
		CurrentOption = {cfgState.MutationMode},
		MultipleOptions = false,
		Flag = prefix .. "_FilterMode",
		Callback = function(Option)
			cfgState.MutationMode = type(Option) == "table" and Option[1] or Option
			saveStateToDisk()
		end,
	})
	registerControl({cfgDefaults.MutationMode}, filterModeDropdown, function(self, v)
		if self.Element and self.Element.Set then self.Element:Set(v) end
	end)

	local mutDropdown = tab:CreateDropdown({
		Name = "Whitelist Mutations",
		Options = MUTATIONS,
		CurrentOption = cfgState.SelectedMutations,
		MultipleOptions = true,
		Flag = prefix .. "_WhitelistMutations",
		Callback = function(Options)
			cfgState.SelectedMutations = type(Options) == "table" and Options or {}
			saveStateToDisk()
		end,
	})
	registerControl(cloneStringArray(cfgDefaults.SelectedMutations), mutDropdown, function(self, v)
		if self.Element and self.Element.Set then self.Element:Set(v) end
	end)

	local giantInput = tab:CreateInput({
		Name = "Min Giant % Threshold (0 - 1000)",
		CurrentValue = tostring(cfgState.MinGiantPercent),
		PlaceholderText = "e.g. 600 for 600%+ Giant",
		RemoveTextAfterFocusLost = false,
		Flag = prefix .. "_MinGiantPercent",
		Callback = function(Text)
			local cleaned = tostring(Text):gsub("%%", ""):gsub("%+", "")
			local num = tonumber(cleaned)
			if num then
				cfgState.MinGiantPercent = math.clamp(num, 0, 1000)
				saveStateToDisk()
			end
		end,
	})
	registerControl(tostring(cfgDefaults.MinGiantPercent), giantInput, function(self, v)
		if self.Element and self.Element.Set then self.Element:Set(v) end
	end)
end

buildConfigTab(Config1Tab, State.Config1, Defaults.Config1, "Config1")
buildConfigTab(Config2Tab, State.Config2, Defaults.Config2, "Config2")

-- Player Tab UI (All Features Off by Default)
PlayerTab:CreateSection("Movement & Physics")

local WalkSpeedToggle = PlayerTab:CreateToggle({
	Name = "WalkSpeed",
	CurrentValue = State.WalkSpeedEnabled,
	Flag = "WalkSpeedToggle",
	Callback = function(Value)
		State.WalkSpeedEnabled = Value
		if not Value then
			local hum = getHumanoid()
			if hum then
				pcall(function()
					hum.WalkSpeed = OriginalWorldValues.WalkSpeed
				end)
			end
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.WalkSpeedEnabled, WalkSpeedToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local WalkSpeedSlider = PlayerTab:CreateSlider({
	Name = "WalkSpeed Value",
	Range = {16, 250},
	Increment = 1,
	Suffix = " SPS",
	CurrentValue = State.WalkSpeed,
	Flag = "WalkSpeedSlider",
	Callback = function(Value)
		State.WalkSpeed = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.WalkSpeed, WalkSpeedSlider, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local JumpPowerToggle = PlayerTab:CreateToggle({
	Name = "JumpPower",
	CurrentValue = State.JumpPowerEnabled,
	Flag = "JumpPowerToggle",
	Callback = function(Value)
		State.JumpPowerEnabled = Value
		if not Value then
			local hum = getHumanoid()
			if hum then
				pcall(function()
					hum.UseJumpPower = true
					hum.JumpPower = OriginalWorldValues.JumpPower
				end)
			end
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.JumpPowerEnabled, JumpPowerToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local JumpPowerSlider = PlayerTab:CreateSlider({
	Name = "JumpPower Value",
	Range = {50, 350},
	Increment = 1,
	Suffix = " JP",
	CurrentValue = State.JumpPower,
	Flag = "JumpPowerSlider",
	Callback = function(Value)
		State.JumpPower = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.JumpPower, JumpPowerSlider, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local InfJumpToggle = PlayerTab:CreateToggle({
	Name = "Infinite Jump",
	CurrentValue = State.InfJumpEnabled,
	Flag = "InfJumpToggle",
	Callback = function(Value)
		State.InfJumpEnabled = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.InfJumpEnabled, InfJumpToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local NoClipToggle = PlayerTab:CreateToggle({
	Name = "NoClip",
	CurrentValue = State.NoClipEnabled,
	Flag = "NoClipToggle",
	Callback = function(Value)
		State.NoClipEnabled = Value
		if not Value then
			restoreCharacterCollision()
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.NoClipEnabled, NoClipToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

PlayerTab:CreateSection("Camera, Prompts & Protection")

local MaxZoomToggle = PlayerTab:CreateToggle({
	Name = "MaxZoom",
	CurrentValue = State.MaxZoomEnabled,
	Flag = "MaxZoomToggle",
	Callback = function(Value)
		State.MaxZoomEnabled = Value
		if not Value then
			pcall(function()
				LocalPlayer.CameraMaxZoomDistance = OriginalWorldValues.MaxZoom
			end)
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.MaxZoomEnabled, MaxZoomToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local MaxZoomSlider = PlayerTab:CreateSlider({
	Name = "MaxZoom Distance",
	Range = {10, 5000},
	Increment = 10,
	Suffix = " Studs",
	CurrentValue = State.MaxZoom,
	Flag = "MaxZoomSlider",
	Callback = function(Value)
		State.MaxZoom = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.MaxZoom, MaxZoomSlider, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local InstantPromptToggle = PlayerTab:CreateToggle({
	Name = "Instant ProximityPrompt",
	CurrentValue = State.InstantPromptEnabled,
	Flag = "InstantPromptToggle",
	Callback = function(Value)
		State.InstantPromptEnabled = Value
		if Value then
			applyInstantPromptsOnce()
		else
			restorePromptDurations()
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.InstantPromptEnabled, InstantPromptToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local AntiAFKToggle = PlayerTab:CreateToggle({
	Name = "Anti-AFK",
	CurrentValue = State.AntiAFKEnabled,
	Flag = "AntiAFKToggle",
	Callback = function(Value)
		State.AntiAFKEnabled = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.AntiAFKEnabled, AntiAFKToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

PlayerTab:CreateSection("Visuals & Actions")

local PlayerESPToggle = PlayerTab:CreateToggle({
	Name = "Player ESP",
	CurrentValue = State.PlayerESPEnabled,
	Flag = "PlayerESPToggle",
	Callback = function(Value)
		State.PlayerESPEnabled = Value
		applyPlayerESPOnce()
		saveStateToDisk()
	end,
})
registerControl(Defaults.PlayerESPEnabled, PlayerESPToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

PlayerTab:CreateButton({
	Name = "Respawn Character",
	Callback = function()
		respawnCharacter()
		Rayfield:Notify({
			Title = "Respawn Triggered",
			Content = "Respawning your character.",
			Duration = 2.5
		})
	end,
})

local function restoreEntireScriptDefaults()
	isHydratingUI = true

	State.Config1Enabled = Defaults.Config1Enabled
	State.Config2Enabled = Defaults.Config2Enabled
	State.Config1 = createDefaultProfile()
	State.Config2 = createDefaultProfile()
	State.AutoChopChocolate = Defaults.AutoChopChocolate
	State.AutoTrainEnabled = Defaults.AutoTrainEnabled
	State.ReturnToSafeAfterFruit = true
	State.ReturnToLastPosition = true
	State.LastPositionCFrame = nil
	State.StatusText = "Idle"
	State.DetectedText = "None"

	State.WalkSpeedEnabled = Defaults.WalkSpeedEnabled
	State.WalkSpeed = Defaults.WalkSpeed
	State.JumpPowerEnabled = Defaults.JumpPowerEnabled
	State.JumpPower = Defaults.JumpPower
	State.InfJumpEnabled = Defaults.InfJumpEnabled
	State.NoClipEnabled = Defaults.NoClipEnabled
	State.MaxZoomEnabled = Defaults.MaxZoomEnabled
	State.MaxZoom = Defaults.MaxZoom
	State.InstantPromptEnabled = Defaults.InstantPromptEnabled
	State.AntiAFKEnabled = Defaults.AntiAFKEnabled
	State.PlayerESPEnabled = Defaults.PlayerESPEnabled

	for _, control in ipairs(UIControls) do
		if control and type(control.Set) == "function" then
			pcall(function()
				control:Set(control.Default)
			end)
		end
	end

	isHydratingUI = false

	clearESP()
	restorePromptDurations()
	restoreCharacterCollision()

	pcall(function()
		LocalPlayer.CameraMaxZoomDistance = OriginalWorldValues.MaxZoom
	end)

	local hum = getHumanoid()
	if hum then
		pcall(function()
			hum.WalkSpeed = OriginalWorldValues.WalkSpeed
			hum.UseJumpPower = true
			hum.JumpPower = OriginalWorldValues.JumpPower
		end)
	end

	saveStateToDisk()
end

PlayerTab:CreateButton({
	Name = "Restore Defaults (Whole Script)",
	Callback = function()
		restoreEntireScriptDefaults()
		Rayfield:Notify({
			Title = "Defaults Restored",
			Content = "Auto Farm, Config 1/2 & Player settings reset to defaults.",
			Duration = 4
		})
	end,
})

isHydratingUI = false
saveStateToDisk()

-- Event-Driven Listeners
UserInputService.JumpRequest:Connect(function()
	if State.InfJumpEnabled then
		local hum = getHumanoid()
		if hum then
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end)
		end
	end
end)

LocalPlayer.Idled:Connect(function()
	if State.AntiAFKEnabled then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end)

ProximityPromptService.PromptShown:Connect(function(prompt)
	if State.InstantPromptEnabled and prompt then
		applyInstantPromptToInstance(prompt)
	end
end)

Workspace.DescendantAdded:Connect(function(desc)
	if State.InstantPromptEnabled and desc:IsA("ProximityPrompt") then
		applyInstantPromptToInstance(desc)
	end
end)

-- Immediately prevent holding/banking non-whitelisted fruit tools when added
LocalPlayer.CharacterAdded:Connect(function(newChar)
	newChar.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and not NON_FRUIT_TOOLS[child.Name] and not isAxeTool(child) then
			if isAnyFarmEnabled() and not isFruitAllowedInAnyActiveConfig(child) then
				task.defer(function()
					unequipOrDropTool(child)
				end)
			end
		end
	end)
end)

if LocalPlayer.Character then
	LocalPlayer.Character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and not NON_FRUIT_TOOLS[child.Name] and not isAxeTool(child) then
			if isAnyFarmEnabled() and not isFruitAllowedInAnyActiveConfig(child) then
				task.defer(function()
					unequipOrDropTool(child)
				end)
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(plr)
	if State.PlayerESPEnabled then
		pcall(function()
			local h = ESPFolder:FindFirstChild(plr.Name .. "_Highlight")
			if h then h:Destroy() end
			local t = ESPFolder:FindFirstChild(plr.Name .. "_Tag")
			if t then t:Destroy() end
		end)
	end
end)

Players.PlayerAdded:Connect(function(plr)
	if State.PlayerESPEnabled then
		plr.CharacterAdded:Connect(function()
			task.wait(0.25)
			if State.PlayerESPEnabled then
				attachESPToPlayer(plr)
			end
		end)
	end
end)

for _, plr in ipairs(Players:GetPlayers()) do
	if plr ~= LocalPlayer then
		plr.CharacterAdded:Connect(function()
			task.wait(0.25)
			if State.PlayerESPEnabled then
				attachESPToPlayer(plr)
			end
		end)
	end
end

-- Continuous Movement & Camera Enforcement
RunService.RenderStepped:Connect(function()
	Camera = Workspace.CurrentCamera
	local char = getCharacter()
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if hum then
		if State.WalkSpeedEnabled and hum.WalkSpeed ~= State.WalkSpeed then
			pcall(function()
				hum.WalkSpeed = State.WalkSpeed
			end)
		end
		if State.JumpPowerEnabled then
			pcall(function()
				hum.UseJumpPower = true
				if hum.JumpPower ~= State.JumpPower then
					hum.JumpPower = State.JumpPower
				end
			end)
		end
	end

	if State.NoClipEnabled and char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				pcall(function()
					part.CanCollide = false
				end)
			end
		end
	end

	if State.MaxZoomEnabled and LocalPlayer.CameraMaxZoomDistance ~= State.MaxZoom then
		pcall(function()
			LocalPlayer.CameraMaxZoomDistance = State.MaxZoom
		end)
	end
end)

-- Strict Per-Config Step Execution:
-- Checks ONLY whitelisted fruits and whitelisted trees for that config.
local function executeStrictConfigPass(cfg, configName)
	if not isAnyFarmEnabled() or not cfg then return false end

	if enforceHeldFruitWhitelist() then
		State.LastHeartbeatClock = os.clock()
		return true
	end

	local fruitItem = findPriorityFruitForConfig(cfg)
	if fruitItem then
		State.LastHeartbeatClock = os.clock()
		local fMut = extractMutationFromInstance(fruitItem)
		State.DetectedText = string.format("[%s] Fruit: %s [%s]", configName, fruitItem.Name, fMut)
		collectOneFruitForConfig(cfg, configName)
		return true
	end

	local treeModel, mutName, zoneNum = findNextTreeForConfig(cfg)
	if treeModel then
		State.LastHeartbeatClock = os.clock()
		State.DetectedText = string.format("[%s] Z%d %s [%s]", configName, zoneNum or 0, treeModel.Name, mutName)
		chopSingleTreeForConfig(cfg, configName, treeModel, mutName, zoneNum, true)
		return true
	end

	return false
end

-- Main Infinite Automation Loop (Until Toggled Off)
task.spawn(function()
	local idleSinceClock = nil

	while true do
		if isAnyFarmEnabled() then
			if enforceHeldFruitWhitelist() then
				idleSinceClock = nil
				State.LastHeartbeatClock = os.clock()
				task.wait(0.02)
				continue
			end

			local didAction = false

			-- Config 1 Whitelisted Fruits & Trees
			if State.Config1Enabled then
				State.ActiveConfigLabel = "Config 1"
				if executeStrictConfigPass(State.Config1, "Config 1") then
					didAction = true
				end
			end

			-- Config 2 Whitelisted Fruits & Trees (e.g., Zone 15 all trees)
			if not didAction and State.Config2Enabled then
				State.ActiveConfigLabel = "Config 2"
				if executeStrictConfigPass(State.Config2, "Config 2") then
					didAction = true
				end
			end

			-- Chocolate Trees (Christmas Event): Chop only; do NOT bank Chocolate fruit unless whitelisted
			if not didAction and State.AutoChopChocolate then
				State.ActiveConfigLabel = "Chocolate"
				local chocTree, chocMut, chocZone = findNextChocolateTree()
				if chocTree then
					didAction = true
					idleSinceClock = nil
					State.LastHeartbeatClock = os.clock()
					State.DetectedText = string.format("[Chocolate] Z%d %s [%s]", chocZone or 0, chocTree.Name, chocMut)
					chopSingleTreeForConfig(nil, "Chocolate", chocTree, chocMut, chocZone, false)
				end
			end

			-- Idle 3s -> Auto Train when no whitelisted targets remain
			refreshDetectedSnapshot()
			if didAction or State.DetectedText ~= "None" then
				idleSinceClock = nil
				State.LastHeartbeatClock = os.clock()
				task.wait(0.02)
			else
				State.ActiveConfigLabel = "None"
				if idleSinceClock == nil then
					idleSinceClock = os.clock()
				end

				local idleElapsed = os.clock() - idleSinceClock
				if State.AutoTrainEnabled and idleElapsed >= IDLE_TRAIN_DELAY then
					performAutoTrainStep()
					State.LastHeartbeatClock = os.clock()
					task.wait(0.08)
				else
					State.StatusText = string.format("Idle (%.1fs / %.1fs) - No whitelisted targets",
						math.min(idleElapsed, IDLE_TRAIN_DELAY), IDLE_TRAIN_DELAY)
					task.wait(0.05)
				end
			end
		else
			idleSinceClock = nil
			State.ActiveConfigLabel = "None"
			State.DetectedText = "None"
			State.StatusText = "Stopped"
			task.wait(0.1)
		end
	end
end)

-- Watchdog: Ensures active farm never stays stalled
task.spawn(function()
	while task.wait(0.25) do
		if isAnyFarmEnabled() then
			if (os.clock() - State.LastHeartbeatClock) > 3.5 then
				State.LastHeartbeatClock = os.clock()
				refreshDetectedSnapshot()
				if State.DetectedText == "None" and State.AutoTrainEnabled then
					performAutoTrainStep()
				elseif State.DetectedText ~= "None" then
					strictlyUnholdFruitBeforeAxe()
					ensureAxeEquipped()
				end
			end
		end
	end
end)

if isAnyFarmEnabled() then
	if not enforceHeldFruitWhitelist() then
		captureLastPositionIfNeeded()
		strictlyUnholdFruitBeforeAxe()
		ensureAxeEquipped()
	end
end
if State.InstantPromptEnabled then
	applyInstantPromptsOnce()
end
if State.PlayerESPEnabled then
	applyPlayerESPOnce()
end

Rayfield:Notify({
	Title = "Chop & Grow | Auto Farm v2.6",
	Content = "Strict whitelists, Chocolate chop-only, 25s Zone 15+ chop budget & infinite loop active.",
	Duration = 4
})
