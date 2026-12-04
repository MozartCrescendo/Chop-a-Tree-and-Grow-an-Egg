-- Draft 1: Chop a Tree and Grow an Egg (PlaceId: 86473586185495)
-- Focus: Auto Chop Trees, Mutation Filter, Auto Pickup Fruits, Return to Safe Zone

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Chop & Grow | Auto Farm (Draft 1)",
    LoadingTitle = "Chop a Tree and Grow an Egg",
    LoadingSubtitle = "Auto Chop & Fruit Collector v0.1",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "MozartCrescendo_ChopGrow",
        FileName = "Draft1_Config"
    },
    KeySystem = false
})

local FarmTab = Window:CreateTab("Auto Farm", 4483362458)

-- Game Data (from recon)
local ZONES = {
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

local ANY_MUTATION_TAG = "__ANY__"
local MUTATED_ONLY_TAG = "__MUTATED_ONLY__"

-- Runtime State
local State = {
    Enabled = false,
    SelectedZone = "All Zones",
    MutationMode = "Any Tree", -- "Any Tree", "Mutated Only", "Selected Mutations"
    SelectedMutations = {},
    HitDelay = 0.35, -- Matches TreeCfg.HitCooldown = 0.35
    ReturnMode = "Every Fruit", -- "Off", "Every Fruit", "After X Fruits", "On Target Mutation"
    FruitsBeforeReturn = 5,
    FruitsCollectedSession = 0,
    FruitsSinceReturn = 0,
    SafeCFrame = nil,
    StatusText = "Idle",
}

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

-- Character & Movement Helpers
local function getRootPart()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
end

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
        State.FruitsSinceReturn = 0
        task.wait(0.25)
    end
end

-- Tree & Mutation Helpers
local function getZoneNumberFromSelection(sel)
    if not sel or sel == "All Zones" then return nil end
    local numStr = sel:match("^Zone%s+(%d+)")
    return numStr and tonumber(numStr) or nil
end

local function getTreeMutation(treeModel)
    local mut = treeModel:GetAttribute("Mutation")
    if type(mut) == "string" and mut ~= "" and mut ~= "Normal" then
        return mut
    end
    local giant = treeModel:GetAttribute("Giant")
    if giant == true or (type(giant) == "number" and giant > 0) then
        return "Giant"
    end
    return "Normal"
end

local function matchesMutationFilter(treeModel)
    local mut = getTreeMutation(treeModel)
    if State.MutationMode == "Any Tree" then
        return true, mut
    elseif State.MutationMode == "Mutated Only" then
        return mut ~= "Normal", mut
    elseif State.MutationMode == "Selected Mutations" then
        if #State.SelectedMutations == 0 then
            return true, mut
        end
        for _, wanted in ipairs(State.SelectedMutations) do
            if mut == wanted then
                return true, mut
            end
        end
        return false, mut
    end
    return true, mut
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
    if not treeZones then return nil, nil end

    local targetZoneNum = getZoneNumberFromSelection(State.SelectedZone)
    local root = getRootPart()
    local bestTree, bestDist, bestMut = nil, math.huge, "Normal"

    for zNum = 1, 17 do
        if not targetZoneNum or zNum == targetZoneNum then
            local zoneFolder = treeZones:FindFirstChild("Zone" .. zNum)
            local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees")
            if treesFolder then
                for _, treeModel in ipairs(treesFolder:GetChildren()) do
                    if treeModel:IsA("Model") and isTreeChopable(treeModel) then
                        local okMut, mutName = matchesMutationFilter(treeModel)
                        if okMut then
                            local tCF = getTreePivotCFrame(treeModel)
                            local dist = (root and tCF) and (root.Position - tCF.Position).Magnitude or zNum * 100
                            if dist < bestDist then
                                bestDist = dist
                                bestTree = treeModel
                                bestMut = mutName
                            end
                        end
                    end
                end
            end
        end
    end

    return bestTree, bestMut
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

local function collectNearbyFruits()
    local gf = getGroundFruitsFolder()
    if not gf then return 0 end

    local collectedCount = 0
    for _, fruitItem in ipairs(gf:GetChildren()) do
        if not State.Enabled then break end
        if fruitItem and fruitItem.Parent then
            local prompt = findFruitPrompt(fruitItem)
            local fCF = getFruitPosition(fruitItem, prompt)
            if fCF then
                State.StatusText = "Collecting fruit: " .. fruitItem.Name
                teleportToCFrame(fCF)
                local deadline = os.clock() + 2.5
                while fruitItem.Parent == gf and os.clock() < deadline and State.Enabled do
                    teleportToCFrame(fCF)
                    if prompt then
                        triggerPromptSafe(prompt)
                    end
                    task.wait(0.12)
                end
                if fruitItem.Parent ~= gf then
                    collectedCount += 1
                    State.FruitsCollectedSession += 1
                    State.FruitsSinceReturn += 1
                end
            end
        end
    end
    return collectedCount
end

-- Chop One Tree Until Depleted or Timeout
local function chopSingleTree(treeModel, mutName)
    local chopRemote = getTreeChopRemote()
    if not chopRemote then
        State.StatusText = "TreeChop remote missing"
        task.wait(1)
        return false
    end

    local tCF = getTreePivotCFrame(treeModel)
    if tCF then
        teleportToCFrame(tCF * CFrame.new(0, 0, 5))
    end

    local startTime = os.clock()
    local maxChopDuration = 12 -- Guard against stuck/desynced trees

    while State.Enabled and isTreeChopable(treeModel) and (os.clock() - startTime) < maxChopDuration do
        local currentCF = getTreePivotCFrame(treeModel)
        if currentCF then
            local root = getRootPart()
            if root and (root.Position - currentCF.Position).Magnitude > 14 then
                teleportToCFrame(currentCF * CFrame.new(0, 0, 5))
            end
        end

        State.StatusText = string.format("Chopping %s [%s]", treeModel.Name, mutName)
        pcall(function()
            chopRemote:FireServer(treeModel)
        end)

        task.wait(math.max(State.HitDelay, 0.08))
    end

    -- Brief pause for fruit drop & prompt spawn
    task.wait(0.35)
    return true
end

-- Main Automation Loop
task.spawn(function()
    while true do
        if State.Enabled then
            -- First check if any dropped fruits are already sitting on the ground
            local picked = collectNearbyFruits()
            if picked > 0 then
                if State.ReturnMode == "Every Fruit" then
                    returnToSafeZone()
                elseif State.ReturnMode == "After X Fruits" and State.FruitsSinceReturn >= State.FruitsBeforeReturn then
                    returnToSafeZone()
                end
            end

            if not State.Enabled then
                task.wait(0.2)
                continue
            end

            local treeModel, mutName = findNextTree()
            if treeModel then
                chopSingleTree(treeModel, mutName)

                -- Collect any fruit dropped from that tree
                local newlyPicked = collectNearbyFruits()

                -- Check return-to-safe-zone conditions
                if newlyPicked > 0 then
                    if State.ReturnMode == "Every Fruit" then
                        returnToSafeZone()
                    elseif State.ReturnMode == "After X Fruits" and State.FruitsSinceReturn >= State.FruitsBeforeReturn then
                        returnToSafeZone()
                    elseif State.ReturnMode == "On Target Mutation" and mutName ~= "Normal" then
                        returnToSafeZone()
                    end
                end
            else
                State.StatusText = "No matching standing trees (waiting on refresh)"
                task.wait(1.5)
            end
        else
            State.StatusText = "Idle"
            task.wait(0.25)
        end
    end
end)

-- UI Elements
local StatusParagraph = FarmTab:CreateParagraph({
    Title = "Farm Status",
    Content = "Status: Idle | Session Fruits: 0"
})

task.spawn(function()
    while task.wait(0.4) do
        pcall(function()
            StatusParagraph:Set({
                Title = "Farm Status",
                Content = string.format("Status: %s | Session Fruits: %d (Since Safe: %d)",
                    State.StatusText, State.FruitsCollectedSession, State.FruitsSinceReturn)
            })
        end)
    end
end)

FarmTab:CreateToggle({
    Name = "Auto Chop & Collect Fruits",
    CurrentValue = false,
    Flag = "AutoChopToggle",
    Callback = function(Value)
        State.Enabled = Value
        if not Value then
            State.StatusText = "Stopped"
        end
    end,
})

FarmTab:CreateDropdown({
    Name = "Target Zone (17 Zones)",
    Options = ZONES,
    CurrentOption = {"All Zones"},
    MultipleOptions = false,
    Flag = "TargetZoneDropdown",
    Callback = function(Option)
        State.SelectedZone = type(Option) == "table" and Option[1] or Option
    end,
})

FarmTab:CreateDropdown({
    Name = "Mutation Filter Mode",
    Options = {"Any Tree", "Mutated Only", "Selected Mutations"},
    CurrentOption = {"Any Tree"},
    MultipleOptions = false,
    Flag = "MutationModeDropdown",
    Callback = function(Option)
        State.MutationMode = type(Option) == "table" and Option[1] or Option
    end,
})

FarmTab:CreateDropdown({
    Name = "Target Mutations (14 + Giant)",
    Options = MUTATIONS,
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "TargetMutationsDropdown",
    Callback = function(Options)
        State.SelectedMutations = type(Options) == "table" and Options or {}
    end,
})

FarmTab:CreateDropdown({
    Name = "Return to Safe Zone Mode",
    Options = {"Every Fruit", "After X Fruits", "On Target Mutation", "Off"},
    CurrentOption = {"Every Fruit"},
    MultipleOptions = false,
    Flag = "ReturnModeDropdown",
    Callback = function(Option)
        State.ReturnMode = type(Option) == "table" and Option[1] or Option
    end,
})

FarmTab:CreateSlider({
    Name = "Fruits Before Return (X)",
    Range = {1, 25},
    Increment = 1,
    Suffix = "Fruits",
    CurrentValue = 5,
    Flag = "FruitsBeforeReturnSlider",
    Callback = function(Value)
        State.FruitsBeforeReturn = Value
    end,
})

FarmTab:CreateSlider({
    Name = "Chop Interval Delay",
    Range = {0.10, 1.00},
    Increment = 0.05,
    Suffix = "s",
    CurrentValue = 0.35,
    Flag = "HitDelaySlider",
    Callback = function(Value)
        State.HitDelay = Value
    end,
})

FarmTab:CreateButton({
    Name = "Set Current Position as Safe Zone",
    Callback = function()
        local root = getRootPart()
        if root then
            State.SafeCFrame = root.CFrame
            Rayfield:Notify({
                Title = "Safe Zone Saved",
                Content = "Custom safe position updated.",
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

Rayfield:Notify({
    Title = "Draft 1 Loaded",
    Content = "Chop a Tree and Grow an Egg module ready.",
    Duration = 4
})
