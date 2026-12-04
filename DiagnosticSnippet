local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local char = lp.Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")
local hum = char and char:FindFirstChildOfClass("Humanoid")

print("=== [1] PLAYER & TELEPORT PROBE ===")
print("Char:", char and char.Name, "HRP:", hrp and hrp.Name, "HRP Anchored:", hrp and hrp.Anchored)
print("Hum State:", hum and tostring(hum:GetState()), "SeatPart:", hum and hum.SeatPart)
if hrp then
	print("Start Pos:", hrp.Position)
	local oldCF = hrp.CFrame
	local testCF = oldCF + Vector3.new(0, 6, 0)
	pcall(function() char:PivotTo(testCF) end)
	pcall(function() hrp.CFrame = testCF end)
	task.wait(0.15)
	print("After +6Y move Pos:", hrp.Position, "DiffY:", hrp.Position.Y - oldCF.Y)
	pcall(function() char:PivotTo(oldCF) end)
	pcall(function() hrp.CFrame = oldCF end)
end

print("\n=== [2] GROUNDFRUITS INSPECTION ===")
local gf = Workspace:FindFirstChild("GroundFruits")
print("GroundFruits exists:", gf ~= nil, "Count:", gf and #gf:GetChildren() or 0)
if gf then
	for i, item in ipairs(gf:GetChildren()) do
		if i <= 10 then
			local attrs = item:GetAttributes()
			local attrStr = ""
			for k, v in pairs(attrs) do
				attrStr = attrStr .. tostring(k) .. "=" .. tostring(v) .. " (" .. typeof(v) .. "), "
			end
			local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
			print(string.format("Fruit[%d] Name=%s Class=%s Attrs={%s} Prompt=%s (Hold=%.2f, Dist=%.1f, Action=%s)",
				i, item.Name, item.ClassName, attrStr,
				prompt and prompt:GetFullName() or "NONE",
				prompt and prompt.HoldDuration or -1,
				prompt and prompt.MaxActivationDistance or -1,
				prompt and prompt.ActionText or ""
			))
		end
	end
end

print("\n=== [3] TREEZONES SAMPLE (Z1, Z2, Z10, Z17) ===")
local tz = Workspace:FindFirstChild("Lobby") and Workspace.Lobby:FindFirstChild("TreeZones")
print("Lobby.TreeZones exists:", tz ~= nil)
if tz then
	for _, z in ipairs({1, 2, 10, 17}) do
		local zf = tz:FindFirstChild("Zone" .. z)
		local tf = zf and zf:FindFirstChild("Trees")
		local firstTree = tf and tf:GetChildren()[1]
		local tAttrs = ""
		if firstTree then
			for k, v in pairs(firstTree:GetAttributes()) do
				tAttrs = tAttrs .. tostring(k) .. "=" .. tostring(v) .. ", "
			end
		end
		print(string.format("Zone%d: folder=%s treesFolder=%s count=%d sample=%s attrs={%s}",
			z, tostring(zf ~= nil), tostring(tf ~= nil),
			tf and #tf:GetChildren() or 0,
			firstTree and firstTree.Name or "NONE",
			tAttrs
		))
	end
end

print("\n=== [4] REMOTES & SCRIPTS CHECK ===")
local remotes = ReplicatedStorage:FindFirstChild("EggGame") and ReplicatedStorage.EggGame:FindFirstChild("Remotes")
if remotes then
	for _, r in ipairs(remotes:GetChildren()) do
		if r.Name:lower():find("tree") or r.Name:lower():find("fruit") or r.Name:lower():find("train") or r.Name:lower():find("travel") then
			print("Remote:", r.Name, r.ClassName)
		end
	end
end
