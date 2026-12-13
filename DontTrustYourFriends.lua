local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Don't trust your friends")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local itemEspEnabled = false
local isRunningItemEsp = false

local monsterEspEnabled = false
local isRunningMonsterEsp = false

local SCAN_INTERVAL = 0.25
local MAX_ESP_DISTANCE = 1500
local ITEM_TP_HEIGHT_OFFSET = 3
local FLOOR_TP_HEIGHT_OFFSET = 3.5
local FLOOR_XY_PADDING = 2
local FLOOR_MIN_Y_OFFSET = -6
local FLOOR_MAX_Y_OFFSET = 14

local COLOR_PALETTE = {
	Color3.fromRGB(0, 255, 170),
	Color3.fromRGB(255, 85, 127),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(185, 110, 255),
	Color3.fromRGB(255, 130, 50),
	Color3.fromRGB(60, 235, 255),
	Color3.fromRGB(150, 255, 90),
	Color3.fromRGB(255, 105, 220),
	Color3.fromRGB(120, 145, 255),
}

local modelNameColorMap = {}
local nextColorIndex = 1

local itemEspEntries = {}
local itemUpdateConn = nil

local monsterEspEntries = {}
local monsterUpdateConn = nil

local lastRandomItem = nil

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

local function getTargetAnchor(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") then
		if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
			return obj.PrimaryPart
		end
		local hrp = obj:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp
		end
		return obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function getTargetCFrame(obj, heightOffset)
	if not obj or not obj.Parent then
		return nil
	end

	local offset = heightOffset or 0

	if obj:IsA("BasePart") then
		return obj.CFrame * CFrame.new(0, (obj.Size.Y * 0.5) + offset, 0)
	elseif obj:IsA("Attachment") then
		return obj.WorldCFrame * CFrame.new(0, offset, 0)
	elseif obj:IsA("Model") then
		local anchor = getTargetAnchor(obj)
		if anchor then
			return anchor.CFrame * CFrame.new(0, (anchor.Size.Y * 0.5) + offset, 0)
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot()
		end)
		if ok and pivot then
			return pivot * CFrame.new(0, offset, 0)
		end
	end

	local part = obj:FindFirstChildWhichIsA("BasePart", true)
	if part then
		return part.CFrame * CFrame.new(0, (part.Size.Y * 0.5) + offset, 0)
	end

	return nil
end

local function teleportCharacterToCFrame(destCF)
	local _, hum, root = getCharacterParts()
	if not (hum and root and destCF) then
		return false
	end

	if hum.Sit then
		hum.Sit = false
	end
	if hum.PlatformStand then
		hum.PlatformStand = false
	end

	local keepRot = root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.new(destCF.Position) * keepRot
	return true
end

-- ==================== Lift Floor 判斷與 TP Back ====================

local function getLiftFloorTarget()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return nil
	end
	local lift = mapFolder:FindFirstChild("Lift")
	if not lift then
		return nil
	end
	return lift:FindFirstChild("Floor")
end

local function getFloorParts(floorObj)
	local parts = {}
	if not floorObj then
		return parts
	end
	if floorObj:IsA("BasePart") then
		parts[#parts + 1] = floorObj
	end
	for _, desc in ipairs(floorObj:GetDescendants()) do
		if desc:IsA("BasePart") then
			parts[#parts + 1] = desc
		end
	end
	return parts
end

local function isItemOnLiftFloor(itemObj, floorObj)
	if not (itemObj and itemObj.Parent and floorObj and floorObj.Parent) then
		return false
	end

	if itemObj:IsDescendantOf(floorObj) then
		return true
	end

	local itemCF = getTargetCFrame(itemObj, 0)
	if not itemCF then
		return false
	end
	local itemPos = itemCF.Position

	local floorParts = getFloorParts(floorObj)
	if #floorParts > 0 then
		for _, part in ipairs(floorParts) do
			local localPos = part.CFrame:PointToObjectSpace(itemPos)
			local halfX = (part.Size.X * 0.5) + FLOOR_XY_PADDING
			local halfZ = (part.Size.Z * 0.5) + FLOOR_XY_PADDING
			local halfY = part.Size.Y * 0.5

			local withinXZ = math.abs(localPos.X) <= halfX and math.abs(localPos.Z) <= halfZ
			local withinY = localPos.Y >= (FLOOR_MIN_Y_OFFSET - halfY) and localPos.Y <= (FLOOR_MAX_Y_OFFSET + halfY)

			if withinXZ and withinY then
				return true
			end
		end
		return false
	end

	local floorCF = getTargetCFrame(floorObj, 0)
	if floorCF then
		local delta = itemPos - floorCF.Position
		local horizDist = Vector2.new(delta.X, delta.Z).Magnitude
		if horizDist <= 12 and math.abs(delta.Y) <= 10 then
			return true
		end
	end

	return false
end

local function tpBackToLiftFloor()
	local floorObj = getLiftFloorTarget()
	if not floorObj then
		warn("[TP Back] 找不到 workspace.Map.Lift.Floor")
		return
	end

	local destCF = getTargetCFrame(floorObj, FLOOR_TP_HEIGHT_OFFSET)
	if not destCF then
		warn("[TP Back] 無法取得 Floor 座標")
		return
	end

	teleportCharacterToCFrame(destCF)
end

-- ==================== TP Random Item ====================

local function collectPickupModels()
	local pickupsFolder = Workspace:FindFirstChild("Pickups")
	if not pickupsFolder then
		return {}
	end

	local floorObj = getLiftFloorTarget()
	local models = {}

	for _, desc in ipairs(pickupsFolder:GetDescendants()) do
		if desc:IsA("Model") and getTargetCFrame(desc, ITEM_TP_HEIGHT_OFFSET) then
			if not isItemOnLiftFloor(desc, floorObj) then
				models[#models + 1] = desc
			end
		end
	end

	return models
end

local function tpToRandomItem()
	local models = collectPickupModels()
	if #models == 0 then
		warn("[TP Random Item] 找不到可用的 Pickups Model（或都在 workspace.Map.Lift.Floor 上）")
		return
	end

	local candidates = {}
	for _, m in ipairs(models) do
		if #models == 1 or m ~= lastRandomItem then
			candidates[#candidates + 1] = m
		end
	end

	local chosen = candidates[math.random(1, #candidates)]
	local destCF = getTargetCFrame(chosen, ITEM_TP_HEIGHT_OFFSET)
	if destCF and teleportCharacterToCFrame(destCF) then
		lastRandomItem = chosen
	end
end

-- ==================== 共用 ESP 輔助 ====================

local function getColorForName(name)
	local key = tostring(name or "Target")
	if modelNameColorMap[key] then
		return modelNameColorMap[key]
	end

	local color = COLOR_PALETTE[nextColorIndex]
	nextColorIndex += 1
	if nextColorIndex > #COLOR_PALETTE then
		local hash = 0
		for i = 1, #key do
			hash = (hash * 31 + string.byte(key, i)) % 360
		end
		color = Color3.fromHSV(hash / 360, 0.85, 1)
	end

	modelNameColorMap[key] = color
	return color
end

local function getEspGuiFolder(folderName)
	local coreGui = game:GetService("CoreGui")
	local folder = coreGui:FindFirstChild(folderName)
	if not folder then
		local ok, created = pcall(function()
			local f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = coreGui
			return f
		end)
		if ok and created then
			folder = created
		else
			local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
			if playerGui then
				folder = playerGui:FindFirstChild(folderName)
				if not folder then
					folder = Instance.new("Folder")
					folder.Name = folderName
					folder.Parent = playerGui
				end
			end
		end
	end
	return folder
end

local function removeEspEntry(entriesMap, target)
	local entry = entriesMap[target]
	if not entry then
		return
	end
	if entry.highlight and entry.highlight.Parent then
		entry.highlight:Destroy()
	end
	if entry.billboard and entry.billboard.Parent then
		entry.billboard:Destroy()
	end
	entriesMap[target] = nil
end

local function clearEspGroup(entriesMap, folderName)
	for target in pairs(entriesMap) do
		removeEspEntry(entriesMap, target)
	end
	table.clear(entriesMap)

	local coreGui = game:GetService("CoreGui")
	local cgFolder = coreGui:FindFirstChild(folderName)
	if cgFolder then
		cgFolder:Destroy()
	end

	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local pgFolder = playerGui and playerGui:FindFirstChild(folderName)
	if pgFolder then
		pgFolder:Destroy()
	end
end

local function createEspEntry(entriesMap, folderName, prefix, target, fixedColor)
	local anchor = getTargetAnchor(target)
	if not anchor then
		return
	end

	local color = fixedColor or getColorForName(target.Name)

	local highlight = Instance.new("Highlight")
	highlight.Name = prefix .. "_Highlight"
	highlight.Adornee = target
	highlight.FillColor = color
	highlight.FillTransparency = 0.55
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = target

	local billboard = Instance.new("BillboardGui")
	billboard.Name = prefix .. "_Tag"
	billboard.Adornee = anchor
	billboard.Size = UDim2.fromOffset(150, 34)
	billboard.StudsOffset = Vector3.new(0, 2.4, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = MAX_ESP_DISTANCE
	billboard.Parent = getEspGuiFolder(folderName)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = target.Name
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(15, 15, 20)
	label.TextStrokeTransparency = 0.15
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = billboard

	entriesMap[target] = {
		highlight = highlight,
		billboard = billboard,
		label = label,
		anchor = anchor,
		color = color,
	}
end

local function updateEspDistances(entriesMap)
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local originPos = root and root.Position

	for target, entry in pairs(entriesMap) do
		if not target.Parent then
			removeEspEntry(entriesMap, target)
		else
			local anchor = entry.anchor and entry.anchor.Parent and entry.anchor or getTargetAnchor(target)
			if anchor then
				entry.anchor = anchor
				if entry.billboard and entry.billboard.Adornee ~= anchor then
					entry.billboard.Adornee = anchor
				end
				if entry.label then
					if originPos then
						local dist = math.floor((anchor.Position - originPos).Magnitude)
						entry.label.Text = string.format("%s [%dm]", target.Name, dist)
					else
						entry.label.Text = target.Name
					end
				end
			end
		end
	end
end

-- ==================== Item ESP ====================

local ITEM_ESP_FOLDER = "ValueHatItemEspGuis"

local function refreshItemEspTargets()
	local currentModels = collectPickupModels()
	local activeSet = {}

	for _, model in ipairs(currentModels) do
		if model.Parent and getTargetAnchor(model) then
			activeSet[model] = true
			if not itemEspEntries[model] then
				createEspEntry(itemEspEntries, ITEM_ESP_FOLDER, "ValueHatItemEsp", model, nil)
			else
				local expectedColor = getColorForName(model.Name)
				local entry = itemEspEntries[model]
				if entry.color ~= expectedColor then
					entry.color = expectedColor
					if entry.highlight then
						entry.highlight.FillColor = expectedColor
						entry.highlight.OutlineColor = expectedColor
					end
					if entry.label then
						entry.label.TextColor3 = expectedColor
					end
				end
			end
		end
	end

	for model in pairs(itemEspEntries) do
		if not activeSet[model] or not model.Parent then
			removeEspEntry(itemEspEntries, model)
		end
	end
end

local function stopItemEsp()
	if itemUpdateConn then
		itemUpdateConn:Disconnect()
		itemUpdateConn = nil
	end
	clearEspGroup(itemEspEntries, ITEM_ESP_FOLDER)
	isRunningItemEsp = false
end

local function startItemEsp()
	if isRunningItemEsp then
		return
	end
	isRunningItemEsp = true

	refreshItemEspTargets()
	updateEspDistances(itemEspEntries)

	itemUpdateConn = RunService.RenderStepped:Connect(function()
		if not itemEspEnabled then
			stopItemEsp()
			return
		end
		updateEspDistances(itemEspEntries)
	end)

	task.spawn(function()
		while itemEspEnabled do
			refreshItemEspTargets()
			local tStart = os.clock()
			while itemEspEnabled and (os.clock() - tStart) < SCAN_INTERVAL do
				task.wait(0.05)
			end
		end
	end)
end

-- ==================== Monster ESP (workspace.Monster) ====================

local MONSTER_ESP_FOLDER = "ValueHatMonsterEspGuis"
local MONSTER_COLOR = Color3.fromRGB(255, 65, 65)

local function collectMonsterTargets()
	local monsterFolder = Workspace:FindFirstChild("Monster")
	if not monsterFolder then
		return {}
	end

	local targets = {}
	local seen = {}

	for _, desc in ipairs(monsterFolder:GetDescendants()) do
		if desc:IsA("Model") and not seen[desc] and getTargetAnchor(desc) then
			seen[desc] = true
			targets[#targets + 1] = desc
		end
	end

	if #targets == 0 then
		for _, child in ipairs(monsterFolder:GetChildren()) do
			if child:IsA("BasePart") and not seen[child] then
				seen[child] = true
				targets[#targets + 1] = child
			end
		end
	end

	return targets
end

local function refreshMonsterEspTargets()
	local currentMonsters = collectMonsterTargets()
	local activeSet = {}

	for _, monster in ipairs(currentMonsters) do
		if monster.Parent and getTargetAnchor(monster) then
			activeSet[monster] = true
			if not monsterEspEntries[monster] then
				createEspEntry(monsterEspEntries, MONSTER_ESP_FOLDER, "ValueHatMonsterEsp", monster, MONSTER_COLOR)
			end
		end
	end

	for monster in pairs(monsterEspEntries) do
		if not activeSet[monster] or not monster.Parent then
			removeEspEntry(monsterEspEntries, monster)
		end
	end
end

local function stopMonsterEsp()
	if monsterUpdateConn then
		monsterUpdateConn:Disconnect()
		monsterUpdateConn = nil
	end
	clearEspGroup(monsterEspEntries, MONSTER_ESP_FOLDER)
	isRunningMonsterEsp = false
end

local function startMonsterEsp()
	if isRunningMonsterEsp then
		return
	end
	isRunningMonsterEsp = true

	refreshMonsterEspTargets()
	updateEspDistances(monsterEspEntries)

	monsterUpdateConn = RunService.RenderStepped:Connect(function()
		if not monsterEspEnabled then
			stopMonsterEsp()
			return
		end
		updateEspDistances(monsterEspEntries)
	end)

	task.spawn(function()
		while monsterEspEnabled do
			refreshMonsterEspTargets()
			local tStart = os.clock()
			while monsterEspEnabled and (os.clock() - tStart) < SCAN_INTERVAL do
				task.wait(0.05)
			end
		end
	end)
end

-- ==================== UI ====================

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
	warn("[UI] 找不到按鈕方法，請確認 ValueHatGui7.lua 的按鈕函式名稱")
end

UI:Toggle("ItemEspToggle", "Item ESP", function(enabled)
	itemEspEnabled = enabled
	if enabled then
		startItemEsp()
	else
		stopItemEsp()
	end
end)

UI:Toggle("MonsterEspToggle", "Monster ESP", function(enabled)
	monsterEspEnabled = enabled
	if enabled then
		startMonsterEsp()
	else
		stopMonsterEsp()
	end
end)

addUiButton("TpRandomItemButton", "TP Random Item", function()
	tpToRandomItem()
end)

addUiButton("TpBackButton", "TP Back", function()
	tpBackToLiftFloor()
end)

UI:Status("Status", "Tik Tok: ValueHat")
