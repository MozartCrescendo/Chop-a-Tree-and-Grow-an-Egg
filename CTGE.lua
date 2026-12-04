-- Draft 4: Chop a Tree and Grow an Egg (PlaceId: 86473586185495)
-- Updates: Minimum Giant % Whitelist Filter + Return to Last Position After Round/Fruit

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local CONFIG_FOLDER = "MozartCrescendo_ChopGrow"
local STATE_FILE = CONFIG_FOLDER .. "/Draft4_State.json"

local Window = Rayfield:CreateWindow({
    Name = "Chop & Grow | Auto Farm (Draft 4)",
    LoadingTitle = "Chop a Tree and Grow an Egg",
    LoadingSubtitle = "Auto Chop & Fruit Collector v0.4",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = CONFIG_FOLDER,
        FileName = "Draft4_Config"
    },
    KeySystem = false
})

local FarmTab = Window:CreateTab("Auto Farm", 4483362458)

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

local FIXED_HIT_DELAY = 0.01

-- Runtime State
local State = {
    Enabled = false,
    SelectedZones = {"All Zones"},
    MutationMode = "Any Tree", -- "Any Tree", "Mutated Only", "Selected Mutations"
    SelectedMutations = {},
    MinGiantPercent = 0, -- Minimum Giant % required (0 to 1000), e.g., 600 for >600%
    AutoChopChocolate = false,
    ReturnToSafeAfterFruit = false,
    ReturnToLastPosition = true,
    LastPositionCFrame = nil,
    FruitsCollectedSession = 0,
    ChocolateTreesChopped = 0,
    SafeCFrame = nil,
    StatusText = "Idle",
}

local isHydratingUI = false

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

-- Character & Tool Helpers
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

-- Movement, Last Position & Safe Zone Helpers
local function teleportToCFrame(cf)
    local root = getRootPart()
    if not root or not cf then return end
    pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = cf + Vector3.new(0, 3, 0)
    end)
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

local function returnToSafeZone()
    local safeCF = getDefaultSafeCFrame()
    if safeCF then
        State.StatusText = "Returning to Safe Zone..."
        teleportToCFrame(safeCF)
        task.wait(0.2)
    end
end

local function captureLastPositionIfNeeded()
    if not State.ReturnToLastPosition then return end
    local root = getRootPart()
    if not root then return end

    local safeCF = getDefaultSafeCFrame()
    -- Avoid overwriting last position with the safe zone CFrame if we're already sitting right on it
    if safeCF and (root.Position - safeCF.Position).Magnitude < 12 then
        return
    end
    State.LastPositionCFrame = root.CFrame
end

local function returnToLastPosition()
    if not State.ReturnToLastPosition or not State.LastPositionCFrame then
        return false
    end
    State.StatusText = "Returning to Last Position..."
    teleportToCFrame(State.LastPositionCFrame)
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

-- Extracts numeric Giant % if present on an instance (returns nil when no numeric scale attribute exists)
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
                return nil -- boolean-like 0 or 1 flag without percentage scale
            end
            -- If stored as a multiplier like 6.5 (650%) vs raw percent like 650:
            -- Giant variants range from +100% to +1000%; values > 25 are treated as already in %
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
        -- No numeric Giant % attribute exposed on this instance; allow rather than dropping silently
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

-- Fruit Pickup Helpers (Max 1 Fruit per Cycle + Whitelist & Giant % Check)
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

-- Picks up at most 1 whitelisted fruit and returns true if collected
local function collectOneFruit()
    local fruitItem, prompt = findPriorityFruit()
    if not fruitItem then
        return false
    end

    local gf = getGroundFruitsFolder()
    local fCF = getFruitPosition(fruitItem, prompt)
    if not fCF then return false end

    captureLastPositionIfNeeded()

    State.StatusText = "Picking up fruit: " .. fruitItem.Name
    teleportToCFrame(fCF)

    local deadline = os.clock() + 3.0
    while fruitItem.Parent and (not gf or fruitItem.Parent == gf) and os.clock() < deadline and State.Enabled do
        teleportToCFrame(fCF)
        if not prompt or not prompt.Parent then
            prompt = findFruitPrompt(fruitItem)
        end
        if prompt then
            triggerPromptSafe(prompt)
        end
        task.wait(0.08)
    end

    local picked = (fruitItem.Parent == nil) or (gf and fruitItem.Parent ~= gf)
    if picked then
        State.FruitsCollectedSession += 1
        if State.ReturnToSafeAfterFruit then
            returnToSafeZone()
        elseif State.ReturnToLastPosition then
            returnToLastPosition()
        end
        return true
    end

    return false
end

-- Chop One Tree Completely Until Depleted or Timeout
local function chopSingleTree(treeModel, mutName, zoneNum)
    local chopRemote = getTreeChopRemote()
    if not chopRemote then
        State.StatusText = "TreeChop remote missing"
        task.wait(1)
        return false
    end

    captureLastPositionIfNeeded()

    local tCF = getTreePivotCFrame(treeModel)
    if tCF then
        teleportToCFrame(tCF * CFrame.new(0, 0, 5))
    end

    local startTime = os.clock()
    local maxChopDuration = 15

    while State.Enabled and isTreeChopable(treeModel) and (os.clock() - startTime) < maxChopDuration do
        ensureAxeEquipped()

        local currentCF = getTreePivotCFrame(treeModel)
        if currentCF then
            local root = getRootPart()
            if root and (root.Position - currentCF.Position).Magnitude > 14 then
                teleportToCFrame(currentCF * CFrame.new(0, 0, 5))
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

-- Main Loop: Whitelisted Fruit Priority First -> Chop Whitelisted Trees / Chocolate Trees -> Return
task.spawn(function()
    while true do
        if State.Enabled then
            ensureAxeEquipped()

            -- Priority 1: Collect available whitelisted ground fruit first (max 1 per cycle)
            local pickedFruit = collectOneFruit()
            if pickedFruit then
                continue
            end

            if not State.Enabled then
                task.wait(0.2)
                continue
            end

            -- Priority 2: No whitelisted ground fruit available -> find and chop a matching tree in whitelisted zones
            local treeModel, mutName, zoneNum = findNextTree()
            if treeModel then
                chopSingleTree(treeModel, mutName, zoneNum)

                -- Collect dropped fruit if allowed (returns to Safe Zone or Last Position inside collectOneFruit)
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

-- UI Elements
local StatusParagraph = FarmTab:CreateParagraph({
    Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
    Content = "Status: Idle | Fruits: 0 | Choc Trees: 0"
})

task.spawn(function()
    while task.wait(0.25) do
        pcall(function()
            local equippedStr = isAxeEquipped() and "Equipped" or "Not Equipped"
            StatusParagraph:Set({
                Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
                Content = string.format("Status: %s | Axe: %s | Fruits: %d | Choc Trees: %d",
                    State.StatusText, equippedStr, State.FruitsCollectedSession, State.ChocolateTreesChopped)
            })
        end)
    end
end)

isHydratingUI = true

FarmTab:CreateToggle({
    Name = "Auto Chop & Collect Fruits",
    CurrentValue = State.Enabled,
    Flag = "AutoChopToggle",
    Callback = function(Value)
        State.Enabled = Value
        if Value then
            captureLastPositionIfNeeded()
            ensureAxeEquipped()
        else
            State.StatusText = "Stopped"
        end
        saveStateToDisk()
    end,
})

FarmTab:CreateToggle({
    Name = "Auto Chop Chocolate Trees (Event Currency)",
    CurrentValue = State.AutoChopChocolate,
    Flag = "AutoChopChocolateToggle",
    Callback = function(Value)
        State.AutoChopChocolate = Value
        saveStateToDisk()
    end,
})

FarmTab:CreateDropdown({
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

FarmTab:CreateDropdown({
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

FarmTab:CreateDropdown({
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

FarmTab:CreateInput({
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

FarmTab:CreateToggle({
    Name = "Return to Last Position After Round/Fruit",
    CurrentValue = State.ReturnToLastPosition,
    Flag = "ReturnLastPosToggle",
    Callback = function(Value)
        State.ReturnToLastPosition = Value
        saveStateToDisk()
    end,
})

FarmTab:CreateToggle({
    Name = "Return to Safe Zone After 1 Fruit",
    CurrentValue = State.ReturnToSafeAfterFruit,
    Flag = "ReturnAfterFruitToggle",
    Callback = function(Value)
        State.ReturnToSafeAfterFruit = Value
        saveStateToDisk()
    end,
})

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
        returnToSafeZone()
    end,
})

isHydratingUI = false
saveStateToDisk()

if State.Enabled then
    captureLastPositionIfNeeded()
    ensureAxeEquipped()
end

Rayfield:Notify({
    Title = "Draft 4 Loaded",
    Content = "Giant % filter & Last Position return active.",
    Duration = 4
})
