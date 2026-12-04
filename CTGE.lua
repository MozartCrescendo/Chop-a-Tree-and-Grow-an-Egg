-- Draft 6: Chop a Tree and Grow an Egg (PlaceId: 86473586185495)
-- Updates: Reliable Far-Zone/Safe-Zone Teleports, Safe Return When Holding Fruit, Unequip Held Fruit Before Axe Equip

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local CONFIG_FOLDER = "MozartCrescendo_ChopGrow"
local STATE_FILE = CONFIG_FOLDER .. "/Draft6_State.json"

local Window = Rayfield:CreateWindow({
	Name = "Chop & Grow | Auto Farm (Draft 6)",
	LoadingTitle = "Chop a Tree and Grow an Egg",
	LoadingSubtitle = "Auto Chop, Fruit Collector & Player v0.6",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = CONFIG_FOLDER,
		FileName = "Draft6_Config"
	},
	KeySystem = false
})

local FarmTab = Window:CreateTab("Auto Farm", 4483362458)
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

local OriginalWorldValues = {
	WalkSpeed = 16,
	JumpPower = 50,
	MaxZoom = math.clamp(LocalPlayer.CameraMaxZoomDistance or 128, 10, 5000),
}

local Defaults = {
	-- Auto Farm Defaults
	Enabled = false,
	SelectedZones = {"All Zones"},
	MutationMode = "Any Tree",
	SelectedMutations = {},
	MinGiantPercent = 0,
	AutoChopChocolate = false,
	ReturnToSafeAfterFruit = false,
	ReturnToLastPosition = true,

	-- Player Tab Defaults (All Off by Default)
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
	-- Auto Farm State
	Enabled = Defaults.Enabled,
	SelectedZones = {"All Zones"},
	MutationMode = Defaults.MutationMode,
	SelectedMutations = {},
	MinGiantPercent = Defaults.MinGiantPercent,
	AutoChopChocolate = Defaults.AutoChopChocolate,
	ReturnToSafeAfterFruit = Defaults.ReturnToSafeAfterFruit,
	ReturnToLastPosition = Defaults.ReturnToLastPosition,
	LastPositionCFrame = nil,
	FruitsCollectedSession = 0,
	ChocolateTreesChopped = 0,
	SafeCFrame = nil,
	StatusText = "Idle",

	-- Player State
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

-- Persistence Helpers (Survives Re-Execution)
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
		local ok, cf = pcall(CFrame.new, unpack(tbl))
		if ok then return cf end
	end
	return nil
end

local function saveStateToDisk()
	if isHydratingUI then return end
	if type(writefile) ~= "function" then return end
	ensureFolderExists()

	local payload = {
		Enabled = State.Enabled,
		SelectedZones = State.SelectedZones,
		MutationMode = State.MutationMode,
		SelectedMutations = State.SelectedMutations,
		MinGiantPercent = State.MinGiantPercent,
		AutoChopChocolate = State.AutoChopChocolate,
		ReturnToSafeAfterFruit = State.ReturnToSafeAfterFruit,
		ReturnToLastPosition = State.ReturnToLastPosition,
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

local function loadStateFromDisk()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	local okExists, exists = pcall(isfile, STATE_FILE)
	if not okExists or not exists then return end

	local okRead, raw = pcall(readfile, STATE_FILE)
	if not okRead or type(raw) ~= "string" or raw == "" then return end

	local okDecode, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDecode or type(data) ~= "table" then return end

	if type(data.Enabled) == "boolean" then State.Enabled = data.Enabled end
	if type(data.SelectedZones) == "table" then State.SelectedZones = data.SelectedZones end
	if type(data.MutationMode) == "string" then State.MutationMode = data.MutationMode end
	if type(data.SelectedMutations) == "table" then State.SelectedMutations = data.SelectedMutations end
	if type(data.MinGiantPercent) == "number" then
		State.MinGiantPercent = math.clamp(data.MinGiantPercent, 0, 1000)
	end
	if type(data.AutoChopChocolate) == "boolean" then State.AutoChopChocolate = data.AutoChopChocolate end
	if type(data.ReturnToSafeAfterFruit) == "boolean" then State.ReturnToSafeAfterFruit = data.ReturnToSafeAfterFruit end
	if type(data.ReturnToLastPosition) == "boolean" then State.ReturnToLastPosition = data.ReturnToLastPosition end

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

local function getTreeZonesFolder()
	local lobby = Workspace:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("TreeZones") or nil
end

local function getGroundFruitsFolder()
	return Workspace:FindFirstChild("GroundFruits")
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

local function getHeldFruitTool()
	local char = getCharacter()
	if not char then return nil end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") and not NON_FRUIT_TOOLS[item.Name] then
			return item
		end
	end
	return nil
end

local function isHoldingFruit()
	return getHeldFruitTool() ~= nil
end

local function unequipHeldFruit()
	local char = getCharacter()
	local hum = getHumanoid()
	local backpack = LocalPlayer:FindFirstChild("Backpack")

	local heldFruit = getHeldFruitTool()
	if not heldFruit then
		return true
	end

	pcall(function()
		if hum then
			hum:UnequipTools()
		end
		if heldFruit.Parent == char and backpack then
			heldFruit.Parent = backpack
		end
	end)

	local deadline = os.clock() + 0.5
	while getHeldFruitTool() ~= nil and os.clock() < deadline do
		pcall(function()
			if hum then
				hum:UnequipTools()
			end
			if heldFruit.Parent == char and backpack then
				heldFruit.Parent = backpack
			end
		end)
		task.wait(0.03)
	end

	return getHeldFruitTool() == nil
end

local function isAxeEquipped()
	local char = getCharacter()
	if not char then return false end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") and item.Name == "Axe" then
			return true
		end
	end
	return false
end

local function ensureAxeEquipped()
	if not State.Enabled then return false end
	if isAxeEquipped() then
		return true
	end

	-- Always unequip/unhold any stolen fruit first before equipping the Axe
	if isHoldingFruit() then
		unequipHeldFruit()
	end

	local humanoid = getHumanoid()
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not humanoid or not backpack then return false end

	local axeTool = backpack:FindFirstChild("Axe")
	if axeTool and axeTool:IsA("Tool") then
		pcall(function()
			humanoid:EquipTool(axeTool)
		end)
	end

	return isAxeEquipped()
end

-- Movement, Last Position & Safe Zone Helpers (Stabilized for Far Zones & Held Fruits)
local function reliableTeleport(cf)
	local root = getRootPart()
	local hum = getHumanoid()
	if not root or not cf then return false end

	local destination = cf + Vector3.new(0, 3.5, 0)

	for attempt = 1, 3 do
		pcall(function()
			if hum and hum.SeatPart then
				hum.Sit = false
			end
			if hum and hum.PlatformStand and not State.WalkSpeedEnabled then
				hum.PlatformStand = false
			end
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = destination
		end)

		task.wait(0.04)

		root = getRootPart()
		if root and (root.Position - destination.Position).Magnitude <= 12 then
			pcall(function()
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end)
			return true
		end
	end

	return false
end

local function getDefaultSafeCFrame()
	if State.SafeCFrame then
		return State.SafeCFrame
	end
	local plots = Workspace:FindFirstChild("Plots")
	if plots then
		for i = 1, 8 do
			local plot = plots:FindFirstChild("Plot" .. i)
			local sp = plot and plot:FindFirstChild("Spawn")
			if sp and sp:IsA("BasePart") then
				return sp.CFrame
			end
		end
	end
	local root = getRootPart()
	return root and root.CFrame or nil
end

local function returnToSafeZone(unequipAfterArrival)
	local safeCF = getDefaultSafeCFrame()
	if safeCF then
		State.StatusText = "Returning to Safe Zone..."
		reliableTeleport(safeCF)
		task.wait(0.2)
		if unequipAfterArrival then
			unequipHeldFruit()
		end
	end
end

local function captureLastPositionIfNeeded()
	if not State.ReturnToLastPosition then return end
	local root = getRootPart()
	if not root then return end

	local safeCF = getDefaultSafeCFrame()
	if safeCF and (root.Position - safeCF.Position).Magnitude < 14 then
		return
	end
	State.LastPositionCFrame = root.CFrame
end

local function returnToLastPosition()
	if not State.ReturnToLastPosition or not State.LastPositionCFrame then
		return false
	end
	State.StatusText = "Returning to Last Position..."
	reliableTeleport(State.LastPositionCFrame)
	task.wait(0.2)
	return true
end

-- Zone & Mutation Helpers
local function isZoneWhitelisted(zoneNum)
	local selList = State.SelectedZones
	if type(selList) ~= "table" or #selList == 0 then
		return true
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

local function passesGiantThreshold(inst, mutName)
	if mutName ~= "Giant" then
		return true
	end
	local minReq = tonumber(State.MinGiantPercent) or 0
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
	return "Normal"
end

local function isMutationWhitelistedForFruit(mutName, inst)
	if State.MutationMode == "Any Tree" then
		return passesGiantThreshold(inst, mutName)
	elseif State.MutationMode == "Mutated Only" then
		return (mutName ~= "Normal") and passesGiantThreshold(inst, mutName)
	elseif State.MutationMode == "Selected Mutations" then
		if #State.SelectedMutations == 0 then
			return passesGiantThreshold(inst, mutName)
		end
		for _, wanted in ipairs(State.SelectedMutations) do
			if mutName == wanted then
				return passesGiantThreshold(inst, mutName)
			end
		end
		return false
	end
	return passesGiantThreshold(inst, mutName)
end

local function isChocolateWhitelistedForFruit()
	if State.MutationMode == "Any Tree" or State.MutationMode == "Mutated Only" then
		return true
	elseif State.MutationMode == "Selected Mutations" then
		if #State.SelectedMutations == 0 then
			return true
		end
		for _, wanted in ipairs(State.SelectedMutations) do
			if wanted == "Chocolate" then
				return true
			end
		end
		return false
	end
	return false
end

local function canChopTree(treeModel, mutName)
	if State.AutoChopChocolate and mutName == "Chocolate" then
		return true
	end
	return isMutationWhitelistedForFruit(mutName, treeModel)
end

local function isTreeChopable(treeModel)
	if not treeModel or not treeModel.Parent then return false end
	local stateAttr = treeModel:GetAttribute("State")
	if type(stateAttr) == "string" and stateAttr:lower() ~= "standing" then
		return false
	end
	local health = treeModel:GetAttribute("Health")
	if type(health) == "number" and health <= 0 then
		return false
	end
	return true
end

local function getTreePivotCFrame(treeModel)
	local ok, cf = pcall(function()
		return treeModel:GetPivot()
	end)
	if ok and cf then return cf end
	local hitbox = treeModel:FindFirstChild("Hitbox") or treeModel:FindFirstChildWhichIsA("BasePart", true)
	return hitbox and hitbox.CFrame or nil
end

local function findNextTree()
	local treeZones = getTreeZonesFolder()
	if not treeZones then return nil, nil, nil end

	local root = getRootPart()
	local bestTree, bestDist, bestMut, bestZone = nil, math.huge, "Normal", nil

	for zNum = 1, 17 do
		if isZoneWhitelisted(zNum) then
			local zoneFolder = treeZones:FindFirstChild("Zone" .. zNum)
			local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees")
			if treesFolder then
				for _, treeModel in ipairs(treesFolder:GetChildren()) do
					if treeModel:IsA("Model") and isTreeChopable(treeModel) then
						local mutName = extractMutationFromInstance(treeModel)
						if canChopTree(treeModel, mutName) then
							local tCF = getTreePivotCFrame(treeModel)
							local dist = (root and tCF) and (root.Position - tCF.Position).Magnitude or (zNum * 100)
							if dist < bestDist then
								bestDist = dist
								bestTree = treeModel
								bestMut = mutName
								bestZone = zNum
							end
						end
					end
				end
			end
		end
	end

	return bestTree, bestMut, bestZone
end

-- Fruit Pickup Helpers
local function findFruitPrompt(fruitInst)
	for _, desc in ipairs(fruitInst:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			return desc
		end
	end
	return nil
end

local function getFruitPosition(fruitInst, prompt)
	if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
		return prompt.Parent.CFrame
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
		prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 25)
	end)
	if type(fireproximityprompt) == "function" then
		local ok = pcall(fireproximityprompt, prompt)
		if ok then return true end
	end
	return false
end

local function isFruitAllowedForPickup(fruitItem)
	local rawMut = fruitItem:GetAttribute("Mutation")
	local fruitMut = (type(rawMut) == "string" and rawMut ~= "" and rawMut ~= "Normal")
		and rawMut
		or extractMutationFromInstance(fruitItem)

	if fruitMut == "Chocolate" and not isChocolateWhitelistedForFruit() then
		return false
	end

	if rawMut ~= nil and rawMut ~= "" and rawMut ~= "Normal" then
		return isMutationWhitelistedForFruit(fruitMut, fruitItem)
	end

	if State.MutationMode == "Mutated Only" then
		return false
	elseif State.MutationMode == "Selected Mutations" and #State.SelectedMutations > 0 then
		return false
	end

	return true
end

local function findPriorityFruit()
	local gf = getGroundFruitsFolder()
	if not gf then return nil, nil end

	local root = getRootPart()
	local bestFruit, bestDist, bestPrompt = nil, math.huge, nil

	for _, fruitItem in ipairs(gf:GetChildren()) do
		if fruitItem and fruitItem.Parent and isFruitAllowedForPickup(fruitItem) then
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

-- If already holding a fruit and ReturnToSafeAfterFruit is enabled, return to Safe Zone and unhold it
local function handleHeldFruitReturnIfNeeded()
	if State.ReturnToSafeAfterFruit and isHoldingFruit() then
		captureLastPositionIfNeeded()
		returnToSafeZone(true)
		return true
	end
	return false
end

local function collectOneFruit()
	if handleHeldFruitReturnIfNeeded() then
		return true
	end

	local fruitItem, prompt = findPriorityFruit()
	if not fruitItem then
		return false
	end

	local gf = getGroundFruitsFolder()
	local fCF = getFruitPosition(fruitItem, prompt)
	if not fCF then return false end

	captureLastPositionIfNeeded()

	State.StatusText = "Picking up fruit: " .. fruitItem.Name
	reliableTeleport(fCF)

	local deadline = os.clock() + 3.0
	while fruitItem.Parent and (not gf or fruitItem.Parent == gf) and not isHoldingFruit() and os.clock() < deadline and State.Enabled do
		reliableTeleport(fCF)
		if not prompt or not prompt.Parent then
			prompt = findFruitPrompt(fruitItem)
		end
		if prompt then
			triggerPromptSafe(prompt)
		end
		task.wait(0.08)
	end

	local removedFromGround = (fruitItem.Parent == nil) or (gf and fruitItem.Parent ~= gf)
	local nowHolding = isHoldingFruit()

	if removedFromGround or nowHolding then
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

local function chopSingleTree(treeModel, mutName, zoneNum)
	local chopRemote = getTreeChopRemote()
	if not chopRemote then
		State.StatusText = "TreeChop remote missing"
		task.wait(1)
		return false
	end

	captureLastPositionIfNeeded()
	unequipHeldFruit()
	ensureAxeEquipped()

	local tCF = getTreePivotCFrame(treeModel)
	if tCF then
		State.StatusText = string.format("Teleporting to Z%d %s...", zoneNum or 0, treeModel.Name)
		reliableTeleport(tCF * CFrame.new(0, 0, 5))
	end

	local startTime = os.clock()
	local maxChopDuration = 15

	while State.Enabled and isTreeChopable(treeModel) and (os.clock() - startTime) < maxChopDuration do
		ensureAxeEquipped()

		local currentCF = getTreePivotCFrame(treeModel)
		if currentCF then
			local root = getRootPart()
			if root and (root.Position - currentCF.Position).Magnitude > 14 then
				reliableTeleport(currentCF * CFrame.new(0, 0, 5))
			end
		end

		State.StatusText = string.format("Chopping Z%d %s [%s]", zoneNum or 0, treeModel.Name, mutName)
		pcall(function()
			chopRemote:FireServer(treeModel)
		end)

		task.wait(FIXED_HIT_DELAY)
	end

	if mutName == "Chocolate" then
		State.ChocolateTreesChopped += 1
	end

	task.wait(0.25)
	return true
end

-- Player Tab Helpers (ESP, Prompts, NoClip, Character)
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

local function updateESP()
	clearESP()
	if not State.PlayerESPEnabled then return end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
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

				local hum = plr.Character:FindFirstChildOfClass("Humanoid")
				local hp = hum and math.floor(hum.Health) or 0
				local maxHp = hum and math.max(1, math.floor(hum.MaxHealth)) or 100
				local distStuds = 0
				local myRoot = getRootPart()
				if myRoot then
					distStuds = math.floor((myRoot.Position - root.Position).Magnitude)
				end

				label.Text = string.format("%s [%d/%d HP | %dm]", plr.DisplayName, hp, maxHp, distStuds)
				label.Parent = billboard
			end
		end
	end
end

local function applyInstantPrompts(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") then return end
	if SavedPromptDurations[prompt] == nil then
		SavedPromptDurations[prompt] = prompt.HoldDuration
	end
	pcall(function()
		prompt.HoldDuration = 0
	end)
end

local function patchAllPrompts()
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			applyInstantPrompts(desc)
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

-- Auto Farm UI
local StatusParagraph = FarmTab:CreateParagraph({
	Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
	Content = "Status: Idle | Fruits: 0 | Choc Trees: 0"
})

task.spawn(function()
	while task.wait(0.25) do
		pcall(function()
			local equippedStr = isAxeEquipped() and "Equipped" or (isHoldingFruit() and "Holding Fruit" or "Not Equipped")
			StatusParagraph:Set({
				Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
				Content = string.format("Status: %s | Tool: %s | Fruits: %d | Choc Trees: %d",
					State.StatusText, equippedStr, State.FruitsCollectedSession, State.ChocolateTreesChopped)
			})
		end)
	end
end)

isHydratingUI = true

local AutoFarmToggle = FarmTab:CreateToggle({
	Name = "Auto Chop & Collect Fruits",
	CurrentValue = State.Enabled,
	Flag = "AutoChopToggle",
	Callback = function(Value)
		State.Enabled = Value
		if Value then
			if not handleHeldFruitReturnIfNeeded() then
				captureLastPositionIfNeeded()
				ensureAxeEquipped()
			end
		else
			State.StatusText = "Stopped"
		end
		saveStateToDisk()
	end,
})
registerControl(Defaults.Enabled, AutoFarmToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local ChocolateToggle = FarmTab:CreateToggle({
	Name = "Auto Chop Chocolate Trees (Event Currency)",
	CurrentValue = State.AutoChopChocolate,
	Flag = "AutoChopChocolateToggle",
	Callback = function(Value)
		State.AutoChopChocolate = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.AutoChopChocolate, ChocolateToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local ZoneDropdown = FarmTab:CreateDropdown({
	Name = "Target Zones (Multi-Select)",
	Options = ZONE_OPTIONS,
	CurrentOption = State.SelectedZones,
	MultipleOptions = true,
	Flag = "TargetZonesDropdown",
	Callback = function(Options)
		State.SelectedZones = type(Options) == "table" and Options or {"All Zones"}
		saveStateToDisk()
	end,
})
registerControl(Defaults.SelectedZones, ZoneDropdown, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local MutModeDropdown = FarmTab:CreateDropdown({
	Name = "Fruit / Tree Mutation Filter Mode",
	Options = {"Any Tree", "Mutated Only", "Selected Mutations"},
	CurrentOption = {State.MutationMode},
	MultipleOptions = false,
	Flag = "MutationModeDropdown",
	Callback = function(Option)
		State.MutationMode = type(Option) == "table" and Option[1] or Option
		saveStateToDisk()
	end,
})
registerControl({Defaults.MutationMode}, MutModeDropdown, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local TargetMutsDropdown = FarmTab:CreateDropdown({
	Name = "Whitelisted Mutations (14 + Giant)",
	Options = MUTATIONS,
	CurrentOption = State.SelectedMutations,
	MultipleOptions = true,
	Flag = "TargetMutationsDropdown",
	Callback = function(Options)
		State.SelectedMutations = type(Options) == "table" and Options or {}
		saveStateToDisk()
	end,
})
registerControl(Defaults.SelectedMutations, TargetMutsDropdown, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local GiantPctInput = FarmTab:CreateInput({
	Name = "Min Giant % Threshold (0 - 1000)",
	CurrentValue = tostring(State.MinGiantPercent),
	PlaceholderText = "e.g. 600 for 600%+ Giant",
	RemoveTextAfterFocusLost = false,
	Flag = "MinGiantPercentInput",
	Callback = function(Text)
		local cleaned = tostring(Text):gsub("%%", ""):gsub("%+", "")
		local num = tonumber(cleaned)
		if num then
			State.MinGiantPercent = math.clamp(num, 0, 1000)
			saveStateToDisk()
		end
	end,
})
registerControl(tostring(Defaults.MinGiantPercent), GiantPctInput, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local ReturnLastPosToggle = FarmTab:CreateToggle({
	Name = "Return to Last Position After Round/Fruit",
	CurrentValue = State.ReturnToLastPosition,
	Flag = "ReturnLastPosToggle",
	Callback = function(Value)
		State.ReturnToLastPosition = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.ReturnToLastPosition, ReturnLastPosToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

local ReturnSafeToggle = FarmTab:CreateToggle({
	Name = "Return to Safe Zone After 1 Fruit",
	CurrentValue = State.ReturnToSafeAfterFruit,
	Flag = "ReturnAfterFruitToggle",
	Callback = function(Value)
		State.ReturnToSafeAfterFruit = Value
		saveStateToDisk()
	end,
})
registerControl(Defaults.ReturnToSafeAfterFruit, ReturnSafeToggle, function(self, v)
	if self.Element and self.Element.Set then self.Element:Set(v) end
end)

FarmTab:CreateButton({
	Name = "Set Current Position as Safe Zone",
	Callback = function()
		local root = getRootPart()
		if root then
			State.SafeCFrame = root.CFrame
			saveStateToDisk()
			Rayfield:Notify({
				Title = "Safe Zone Saved",
				Content = "Custom safe position saved to disk.",
				Duration = 3
			})
		end
	end,
})

FarmTab:CreateButton({
	Name = "Teleport to Safe Zone Now",
	Callback = function()
		returnToSafeZone(true)
	end,
})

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
			patchAllPrompts()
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
		updateESP()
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

	State.Enabled = Defaults.Enabled
	State.SelectedZones = {"All Zones"}
	State.MutationMode = Defaults.MutationMode
	State.SelectedMutations = {}
	State.MinGiantPercent = Defaults.MinGiantPercent
	State.AutoChopChocolate = Defaults.AutoChopChocolate
	State.ReturnToSafeAfterFruit = Defaults.ReturnToSafeAfterFruit
	State.ReturnToLastPosition = Defaults.ReturnToLastPosition
	State.LastPositionCFrame = nil
	State.StatusText = "Idle"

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
			Content = "Auto Farm & Player settings reset to defaults.",
			Duration = 4
		})
	end,
})

isHydratingUI = false
saveStateToDisk()

-- Input & Protection Listeners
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
		applyInstantPrompts(prompt)
	end
end)

Players.PlayerRemoving:Connect(function()
	if State.PlayerESPEnabled then
		task.defer(updateESP)
	end
end)

Players.PlayerAdded:Connect(function(plr)
	if State.PlayerESPEnabled then
		plr.CharacterAdded:Connect(function()
			task.wait(0.25)
			if State.PlayerESPEnabled then
				updateESP()
			end
		end)
	end
end)

-- Continuous Player Enforcement & Periodic Sync
local lastSlowTick = 0
RunService.RenderStepped:Connect(function(dt)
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

	lastSlowTick += dt
	if lastSlowTick >= 0.5 then
		lastSlowTick = 0
		if State.InstantPromptEnabled then
			patchAllPrompts()
		end
		if State.PlayerESPEnabled then
			updateESP()
		end
	end
end)

-- Main Auto Farm Loop
task.spawn(function()
	while true do
		if State.Enabled then
			if handleHeldFruitReturnIfNeeded() then
				continue
			end

			ensureAxeEquipped()

			local pickedFruit = collectOneFruit()
			if pickedFruit then
				continue
			end

			if not State.Enabled then
				task.wait(0.2)
				continue
			end

			local treeModel, mutName, zoneNum = findNextTree()
			if treeModel then
				chopSingleTree(treeModel, mutName, zoneNum)

				local collectedAfterChop = collectOneFruit()
				if not collectedAfterChop and State.ReturnToLastPosition then
					returnToLastPosition()
				end
			else
				State.StatusText = "No matching fruits or standing trees in selected zones"
				task.wait(1.0)
			end
		else
			State.StatusText = "Stopped"
			task.wait(0.25)
		end
	end
end)

if State.Enabled then
	if not handleHeldFruitReturnIfNeeded() then
		captureLastPositionIfNeeded()
		ensureAxeEquipped()
	end
end
if State.InstantPromptEnabled then
	patchAllPrompts()
end
if State.PlayerESPEnabled then
	updateESP()
end

Rayfield:Notify({
	Title = "Draft 6 Loaded",
	Content = "Stabilized teleports, held-fruit safe return & axe equip fix active.",
	Duration = 4
})
