local okUI, ValueHatUI = pcall(function()
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
end)
if not okUI or not ValueHatUI or not ValueHatUI.Init then
	warn("[UI] Failed to load ValueHatGui7.lua")
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local UI = ValueHatUI.Init("Pull a seed")

local BUY_COOLDOWN = 0.5
local PLANT_STEP_DELAY = 0.08
local PLANT_CYCLE_COOLDOWN = 0.5
local HARVEST_STEP_DELAY = 0.08
local HARVEST_CYCLE_COOLDOWN = 0.5
local SELL_TP_WAIT = 0.25
local SELL_RETURN_WAIT = 0.2

local PLANT_SEED_NAMES = {
	"Mossy",
	"Speckled",
	"Twisted",
	"Ancient",
	"Glowing",
	"Crystal",
	"Tide",
	"Ember",
	"Gilded",
	"Core",
	"Bedrock",
	"DiamondVein",
}

-- 依影片由上到下的名稱對照你提供的 Remote 順序（影片共 11 項，Remote 共 12 項）
local SEED_LIST = {
	{ id = "ClaySeed",            label = "Clay Seed",            remoteArg = "Mossy" },
	{ id = "RootCavesSeed",       label = "Root Caves Seed",       remoteArg = "Speckled" },
	{ id = "FossilBedsSeed",      label = "Fossil Beds Seed",      remoteArg = "Twisted" },
	{ id = "MushroomGrottoSeed",  label = "Mushroom Grotto Seed",  remoteArg = "Ancient" },
	{ id = "CrystalCavernsSeed",  label = "Crystal Caverns Seed",  remoteArg = "Glowing" },
	{ id = "UndergroundLakeSeed", label = "Underground Lake Seed", remoteArg = "Crystal" },
	{ id = "MagmaSeed",           label = "Magma Seed",           remoteArg = "Tide" },
	{ id = "AncientRuinsSeed",    label = "Ancient Ruins Seed",    remoteArg = "Ember" },
	{ id = "CoreSeed",            label = "Core Seed",            remoteArg = "Gilded" },
	{ id = "BedrockSeed",         label = "Bedrock Seed",         remoteArg = "Core" },
	{ id = "DiamondVeinSeed",     label = "Diamond Vein Seed",     remoteArg = "Bedrock" },
}

local seedStates = {}
local seedThreads = {}

local autoPlantEnabled = false
local autoPlantThread = nil

local autoHarvestEnabled = false
local autoHarvestThread = nil

local isSellingAll = false

local function getNetFolder()
	return ReplicatedStorage:FindFirstChild("PlantASeedNet")
end

local function getActRemote()
	local net = getNetFolder()
	local act = net and net:FindFirstChild("Act")
	if act and act:IsA("RemoteFunction") then
		return act
	end
	return nil
end

local function getSellStallCFrame()
	local map = Workspace:FindFirstChild("Map")
	local stalls = map and map:FindFirstChild("Stalls")
	local stall = stalls and stalls:FindFirstChild("SellStall")
	if not stall then
		return nil
	end

	if stall:IsA("BasePart") then
		return stall.CFrame * CFrame.new(0, stall.Size.Y * 0.5 + 3, 0)
	elseif stall:IsA("Model") then
		if stall.PrimaryPart then
			return stall.PrimaryPart.CFrame * CFrame.new(0, stall.PrimaryPart.Size.Y * 0.5 + 3, 0)
		end
		local ok, pivot = pcall(function()
			return stall:GetPivot()
		end)
		if ok and pivot then
			return pivot * CFrame.new(0, 3, 0)
		end
	end

	local part = stall:FindFirstChildWhichIsA("BasePart", true)
	return part and (part.CFrame * CFrame.new(0, part.Size.Y * 0.5 + 3, 0)) or nil
end

local function teleportCharacter(targetCf)
	local char = LocalPlayer.Character
	if not char or not targetCf then
		return
	end
	local ok = pcall(function()
		char:PivotTo(targetCf)
	end)
	if not ok then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = targetCf
		end
	end
end

local function buySeedOnce(remoteArg)
	local act = getActRemote()
	if not act then
		return
	end
	pcall(function()
		act:InvokeServer("BuySeed", remoteArg, 1)
	end)
end

local function plantSeedOnce(slotIndex, seedName)
	local act = getActRemote()
	if not act then
		return
	end
	pcall(function()
		act:InvokeServer("Plant", slotIndex, seedName)
	end)
end

local function harvestSlotOnce(slotIndex)
	local act = getActRemote()
	if not act then
		return
	end
	pcall(function()
		act:InvokeServer("Harvest", slotIndex)
	end)
end

local function sellAllOnce()
	if isSellingAll then
		return
	end
	local act = getActRemote()
	if not act then
		return
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local stallCf = getSellStallCFrame()
	if not root or not stallCf then
		return
	end

	isSellingAll = true
	local returnCf = root.CFrame

	local ok, err = pcall(function()
		teleportCharacter(stallCf)
		task.wait(SELL_TP_WAIT)

		act:InvokeServer("Sell", "all")

		task.wait(SELL_RETURN_WAIT)
		teleportCharacter(returnCf)
	end)

	isSellingAll = false
	if not ok then
		pcall(teleportCharacter, returnCf)
		warn("[SellAll]", err)
	end
end

local function setAutoBuySeed(entry, enabled)
	seedStates[entry.id] = enabled

	local existing = seedThreads[entry.id]
	if existing then
		pcall(task.cancel, existing)
		seedThreads[entry.id] = nil
	end

	if not enabled then
		return
	end

	seedThreads[entry.id] = task.spawn(function()
		while seedStates[entry.id] do
			buySeedOnce(entry.remoteArg)
			task.wait(BUY_COOLDOWN)
		end
	end)
end

local function setAutoPlant(enabled)
	autoPlantEnabled = enabled

	if autoPlantThread then
		pcall(task.cancel, autoPlantThread)
		autoPlantThread = nil
	end

	if not enabled then
		return
	end

	autoPlantThread = task.spawn(function()
		while autoPlantEnabled do
			for slot = 1, 12 do
				if not autoPlantEnabled then
					break
				end
				for _, seedName in ipairs(PLANT_SEED_NAMES) do
					if not autoPlantEnabled then
						break
					end
					plantSeedOnce(slot, seedName)
					task.wait(PLANT_STEP_DELAY)
				end
			end
			task.wait(PLANT_CYCLE_COOLDOWN)
		end
	end)
end

local function setAutoHarvest(enabled)
	autoHarvestEnabled = enabled

	if autoHarvestThread then
		pcall(task.cancel, autoHarvestThread)
		autoHarvestThread = nil
	end

	if not enabled then
		return
	end

	autoHarvestThread = task.spawn(function()
		while autoHarvestEnabled do
			for slot = 1, 12 do
				if not autoHarvestEnabled then
					break
				end
				harvestSlotOnce(slot)
				task.wait(HARVEST_STEP_DELAY)
			end
			task.wait(HARVEST_CYCLE_COOLDOWN)
		end
	end)
end

-- 1. 最上面：Auto Buy Seed
local autoBuyMenu = UI:Menu("AutoBuySeed", "Auto Buy Seed")
for _, entry in ipairs(SEED_LIST) do
	autoBuyMenu:Toggle(entry.id, entry.label, function(state)
		setAutoBuySeed(entry, state)
	end)
end

-- 2. 中間：Auto Plant、Auto Harvest、Sell All
UI:Toggle("AutoPlant", "Auto Plant", setAutoPlant)
UI:Toggle("AutoHarvest", "Auto Harvest", setAutoHarvest)
UI:Button("SellAll", "Sell All", function()
	task.spawn(sellAllOnce)
end)

-- 3. 最下面：Status
UI:Status("Info", "YouTube: ValueHat")
