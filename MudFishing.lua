-- Gui
local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()

local UI = ValueHatUI.Init("Mud fishing")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer

local ZONES = {
	"Candy Valley",
	"Cosmic Abyss",
	"Frozen Tundra",
	"Glowshroom Caverns",
	"Jungle Ruins",
	"Misty Swamp",
	"Mount Olympus",
	"Sakura Gardens",
	"Summer Forest",
	"Sunset Canyon",
	"Volcanic Crater",
}

local ZONE_RADIUS = 50
local FLOOR_CLEARANCE = 7

local selectedZone = ZONES[1]
local autoCatch = false
local catchThread = nil

local function getZoneTarget(zoneName)
	local mapStructure = workspace:FindFirstChild("MapStructure")
	local zonesFolder = mapStructure and mapStructure:FindFirstChild("Zones")
	local zoneFolder = zonesFolder and zonesFolder:FindFirstChild(zoneName)
	if not zoneFolder then
		warn("[AutoCatch] 找不到 Zone:", zoneName)
		return nil
	end

	local zoneObj = zoneFolder:FindFirstChild("Zone")
	if not zoneObj then
		warn("[AutoCatch] 找不到 Zone 節點:", zoneName)
		return nil
	end

	if zoneObj:IsA("BasePart") then
		return zoneObj
	end
	if zoneObj:IsA("Model") then
		return zoneObj.PrimaryPart or zoneObj:FindFirstChildWhichIsA("BasePart", true) or zoneObj
	end
	return zoneObj:FindFirstChildWhichIsA("BasePart", true) or zoneObj
end

local function randomPointInRadius(radius)
	local angle = math.random() * math.pi * 2
	local dist = math.sqrt(math.random()) * radius
	return math.cos(angle) * dist, math.sin(angle) * dist
end

local function teleportToZone(zoneName)
	local targetObj = getZoneTarget(zoneName)
	if not targetObj then return false end

	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return false end

	if hum then
		hum.Sit = false
	end

	local offsetX, offsetZ = randomPointInRadius(ZONE_RADIUS)
	local targetCF

	if targetObj:IsA("BasePart") then
		local centerCF = CFrame.new(targetObj.Position)
		local topY = targetObj.Size.Y * 0.5 + FLOOR_CLEARANCE
		targetCF = centerCF * CFrame.new(offsetX, topY, offsetZ)
	else
		local ok, pivot = pcall(function()
			return targetObj:GetPivot()
		end)
		if not ok or not pivot then return false end
		local centerCF = CFrame.new(pivot.Position)
		targetCF = centerCF * CFrame.new(offsetX, FLOOR_CLEARANCE + 2, offsetZ)
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = targetCF
	return true
end

local function clickScreenCenter()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local x, y = vp.X * 0.5, vp.Y * 0.5

	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.05)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
	end
end

local function waitForCaughtEvent(timeoutSec)
	local remoteRoot = ReplicatedStorage:FindFirstChild("Remote")
	local events = remoteRoot and remoteRoot:FindFirstChild("Events")
	local mudFishing = events and events:FindFirstChild("MudFishing")
	if not mudFishing or not mudFishing:IsA("RemoteEvent") then
		task.wait(timeoutSec)
		return false
	end

	local caught = false
	local conn
	conn = mudFishing.OnClientEvent:Connect(function(kind, payload)
		if kind == "Caught" or (type(payload) == "table" and payload.Zone ~= nil) then
			caught = true
		end
	end)

	local deadline = os.clock() + timeoutSec
	while autoCatch and not caught and os.clock() < deadline do
		task.wait(0.1)
	end

	if conn then
		conn:Disconnect()
	end
	return caught
end

UI:Dropdown("SelectZone", "Select Zone", ZONES, function(option)
	if option and option ~= "" then
		selectedZone = option
	end
end)

UI:Toggle("AutoCatch", "Auto Catch", function(on)
	autoCatch = on
	if not on then
		catchThread = nil
		return
	end
	if catchThread then return end

	catchThread = task.spawn(function()
		local busy = false
		while autoCatch do
			if not busy then
				busy = true
				pcall(function()
					local moved = teleportToZone(selectedZone)
					if moved then
						task.wait(0.25)
						clickScreenCenter()
						waitForCaughtEvent(4)
					end
				end)
				busy = false
			end
			task.wait(0.35)
		end
		catchThread = nil
	end)
end)

-- Upgrade Plot
local autoUpgradePlot = false
local upgradePlotThread = nil

UI:Toggle("UpgradePlot", "Upgrade Plot", function(on)
	autoUpgradePlot = on
	if not on then
		upgradePlotThread = nil
		return
	end
	if upgradePlotThread then return end

	upgradePlotThread = task.spawn(function()
		while autoUpgradePlot do
			local remoteRoot = ReplicatedStorage:FindFirstChild("Remote")
			local events = remoteRoot and remoteRoot:FindFirstChild("Events")
			local plotUpgrade = events and events:FindFirstChild("PlotUpgrade")

			if plotUpgrade and plotUpgrade:IsA("RemoteEvent") then
				pcall(function()
					plotUpgrade:FireServer("Upgrade")
				end)
			end

			task.wait(0.5)
		end
		upgradePlotThread = nil
	end)
end)

-- Equip Best
local autoEquipBest = false
local equipBestThread = nil

UI:Toggle("EquipBest", "Equip Best", function(on)
	autoEquipBest = on
	if not on then
		equipBestThread = nil
		return
	end
	if equipBestThread then return end

	equipBestThread = task.spawn(function()
		local busy = false
		while autoEquipBest do
			if not busy then
				busy = true
				local remoteRoot = ReplicatedStorage:FindFirstChild("Remote")
				local funcs = remoteRoot and remoteRoot:FindFirstChild("Functions")
				local fishAction = funcs and funcs:FindFirstChild("FishAction")

				if fishAction and fishAction:IsA("RemoteFunction") then
					pcall(function()
						fishAction:InvokeServer("EquipBest", nil)
					end)
				end
				busy = false
			end
			task.wait(1)
		end
		equipBestThread = nil
	end)
end)

-- Auto Collect Cash (1~20)
local autoCollectCash = false
local collectCashThread = nil

UI:Toggle("AutoCollectCash", "Auto Collect Cash", function(on)
	autoCollectCash = on
	if not on then
		collectCashThread = nil
		return
	end
	if collectCashThread then return end

	collectCashThread = task.spawn(function()
		while autoCollectCash do
			local remoteRoot = ReplicatedStorage:FindFirstChild("Remote")
			local events = remoteRoot and remoteRoot:FindFirstChild("Events")
			local plotPad = events and events:FindFirstChild("PlotPad")

			if plotPad and plotPad:IsA("RemoteEvent") then
				for padIndex = 1, 20 do
					if not autoCollectCash then break end
					pcall(function()
						plotPad:FireServer(padIndex, "Collect")
					end)
					task.wait(0.05)
				end
			end

			task.wait(0.5)
		end
		collectCashThread = nil
	end)
end)

-- Sell All
local sellingAll = false

UI:Button("SellAll", "Sell All", function()
	if sellingAll then return end
	sellingAll = true

	task.spawn(function()
		local remoteRoot = ReplicatedStorage:FindFirstChild("Remote")
		local funcs = remoteRoot and remoteRoot:FindFirstChild("Functions")
		local fishAction = funcs and funcs:FindFirstChild("FishAction")

		if fishAction and fishAction:IsA("RemoteFunction") then
			pcall(function()
				fishAction:InvokeServer("SellAll", nil)
			end)
		end
		sellingAll = false
	end)
end)

UI:Status("Info", "YouTube: ValueHat")
