local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Kick For Footballers")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local instantFootballerEnabled = false
local equipBestEnabled = false
local upgradeAllEnabled = false
local trainBonusEnabled = false

local isRunningInstantFootballer = false
local isRunningEquipBest = false
local isRunningUpgradeAll = false
local isRunningTrainBonus = false

local LOOP_DELAY = 0.05
local EQUIP_BEST_DELAY = 0.25
local UPGRADE_ALL_DELAY = 0.25
local TRAIN_BONUS_DELAY = 0.1

local function getRemotesFolder()
	return ReplicatedStorage:FindFirstChild("Remotes")
end

local function getThrowRemotes()
	local remotes = getRemotesFolder()
	if not remotes then
		return nil, nil, nil
	end
	return
		remotes:FindFirstChild("Throw_Start"),
		remotes:FindFirstChild("Throw_Resolve"),
		remotes:FindFirstChild("Throw_Complete")
end

local function getPlotEquipBestRemote()
	local remotes = getRemotesFolder()
	if not remotes then
		return nil
	end
	return remotes:FindFirstChild("Plot_EquipBest")
end

local function getUpgradeRemotes()
	local remotes = getRemotesFolder()
	if not remotes then
		return nil, nil
	end
	return
		remotes:FindFirstChild("Plot_UpgradeFence"),
		remotes:FindFirstChild("Stand_Upgrade")
end

local function getTapBonusButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local trainingSeq = playerGui:FindFirstChild("TrainingSequence")
	local tapBonusLayer = trainingSeq and trainingSeq:FindFirstChild("TapBonusLayer")
	local tapBonus = tapBonusLayer and tapBonusLayer:FindFirstChild("TapBonus")
	return tapBonus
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

local function invokeRemoteSafe(remote, ...)
	if not remote then
		return
	end
	local args = { ... }
	pcall(function()
		if remote:IsA("RemoteFunction") then
			remote:InvokeServer(table.unpack(args))
		elseif remote:IsA("RemoteEvent") then
			remote:FireServer(table.unpack(args))
		end
	end)
end

local function runInstantFootballerLoop()
	if isRunningInstantFootballer then
		return
	end
	isRunningInstantFootballer = true

	while instantFootballerEnabled do
		local throwStart, throwResolve, throwComplete = getThrowRemotes()

		if instantFootballerEnabled and throwStart then
			invokeRemoteSafe(throwStart)
		end
		if instantFootballerEnabled and throwResolve then
			invokeRemoteSafe(throwResolve, 1)
		end
		if instantFootballerEnabled and throwComplete then
			invokeRemoteSafe(throwComplete)
		end

		task.wait(LOOP_DELAY)
	end

	isRunningInstantFootballer = false
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		local plotEquipBest = getPlotEquipBestRemote()
		if equipBestEnabled and plotEquipBest then
			invokeRemoteSafe(plotEquipBest)
		end

		task.wait(EQUIP_BEST_DELAY)
	end

	isRunningEquipBest = false
end

local function runUpgradeAllLoop()
	if isRunningUpgradeAll then
		return
	end
	isRunningUpgradeAll = true

	while upgradeAllEnabled do
		local plotUpgradeFence, standUpgrade = getUpgradeRemotes()

		if upgradeAllEnabled and plotUpgradeFence then
			invokeRemoteSafe(plotUpgradeFence)
		end
		if upgradeAllEnabled and standUpgrade then
			invokeRemoteSafe(standUpgrade)
		end

		task.wait(UPGRADE_ALL_DELAY)
	end

	isRunningUpgradeAll = false
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		local tapBonus = getTapBonusButton()
		if tapBonus then
			fireGuiButton(tapBonus)
		end

		task.wait(TRAIN_BONUS_DELAY)
	end

	isRunningTrainBonus = false
end

local function onInstantFootballerToggle(state)
	instantFootballerEnabled = state
	if state and not isRunningInstantFootballer then
		task.spawn(runInstantFootballerLoop)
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

UI:Toggle("InstantFootballerToggle", "Instant Footballer", onInstantFootballerToggle)
UI:Toggle("EquipBestToggle", "Equip Best", onEquipBestToggle)
UI:Toggle("UpgradeAllToggle", "Upgrade All", onUpgradeAllToggle)
UI:Toggle("TrainBonusToggle", "Train Bonus", onTrainBonusToggle)
UI:Status("Status", "Tik Tok: ValueHat")
