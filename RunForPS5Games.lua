local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Run For PS5 Games")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local selectedRarity = nil
local autoCollectEnabled = false
local isRunningAutoCollect = false

local autoRebirthEnabled = false
local isRunningAutoRebirth = false

local autoUpgradeSpeedEnabled = false
local isRunningAutoUpgradeSpeed = false

local autoUpgradeFloorEnabled = false
local isRunningAutoUpgradeFloor = false

local PROMPT_RADIUS = 5
local TELEPORT_PICKUP_WAIT = 0.2
local LOOP_IDLE_WAIT = 0.2
local REBIRTH_LOOP_DELAY = 1
local UPGRADE_SPEED_AMOUNT = 10
local UPGRADE_SPEED_DELAY = 0.25
local UPGRADE_FLOOR_DELAY = 1

local DEFAULT_RARITIES = {
	"Common",
	"Uncommon",
	"Rare",
	"Epic",
	"Legendary",
	"Mythic",
	"Godly",
	"Divine",
	"Cosmic",
	"Secret",
	"Celestial",
}

local function getGameplayFolder()
	local gameplay = Workspace:FindFirstChild("Gameplay")
	if gameplay then
		return gameplay
	end
	return Workspace:FindFirstChild("Gameplay", true)
end

local function getSpawnersFolder()
	local gameplay = getGameplayFolder()
	if gameplay then
		local spawners = gameplay:FindFirstChild("Spawners")
		if spawners then
			return spawners
		end
	end
	return Workspace:FindFirstChild("Spawners", true)
end

local function getTrackGamesFolder()
	local gameplay = getGameplayFolder()
	if gameplay then
		local runtime = gameplay:FindFirstChild("Runtime")
		local trackGames = runtime and runtime:FindFirstChild("TrackGames")
		if trackGames then
			return trackGames
		end
	end
	return Workspace:FindFirstChild("TrackGames", true)
end

local function getLobbySpawnLocation()
	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		local lobbyFolder = mapFolder:FindFirstChild("Lobby")
		if lobbyFolder then
			local spawnLoc = lobbyFolder:FindFirstChild("SpawnLocation")
			if spawnLoc then
				return spawnLoc
			end
			return lobbyFolder:FindFirstChild("SpawnLocation", true)
		end
	end

	local lobbyFallback = Workspace:FindFirstChild("Lobby", true)
	if lobbyFallback then
		return lobbyFallback:FindFirstChild("SpawnLocation", true)
	end

	return Workspace:FindFirstChild("SpawnLocation", true)
end

local function getEventsFolder()
	local events = ReplicatedStorage:FindFirstChild("Events")
	if events then
		return events
	end
	return ReplicatedStorage:FindFirstChild("Events", true)
end

local function getRequestRebirthRemote()
	local events = getEventsFolder()
	if events then
		local remote = events:FindFirstChild("RequestRebirth")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("RequestRebirth", true)
end

local function getPurchaseSpeedRemote()
	local events = getEventsFolder()
	if events then
		local remote = events:FindFirstChild("PurchaseSpeed")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("PurchaseSpeed", true)
end

local function getGarageUnlockFloorRemote()
	local events = getEventsFolder()
	if events then
		local remote = events:FindFirstChild("Garage_UnlockFloor")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("Garage_UnlockFloor", true)
end

local function getRequestSellRemote()
	local events = getEventsFolder()
	if events then
		local remote = events:FindFirstChild("RequestSell")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("RequestSell", true)
end

local function fireRequestRebirth()
	local remote = getRequestRebirthRemote()
	if remote and remote:IsA("RemoteEvent") then
		pcall(function()
			remote:FireServer()
		end)
	end
end

local function firePurchaseSpeed()
	local remote = getPurchaseSpeedRemote()
	if remote and remote:IsA("RemoteEvent") then
		pcall(function()
			remote:FireServer(UPGRADE_SPEED_AMOUNT)
		end)
	end
end

local function invokeGarageUnlockFloor()
	local remote = getGarageUnlockFloorRemote()
	if remote and remote:IsA("RemoteFunction") then
		pcall(function()
			remote:InvokeServer()
		end)
	elseif remote and remote:IsA("RemoteEvent") then
		pcall(function()
			remote:FireServer()
		end)
	end
end

local function fireSellAll()
	local remote = getRequestSellRemote()
	if remote and remote:IsA("RemoteEvent") then
		pcall(function()
			remote:FireServer("Inventory")
		end)
	elseif remote and remote:IsA("RemoteFunction") then
		pcall(function()
			remote:InvokeServer("Inventory")
		end)
	end
end

local function getRarityOptions()
	local spawners = getSpawnersFolder()
	local foundMap = {}
	local list = {}

	if spawners then
		for _, child in ipairs(spawners:GetChildren()) do
			foundMap[child.Name] = true
		end
	end

	for _, name in ipairs(DEFAULT_RARITIES) do
		if foundMap[name] then
			table.insert(list, name)
			foundMap[name] = nil
		end
	end

	local extra = {}
	for name in pairs(foundMap) do
		table.insert(extra, name)
	end
	table.sort(extra)
	for _, name in ipairs(extra) do
		table.insert(list, name)
	end

	if #list == 0 then
		for _, name in ipairs(DEFAULT_RARITIES) do
			table.insert(list, name)
		end
	end

	return list
end

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then
		local charactersFolder = Workspace:FindFirstChild("Characters")
		char = charactersFolder and charactersFolder:FindFirstChild(LocalPlayer.Name)
	end
	if not char or not char.Parent then
		return nil, nil, nil
	end

	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
		or (char:IsA("Model") and char.PrimaryPart)
		or char:FindFirstChildWhichIsA("BasePart", true)

	return char, root, humanoid
end

local function getObjectPosition(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj.Position
	elseif obj:IsA("Model") or obj:IsA("WorldModel") then
		if obj.PrimaryPart then
			return obj.PrimaryPart.Position
		end
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.Position
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot()
		end)
		if ok and pivot then
			return pivot.Position
		end
	else
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.Position
		end
	end
	return nil
end

local function getLobbyReturnCFrame(fallbackCFrame)
	local spawnObj = getLobbySpawnLocation()
	if spawnObj and spawnObj.Parent then
		local pos = getObjectPosition(spawnObj)
		if pos then
			local offsetY = 3
			if spawnObj:IsA("BasePart") then
				offsetY = (spawnObj.Size.Y * 0.5) + 3
			end
			local rot = fallbackCFrame and (fallbackCFrame - fallbackCFrame.Position) or CFrame.Angles(0, 0, 0)
			return CFrame.new(pos + Vector3.new(0, offsetY, 0)) * rot
		end
	end
	return fallbackCFrame
end

local function getRegionParts(rarityName)
	local spawners = getSpawnersFolder()
	if not spawners or not rarityName then
		return {}
	end

	local regionObj = spawners:FindFirstChild(rarityName)
	if not regionObj then
		return {}
	end

	local parts = {}
	if regionObj:IsA("BasePart") then
		table.insert(parts, regionObj)
	end
	for _, desc in ipairs(regionObj:GetDescendants()) do
		if desc:IsA("BasePart") then
			table.insert(parts, desc)
		end
	end
	return parts
end

local function isPositionInRegion(worldPos, regionParts)
	if not worldPos or #regionParts == 0 then
		return false
	end

	for _, part in ipairs(regionParts) do
		if part and part.Parent then
			local localPos = part.CFrame:PointToObjectSpace(worldPos)
			local halfX = (part.Size.X * 0.5) + 2
			local halfZ = (part.Size.Z * 0.5) + 2
			local minY = -(part.Size.Y * 0.5 + 10)
			local maxY = (part.Size.Y * 0.5 + 45)

			if math.abs(localPos.X) <= halfX
				and math.abs(localPos.Z) <= halfZ
				and localPos.Y >= minY
				and localPos.Y <= maxY then
				return true
			end
		end
	end

	return false
end

local function collectModelsInSelectedRarity()
	local trackGames = getTrackGamesFolder()
	if not trackGames then
		return {}
	end

	local regionParts = getRegionParts(selectedRarity)
	if #regionParts == 0 then
		return {}
	end

	local matched = {}
	for _, child in ipairs(trackGames:GetChildren()) do
		if child:IsA("Model") and child.Parent then
			local pos = getObjectPosition(child)
			if pos and isPositionInRegion(pos, regionParts) then
				table.insert(matched, child)
			end
		end
	end

	return matched
end

local function teleportRootToCFrame(targetCF)
	if not targetCF then
		return false
	end

	local char, root, humanoid = getCharacterParts()
	if not char or not root then
		return false
	end

	local ok = pcall(function()
		if humanoid and humanoid.Sit then
			humanoid.Sit = false
			task.wait()
		end

		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end
		end

		root.CFrame = targetCF

		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)

	return ok
end

local function firePromptSafe(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
		return
	end
	pcall(function()
		if fireproximityprompt then
			fireproximityprompt(prompt)
		else
			prompt:InputHoldBegin()
			task.wait(prompt.HoldDuration or 0)
			prompt:InputHoldEnd()
		end
	end)
end

local function getPromptWorldPosition(prompt)
	local parent = prompt.Parent
	if not parent then
		return nil
	end
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Model") then
		return getObjectPosition(parent)
	end
	return nil
end

local function triggerPromptsWithinRadius(centerPos, radius)
	if not centerPos then
		return 0
	end

	local count = 0
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			local pos = getPromptWorldPosition(desc)
			if pos and (pos - centerPos).Magnitude <= radius then
				firePromptSafe(desc)
				count += 1
			end
		end
	end
	return count
end

local function collectSingleModel(targetModel)
	if not targetModel or not targetModel.Parent then
		return
	end

	local _, root = getCharacterParts()
	if not root then
		return
	end

	local fallbackCFrame = root.CFrame
	local modelPos = getObjectPosition(targetModel)
	if not modelPos then
		return
	end

	local lookRot = root.CFrame - root.CFrame.Position
	local targetCF = CFrame.new(modelPos + Vector3.new(0, 3, 0)) * lookRot

	if not teleportRootToCFrame(targetCF) then
		return
	end

	-- 觸發目標 Model 內部或周圍 5 Studs 內的 ProximityPrompt
	for _, desc in ipairs(targetModel:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			firePromptSafe(desc)
		end
	end

	local _, curRoot = getCharacterParts()
	local checkPos = (curRoot and curRoot.Position) or modelPos
	triggerPromptsWithinRadius(checkPos, PROMPT_RADIUS)
	triggerPromptsWithinRadius(modelPos, PROMPT_RADIUS)

	task.wait(TELEPORT_PICKUP_WAIT)

	-- 再次確認觸發後傳回 workspace.Map.Lobby.SpawnLocation
	if autoCollectEnabled then
		local _, afterRoot = getCharacterParts()
		local afterPos = (afterRoot and afterRoot.Position) or modelPos
		triggerPromptsWithinRadius(afterPos, PROMPT_RADIUS)
	end

	local returnCFrame = getLobbyReturnCFrame(fallbackCFrame)
	teleportRootToCFrame(returnCFrame)
end

local function runAutoCollectLoop()
	if isRunningAutoCollect then
		return
	end
	isRunningAutoCollect = true

	while autoCollectEnabled do
		local models = collectModelsInSelectedRarity()
		if #models > 0 then
			for _, model in ipairs(models) do
				if not autoCollectEnabled then
					break
				end
				if model and model.Parent then
					collectSingleModel(model)
					task.wait(0.1)
				end
			end
		else
			task.wait(LOOP_IDLE_WAIT)
		end
	end

	isRunningAutoCollect = false
end

local function runAutoRebirthLoop()
	if isRunningAutoRebirth then
		return
	end
	isRunningAutoRebirth = true

	while autoRebirthEnabled do
		fireRequestRebirth()
		task.wait(REBIRTH_LOOP_DELAY)
	end

	isRunningAutoRebirth = false
end

local function runAutoUpgradeSpeedLoop()
	if isRunningAutoUpgradeSpeed then
		return
	end
	isRunningAutoUpgradeSpeed = true

	while autoUpgradeSpeedEnabled do
		firePurchaseSpeed()
		task.wait(UPGRADE_SPEED_DELAY)
	end

	isRunningAutoUpgradeSpeed = false
end

local function runAutoUpgradeFloorLoop()
	if isRunningAutoUpgradeFloor then
		return
	end
	isRunningAutoUpgradeFloor = true

	while autoUpgradeFloorEnabled do
		invokeGarageUnlockFloor()
		task.wait(UPGRADE_FLOOR_DELAY)
	end

	isRunningAutoUpgradeFloor = false
end

local rarityList = getRarityOptions()
if #rarityList > 0 then
	selectedRarity = rarityList[1]
end

local function onRaritySelected(val)
	selectedRarity = val
end

local function onAutoCollectToggle(enabled)
	autoCollectEnabled = enabled
	if enabled and not isRunningAutoCollect then
		task.spawn(runAutoCollectLoop)
	end
end

local function onAutoRebirthToggle(enabled)
	autoRebirthEnabled = enabled
	if enabled and not isRunningAutoRebirth then
		task.spawn(runAutoRebirthLoop)
	end
end

local function onAutoUpgradeSpeedToggle(enabled)
	autoUpgradeSpeedEnabled = enabled
	if enabled and not isRunningAutoUpgradeSpeed then
		task.spawn(runAutoUpgradeSpeedLoop)
	end
end

local function onAutoUpgradeFloorToggle(enabled)
	autoUpgradeFloorEnabled = enabled
	if enabled and not isRunningAutoUpgradeFloor then
		task.spawn(runAutoUpgradeFloorLoop)
	end
end

UI:Dropdown("SeleRarityDropdown", "Select Rarity", rarityList, onRaritySelected)
UI:Toggle("AutoCollectToggle", "Auto Collect", onAutoCollectToggle)
UI:Toggle("AutoRebirthToggle", "Auto Rebirth", onAutoRebirthToggle)
UI:Toggle("AutoUpgradeSpeedToggle", "Auto Upgrade Speed", onAutoUpgradeSpeedToggle)
UI:Toggle("AutoUpgradeFloorToggle", "Auto Upgrade Floor", onAutoUpgradeFloorToggle)
UI:Button("SellAllButton", "Sell All", function()
	fireSellAll()
end)
UI:Status("Status", "Tik Tok: ValueHat")
