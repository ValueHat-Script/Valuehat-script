local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Bounce for eggs")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local TELEPORT_HEIGHT_OFFSET = 2.5
local JUMP_WAIT_SECONDS = 1.0
local LOOP_INTERVAL = 0.1
local CONTINUE_LOOP_DELAY = 0.25
local EQUIP_BEST_LOOP_DELAY = 0.5
local UPGRADE_ALL_LOOP_DELAY = 0.5
local BONUS_LOOP_DELAY = 0.08

local autoJumpEnabled = false
local isRunningJumpLoop = false
local isRunningContinueLoop = false
local jumpSessionId = 0

local equipBestEnabled = false
local isRunningEquipBestLoop = false
local equipBestSessionId = 0

local upgradeAllEnabled = false
local isRunningUpgradeAllLoop = false
local upgradeAllSessionId = 0

local trainBonusEnabled = false
local isRunningBonusLoop = false
local bonusSessionId = 0

local isSellingAllEggs = false
local isSellingAllPets = false

local function yieldFrame()
	if RunService:IsClient() then
		RunService.Heartbeat:Wait()
	else
		task.wait()
	end
end

local function waitWithCancel(duration, checkActiveFn)
	local waitUntil = os.clock() + (duration or 0)
	repeat
		yieldFrame()
	until (not checkActiveFn()) or (os.clock() >= waitUntil)
end

local function isJumpActive(sessionId)
	return autoJumpEnabled and jumpSessionId == sessionId
end

local function isEquipBestActive(sessionId)
	return equipBestEnabled and equipBestSessionId == sessionId
end

local function isUpgradeAllActive(sessionId)
	return upgradeAllEnabled and upgradeAllSessionId == sessionId
end

local function isBonusActive(sessionId)
	return trainBonusEnabled and bonusSessionId == sessionId
end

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

local function getTouchZonePart()
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		return nil
	end
	local touchZone = lobby:FindFirstChild("TouchZone")
	if not touchZone then
		return nil
	end
	if touchZone:IsA("BasePart") then
		return touchZone
	end
	if touchZone:IsA("Model") then
		if touchZone.PrimaryPart and touchZone.PrimaryPart:IsA("BasePart") then
			return touchZone.PrimaryPart
		end
		return touchZone:FindFirstChildWhichIsA("BasePart", true)
	end
	return touchZone:FindFirstChildWhichIsA("BasePart", true)
end

local function teleportToTouchZone()
	local _, hum, root = getCharacterParts()
	local zonePart = getTouchZonePart()
	if not (hum and root and zonePart and zonePart.Parent) then
		return false
	end

	if hum.Sit then
		hum.Sit = false
	end
	if hum.PlatformStand then
		hum.PlatformStand = false
	end

	local destPos = zonePart.Position + Vector3.new(0, (zonePart.Size.Y * 0.5) + TELEPORT_HEIGHT_OFFSET, 0)
	local keepRot = root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.new(destPos) * keepRot
	return true
end

local function getBounceSharedRemote(remoteName)
	local bounceShared = ReplicatedStorage:FindFirstChild("BounceShared")
	if not bounceShared then
		return nil
	end
	local remote = bounceShared:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

local function fireJumpClickRemote()
	local remote = getBounceSharedRemote("JumpRemote")
	if not remote then
		return
	end
	pcall(function()
		remote:FireServer("Click", os.clock())
	end)
end

local function fireJumpContinueRemote()
	local remote = getBounceSharedRemote("JumpRemote")
	if not remote then
		return
	end
	pcall(function()
		remote:FireServer("Continue")
	end)
end

local function fireEquipBestOnce()
	local remote = getBounceSharedRemote("PetManagerRemote")
	if remote then
		pcall(function()
			remote:FireServer("EquipBest")
		end)
	end
end

local function fireUpgradeAllOnce(sessionId)
	local trampolineRemote = getBounceSharedRemote("TrampolineRemote")
	if trampolineRemote then
		pcall(function()
			trampolineRemote:FireServer("Upgrade")
		end)
	end
	if sessionId ~= nil and not isUpgradeAllActive(sessionId) then
		return
	end
	yieldFrame()
	if sessionId ~= nil and not isUpgradeAllActive(sessionId) then
		return
	end
	local penRemote = getBounceSharedRemote("PenRemote")
	if penRemote then
		pcall(function()
			penRemote:FireServer("Upgrade")
		end)
	end
end

local function isGuiObjectVisible(guiObj)
	local cur = guiObj
	while cur and cur:IsA("GuiObject") do
		if not cur.Visible then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function fireGuiButtonSignals(btn)
	if not (btn and btn:IsA("GuiButton") and btn.Active and isGuiObjectVisible(btn)) then
		return
	end

	if type(firesignal) == "function" then
		pcall(firesignal, btn.Activated)
		pcall(firesignal, btn.MouseButton1Click)
		pcall(firesignal, btn.MouseButton1Down)
		pcall(firesignal, btn.MouseButton1Up)
	end

	local pos = btn.AbsolutePosition
	local size = btn.AbsoluteSize
	if size.X > 0 and size.Y > 0 then
		local cx = pos.X + (size.X * 0.5)
		local cy = pos.Y + (size.Y * 0.5)
		local inset = GuiService:GetGuiInset()
		local vx = cx + inset.X
		local vy = cy + inset.Y
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(vx, vy, Enum.UserInputType.MouseButton1.Value - 1, true, game, 1)
			VirtualInputManager:SendMouseButtonEvent(vx, vy, Enum.UserInputType.MouseButton1.Value - 1, false, game, 1)
		end)
	end
end

local function getBonusPopup()
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return nil
	end
	local statsGui = playerGui:FindFirstChild("StatsGui")
	if not statsGui then
		return nil
	end
	return statsGui:FindFirstChild("BonusPopup")
end

local function processBonusPopupOnce(sessionId)
	local bonusPopup = getBonusPopup()
	if not bonusPopup then
		return
	end

	if bonusPopup:IsA("GuiButton") then
		if isBonusActive(sessionId) then
			fireGuiButtonSignals(bonusPopup)
		end
	end

	for _, desc in ipairs(bonusPopup:GetDescendants()) do
		if not isBonusActive(sessionId) then
			return
		end
		if desc:IsA("GuiButton") then
			fireGuiButtonSignals(desc)
		elseif desc:IsA("ProximityPrompt") and desc.Enabled then
			if type(fireproximityprompt) == "function" then
				pcall(fireproximityprompt, desc)
			else
				pcall(function()
					desc:InputHoldBegin()
					desc:InputHoldEnd()
				end)
			end
		elseif desc:IsA("ClickDetector") then
			if type(fireclickdetector) == "function" then
				pcall(fireclickdetector, desc)
			end
		end
	end
end

local function triggerSellAllEggs()
	if isSellingAllEggs then
		return
	end
	isSellingAllEggs = true

	local ok, err = pcall(function()
		local sellRemote = getBounceSharedRemote("SellRemote")
		if sellRemote then
			sellRemote:FireServer("SellAll", "Eggs")
		end
	end)
	if not ok then
		warn("[Sell All Egg] 錯誤:", err)
	end

	isSellingAllEggs = false
end

local function triggerSellAllPets()
	if isSellingAllPets then
		return
	end
	isSellingAllPets = true

	local ok, err = pcall(function()
		local sellRemote = getBounceSharedRemote("SellRemote")
		if sellRemote then
			sellRemote:FireServer("SellAll", "Pets")
		end
	end)
	if not ok then
		warn("[Sell All Pet] 錯誤:", err)
	end

	isSellingAllPets = false
end

local function runAutoJumpLoop(sessionId)
	isRunningJumpLoop = true

	while isJumpActive(sessionId) do
		local ok, err = pcall(function()
			if not isJumpActive(sessionId) then
				return
			end
			teleportToTouchZone()
			waitWithCancel(JUMP_WAIT_SECONDS, function()
				return isJumpActive(sessionId)
			end)
			if not isJumpActive(sessionId) then
				return
			end
			fireJumpClickRemote()
		end)
		if not ok then
			warn("[Auto Jump] 錯誤:", err)
		end

		waitWithCancel(LOOP_INTERVAL, function()
			return isJumpActive(sessionId)
		end)
	end

	if jumpSessionId == sessionId then
		isRunningJumpLoop = false
	end
end

local function runBackgroundContinueLoop(sessionId)
	isRunningContinueLoop = true

	while isJumpActive(sessionId) do
		local ok, err = pcall(function()
			if isJumpActive(sessionId) then
				fireJumpContinueRemote()
			end
		end)
		if not ok then
			warn("[Auto Jump Continue] 錯誤:", err)
		end

		waitWithCancel(CONTINUE_LOOP_DELAY, function()
			return isJumpActive(sessionId)
		end)
	end

	if jumpSessionId == sessionId then
		isRunningContinueLoop = false
	end
end

local function runEquipBestLoop(sessionId)
	isRunningEquipBestLoop = true

	while isEquipBestActive(sessionId) do
		local ok, err = pcall(function()
			if isEquipBestActive(sessionId) then
				fireEquipBestOnce()
			end
		end)
		if not ok then
			warn("[Equip Best] 錯誤:", err)
		end

		waitWithCancel(EQUIP_BEST_LOOP_DELAY, function()
			return isEquipBestActive(sessionId)
		end)
	end

	if equipBestSessionId == sessionId then
		isRunningEquipBestLoop = false
	end
end

local function runUpgradeAllLoop(sessionId)
	isRunningUpgradeAllLoop = true

	while isUpgradeAllActive(sessionId) do
		local ok, err = pcall(function()
			if isUpgradeAllActive(sessionId) then
				fireUpgradeAllOnce(sessionId)
			end
		end)
		if not ok then
			warn("[Upgrade All] 錯誤:", err)
		end

		waitWithCancel(UPGRADE_ALL_LOOP_DELAY, function()
			return isUpgradeAllActive(sessionId)
		end)
	end

	if upgradeAllSessionId == sessionId then
		isRunningUpgradeAllLoop = false
	end
end

local function runTrainBonusLoop(sessionId)
	isRunningBonusLoop = true

	while isBonusActive(sessionId) do
		local ok, err = pcall(function()
			if isBonusActive(sessionId) then
				processBonusPopupOnce(sessionId)
			end
		end)
		if not ok then
			warn("[Train Bonus] 錯誤:", err)
		end

		waitWithCancel(BONUS_LOOP_DELAY, function()
			return isBonusActive(sessionId)
		end)
	end

	if bonusSessionId == sessionId then
		isRunningBonusLoop = false
	end
end

local function addUiButton(id, label, callback)
	local candidates = { "Button", "Btn", "AddButton", "CreateButton" }
	for _, methodName in ipairs(candidates) do
		if type(UI[methodName]) == "function" then
			local ok = pcall(function()
				UI[methodName](UI, id, label, callback)
			end)
			if ok then
				return
			end
		end
	end
end

UI:Toggle("AutoJumpToggle", "Auto Jump", function(enabled)
	local state = enabled == true
	autoJumpEnabled = state
	jumpSessionId += 1
	local currentSession = jumpSessionId

	if state then
		isRunningJumpLoop = false
		isRunningContinueLoop = false
		task.spawn(runAutoJumpLoop, currentSession)
		task.spawn(runBackgroundContinueLoop, currentSession)
	else
		isRunningJumpLoop = false
		isRunningContinueLoop = false
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	local state = enabled == true
	equipBestEnabled = state
	equipBestSessionId += 1
	local currentSession = equipBestSessionId

	if state then
		isRunningEquipBestLoop = false
		task.spawn(runEquipBestLoop, currentSession)
	else
		isRunningEquipBestLoop = false
	end
end)

UI:Toggle("UpgradeAllToggle", "Upgrade All", function(enabled)
	local state = enabled == true
	upgradeAllEnabled = state
	upgradeAllSessionId += 1
	local currentSession = upgradeAllSessionId

	if state then
		isRunningUpgradeAllLoop = false
		task.spawn(runUpgradeAllLoop, currentSession)
	else
		isRunningUpgradeAllLoop = false
	end
end)

UI:Toggle("AutoTrainBonusToggle", "Train Bonus", function(enabled)
	local state = enabled == true
	trainBonusEnabled = state
	bonusSessionId += 1
	local currentSession = bonusSessionId

	if state then
		isRunningBonusLoop = false
		task.spawn(runTrainBonusLoop, currentSession)
	else
		isRunningBonusLoop = false
	end
end)

addUiButton("SellAllEggButton", "Sell All Egg", function()
	task.spawn(triggerSellAllEggs)
end)

addUiButton("SellAllPetButton", "Sell All Pet", function()
	task.spawn(triggerSellAllPets)
end)

UI:Status("Status", "YT & TikTok: ValueHat")
