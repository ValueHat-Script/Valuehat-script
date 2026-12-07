local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Catch a Sandworm")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local instantWormEnabled = false
local equipBestEnabled = false
local upgradeAllEnabled = false
local trainBonusEnabled = false

local isRunningInstantWorm = false
local isRunningEquipBest = false
local isRunningUpgradeAll = false
local isRunningTrainBonus = false

local LOOP_DELAY = 0.25

local function getActionRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		return nil
	end
	local action = remotes:FindFirstChild("Action")
	if action and action:IsA("RemoteEvent") then
		return action
	end
	return nil
end

local function getBonusTapButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local hud = playerGui:FindFirstChild("Hud")
	local bonus = hud and hud:FindFirstChild("Bonus")
	local tap = bonus and bonus:FindFirstChild("Tap")
	return tap
end

local function fireGuiButton(btn)
	if not btn then
		return false
	end

	local ok = pcall(function()
		if type(firesignal) == "function" then
			if btn:IsA("GuiButton") then
				for _, sigName in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
					local sig = btn[sigName]
					if sig then
						pcall(firesignal, sig)
					end
				end
			end
		elseif btn:IsA("ImageButton") or btn:IsA("TextButton") then
			btn:Activate()
		end
	end)

	return ok
end

local function runInstantWormLoop()
	if isRunningInstantWorm then
		return
	end
	isRunningInstantWorm = true

	while instantWormEnabled do
		local actionRemote = getActionRemote()
		if actionRemote then
			pcall(function()
				actionRemote:FireServer("Land", math.huge, false, 1)
			end)
		end
		task.wait(LOOP_DELAY)
	end

	isRunningInstantWorm = false
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		local actionRemote = getActionRemote()
		if actionRemote then
			pcall(function()
				actionRemote:FireServer("EquipBest")
			end)
		end
		task.wait(LOOP_DELAY)
	end

	isRunningEquipBest = false
end

local function runUpgradeAllLoop()
	if isRunningUpgradeAll then
		return
	end
	isRunningUpgradeAll = true

	while upgradeAllEnabled do
		local actionRemote = getActionRemote()
		if actionRemote then
			pcall(function()
				actionRemote:FireServer("UpgradeRack")
				actionRemote:FireServer("UpgradePen")
			end)
		end
		task.wait(LOOP_DELAY)
	end

	isRunningUpgradeAll = false
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		local tapBtn = getBonusTapButton()
		if tapBtn then
			fireGuiButton(tapBtn)
		end
		task.wait(LOOP_DELAY)
	end

	isRunningTrainBonus = false
end

local function onInstantWormToggle(state)
	instantWormEnabled = state
	if state and not isRunningInstantWorm then
		task.spawn(runInstantWormLoop)
	end
end

local function onEquipBestToggle(state)
	equipBestEnabled = state
	if state and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end

local function onUpgradeAllToggle(state)
	upgradeAllEnabled = state
	if state and not isRunningUpgradeAll then
		task.spawn(runUpgradeAllLoop)
	end
end

local function onTrainBonusToggle(state)
	trainBonusEnabled = state
	if state and not isRunningTrainBonus then
		task.spawn(runTrainBonusLoop)
	end
end

UI:Toggle("InstantWormToggle", "Instant Worm", onInstantWormToggle)
UI:Toggle("EquipBestToggle", "Equip Best", onEquipBestToggle)
UI:Toggle("UpgradeAllToggle", "Upgrade All", onUpgradeAllToggle)
UI:Toggle("TrainBonusToggle", "Train Bonus", onTrainBonusToggle)
UI:Status("Status", "Tik Tok: ValueHat")
