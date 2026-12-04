-- Draft 2: Chop a Tree and Grow an Egg (PlaceId: 86473586185495)
-- Focus: Fruit-First Priority, Smart Axe Equip, 0.01s Chop Loop, 1-Fruit Max + Return to Safe Zone

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Chop & Grow | Auto Farm (Draft 2)",
    LoadingTitle = "Chop a Tree and Grow an Egg",
    LoadingSubtitle = "Auto Chop & Fruit Collector v0.2",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "MozartCrescendo_ChopGrow",
        FileName = "Draft2_Config"
    },
    KeySystem = false
})

local FarmTab = Window:CreateTab("Auto Farm", 4483362458)

-- Game Data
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

local FIXED_HIT_DELAY = 0.01

-- Runtime State
local State = {
    Enabled = false,
    SelectedZone = "All Zones",
    MutationMode = "Any Tree", -- "Any Tree", "Mutated Only", "Selected Mutations"
    SelectedMutations = {},
    ReturnToSafeAfterFruit = true, -- Max 1 fruit per run, then return to safe zone
    FruitsCollectedSession = 0,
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

-- Movement & Safe Zone Helpers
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
        task.wait(0.25)
    end
end

-- Mutation & Target Helpers
local function getZoneNumberFromSelection(sel)
    if not sel or sel == "All Zones" then return nil end
    local numStr = sel:match("^Zone%s+(%d+)")
    return numStr and tonumber(numStr) or nil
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

local function matchesMutationName(mutName)
    if State.MutationMode == "Any Tree" then
        return true
    elseif State.MutationMode == "Mutated Only" then
        return mutName ~= "Normal"
    elseif State.MutationMode == "Selected Mutations" then
        if #State.SelectedMutations == 0 then
            return true
        end
        for _, wanted in ipairs(State.SelectedMutations) do
            if mutName == wanted then
                return true
            end
        end
        return false
    end
    return true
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
                        local mutName = extractMutationFromInstance(treeModel)
                        if matchesMutationName(mutName) then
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

-- Fruit Pickup Helpers (Max 1 Fruit per Cycle)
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

local function findPriorityFruit()
    local gf = getGroundFruitsFolder()
    if not gf then return nil, nil end

    local root = getRootPart()
    local bestFruit, bestDist, bestPrompt = nil, math.huge, nil

    for _, fruitItem in ipairs(gf:GetChildren()) do
        if fruitItem and fruitItem.Parent then
            -- Ground fruit may carry a Mutation/Giant attribute, or fall back to Any when none is set
            local rawMut = fruitItem:GetAttribute("Mutation")
            local fruitMut = (type(rawMut) == "string" and rawMut ~= "" and rawMut ~= "Normal")
                and rawMut
                or extractMutationFromInstance(fruitItem)

            local allowed = true
            if rawMut ~= nil and rawMut ~= "" then
                allowed = matchesMutationName(fruitMut)
            end

            if allowed then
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
    end

    return bestFruit, bestPrompt
end

-- Picks up at most 1 fruit and returns true if collected
local function collectOneFruit()
    local fruitItem, prompt = findPriorityFruit()
    if not fruitItem then
        return false
    end

    local gf = getGroundFruitsFolder()
    local fCF = getFruitPosition(fruitItem, prompt)
    if not fCF then return false end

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
        end
        return true
    end

    return false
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
    local maxChopDuration = 12

    while State.Enabled and isTreeChopable(treeModel) and (os.clock() - startTime) < maxChopDuration do
        ensureAxeEquipped()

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

        task.wait(FIXED_HIT_DELAY)
    end

    task.wait(0.25)
    return true
end

-- Main Loop: Fruit Priority First -> Chop Whitelisted Trees Second -> Max 1 Fruit & Return Safe
task.spawn(function()
    while true do
        if State.Enabled then
            ensureAxeEquipped()

            -- Priority 1: Collect available ground fruit first (max 1 per cycle)
            local pickedFruit = collectOneFruit()
            if pickedFruit then
                continue
            end

            if not State.Enabled then
                task.wait(0.2)
                continue
            end

            -- Priority 2: No whitelisted ground fruit available -> find and chop a whitelisted tree
            local treeModel, mutName = findNextTree()
            if treeModel then
                chopSingleTree(treeModel, mutName)

                -- Immediately check if chopping dropped a fruit so we grab it (max 1) and return safe
                collectOneFruit()
            else
                State.StatusText = "No matching fruits or standing trees"
                task.wait(1.0)
            end
        else
            State.StatusText = "Idle"
            task.wait(0.25)
        end
    end
end)

-- UI Elements
local StatusParagraph = FarmTab:CreateParagraph({
    Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
    Content = "Status: Idle | Session Fruits: 0"
})

task.spawn(function()
    while task.wait(0.25) do
        pcall(function()
            local equippedStr = isAxeEquipped() and "Equipped" or "Not Equipped"
            StatusParagraph:Set({
                Title = "Farm Status (0.01s Chop | Max 1 Fruit)",
                Content = string.format("Status: %s | Axe: %s | Session Fruits: %d",
                    State.StatusText, equippedStr, State.FruitsCollectedSession)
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
        if Value then
            ensureAxeEquipped()
        else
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

FarmTab:CreateToggle({
    Name = "Return to Safe Zone After 1 Fruit",
    CurrentValue = true,
    Flag = "ReturnAfterFruitToggle",
    Callback = function(Value)
        State.ReturnToSafeAfterFruit = Value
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
    Title = "Draft 2 Loaded",
    Content = "Fruit-first priority, smart Axe equip & 0.01s chop active.",
    Duration = 4
})
