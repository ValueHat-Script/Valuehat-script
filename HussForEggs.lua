local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Huss for eggs")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local ZONE_LIST = {}
for i = 1, 12 do
	ZONE_LIST[#ZONE_LIST + 1] = "Zone" .. tostring(i)
end

local selectedZone = "Zone1"
local autoHussEnabled = false
local autoStealEnabled = false
local equipBestEnabled = false
local upgradeAllEnabled = false
local autoRebirthEnabled = false
local trainBonusEnabled = false

local isRunningAutoHuss = false
local isRunningAutoSteal = false
local isRunningEquipBest = false
local isRunningUpgradeAll = false
local isRunningAutoRebirth = false
local isRunningTrainBonus = false

local LOOP_DELAY = 0.25
local EQUIP_BEST_DELAY = 1
local UPGRADE_ALL_DELAY = 0.5
local AUTO_REBIRTH_DELAY = 1
local TRAIN_BONUS_DELAY = 0.5
local PROMPT_RADIUS = 5
local STEAL_WAIT_TIME = 17      -- 第一次觸發後，等幾秒再觸發第二次
local TELEPORT_SETTLE = 0.2     -- 傳送後等一下，讓伺服器收到新位置再觸發

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hum, root
end

local function zeroVelocities(char)
	if not char then
		return
	end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.AssemblyLinearVelocity = Vector3.zero
			desc.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function getObjectCFrame(obj)
	if not obj or not obj.Parent then
		return nil
	end

	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		local root = obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.CFrame
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot()
		end)
		if ok and pivot then
			return pivot
		end
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	else
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	end

	return nil
end

local function getSafeStripCFrame(fallbackCF)
	local mapFolder = Workspace:FindFirstChild("Map")
	local lobbyFolder = mapFolder and mapFolder:FindFirstChild("Lobby")
	local safeStrip = (lobbyFolder and lobbyFolder:FindFirstChild("SafeStrip"))
		or (mapFolder and mapFolder:FindFirstChild("SafeStrip", true))
		or Workspace:FindFirstChild("SafeStrip", true)

	if safeStrip then
		if safeStrip:IsA("BasePart") then
			return safeStrip.CFrame * CFrame.new(0, (safeStrip.Size.Y * 0.5) + 3, 0)
		end
		local baseCF = getObjectCFrame(safeStrip)
		if baseCF then
			return baseCF * CFrame.new(0, 3, 0)
		end
	end

	return fallbackCF
end

local function getZoneFolder(zoneName)
	local gameFolder = Workspace:FindFirstChild("Game")
	local eggsFolder = gameFolder and gameFolder:FindFirstChild("Eggs")
	return eggsFolder and eggsFolder:FindFirstChild(zoneName) or nil
end

local function pickRandomZoneModel(zoneName)
	local zoneFolder = getZoneFolder(zoneName)
	if not zoneFolder then
		return nil
	end

	local candidates = {}
	for _, child in ipairs(zoneFolder:GetChildren()) do
		if child:IsA("Model") and getObjectCFrame(child) ~= nil then
			candidates[#candidates + 1] = child
		end
	end

	if #candidates == 0 then
		return nil
	end

	return candidates[math.random(1, #candidates)]
end

local function teleportToCFrame(targetCF)
	local char, hum, root = getCharacterParts()
	if not targetCF or not char or not hum or not root then
		return
	end

	pcall(function()
		if hum.Sit then
			hum.Sit = false
		end
		zeroVelocities(char)
		root.CFrame = targetCF
		zeroVelocities(char)
	end)
end

-- 固定在指定位置：每幀設定位置並清速度，避免被重力或碰撞推走。回傳 stop 函式
local function holdPosition(cf)
	local _, _, r0 = getCharacterParts()
	if not r0 then
		return function() end
	end
	local pos = cf.Position
	local rot = r0.CFrame.Rotation

	local conn = RunService.Heartbeat:Connect(function()
		local _, _, r = getCharacterParts()
		if not r then
			return
		end
		r.CFrame = CFrame.new(pos) * rot
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end)

	return function()
		conn:Disconnect()
	end
end

local function getPromptWorldPosition(prompt)
	local parent = prompt.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent and parent:IsA("Model") then
		local cf = getObjectCFrame(parent)
		if cf then
			return cf.Position
		end
	end
	local _, _, r = getCharacterParts()
	return r and r.Position or nil
end

local function triggerSinglePrompt(prompt)
	pcall(function()
		if type(fireproximityprompt) == "function" then
			fireproximityprompt(prompt)
		else
			prompt:InputHoldBegin()
			task.wait(math.max(prompt.HoldDuration, 0.05))
			prompt:InputHoldEnd()
		end
	end)
end

local function triggerNearbyPrompts(radius, targetModel)
	local _, _, root = getCharacterParts()
	if not root then
		return
	end
	local centerPos = root.Position

	local searchRoots = {}
	if targetModel and targetModel.Parent then
		searchRoots[#searchRoots + 1] = targetModel
	end
	local zoneFolder = getZoneFolder(selectedZone)
	if zoneFolder then
		searchRoots[#searchRoots + 1] = zoneFolder
	end
	local gameFolder = Workspace:FindFirstChild("Game")
	if gameFolder then
		searchRoots[#searchRoots + 1] = gameFolder
	end

	local triggeredSet = {}
	for _, rootObj in ipairs(searchRoots) do
		for _, desc in ipairs(rootObj:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Enabled and not triggeredSet[desc] then
				local pPos = getPromptWorldPosition(desc)
				if pPos and (pPos - centerPos).Magnitude <= radius then
					triggeredSet[desc] = true
					triggerSinglePrompt(desc)
				end
			end
		end
	end
end

local function fireBattleTap()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local battleTap = remotes and remotes:FindFirstChild("BattleTap")
	if not battleTap then
		return
	end

	pcall(function()
		if battleTap:IsA("RemoteEvent") then
			battleTap:FireServer(math.huge)
		elseif battleTap:IsA("RemoteFunction") then
			battleTap:InvokeServer(math.huge)
		end
	end)
end

local function invokeEquipBest()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local equipBest = remotes and remotes:FindFirstChild("EquipBest")
	if not equipBest then
		return
	end

	pcall(function()
		if equipBest:IsA("RemoteFunction") then
			equipBest:InvokeServer()
		elseif equipBest:IsA("RemoteEvent") then
			equipBest:FireServer()
		end
	end)
end

local function fireSignBuy(targetName)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local signBuy = remotes and remotes:FindFirstChild("SignBuy")
	if not signBuy then
		return
	end

	pcall(function()
		if signBuy:IsA("RemoteEvent") then
			signBuy:FireServer(targetName)
		elseif signBuy:IsA("RemoteFunction") then
			signBuy:InvokeServer(targetName)
		end
	end)
end

local function invokeRebirth()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local rebirth = remotes and remotes:FindFirstChild("Rebirth")
	if not rebirth then
		return
	end

	pcall(function()
		if rebirth:IsA("RemoteFunction") then
			rebirth:InvokeServer()
		elseif rebirth:IsA("RemoteEvent") then
			rebirth:FireServer()
		end
	end)
end

local function activateGuiButton(btn)
	if not btn or not btn:IsA("GuiButton") then
		return
	end
	if btn.Visible == false or btn.Active == false then
		return
	end

	pcall(function()
		if type(firesignal) == "function" then
			firesignal(btn.MouseButton1Click)
			firesignal(btn.Activated)
		end
	end)
	pcall(function()
		btn:Activate()
	end)
end

local function triggerTrainBonus()
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	local hussGui = playerGui:FindFirstChild("HussCourtX2")
	if not hussGui then
		return
	end
	if hussGui:IsA("LayerCollector") and not hussGui.Enabled then
		return
	end

	local rootFrame = hussGui:FindFirstChild("Root")
	if rootFrame and rootFrame:IsA("GuiObject") and not rootFrame.Visible then
		return
	end

	local target = (rootFrame and rootFrame:FindFirstChild("X2")) or hussGui:FindFirstChild("X2", true)
	if not target then
		return
	end

	if target:IsA("GuiButton") then
		activateGuiButton(target)
	else
		local innerBtn = target:FindFirstChildWhichIsA("GuiButton", true)
		if innerBtn then
			activateGuiButton(innerBtn)
		end
	end
end

-- 可中斷等待：等滿回傳 true，中途被中斷回傳 false
local function waitInterruptible(seconds, shouldContinueFn)
	local tStart = os.clock()
	while (os.clock() - tStart) < seconds do
		if shouldContinueFn and not shouldContinueFn() then
			return false
		end
		task.wait(0.05)
	end
	return true
end

local function runAutoHussLoop()
	if isRunningAutoHuss then
		return
	end
	isRunningAutoHuss = true

	while autoHussEnabled do
		fireBattleTap()
		task.wait()
	end

	isRunningAutoHuss = false
end

-- Auto Steal：傳送到 Model -> 觸發周圍 Prompt -> 等 10 秒 -> 再觸發一次 -> 傳回 SafeStrip
local function runAutoStealLoop()
	if isRunningAutoSteal then
		return
	end
	isRunningAutoSteal = true

	while autoStealEnabled do
		local targetModel = pickRandomZoneModel(selectedZone)
		local targetCF = targetModel and getObjectCFrame(targetModel)
		local _, _, startRoot = getCharacterParts()

		if targetModel and targetCF and startRoot then
			local fallbackCF = startRoot.CFrame
			local destCF = targetCF * CFrame.new(0, 3, 4)

			-- 1. 傳送到 Model，並固定在原地
			teleportToCFrame(destCF)
			local stopHold = holdPosition(destCF)
			task.wait(TELEPORT_SETTLE)

			-- 2. 第一次觸發周圍 Prompt
			triggerNearbyPrompts(PROMPT_RADIUS, targetModel)

			-- 3. 等 10 秒，再觸發一次
			local waited = waitInterruptible(STEAL_WAIT_TIME, function()
				return autoStealEnabled
			end)
			if waited then
				triggerNearbyPrompts(PROMPT_RADIUS, targetModel)
			end

			-- 4. 傳回 SafeStrip（就算中途關閉開關也會回去）
			stopHold()
			local returnCF = getSafeStripCFrame(fallbackCF)
			if returnCF then
				teleportToCFrame(returnCF)
			end
		end

		task.wait(LOOP_DELAY)
	end

	isRunningAutoSteal = false
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		invokeEquipBest()
		if not waitInterruptible(EQUIP_BEST_DELAY, function()
			return equipBestEnabled
		end) then
			break
		end
	end

	isRunningEquipBest = false
end

local function runUpgradeAllLoop()
	if isRunningUpgradeAll then
		return
	end
	isRunningUpgradeAll = true

	while upgradeAllEnabled do
		fireSignBuy("Court")
		if not upgradeAllEnabled then
			break
		end
		fireSignBuy("Pen")

		if not waitInterruptible(UPGRADE_ALL_DELAY, function()
			return upgradeAllEnabled
		end) then
			break
		end
	end

	isRunningUpgradeAll = false
end

local function runAutoRebirthLoop()
	if isRunningAutoRebirth then
		return
	end
	isRunningAutoRebirth = true

	while autoRebirthEnabled do
		invokeRebirth()
		if not waitInterruptible(AUTO_REBIRTH_DELAY, function()
			return autoRebirthEnabled
		end) then
			break
		end
	end

	isRunningAutoRebirth = false
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		triggerTrainBonus()
		if not waitInterruptible(TRAIN_BONUS_DELAY, function()
			return trainBonusEnabled
		end) then
			break
		end
	end

	isRunningTrainBonus = false
end

UI:Dropdown("SelectZoneDropdown", "Select Zone", ZONE_LIST, function(selected)
	selectedZone = selected
end)

UI:Toggle("AutoHussToggle", "Auto Huss", function(enabled)
	autoHussEnabled = enabled
	if enabled and not isRunningAutoHuss then
		task.spawn(runAutoHussLoop)
	end
end)

UI:Toggle("AutoStealToggle", "Auto Steal", function(enabled)
	autoStealEnabled = enabled
	if enabled and not isRunningAutoSteal then
		task.spawn(runAutoStealLoop)
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	equipBestEnabled = enabled
	if enabled and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end)

UI:Toggle("UpgradeAllToggle", "Upgrade All", function(enabled)
	upgradeAllEnabled = enabled
	if enabled and not isRunningUpgradeAll then
		task.spawn(runUpgradeAllLoop)
	end
end)

UI:Toggle("AutoRebirthToggle", "Auto Rebirth", function(enabled)
	autoRebirthEnabled = enabled
	if enabled and not isRunningAutoRebirth then
		task.spawn(runAutoRebirthLoop)
	end
end)

UI:Toggle("TrainBonusToggle", "Train Bonus", function(enabled)
	trainBonusEnabled = enabled
	if enabled and not isRunningTrainBonus then
		task.spawn(runTrainBonusLoop)
	end
end)

UI:Status("Status", "Tik Tok: ValueHat")
