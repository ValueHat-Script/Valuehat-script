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
local VirtualInputManager = pcall(game.GetService, game, "VirtualInputManager") and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer

local UI = ValueHatUI.Init("Throw powers for superheros")

local THROW_POWER = 0.9446750843606827
local INSTANT_HERO_STEP_DELAY = 0.05
local INSTANT_HERO_CYCLE_DELAY = 0.1
local EQUIP_BEST_COOLDOWN = 2
local UPGRADE_ALL_STEP_DELAY = 0.1
local UPGRADE_ALL_COOLDOWN = 1
local TRAIN_BONUS_COOLDOWN = 0.25

local instantHeroEnabled = false
local instantHeroThread = nil

local equipBestEnabled = false
local equipBestThread = nil

local upgradeAllEnabled = false
local upgradeAllThread = nil

local trainBonusEnabled = false
local trainBonusThread = nil

local isSellingAll = false

local cachedRemotes = nil

local function getRemotesFolder()
	if cachedRemotes and cachedRemotes.Parent then
		return cachedRemotes
	end
	cachedRemotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:FindFirstChild("Remotes", true)
	return cachedRemotes
end

local function getRemoteFunction(name)
	local remotes = getRemotesFolder()
	local rf = remotes and remotes:FindFirstChild(name, true)
	if rf and rf:IsA("RemoteFunction") then
		return rf
	end
	return nil
end

local function invokeRemote(name, ...)
	local rf = getRemoteFunction(name)
	if not rf then
		return
	end
	local args = { ... }
	pcall(function()
		rf:InvokeServer(table.unpack(args))
	end)
end

local function getFireSignalFn()
	if typeof(firesignal) == "function" then
		return firesignal
	end
	if typeof(getgenv) == "function" then
		local env = getgenv()
		if env and typeof(env.firesignal) == "function" then
			return env.firesignal
		end
	end
	return nil
end

local function getTrainBonusButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local seq = playerGui and playerGui:FindFirstChild("TrainingSequence")
	local layer = seq and seq:FindFirstChild("TapBonusLayer")
	local target = layer and layer:FindFirstChild("TapBonus")
	if not target then
		return nil
	end
	if target:IsA("GuiButton") then
		return target
	end
	return target:FindFirstChildWhichIsA("GuiButton", true)
end

local function isGuiActuallyVisible(guiObject)
	local current = guiObject
	while current and current ~= LocalPlayer do
		if current:IsA("ScreenGui") and not current.Enabled then
			return false
		end
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return true
end

local function triggerGuiButton(button)
	if not button or not button:IsA("GuiButton") then
		return
	end
	if not isGuiActuallyVisible(button) then
		return
	end

	local fireSig = getFireSignalFn()
	if fireSig then
		pcall(fireSig, button.Activated)
		pcall(fireSig, button.MouseButton1Click)
		return
	end

	local pos = button.AbsolutePosition + button.AbsoluteSize * 0.5
	local camera = Workspace.CurrentCamera
	local x = math.floor(pos.X)
	local y = math.floor(pos.Y)

	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseMoveEvent(x, y, game)
			task.wait(0.02)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.04)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		return
	end

	local okUser, vu = pcall(function()
		return game:GetService("VirtualUser")
	end)
	if okUser and vu then
		pcall(function()
			vu:CaptureController()
			vu:ClickButton1(Vector2.new(x, y), camera)
		end)
	end
end

local function runInstantHeroCycle()
	invokeRemote("Throw_Start")
	if not instantHeroEnabled then
		return
	end
	task.wait(INSTANT_HERO_STEP_DELAY)

	invokeRemote("Throw_Resolve", THROW_POWER)
	if not instantHeroEnabled then
		return
	end
	task.wait(INSTANT_HERO_STEP_DELAY)

	invokeRemote("Throw_Complete")
end

local function runUpgradeAllCycle()
	invokeRemote("Plot_UpgradeFence")
	if not upgradeAllEnabled then
		return
	end
	task.wait(UPGRADE_ALL_STEP_DELAY)

	invokeRemote("Stand_Upgrade")
end

local function sellAllOnce()
	if isSellingAll then
		return
	end
	isSellingAll = true

	local ok, err = pcall(function()
		invokeRemote("Plot_SellAll")
	end)

	isSellingAll = false
	if not ok then
		warn("[SellAll]", err)
	end
end

local function setInstantHero(enabled)
	instantHeroEnabled = enabled

	if instantHeroThread then
		pcall(task.cancel, instantHeroThread)
		instantHeroThread = nil
	end

	if not enabled then
		return
	end

	instantHeroThread = task.spawn(function()
		while instantHeroEnabled do
			runInstantHeroCycle()
			task.wait(INSTANT_HERO_CYCLE_DELAY)
		end
	end)
end

local function setEquipBest(enabled)
	equipBestEnabled = enabled

	if equipBestThread then
		pcall(task.cancel, equipBestThread)
		equipBestThread = nil
	end

	if not enabled then
		return
	end

	equipBestThread = task.spawn(function()
		while equipBestEnabled do
			invokeRemote("Plot_EquipBest")
			task.wait(EQUIP_BEST_COOLDOWN)
		end
	end)
end

local function setUpgradeAll(enabled)
	upgradeAllEnabled = enabled

	if upgradeAllThread then
		pcall(task.cancel, upgradeAllThread)
		upgradeAllThread = nil
	end

	if not enabled then
		return
	end

	upgradeAllThread = task.spawn(function()
		while upgradeAllEnabled do
			runUpgradeAllCycle()
			task.wait(UPGRADE_ALL_COOLDOWN)
		end
	end)
end

local function setTrainBonus(enabled)
	trainBonusEnabled = enabled

	if trainBonusThread then
		pcall(task.cancel, trainBonusThread)
		trainBonusThread = nil
	end

	if not enabled then
		return
	end

	trainBonusThread = task.spawn(function()
		while trainBonusEnabled do
			local btn = getTrainBonusButton()
			if btn then
				triggerGuiButton(btn)
			end
			task.wait(TRAIN_BONUS_COOLDOWN)
		end
	end)
end

UI:Toggle("InstantHero", "Instant Heros", setInstantHero)
UI:Toggle("EquipBest", "Equip Best", setEquipBest)
UI:Toggle("UpgradeAll", "Upgrade All", setUpgradeAll)
UI:Toggle("TrainBonus", "Train Bonus", setTrainBonus)
UI:Button("SellAll", "Sell All", function()
	task.spawn(sellAllOnce)
end)
UI:Status("Info", "YouTube: ValueHat")
