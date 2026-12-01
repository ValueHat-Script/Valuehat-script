local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui6.lua"))().Init("Snipe For Animals")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local selectedStageName = nil
local autoAnimalsEnabled = false
local isRunningAutoAnimals = false

local equipBestEnabled = false
local isRunningEquipBest = false

local trainBonusEnabled = false
local isRunningTrainBonus = false

local function getStagesFolder()
	local stages = Workspace:FindFirstChild("Stages")
	if stages then
		return stages
	end
	return Workspace:FindFirstChild("Stages", true)
end

local function getStageNames()
	local stagesFolder = getStagesFolder()
	local names = {}
	if stagesFolder then
		for _, child in ipairs(stagesFolder:GetChildren()) do
			table.insert(names, child.Name)
		end
	end
	table.sort(names)
	if #names == 0 then
		table.insert(names, "All")
	end
	return names
end

local function getHerdViewFolder()
	local herdView = Workspace:FindFirstChild("HerdView")
	if herdView then
		return herdView
	end
	return Workspace:FindFirstChild("HerdView", true)
end

local function getReachWallObject()
	local wall = Workspace:FindFirstChild("ReachWall")
	if wall and wall.Parent then
		return wall
	end
	local found = Workspace:FindFirstChild("ReachWall", true)
	if found and found.Parent then
		return found
	end
	return nil
end

local function getRemotesFolder()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		return remotes
	end
	return ReplicatedStorage:FindFirstChild("Remotes", true)
end

local function fireEquipBest()
	local remotes = getRemotesFolder()
	local eggAction = remotes and remotes:FindFirstChild("EggAction")
	if eggAction and eggAction:IsA("RemoteEvent") then
		pcall(function()
			eggAction:FireServer("EquipBest", nil)
		end)
	end
end

local function fireTrainBonus()
	local remotes = getRemotesFolder()
	local afkBoost = remotes and remotes:FindFirstChild("AfkBoost")
	if afkBoost and afkBoost:IsA("RemoteEvent") then
		pcall(function()
			afkBoost:FireServer()
		end)
	end
end

local function fireSellAll()
	local remotes = getRemotesFolder()
	local eggAction = remotes and remotes:FindFirstChild("EggAction")
	if eggAction and eggAction:IsA("RemoteEvent") then
		pcall(function()
			eggAction:FireServer("SellAll", nil)
		end)
	end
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

local function getPlayerPosition()
	local char = LocalPlayer.Character
	if not char then
		local charactersFolder = Workspace:FindFirstChild("Characters")
		char = charactersFolder and charactersFolder:FindFirstChild(LocalPlayer.Name)
	end
	if not char then
		return nil
	end

	local root = char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
		or (char:IsA("Model") and char.PrimaryPart)
		or char:FindFirstChildWhichIsA("BasePart", true)

	if root then
		return root.Position
	end

	return getObjectPosition(char)
end

local function getStageFloorParts(stageName)
	local stagesFolder = getStagesFolder()
	if not stagesFolder or not stageName or stageName == "" or stageName == "All" then
		return {}
	end

	local stageObj = stagesFolder:FindFirstChild(stageName)
	if not stageObj then
		return {}
	end

	local floorParts = {}
	local fallbackParts = {}

	local function scanObj(obj)
		if obj:IsA("BasePart") then
			table.insert(fallbackParts, obj)
			if string.lower(obj.Name) == "floor" or string.find(string.lower(obj.Name), "floor", 1, true) then
				table.insert(floorParts, obj)
			end
		end
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") then
				table.insert(fallbackParts, desc)
				if string.lower(desc.Name) == "floor" or string.find(string.lower(desc.Name), "floor", 1, true) then
					table.insert(floorParts, desc)
				end
			end
		end
	end

	scanObj(stageObj)
	return #floorParts > 0 and floorParts or fallbackParts
end

local function isPositionAboveFloorCorrespondsToStage(pos, floorPart, stageObj)
	if not pos or not floorPart then
		return false
	end

	local localPos = floorPart.CFrame:PointToObjectSpace(pos)
	local halfX = floorPart.Size.X * 0.5 + 3
	local halfZ = floorPart.Size.Z * 0.5 + 3
	local floorTopY = floorPart.Position.Y + (floorPart.Size.Y * 0.5)

	if math.abs(localPos.X) > halfX or math.abs(localPos.Z) > halfZ then
		return false
	end
	if pos.Y < (floorTopY - 3) or pos.Y > (floorTopY + 120) then
		return false
	end

	local origin = Vector3.new(pos.X, floorTopY + 0.2, pos.Z)
	local direction = Vector3.new(0, math.max(pos.Y - floorTopY + 8, 12), 0)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { stageObj }

	local result = Workspace:Raycast(origin, direction, rayParams)
	if result and result.Instance and result.Instance:IsDescendantOf(stageObj) then
		return true
	end

	return true
end

local function isModelInSelectedStage(modelPos, stageName)
	if not modelPos or not stageName or stageName == "" or stageName == "All" then
		return true
	end

	local stagesFolder = getStagesFolder()
	local stageObj = stagesFolder and stagesFolder:FindFirstChild(stageName)
	if not stageObj then
		return true
	end

	local floorParts = getStageFloorParts(stageName)
	if #floorParts == 0 then
		return true
	end

	for _, floorPart in ipairs(floorParts) do
		if isPositionAboveFloorCorrespondsToStage(modelPos, floorPart, stageObj) then
			return true
		end
	end

	return false
end

local function getHerdId(model)
	if not model then
		return nil
	end

	local attr = model:GetAttribute("HerdId")
	if attr ~= nil then
		local num = tonumber(attr)
		if num then
			return num
		end
	end

	local herdIdObj = model:FindFirstChild("HerdId", true)
	if herdIdObj then
		if herdIdObj:IsA("ValueBase") then
			local num = tonumber(herdIdObj.Value)
			if num then
				return num
			end
		elseif herdIdObj:IsA("Configuration") or herdIdObj:IsA("Folder") then
			local valChild = herdIdObj:FindFirstChildWhichIsA("ValueBase", true)
			if valChild then
				local num = tonumber(valChild.Value)
				if num then
					return num
				end
			end
		end
	end

	return nil
end

local function isBetweenPlayerAndWall(targetPos, playerPos, wallPos)
	local toWall = wallPos - playerPos
	local wallDistSq = toWall:Dot(toWall)
	if wallDistSq <= 1e-4 then
		return true
	end

	local toTarget = targetPos - playerPos
	local t = toTarget:Dot(toWall) / wallDistSq
	return t >= 0 and t <= 1
end

local function collectTargetAnimals()
	local targets = {}
	local herdView = getHerdViewFolder()
	if not herdView then
		return targets
	end

	local reachWall = getReachWallObject()
	local wallPos = getObjectPosition(reachWall)
	local playerPos = wallPos and getPlayerPosition() or nil

	for _, desc in ipairs(herdView:GetDescendants()) do
		if desc:IsA("Model") then
			local pos = getObjectPosition(desc)
			local herdId = getHerdId(desc)
			if pos and herdId then
				local inStage = isModelInSelectedStage(pos, selectedStageName)
				local inWallRange = true
				if wallPos and playerPos then
					inWallRange = isBetweenPlayerAndWall(pos, playerPos, wallPos)
				end

				if inStage and inWallRange then
					table.insert(targets, {
						model = desc,
						pos = pos,
						herdId = herdId,
					})
				end
			end
		end
	end

	return targets
end

local function fireAnimalAttack(targetPos, herdId)
	local remotes = getRemotesFolder()
	if not remotes or not targetPos or not herdId then
		return
	end

	local shotFx = remotes:FindFirstChild("ShotFx")
	local herdShoot = remotes:FindFirstChild("HerdShoot")

	pcall(function()
		if shotFx and shotFx:IsA("RemoteEvent") then
			shotFx:FireServer(targetPos)
		end
		task.wait(0.04)
		if herdShoot and herdShoot:IsA("RemoteEvent") then
			herdShoot:FireServer(herdId)
		end
	end)
end

local function runAutoAnimalsLoop()
	if isRunningAutoAnimals then
		return
	end
	isRunningAutoAnimals = true

	while autoAnimalsEnabled do
		local targets = collectTargetAnimals()
		for _, entry in ipairs(targets) do
			if not autoAnimalsEnabled then
				break
			end
			if entry.model and entry.model.Parent then
				local currentPos = getObjectPosition(entry.model) or entry.pos
				fireAnimalAttack(currentPos, entry.herdId)
				task.wait(0.05)
			end
		end
		task.wait(0.1)
	end

	isRunningAutoAnimals = false
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		fireEquipBest()
		task.wait(1)
	end

	isRunningEquipBest = false
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		fireTrainBonus()
		task.wait(1)
	end

	isRunningTrainBonus = false
end

local stageList = getStageNames()
if #stageList > 0 then
	selectedStageName = stageList[1]
end

local function onSelectStage(stageName)
	selectedStageName = stageName
end

local function onAutoAnimalsToggle(enabled)
	autoAnimalsEnabled = enabled
	if enabled and not isRunningAutoAnimals then
		task.spawn(runAutoAnimalsLoop)
	end
end

local function onEquipBestToggle(enabled)
	equipBestEnabled = enabled
	if enabled and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end

local function onTrainBonusToggle(enabled)
	trainBonusEnabled = enabled
	if enabled and not isRunningTrainBonus then
		task.spawn(runTrainBonusLoop)
	end
end

UI:Dropdown("SelectStageDropdown", "Select Stage", stageList, function(val)
	onSelectStage(val)
end)

UI:Toggle("AutoAnimalsToggle", "Auto Animals", onAutoAnimalsToggle)
UI:Toggle("EquipBestToggle", "Equip Best", onEquipBestToggle)
UI:Toggle("TrainBonusToggle", "Train Bonus", onTrainBonusToggle)
UI:Button("SellAllButton", "Sell All", function()
	fireSellAll()
end)
UI:Status("Status", "Tik Tok: ValueHat")
