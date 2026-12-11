local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Chop a Tree And Grow an Egg")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local ZONE_LIST = {}
for i = 1, 22 do
	ZONE_LIST[#ZONE_LIST + 1] = "Zone" .. tostring(i)
end

local selectedZone = "Zone1"
local selectedCollectZone = "Zone1"

local autoTreeEnabled = false
local collectFruitEnabled = false
local equipBestEnabled = false
local upgradeBaseEnabled = false
local upgradeTrainerEnabled = false

local isRunningAutoTree = false
local isRunningCollectFruit = false
local isRunningEquipBest = false
local isRunningUpgradeBase = false
local isRunningUpgradeTrainer = false

local lastChoppedTree = nil

local TWEEN_SPEED = 40
local LOOP_DELAY = 1
local PROMPT_RADIUS = 7
local RETURN_POS = Vector3.new(70, 3, 2)
local EQUIP_BEST_DELAY = 1.5
local UPGRADE_BASE_DELAY = 1.5
local UPGRADE_TRAINER_DELAY = 1.5   -- Upgrade Trainer 發送間隔（秒）
local ZONE1_FRUIT_NAME = "Apple"
local ARRIVE_DIST = 1     -- 距離這麼近就直接到位，不做 tween
local MIN_MOVE_TIME = 0.08  -- 最短移動時間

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

local function getHitboxPart(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return nil
	end
	local hitbox = model:FindFirstChild("Hitbox")
	if hitbox and hitbox:IsA("BasePart") and hitbox.Parent == model then
		return hitbox
	end
	return nil
end

local function getModelTargetCFrame(obj)
	if not obj or not obj.Parent then
		return nil
	end

	local baseCF = nil
	local hitbox = obj:IsA("Model") and getHitboxPart(obj) or nil
	if hitbox then
		baseCF = hitbox.CFrame
	else
		baseCF = getObjectCFrame(obj)
	end

	if not baseCF then
		return nil
	end

	return baseCF * CFrame.new(0, 3, 4)
end

local function isValidTreeModel(item, zoneName)
	if not item or not item.Parent then
		return false
	end
	if not item:IsA("Model") then
		return false
	end
	if not getHitboxPart(item) then
		return false
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	local treeZones = lobby and lobby:FindFirstChild("TreeZones")
	local zoneFolder = treeZones and treeZones:FindFirstChild(zoneName)
	local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees")
	if not treesFolder or item.Parent ~= treesFolder then
		return false
	end
	return getModelTargetCFrame(item) ~= nil
end

local function hasAvailableTreesInZone(zoneName)
	local lobby = Workspace:FindFirstChild("Lobby")
	local treeZones = lobby and lobby:FindFirstChild("TreeZones")
	local zoneFolder = treeZones and treeZones:FindFirstChild(zoneName)
	local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees")
	if not treesFolder then
		return false
	end

	for _, child in ipairs(treesFolder:GetChildren()) do
		if isValidTreeModel(child, zoneName) then
			return true
		end
	end

	return false
end

local function shouldPrioritizeChopping()
	return autoTreeEnabled and hasAvailableTreesInZone(selectedZone)
end

local function pickRandomTreeModel(zoneName, excludeModel)
	local lobby = Workspace:FindFirstChild("Lobby")
	local treeZones = lobby and lobby:FindFirstChild("TreeZones")
	local zoneFolder = treeZones and treeZones:FindFirstChild(zoneName)
	local treesFolder = zoneFolder and zoneFolder:FindFirstChild("Trees")
	if not treesFolder then
		return nil
	end

	local otherCandidates = {}
	local fallbackCandidates = {}

	for _, child in ipairs(treesFolder:GetChildren()) do
		if isValidTreeModel(child, zoneName) then
			fallbackCandidates[#fallbackCandidates + 1] = child
			if child ~= excludeModel then
				otherCandidates[#otherCandidates + 1] = child
			end
		end
	end

	if #otherCandidates > 0 then
		return otherCandidates[math.random(1, #otherCandidates)]
	end

	if #fallbackCandidates > 0 then
		return fallbackCandidates[math.random(1, #fallbackCandidates)]
	end

	return nil
end

local function getZoneGroundAnchor(zoneName)
	local lobby = Workspace:FindFirstChild("Lobby")
	local treeZones = lobby and lobby:FindFirstChild("TreeZones")
	local zoneFolder = treeZones and treeZones:FindFirstChild(zoneName)
	local ground = zoneFolder and zoneFolder:FindFirstChild("Ground")
	if not ground then
		return nil
	end
	return getObjectCFrame(ground)
end

local function detectFruitZone(fruitModel)
	local fruitCF = getObjectCFrame(fruitModel)
	if not fruitCF then
		return nil
	end

	local bestZone = nil
	local bestDist = math.huge

	for _, zoneName in ipairs(ZONE_LIST) do
		local groundCF = getZoneGroundAnchor(zoneName)
		if groundCF then
			local dist = (fruitCF.Position - groundCF.Position).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestZone = zoneName
			end
		end
	end

	return bestZone
end

local function isValidFruitModel(item, zoneName)
	local groundFruits = Workspace:FindFirstChild("GroundFruits")
	if not item or not item.Parent or not groundFruits or item.Parent ~= groundFruits then
		return false
	end
	if not item:IsA("Model") then
		return false
	end
	if getObjectCFrame(item) == nil then
		return false
	end
	if zoneName == "Zone1" then
		return item.Name == ZONE1_FRUIT_NAME
	end
	return detectFruitZone(item) == zoneName
end

local function pickTargetFruitModel(zoneName)
	local groundFruits = Workspace:FindFirstChild("GroundFruits")
	if not groundFruits then
		return nil
	end

	for _, child in ipairs(groundFruits:GetChildren()) do
		if isValidFruitModel(child, zoneName) then
			return child
		end
	end

	return nil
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

-- ==================== 防抖動移動 ====================

-- 角色鎖定：移動 / 停留期間關碰撞與 PlatformStand，結束後還原（可巢狀呼叫）
local lock = { count = 0, parts = {}, conn = nil, hum = nil, prevPS = false }

local function lockCharacter()
	lock.count += 1
	if lock.count > 1 then
		return
	end
	local char, hum = getCharacterParts()
	if not char then
		return
	end
	lock.hum, lock.prevPS = hum, hum.PlatformStand
	hum.PlatformStand = true
	lock.parts = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			lock.parts[d] = true
		end
	end
	lock.conn = RunService.Stepped:Connect(function()
		for p in pairs(lock.parts) do
			if p.Parent then
				p.CanCollide = false
			end
		end
	end)
end

local function unlockCharacter()
	lock.count = math.max(0, lock.count - 1)
	if lock.count > 0 then
		return
	end
	if lock.conn then
		lock.conn:Disconnect()
		lock.conn = nil
	end
	for p in pairs(lock.parts) do
		if p.Parent then
			p.CanCollide = true
		end
	end
	lock.parts = {}
	if lock.hum and lock.hum.Parent then
		lock.hum.PlatformStand = lock.prevPS
	end
	lock.hum = nil
end

-- 移動：固定朝向、固定速度，每幀套用位置並清速度；回傳是否成功抵達
local function tweenToCFrameOnce(destCF, shouldContinueFn)
	local char, hum, root = getCharacterParts()
	if not (destCF and char and root) then
		return false
	end

	if hum.Sit then
		hum.Sit = false
		task.wait()
	end
	char, hum, root = getCharacterParts()
	if not root then
		return false
	end

	local startPos = root.Position
	local rot = root.CFrame.Rotation                    -- 保持目前朝向，避免突然轉向
	local goalCF = CFrame.new(destCF.Position) * rot
	local dist = (goalCF.Position - startPos).Magnitude

	if dist <= ARRIVE_DIST then
		root.CFrame = goalCF
		root.AssemblyLinearVelocity = Vector3.zero
		return true
	end

	local duration = math.max(dist / math.max(TWEEN_SPEED, 1), MIN_MOVE_TIME)
	local alpha = Instance.new("NumberValue")
	local tween = TweenService:Create(alpha, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Value = 1 })

	local done, cancelled = false, false
	local completedConn = tween.Completed:Connect(function()
		done = true
	end)

	lockCharacter()
	local stepConn = RunService.Heartbeat:Connect(function()
		local _, _, r = getCharacterParts()
		if not r or (shouldContinueFn and not shouldContinueFn()) then
			cancelled = true
			tween:Cancel()
			return
		end
		r.CFrame = CFrame.new(startPos:Lerp(goalCF.Position, alpha.Value)) * rot
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end)

	tween:Play()
	while not done do
		RunService.Heartbeat:Wait()
	end

	stepConn:Disconnect()
	completedConn:Disconnect()
	alpha:Destroy()

	if not cancelled then
		local _, _, r = getCharacterParts()
		if r then
			r.CFrame = goalCF                             -- 精準落在終點
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end
	unlockCharacter()
	return not cancelled
end

-- 防抖動停留：每幀固定在同一點並清速度，不會被重力慢慢拉走再瞬間拉回
local function holdAt(getCF, continueFn)
	local _, _, r0 = getCharacterParts()
	if not r0 then
		return
	end
	local rot = r0.CFrame.Rotation
	local cf0 = getCF()
	local pos = cf0 and cf0.Position or r0.Position

	lockCharacter()
	local conn = RunService.Heartbeat:Connect(function()
		local _, _, r = getCharacterParts()
		if not r then
			return
		end
		r.CFrame = CFrame.new(pos) * rot
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end)

	while continueFn() do
		task.wait(0.1)
		local cf = getCF()
		if cf then
			pos = cf.Position
		end
	end

	conn:Disconnect()
	unlockCharacter()
end

-- ==================== Prompt ====================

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

local function triggerNearbyPrompts(centerPos, fruitModel, radius)
	local groundFruits = Workspace:FindFirstChild("GroundFruits")
	local searchRoots = {}
	if fruitModel and fruitModel.Parent then
		searchRoots[#searchRoots + 1] = fruitModel
	end
	if groundFruits then
		searchRoots[#searchRoots + 1] = groundFruits
	end

	local triggered = false
	for _, rootObj in ipairs(searchRoots) do
		for _, desc in ipairs(rootObj:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Enabled then
				local pPos = getPromptWorldPosition(desc)
				local _, _, r = getCharacterParts()
				local refPos = centerPos or (r and r.Position)
				if pPos and refPos and (pPos - refPos).Magnitude <= radius then
					triggerSinglePrompt(desc)
					triggered = true
				end
			end
		end
	end
	return triggered
end

-- ==================== Auto Chop ====================

local function holdAtTreeUntilHitboxGone(targetTree, activeZone)
	holdAt(
		function()
			return getModelTargetCFrame(targetTree)
		end,
		function()
			return autoTreeEnabled and (selectedZone == activeZone) and isValidTreeModel(targetTree, activeZone)
		end
	)
end

local function fireEggGameRemote(remoteName, ...)
	local eggGame = ReplicatedStorage:FindFirstChild("EggGame")
	local remotes = eggGame and eggGame:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild(remoteName)
	if not remote then
		return
	end

	local args = { ... }
	pcall(function()
		if remote:IsA("RemoteEvent") then
			remote:FireServer(table.unpack(args))
		elseif remote:IsA("RemoteFunction") then
			remote:InvokeServer(table.unpack(args))
		end
	end)
end

local function runAutoTreeLoop()
	if isRunningAutoTree then
		return
	end
	isRunningAutoTree = true

	while autoTreeEnabled do
		local activeZone = selectedZone
		local targetTree = pickRandomTreeModel(activeZone, lastChoppedTree)
		if targetTree then
			local destCF = getModelTargetCFrame(targetTree)
			if destCF then
				tweenToCFrameOnce(destCF, function()
					return autoTreeEnabled and (selectedZone == activeZone) and isValidTreeModel(targetTree, activeZone)
				end)
				holdAtTreeUntilHitboxGone(targetTree, activeZone)
				if not isValidTreeModel(targetTree, activeZone) then
					lastChoppedTree = targetTree
				end
			end
		else
			lastChoppedTree = nil
		end
		task.wait(LOOP_DELAY)
	end

	isRunningAutoTree = false
end

-- ==================== Collect Fruit ====================

local function runCollectFruitLoop()
	if isRunningCollectFruit then
		return
	end
	isRunningCollectFruit = true

	while collectFruitEnabled do
		if shouldPrioritizeChopping() then
			task.wait(LOOP_DELAY)
			continue
		end

		local activeZone = selectedCollectZone
		local fruitModel = pickTargetFruitModel(activeZone)

		if fruitModel then
			local _, _, startRoot = getCharacterParts()
			local lookVec = startRoot and startRoot.CFrame.LookVector or Vector3.new(0, 0, -1)
			local returnCF = CFrame.lookAt(RETURN_POS, RETURN_POS + lookVec)
			local fruitCF = getObjectCFrame(fruitModel)

			if fruitCF then
				local approachCF = fruitCF * CFrame.new(0, 2, 2)
				tweenToCFrameOnce(approachCF, function()
					return collectFruitEnabled
						and not shouldPrioritizeChopping()
						and (selectedCollectZone == activeZone)
						and isValidFruitModel(fruitModel, activeZone)
				end)

				if collectFruitEnabled and not shouldPrioritizeChopping() and (selectedCollectZone == activeZone) then
					local tStart = os.clock()
					holdAt(
						function()
							return approachCF
						end,
						function()
							if not collectFruitEnabled
								or shouldPrioritizeChopping()
								or selectedCollectZone ~= activeZone
								or not fruitModel.Parent
								or os.clock() - tStart >= 0.8 then
								return false
							end
							local _, _, r = getCharacterParts()
							triggerNearbyPrompts(r and r.Position, fruitModel, PROMPT_RADIUS)
							return true
						end
					)
				end

				if collectFruitEnabled and not shouldPrioritizeChopping() then
					tweenToCFrameOnce(returnCF, function()
						return collectFruitEnabled and not shouldPrioritizeChopping()
					end)
				end
			end
		end

		task.wait(LOOP_DELAY)
	end

	isRunningCollectFruit = false
end

-- ==================== Equip Best / Upgrade Base / Upgrade Trainer ====================

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		fireEggGameRemote("EquipBestPets")
		local elapsed = 0
		while equipBestEnabled and elapsed < EQUIP_BEST_DELAY do
			local step = math.min(0.15, EQUIP_BEST_DELAY - elapsed)
			task.wait(step)
			elapsed += step
		end
	end

	isRunningEquipBest = false
end

local function runUpgradeBaseLoop()
	if isRunningUpgradeBase then
		return
	end
	isRunningUpgradeBase = true

	while upgradeBaseEnabled do
		fireEggGameRemote("UpgradePen")
		local elapsed = 0
		while upgradeBaseEnabled and elapsed < UPGRADE_BASE_DELAY do
			local step = math.min(0.15, UPGRADE_BASE_DELAY - elapsed)
			task.wait(step)
			elapsed += step
		end
	end

	isRunningUpgradeBase = false
end

local function runUpgradeTrainerLoop()
	if isRunningUpgradeTrainer then
		return
	end
	isRunningUpgradeTrainer = true

	while upgradeTrainerEnabled do
		fireEggGameRemote("TrainUpgrade")
		local elapsed = 0
		while upgradeTrainerEnabled and elapsed < UPGRADE_TRAINER_DELAY do
			local step = math.min(0.15, UPGRADE_TRAINER_DELAY - elapsed)
			task.wait(step)
			elapsed += step
		end
	end

	isRunningUpgradeTrainer = false
end

-- ==================== UI ====================

UI:Slider("TweenSpeedSlider", "Tween Speed", 10, 100, TWEEN_SPEED, function(value)
	TWEEN_SPEED = tonumber(value) or TWEEN_SPEED
end)

UI:Dropdown("SelectZoneDropdown", "Select Zone", ZONE_LIST, function(selected)
	selectedZone = selected
	lastChoppedTree = nil
end)

UI:Toggle("AutoTreeToggle", "Auto Chop", function(enabled)
	autoTreeEnabled = enabled
	if enabled and not isRunningAutoTree then
		task.spawn(runAutoTreeLoop)
	end
end)

UI:Dropdown("CollectZoneDropdown", "Collect Zone", ZONE_LIST, function(selected)
	selectedCollectZone = selected
end)

UI:Toggle("CollectFruitToggle", "Collect Fruit", function(enabled)
	collectFruitEnabled = enabled
	if enabled and not isRunningCollectFruit then
		task.spawn(runCollectFruitLoop)
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	equipBestEnabled = enabled
	if enabled and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end)

UI:Toggle("UpgradeBaseToggle", "Upgrade Base", function(enabled)
	upgradeBaseEnabled = enabled
	if enabled and not isRunningUpgradeBase then
		task.spawn(runUpgradeBaseLoop)
	end
end)

UI:Toggle("UpgradeTrainerToggle", "Upgrade Trainer", function(enabled)
	upgradeTrainerEnabled = enabled
	if enabled and not isRunningUpgradeTrainer then
		task.spawn(runUpgradeTrainerLoop)
	end
end)

UI:Status("Status", "Tik Tok: ValueHat")
