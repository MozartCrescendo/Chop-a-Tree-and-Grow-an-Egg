local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local char = lp.Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")

print("=== [A] GROUNDFRUITS DETAILED ===")
local gf = Workspace:FindFirstChild("GroundFruits")
if gf then
	print("Children count:", #gf:GetChildren())
	for i, child in ipairs(gf:GetChildren()) do
		local okP, piv = pcall(function() return child:IsA("Model") and child:GetPivot().Position or (child:IsA("BasePart") and child.Position or nil) end)
		print(string.format("[%d] %s (%s) Pos=%s", i, child.Name, child.ClassName, tostring(piv)))
		for k, v in pairs(child:GetAttributes()) do
			print("   Attr:", k, "=", tostring(v), typeof(v))
		end
		for _, d in ipairs(child:GetDescendants()) do
			if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:GetAttribute("Mutation") ~= nil then
				print("   Desc:", d:GetFullName(), d.ClassName, "MutAttr=", tostring(d:GetAttribute("Mutation")))
			end
		end
	end
end

print("\n=== [B] TREE POSITIONS & TELEPORT TEST ===")
local tz = Workspace:FindFirstChild("Lobby") and Workspace.Lobby:FindFirstChild("TreeZones")
if tz and hrp then
	for _, z in ipairs({1, 2}) do
		local tf = tz:FindFirstChild("Zone" .. z) and tz["Zone" .. z]:FindFirstChild("Trees")
		local tree = tf and tf:GetChildren()[1]
		if tree then
			local ok, pcf = pcall(function() return tree:GetPivot() end)
			print(string.format("Z%d Tree=%s Pivot=%s Dist=%.1f",
				z, tree.Name, ok and tostring(pcf.Position) or "ERR",
				(ok and pcf) and (hrp.Position - pcf.Position).Magnitude or -1
			))
		end
	end
end

print("\n=== [C] BACKPACK & CHARACTER TOOLS ===")
print("Char tools:")
if char then
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") then print("  Char Tool:", t.Name, t:GetAttributes()) end
	end
end
local bp = lp:FindFirstChild("Backpack")
if bp then
	for _, t in ipairs(bp:GetChildren()) do
		if t:IsA("Tool") then print("  Backpack Tool:", t.Name, t:GetAttributes()) end
	end
end
