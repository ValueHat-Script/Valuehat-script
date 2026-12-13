local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Steal an phone")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local ZONE_LIST = {
	"Lane_1",
	"Lane_2",
	"Lane_3",
	"Lane_4",
	"Lane_5",
	"Lane_6",
	"Lane_7",
	"Lane_8",
	"Lane_9",
	"Lane_10",
	"Lane_11",
	"Lane_12",
	"Lane_DarkKingdom",
	"Lane_Rainbow",
	"Lane_Sakura",
	"Lane_SignalLost",
	"Lane_Temple",
}

local selectedLane = "Lane_1"
local autoStealEnabled = false
local isRunningAutoSteal = false
local equipBestEnabled = false
local isRunningEquipBest = false
local trainBonusEnabled = false
local isRunningTrainBonus = false

local TWEEN_SPEED = 45
local PROMPT_RADIUS = 16
local PROMPT_HOLD_TIME = 1.5    -- 長按觸發時間（秒）
local LOOP_DELAY = 0.25
local ARRIVE_SETTLE = 0.2
local FLOOR_MARGIN = 6
local ARRIVE_DIST = 1.5
local MIN_MOVE_TIME = 0.08
local AFTER_FIRE_WAIT = 0.25
local SKIP_TIME = 2
local DEDUPE_DIST = 4
local EQUIP_BEST_DELAY = 0.5
local TRAIN_BONUS_DELAY = 0.5

local homeCF = nil
local visited = setmetatable({}, { __mode = "k" })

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

local function isCharacterAlive()
	local _, hum, root = getCharacterParts()
	return hum ~= nil and root ~= nil
end

local function getObjectCFrame(obj)
	if not obj or not obj.Parent then
		return nil
	end

	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Attachment") then
		return obj.WorldCFrame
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

local function getReturnCFrame()
	local mapFolder = Workspace:FindFirstChild("Map")
	local hubFolder = mapFolder and mapFolder:FindFirstChild("Hub")
	local hubSpawn = hubFolder and hubFolder:FindFirstChild("HubSpawn")

	if hubSpawn then
		if hubSpawn:IsA("BasePart") then
			return hubSpawn.CFrame * CFrame.new(0, (hubSpawn.Size.Y * 0.5) + 3, 0)
		end
		local cf = getObjectCFrame(hubSpawn)
		if cf then
			return cf * CFrame.new(0, 3, 0)
		end
	end

	return homeCF
end

-- ==================== Lane 地板（有快取） ====================

local floorCache = { lane = nil, parts = {} }

local function collectFloorParts(laneName)
	local mapFolder = Workspace:FindFirstChild("Map")
	local lanesFolder = mapFolder and mapFolder:FindFirstChild("Lanes")
	local laneFolder = lanesFolder and lanesFolder:FindFirstChild(laneName)
	local floorObj = laneFolder and laneFolder:FindFirstChild("Floor")
	if not floorObj then
		return {}
	end

	local parts = {}
	if floorObj:IsA("BasePart") then
		parts[#parts + 1] = floorObj
	else
		for _, desc in ipairs(floorObj:GetDescendants()) do
			if desc:IsA("BasePart") then
				parts[#parts + 1] = desc
			end
		end
	end
	return parts
end

local function getLaneFloorParts(laneName)
	local valid = floorCache.lane == laneName and #floorCache.parts > 0
	if valid then
		for _, p in ipairs(floorCache.parts) do
			if not p.Parent then
				valid = false
				break
			end
		end
	end
	if not valid then
		floorCache.lane = laneName
		floorCache.parts = collectFloorParts(laneName)
	end
	return floorCache.parts
end

local function isPositionOnFloorParts(pos, floorParts)
	if not pos or #floorParts == 0 then
		return false
	end

	for _, part in ipairs(floorParts) do
		if part and part.Parent then
			local localPos = part.CFrame:PointToObjectSpace(pos)
			local halfX = (part.Size.X * 0.5) + FLOOR_MARGIN
			local halfZ = (part.Size.Z * 0.5) + FLOOR_MARGIN
			local halfY = (part.Size.Y * 0.5) + 25

			if math.abs(localPos.X) <= halfX
				and math.abs(localPos.Z) <= halfZ
				and math.abs(localPos.Y) <= halfY
			then
				return true
			end
		end
	end

	return false
end

-- ==================== 找蛋 ====================

local function getNestEggModelsInLane(laneName)
	local nestFolder = Workspace:FindFirstChild("ClientNestEggs")
	if not nestFolder then
		return {}
	end

	local floorParts = getLaneFloorParts(laneName)
	if #floorParts == 0 then
		return {}
	end

	local matched = {}
	for _, desc in ipairs(nestFolder:GetDescendants()) do
		if desc:IsA("Model") then
			local cf = getObjectCFrame(desc)
			if cf and isPositionOnFloorParts(cf.Position, floorParts) then
				matched[#matched + 1] = desc
			end
		end
	end

	return matched
end

local function hasUsablePrompt(model)
	local found = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			found = true
			if d.Enabled then
				return true
			end
		end
	end
	return not found
end

local function isRecentlyVisited(model)
	local t = visited[model]
	return t ~= nil and (os.clock() - t) < SKIP_TIME
end

local function markVisited(model, candidates)
	local now = os.clock()
	visited[model] = now
	local cf = getObjectCFrame(model)
	if not cf then
		return
	end
	for _, c in ipairs(candidates) do
		if c.model ~= model and (c.cf.Position - cf.Position).Magnitude <= DEDUPE_DIST then
			visited[c.model] = now
		end
	end
end

-- ==================== 防抖動移動 ====================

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

local function resetLock()
	if lock.count > 0 then
		lock.count = 1
		unlockCharacter()
	end
end

local function tweenToCFrame(destCF, shouldContinueFn)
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
	local rot = root.CFrame.Rotation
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
			r.CFrame = goalCF
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end
	unlockCharacter()
	return not cancelled
end

local function holdPosition(cf)
	local _, _, r0 = getCharacterParts()
	if not r0 then
		return function() end
	end
	local pos = cf.Position
	local rot = r0.CFrame.Rotation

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

	return function()
		conn:Disconnect()
		unlockCharacter()
	end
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
	elseif parent then
		local part = parent:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.Position
		end
	end
	return nil
end

local function triggerSinglePrompt(prompt, continueFn)
	if not prompt or not prompt.Parent or not prompt.Enabled then
		return
	end

	pcall(function()
		prompt.RequiresLineOfSight = false
	end)

	-- 原生按住 1.5 秒觸發（支援可中斷）
	pcall(function()
		prompt:InputHoldBegin()
		local tStart = os.clock()
		while (os.clock() - tStart) < PROMPT_HOLD_TIME do
			if not prompt.Parent or not prompt.Enabled then
				break
			end
			if continueFn and not continueFn() then
				break
			end
			task.wait(0.05)
		end
		prompt:InputHoldEnd()
	end)

	-- 若仍啟用則補一次 fireproximityprompt
	if prompt.Parent and prompt.Enabled and type(fireproximityprompt) == "function" then
		pcall(function()
			fireproximityprompt(prompt)
		end)
	end
end

local function gatherNearbyPrompts(radius, targetModel, eggPos)
	local char, _, root = getCharacterParts()
	if not root then
		return {}
	end
	local playerPos = root.Position
	local seen = {}
	local entries = {}

	local function tryAdd(prompt)
		if not prompt:IsA("ProximityPrompt") or not prompt.Enabled or seen[prompt] then
			return
		end
		if char and prompt:IsDescendantOf(char) then
			return
		end

		local pPos = getPromptWorldPosition(prompt)
		if not pPos then
			return
		end

		local effectiveRadius = math.max(radius, (prompt.MaxActivationDistance or 0) + 6)
		local distPlayer = (pPos - playerPos).Magnitude
		local distEgg = eggPos and (pPos - eggPos).Magnitude or distPlayer
		local minDist = math.min(distPlayer, distEgg)

		if minDist <= effectiveRadius then
			seen[prompt] = true
			entries[#entries + 1] = {
				prompt = prompt,
				dist = minDist,
			}
		end
	end

	if targetModel and targetModel.Parent then
		for _, d in ipairs(targetModel:GetDescendants()) do
			tryAdd(d)
		end
	end

	for _, d in ipairs(Workspace:GetDescendants()) do
		tryAdd(d)
	end

	table.sort(entries, function(a, b)
		return a.dist < b.dist
	end)

	local list = {}
	for _, item in ipairs(entries) do
		list[#list + 1] = item.prompt
	end
	return list
end

local function fireAtModel(targetModel, eggPos, continueFn)
	local prompts = gatherNearbyPrompts(PROMPT_RADIUS, targetModel, eggPos)
	if #prompts == 0 then
		return 0
	end

	for _, p in ipairs(prompts) do
		if not continueFn() then
			break
		end
		if p.Parent and p.Enabled then
			triggerSinglePrompt(p, continueFn)
		end
	end

	return #prompts
end

-- ==================== Auto Steal ====================

local function processEgg(item, candidates, activeLane)
	local model = item.model
	if not model.Parent or isRecentlyVisited(model) then
		return
	end

	local cf = getObjectCFrame(model)
	if not cf then
		return
	end

	local function stillValid()
		return autoStealEnabled and selectedLane == activeLane and model.Parent ~= nil
	end

	local destCF = cf * CFrame.new(0, 1.5, 1.5)
	local reached = tweenToCFrame(destCF, stillValid)

	if reached and stillValid() then
		local stopHold = holdPosition(destCF)
		task.wait(ARRIVE_SETTLE)
		local latestCF = getObjectCFrame(model) or cf
		fireAtModel(model, latestCF.Position, stillValid)
		task.wait(AFTER_FIRE_WAIT)
		stopHold()
	end

	markVisited(model, candidates)
	local returnCF = getReturnCFrame()
	if returnCF then
		tweenToCFrame(returnCF, isCharacterAlive)
	end
end

local function runAutoStealLoop()
	if isRunningAutoSteal then
		return
	end
	isRunningAutoSteal = true
	resetLock()

	while autoStealEnabled do
		local activeLane = selectedLane
		local _, _, root = getCharacterParts()

		if root then
			homeCF = homeCF or root.CFrame
			local anchorCF = getReturnCFrame() or homeCF

			local candidates = {}
			for _, m in ipairs(getNestEggModelsInLane(activeLane)) do
				if not isRecentlyVisited(m) and hasUsablePrompt(m) then
					local cf = getObjectCFrame(m)
					if cf then
						candidates[#candidates + 1] = {
							model = m,
							cf = cf,
							dist = (cf.Position - anchorCF.Position).Magnitude,
						}
					end
				end
			end
			table.sort(candidates, function(a, b)
				return a.dist < b.dist
			end)

			for _, item in ipairs(candidates) do
				if not autoStealEnabled or selectedLane ~= activeLane then
					break
				end
				local ok, err = pcall(processEgg, item, candidates, activeLane)
				if not ok then
					warn("[Auto Steal] 錯誤:", err)
					resetLock()
				end
				task.wait(LOOP_DELAY)
			end
		end

		task.wait(LOOP_DELAY)
	end

	local _, _, r = getCharacterParts()
	local returnCF = getReturnCFrame()
	if r and returnCF and (r.Position - returnCF.Position).Magnitude > 3 then
		tweenToCFrame(returnCF, isCharacterAlive)
	end
	resetLock()
	isRunningAutoSteal = false
end

-- ==================== Equip Best ====================

local function fireEquipBetter()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local requestEquipBetter = remotes and remotes:FindFirstChild("RequestEquipBetter")
	if not requestEquipBetter then
		return
	end

	pcall(function()
		if requestEquipBetter:IsA("RemoteEvent") then
			requestEquipBetter:FireServer()
		elseif requestEquipBetter:IsA("RemoteFunction") then
			requestEquipBetter:InvokeServer()
		end
	end)
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		fireEquipBetter()
		local tStart = os.clock()
		while equipBestEnabled and (os.clock() - tStart) < EQUIP_BEST_DELAY do
			task.wait(0.05)
		end
	end

	isRunningEquipBest = false
end

-- ==================== Train Bonus ====================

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

	local clickGui = playerGui:FindFirstChild("TreadmillClickX2") or playerGui:FindFirstChild("TreadmillClickX2", true)
	if not clickGui then
		return
	end
	if clickGui:IsA("LayerCollector") and not clickGui.Enabled then
		return
	end

	local frameObj = clickGui:FindFirstChild("Frame")
	if frameObj and frameObj:IsA("GuiObject") and not frameObj.Visible then
		return
	end

	local buttonObj = (frameObj and frameObj:FindFirstChild("Button")) or clickGui:FindFirstChild("Button", true)
	if not buttonObj then
		return
	end

	if buttonObj:IsA("GuiButton") then
		activateGuiButton(buttonObj)
	else
		local innerBtn = buttonObj:FindFirstChildWhichIsA("GuiButton", true)
		if innerBtn then
			activateGuiButton(innerBtn)
		end
	end
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		triggerTrainBonus()
		local tStart = os.clock()
		while trainBonusEnabled and (os.clock() - tStart) < TRAIN_BONUS_DELAY do
			task.wait(0.05)
		end
	end

	isRunningTrainBonus = false
end

LocalPlayer.CharacterAdded:Connect(function(char)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if root and autoStealEnabled then
		task.wait(0.5)
		homeCF = root.CFrame
	end
end)

-- ==================== UI ====================

local function createTweenSpeedInput(id, label, defaultValue, onChanged)
	local candidates = { "Input", "Textbox", "TextBox" }
	for _, methodName in ipairs(candidates) do
		if type(UI[methodName]) == "function" then
			local ok = pcall(function()
				UI[methodName](UI, id, label, tostring(defaultValue), function(val)
					local num = tonumber(val)
					if num then
						onChanged(math.max(num, 1))
					end
				end)
			end)
			if ok then
				return
			end
		end
	end
end

createTweenSpeedInput("TweenSpeedInput", "Tween Speed", TWEEN_SPEED, function(val)
	TWEEN_SPEED = val
end)

UI:Dropdown("SelectZoneDropdown", "Select Zone", ZONE_LIST, function(selected)
	selectedLane = selected
end)

UI:Toggle("AutoStealToggle", "Auto Steal", function(enabled)
	autoStealEnabled = enabled
	if enabled then
		if not isRunningAutoSteal then
			local _, _, r = getCharacterParts()
			homeCF = r and r.CFrame or nil
			task.spawn(runAutoStealLoop)
		end
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	equipBestEnabled = enabled
	if enabled and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end)

UI:Toggle("TrainBonusToggle", "Train Bonus", function(enabled)
	trainBonusEnabled = enabled
	if enabled and not isRunningTrainBonus then
		task.spawn(runTrainBonusLoop)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
