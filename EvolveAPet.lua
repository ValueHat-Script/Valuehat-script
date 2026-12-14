local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Evolve a pet")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local STEAL_HEIGHT_OFFSET = 2.5
local POST_PROMPT_WAIT = 0.03
local COOLDOWN_SECONDS = 1.0
local STEAL_LOOP_DELAY = 0.05
local PROMPT_RADIUS = 50
local PROMPT_LOOP_DELAY = 0.02
local SPAWN_LOOP_DELAY = 0.25
local BUY_LOOP_DELAY = 0.25
local BONUS_LOOP_DELAY = 0.05

local DEFAULT_RARITIES = {
	"Common",
	"Rare",
	"Legendary",
	"Mythic",
	"Secret",
	"Eternal",
	"Divine",
}

local rarityList = {}
local selectedRarityName = "All Rarities"

local isUpgradingAll = false

local autoStealEnabled = false
local isRunningStealLoop = false
local stealSessionId = 0

local autoPromptEnabled = false
local isRunningPromptLoop = false
local promptSessionId = 0

local autoSpawnEnabled = false
local isRunningSpawnLoop = false
local spawnSessionId = 0

local autoBuyEnabled = false
local isRunningBuyLoop = false
local buySessionId = 0

local trainBonusEnabled = false
local isRunningBonusLoop = false
local bonusSessionId = 0

local recentlyStolen = setmetatable({}, { __mode = "k" })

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

local function normalizeRarityName(name)
	if type(name) ~= "string" then
		return nil
	end
	local cleaned = name:match("^%s*(.-)%s*$")
	if not cleaned or cleaned == "" then
		return nil
	end
	local lower = string.lower(cleaned)
	for _, r in ipairs(DEFAULT_RARITIES) do
		if string.lower(r) == lower then
			return r
		end
	end
	return cleaned:sub(1, 1):upper() .. cleaned:sub(2)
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

local function getTargetAnchorPart(obj)
	if not (obj and obj.Parent) then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") then
		if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
			return obj.PrimaryPart
		end
		return obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function getTargetPosition(obj)
	local part = getTargetAnchorPart(obj)
	return part and part.Position or nil
end

local function quickTeleportToTarget(targetObj)
	local _, hum, root = getCharacterParts()
	local part = getTargetAnchorPart(targetObj)
	if not (hum and root and part and targetObj and targetObj.Parent) then
		return false
	end

	if hum.Sit then
		hum.Sit = false
	end
	if hum.PlatformStand then
		hum.PlatformStand = false
	end

	local destPos = part.Position + Vector3.new(0, (part.Size.Y * 0.5) + STEAL_HEIGHT_OFFSET, 0)
	local keepRot = root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.new(destPos) * keepRot
	return true
end

-- ==================== 解析稀有度 ====================

local RARITY_ATTR_KEYS = { "Rarity", "Tier", "Rare", "FruitRarity", "PetRarity" }

local function matchKnownRarityInText(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local lower = string.lower(text)
	for _, r in ipairs(DEFAULT_RARITIES) do
		if string.find(lower, string.lower(r), 1, true) then
			return r
		end
	end
	return nil
end

local function inspectObjectRarity(obj)
	if not obj then
		return nil
	end

	for _, attrName in ipairs(RARITY_ATTR_KEYS) do
		local val = obj:GetAttribute(attrName)
		if type(val) == "string" and val ~= "" then
			local norm = normalizeRarityName(val)
			if norm then
				return norm
			end
		end
	end

	local attrs = obj:GetAttributes()
	if attrs then
		for attrName, val in pairs(attrs) do
			if type(val) == "string" and string.find(string.lower(attrName), "rar") then
				local norm = normalizeRarityName(val)
				if norm then
					return norm
				end
			end
		end
	end

	local byName = matchKnownRarityInText(obj.Name)
	if byName then
		return byName
	end

	for _, child in ipairs(obj:GetChildren()) do
		if child:IsA("StringValue") then
			local lowerChild = string.lower(child.Name)
			if string.find(lowerChild, "rar") or string.find(lowerChild, "tier") then
				local norm = normalizeRarityName(child.Value)
				if norm then
					return norm
				end
			end
		end
	end

	return nil
end

local function getFruitRarity(fruitObj)
	if not (fruitObj and fruitObj.Parent) then
		return "Unknown"
	end

	local direct = inspectObjectRarity(fruitObj)
	if direct then
		return direct
	end

	local parent = fruitObj.Parent
	local fruitsFolder = Workspace:FindFirstChild("Fruits")
	while parent and parent ~= Workspace and parent ~= fruitsFolder do
		local pRarity = inspectObjectRarity(parent)
		if pRarity then
			return pRarity
		end
		parent = parent.Parent
	end

	for _, desc in ipairs(fruitObj:GetDescendants()) do
		local dRarity = inspectObjectRarity(desc)
		if dRarity then
			return dRarity
		end
	end

	return "Unknown"
end

local function collectFruitEntries()
	local fruitsFolder = Workspace:FindFirstChild("Fruits")
	local entries = {}
	local extraSet = {}
	local extraRarities = {}

	if not fruitsFolder then
		return entries, extraRarities
	end

	local seen = {}
	for _, desc in ipairs(fruitsFolder:GetDescendants()) do
		if desc:IsA("MeshPart") and desc.Parent and not seen[desc] then
			seen[desc] = true
			local rarityName = getFruitRarity(desc)
			entries[#entries + 1] = {
				target = desc,
				rarity = rarityName,
			}
			if rarityName ~= "Unknown" and not table.find(DEFAULT_RARITIES, rarityName) and not extraSet[rarityName] then
				extraSet[rarityName] = true
				extraRarities[#extraRarities + 1] = rarityName
			end
		end
	end

	if #entries == 0 then
		for _, child in ipairs(fruitsFolder:GetChildren()) do
			if child:IsA("Model") and getTargetAnchorPart(child) and not seen[child] then
				seen[child] = true
				local rarityName = getFruitRarity(child)
				entries[#entries + 1] = {
					target = child,
					rarity = rarityName,
				}
				if rarityName ~= "Unknown" and not table.find(DEFAULT_RARITIES, rarityName) and not extraSet[rarityName] then
					extraSet[rarityName] = true
					extraRarities[#extraRarities + 1] = rarityName
				end
			end
		end
	end

	table.sort(extraRarities, function(a, b)
		return string.lower(a) < string.lower(b)
	end)

	return entries, extraRarities
end

local function refreshRarityList()
	local _, extraRarities = collectFruitEntries()
	local list = { "All Rarities" }
	local seen = { ["All Rarities"] = true }

	for _, r in ipairs(DEFAULT_RARITIES) do
		if not seen[r] then
			seen[r] = true
			list[#list + 1] = r
		end
	end

	for _, r in ipairs(extraRarities) do
		local norm = normalizeRarityName(r)
		if norm and not seen[norm] then
			seen[norm] = true
			list[#list + 1] = norm
		end
	end

	rarityList = list
	if not selectedRarityName then
		selectedRarityName = "All Rarities"
	end
	return rarityList
end

-- ==================== NetworkEvents.RemoteEvent Helper ====================

local function getNetworkRemoteEvent()
	local netEvents = ReplicatedStorage:FindFirstChild("NetworkEvents")
	if netEvents then
		local remote = netEvents:FindFirstChild("RemoteEvent")
		if remote and remote:IsA("RemoteEvent") then
			return remote
		end
	end
	return nil
end

-- ==================== Train Bonus (PlayerGui.BoostOrbs.Orb.Orb) ====================

local function isBonusActive(sessionId)
	return trainBonusEnabled and bonusSessionId == sessionId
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

local function collectBoostOrbs()
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return {}
	end
	local boostOrbs = playerGui:FindFirstChild("BoostOrbs")
	if not boostOrbs then
		return {}
	end

	local targets = {}
	for _, desc in ipairs(boostOrbs:GetDescendants()) do
		if desc.Name == "Orb" then
			if desc:IsA("GuiButton") then
				targets[#targets + 1] = desc
			elseif desc:IsA("GuiObject") then
				for _, child in ipairs(desc:GetChildren()) do
					if child:IsA("GuiButton") then
						targets[#targets + 1] = child
					end
				end
			end
		end
	end

	return targets
end

local function runTrainBonusLoop(sessionId)
	isRunningBonusLoop = true

	while isBonusActive(sessionId) do
		local ok, err = pcall(function()
			local orbs = collectBoostOrbs()
			for _, orbBtn in ipairs(orbs) do
				if not isBonusActive(sessionId) then
					return
				end
				fireGuiButtonSignals(orbBtn)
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

-- ==================== Upgrade All ====================

local function triggerUpgradeAll()
	if isUpgradingAll then
		return
	end
	isUpgradingAll = true

	local ok, err = pcall(function()
		local remote = getNetworkRemoteEvent()
		if not remote then
			return
		end
		remote:FireServer("UpgradeTreadmill")
		yieldFrame()
		remote:FireServer("BuyPetSlot")
	end)

	if not ok then
		warn("[Upgrade All] 錯誤:", err)
	end

	isUpgradingAll = false
end

-- ==================== Auto Spawn (BabyButtonPress) ====================

local function isSpawnActive(sessionId)
	return autoSpawnEnabled and spawnSessionId == sessionId
end

local function runAutoSpawnLoop(sessionId)
	isRunningSpawnLoop = true

	while isSpawnActive(sessionId) do
		local remote = getNetworkRemoteEvent()
		if remote then
			pcall(function()
				remote:FireServer("BabyButtonPress")
			end)
		end
		waitWithCancel(SPAWN_LOOP_DELAY, function()
			return isSpawnActive(sessionId)
		end)
	end

	if spawnSessionId == sessionId then
		isRunningSpawnLoop = false
	end
end

-- ==================== Auto Buy (BuyBaby) ====================

local function isBuyActive(sessionId)
	return autoBuyEnabled and buySessionId == sessionId
end

local function runAutoBuyLoop(sessionId)
	isRunningBuyLoop = true

	while isBuyActive(sessionId) do
		local remote = getNetworkRemoteEvent()
		if remote then
			pcall(function()
				remote:FireServer("BuyBaby")
			end)
		end
		waitWithCancel(BUY_LOOP_DELAY, function()
			return isBuyActive(sessionId)
		end)
	end

	if buySessionId == sessionId then
		isRunningBuyLoop = false
	end
end
-- ==================== 持續觸發周圍 Prompt（嚴格遵守開關狀態，關閉即停） ====================

local function isPromptActive(sessionId)
	if sessionId ~= nil then
		return autoPromptEnabled and promptSessionId == sessionId
	end
	return autoPromptEnabled
end

local function getPromptPosition(prompt)
	local p = prompt and prompt.Parent
	if not p then
		return nil
	end
	if p:IsA("BasePart") then
		return p.Position
	elseif p:IsA("Attachment") then
		return p.WorldPosition
	elseif p:IsA("Model") then
		local part = p.PrimaryPart or p:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position or nil
	end
	local part = p:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

local function fireSinglePrompt(prompt, sessionId)
	if sessionId ~= nil and not isPromptActive(sessionId) then
		return
	end
	if not (prompt and prompt.Parent and prompt.Enabled) then
		return
	end
	if type(fireproximityprompt) == "function" then
		pcall(fireproximityprompt, prompt)
	else
		pcall(function()
			prompt:InputHoldBegin()
			if sessionId == nil or isPromptActive(sessionId) then
				prompt:InputHoldEnd()
			end
		end)
	end
end

local function collectPromptsFromContainer(container, centerPos, maxRadius, seen, outList, sessionId)
	if (sessionId ~= nil and not isPromptActive(sessionId)) or not (container and container.Parent) then
		return
	end
	for _, desc in ipairs(container:GetDescendants()) do
		if sessionId ~= nil and not isPromptActive(sessionId) then
			return
		end
		if desc:IsA("ProximityPrompt") and desc.Enabled and not seen[desc] then
			local pPos = getPromptPosition(desc)
			if not pPos or (pPos - centerPos).Magnitude <= maxRadius then
				seen[desc] = true
				outList[#outList + 1] = desc
			end
		end
	end
end

local function triggerPromptsWithinRadius(centerPos, radius, focusObj, sessionId)
	if not centerPos or (sessionId ~= nil and not isPromptActive(sessionId)) then
		return
	end

	local maxRadius = radius or PROMPT_RADIUS
	local seen = {}
	local prompts = {}

	if focusObj and focusObj.Parent then
		collectPromptsFromContainer(focusObj, centerPos, maxRadius + 5, seen, prompts, sessionId)
		if (sessionId == nil or isPromptActive(sessionId)) and focusObj.Parent ~= Workspace and focusObj.Parent.Parent then
			collectPromptsFromContainer(focusObj.Parent, centerPos, maxRadius, seen, prompts, sessionId)
		end
	end

	local fruitsFolder = Workspace:FindFirstChild("Fruits")
	if (sessionId == nil or isPromptActive(sessionId)) and fruitsFolder then
		collectPromptsFromContainer(fruitsFolder, centerPos, maxRadius, seen, prompts, sessionId)
	end

	for _, prompt in ipairs(prompts) do
		if sessionId ~= nil and not isPromptActive(sessionId) then
			return
		end
		fireSinglePrompt(prompt, sessionId)
	end
end

local function runContinuousPromptLoop(sessionId)
	isRunningPromptLoop = true

	while isPromptActive(sessionId) do
		local ok, err = pcall(function()
			local _, _, root = getCharacterParts()
			if root and isPromptActive(sessionId) then
				triggerPromptsWithinRadius(root.Position, PROMPT_RADIUS, nil, sessionId)
			end
		end)
		if not ok then
			warn("[Auto Prompt] 錯誤:", err)
		end

		waitWithCancel(PROMPT_LOOP_DELAY, function()
			return isPromptActive(sessionId)
		end)
	end

	if promptSessionId == sessionId then
		isRunningPromptLoop = false
	end
end

-- ==================== Auto Steal 開關（冷卻 1 秒） ====================

local function isStealActive(sessionId)
	return autoStealEnabled and stealSessionId == sessionId
end

local function isRecentlyStolen(obj)
	local t = recentlyStolen[obj]
	return t ~= nil and (os.clock() - t) < COOLDOWN_SECONDS
end

local function isRarityMatched(itemRarity, chosenRarity)
	local a = string.lower(normalizeRarityName(itemRarity) or "")
	local b = string.lower(normalizeRarityName(chosenRarity) or "")
	return a ~= "" and a == b
end

local function findNextFruitToSteal(originPos)
	local entries = collectFruitEntries()
	if #entries == 0 then
		return nil, nil
	end

	local filtered = {}
	if selectedRarityName and selectedRarityName ~= "All Rarities" then
		for _, item in ipairs(entries) do
			if isRarityMatched(item.rarity, selectedRarityName) then
				filtered[#filtered + 1] = item
			end
		end
	else
		filtered = entries
	end

	if #filtered == 0 then
		return nil, nil
	end

	local bestItem = nil
	local bestCharDist = math.huge

	for _, item in ipairs(filtered) do
		local target = item.target
		local pos = getTargetPosition(target)
		if target and target.Parent and pos and not isRecentlyStolen(target) then
			local d = (pos - originPos).Magnitude
			if d < bestCharDist then
				bestCharDist = d
				bestItem = item
			end
		end
	end

	if bestItem then
		return bestItem.target, bestItem.rarity
	end
	return nil, nil
end

local function stealSingleFruit(targetObj, sessionId)
	if not isStealActive(sessionId) then
		return
	end
	local _, hum, root = getCharacterParts()
	if not (hum and root and targetObj and targetObj.Parent) then
		return
	end

	recentlyStolen[targetObj] = os.clock()

	if quickTeleportToTarget(targetObj) and isStealActive(sessionId) then
		yieldFrame()
		if not isStealActive(sessionId) then
			return
		end
		local currentPos = getTargetPosition(targetObj) or root.Position
		triggerPromptsWithinRadius(currentPos, PROMPT_RADIUS, targetObj, nil)
		waitWithCancel(POST_PROMPT_WAIT, function()
			return isStealActive(sessionId)
		end)
	end
end

local function runAutoStealLoop(sessionId)
	isRunningStealLoop = true

	while isStealActive(sessionId) do
		local ok, err = pcall(function()
			local _, _, root = getCharacterParts()
			if not root or not isStealActive(sessionId) then
				return
			end
			local targetObj = findNextFruitToSteal(root.Position)
			if targetObj and targetObj.Parent and isStealActive(sessionId) then
				stealSingleFruit(targetObj, sessionId)
			end
		end)
		if not ok then
			warn("[Auto Steal] 錯誤:", err)
		end

		waitWithCancel(STEAL_LOOP_DELAY, function()
			return isStealActive(sessionId)
		end)
	end

	if stealSessionId == sessionId then
		isRunningStealLoop = false
	end
end

-- ==================== UI ====================

refreshRarityList()

local function createSelectRarityDropdown(id, label, options, defaultVal, onSelect)
	local methodNames = { "Dropdown", "DropDown", "Select", "Selector", "ComboBox", "List" }
	for _, methodName in ipairs(methodNames) do
		if type(UI[methodName]) == "function" then
			local attempts = {
				function()
					return UI[methodName](UI, id, label, options, function(choice)
						if type(choice) == "table" then
							choice = choice.Value or choice.Name or choice.Text or choice[1]
						end
						if choice then
							onSelect(tostring(choice))
						end
					end)
				end,
				function()
					return UI[methodName](UI, id, label, options, defaultVal, function(choice)
						if type(choice) == "table" then
							choice = choice.Value or choice.Name or choice.Text or choice[1]
						end
						if choice then
							onSelect(tostring(choice))
						end
					end)
				end,
				function()
					return UI[methodName](UI, label, options, function(choice)
						if type(choice) == "table" then
							choice = choice.Value or choice.Name or choice.Text or choice[1]
						end
						if choice then
							onSelect(tostring(choice))
						end
					end)
				end,
			}

			for _, fn in ipairs(attempts) do
				local ok = pcall(fn)
				if ok then
					return true
				end
			end
		end
	end
	return false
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

local hasDropdown = createSelectRarityDropdown("SelectRarityDropdown", "Select Rarity", rarityList, selectedRarityName, function(choice)
	selectedRarityName = normalizeRarityName(choice) or "All Rarities"
end)

if not hasDropdown then
	addUiButton("CycleRarityButton", "Select Rarity: " .. tostring(selectedRarityName or "All Rarities"), function()
		refreshRarityList()
		if #rarityList == 0 then
			return
		end
		local nextIdx = 1
		for i, name in ipairs(rarityList) do
			if name == selectedRarityName then
				nextIdx = (i % #rarityList) + 1
				break
			end
		end
		selectedRarityName = rarityList[nextIdx]
	end)
end

UI:Toggle("AutoStealToggle", "Auto Steal", function(enabled)
	local state = enabled == true
	autoStealEnabled = state
	stealSessionId += 1
	local currentSession = stealSessionId

	if state then
		isRunningStealLoop = false
		task.spawn(runAutoStealLoop, currentSession)
	else
		isRunningStealLoop = false
	end
end)

UI:Toggle("AutoPromptToggle", "Auto Prompt (50)", function(enabled)
	local state = enabled == true
	autoPromptEnabled = state
	promptSessionId += 1
	local currentSession = promptSessionId

	if state then
		isRunningPromptLoop = false
		task.spawn(runContinuousPromptLoop, currentSession)
	else
		isRunningPromptLoop = false
	end
end)

UI:Toggle("AutoSpawnToggle", "Auto Spawn", function(enabled)
	local state = enabled == true
	autoSpawnEnabled = state
	spawnSessionId += 1
	local currentSession = spawnSessionId

	if state then
		isRunningSpawnLoop = false
		task.spawn(runAutoSpawnLoop, currentSession)
	else
		isRunningSpawnLoop = false
	end
end)

UI:Toggle("AutoBuyToggle", "Auto Buy", function(enabled)
	local state = enabled == true
	autoBuyEnabled = state
	buySessionId += 1
	local currentSession = buySessionId

	if state then
		isRunningBuyLoop = false
		task.spawn(runAutoBuyLoop, currentSession)
	else
		isRunningBuyLoop = false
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

addUiButton("UpgradeAllButton", "Upgrade All", function()
	task.spawn(triggerUpgradeAll)
end)

UI:Status("Status", "Tik Tok: ValueHat")
