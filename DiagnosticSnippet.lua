local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local char = lp.Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")

print("=== [1] SCRIPTS IN EGGGAME & PLAYERSCRIPTS ===")
local eggGame = ReplicatedStorage:FindFirstChild("EggGame")
if eggGame then
	for _, d in ipairs(eggGame:GetDescendants()) do
		if d:IsA("LocalScript") or d:IsA("ModuleScript") then
			print("EggGame:", d:GetFullName(), d.ClassName)
		end
	end
end
local ps = lp:FindFirstChild("PlayerScripts")
if ps then
	for _, d in ipairs(ps:GetDescendants()) do
		if d:IsA("LocalScript") or d:IsA("ModuleScript") then
			print("PlayerScripts:", d:GetFullName(), d.ClassName)
		end
	end
end

print("\n=== [2] FRUIT TOOL SAMPLE ===")
local bp = lp:FindFirstChild("Backpack")
if bp then
	for _, t in ipairs(bp:GetChildren()) do
		if t:IsA("Tool") and t.Name ~= "Bat" and t.Name ~= "Trap" and not t.Name:lower():find("axe") then
			print("Sample Fruit Tool:", t.Name, "Attrs:", t:GetAttributes())
			for _, c in ipairs(t:GetChildren()) do
				if c:IsA("ValueBase") or c:IsA("Configuration") then
					print("  Child:", c.Name, c.ClassName, c:IsA("ValueBase") and tostring(c.Value) or "")
				end
			end
			break
		end
	end
end

print("\n=== [3] TELEPORT TO Z1 TREE CHECK ===")
local tz = Workspace:FindFirstChild("Lobby") and Workspace.Lobby:FindFirstChild("TreeZones")
local z1Tree = tz and tz:FindFirstChild("Zone1") and tz.Zone1:FindFirstChild("Trees") and tz.Zone1.Trees:GetChildren()[1]
if hrp and z1Tree then
	local beforePos = hrp.Position
	local targetPos = z1Tree:GetPivot().Position + Vector3.new(0, 4, 4)
	print("Before:", beforePos, "Target:", targetPos)
	pcall(function() char:PivotTo(CFrame.new(targetPos)) end)
	pcall(function() hrp.CFrame = CFrame.new(targetPos) end)
	task.wait(0.25)
	print("After 0.25s:", hrp.Position, "Dist to target:", (hrp.Position - targetPos).Magnitude)
	task.wait(0.5)
	print("After 0.75s:", hrp.Position, "Dist to target:", (hrp.Position - targetPos).Magnitude)
end
