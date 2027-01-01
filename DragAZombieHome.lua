-- Gui
local src = game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua")
local ValueHatUI = loadstring(src)()
assert(ValueHatUI and ValueHatUI.Init, "[ValueHatUI] 載入失敗，請檢查 ValueHatGui7.lua")

local UI = ValueHatUI.Init("Drag a zombie home")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LocalPlayer = Players.LocalPlayer

local ZONE_PADDING = 18
local TARGET_ZONE = "Ground_Misty Forest"
local BOTTOM_RIGHT_MARGIN = 24

local DEFAULT_ZOMBIE_TYPES = {
	"Bruiser",
	"Runner",
	"Spewer",
	"Tank",
	"Walker",
}

local function normalizeName(str)
	if type(str) ~= "string" then return "" end
	return string.lower((str:gsub("^%s*(.-)%s*$", "%1")))
end

local function normalizeZoneKey(str)
	if type(str) ~= "string" then return "" end
	local s = str:gsub("^Ground_", "")
	s = s:gsub("[%s_]+", "")
	return string.lower(s)
end

local worldZones = {}
local autoFarmZombie = false
local autoGrabDizzy = false
local autoPresent = false
local autoAbility = false
local farmSessionId = 0
local grabSessionId = 0
local presentSessionId = 0
local abilitySessionId = 0
local recentlyGrabbed = setmetatable({}, { __mode = "k" })
local dizzySwitchedZombies = setmetatable({}, { __mode = "k" })

local selectedZombieType = "Bruiser"
local selectedZombieModel = nil
local allZombieMode = false

local function getEffectiveZombieType()
	if allZombieMode then
		return "All"
	end
	return selectedZombieType
end

local function resolveZoneObject(zoneName)
	local obj = worldZones[zoneName]
	if obj and obj.Parent then
		return obj
	end

	local world = workspace:FindFirstChild("World")
	if not world then return nil end

	local direct = world:FindFirstChild(zoneName)
	if direct then
		worldZones[zoneName] = direct
		return direct
	end

	local targetKey = normalizeZoneKey(zoneName)
	for _, child in ipairs(world:GetChildren()) do
		if child:IsA("BasePart") or child:IsA("Model") or child:IsA("Folder") then
			if normalizeZoneKey(child.Name) == targetKey then
				worldZones[zoneName] = child
				return child
			end
		end
	end

	return nil
end

local function getZoneBounds(zoneName)
	local obj = resolveZoneObject(zoneName)
	if not obj then return nil end

	if obj:IsA("BasePart") then
		return obj.CFrame, obj.Size
	end

	local okCF, cf = pcall(function() return obj:GetPivot() end)
	local okSize, size = pcall(function() return obj:GetExtentsSize() end)

	if okCF and cf then
		return cf, (okSize and size or Vector3.new(120, 40, 120))
	end
	return nil
end

local function getEntityAnchorCFrame(entity)
	if not entity then return nil end

	if entity:IsA("BasePart") then
		return entity.CFrame
	end

	if entity:IsA("Model") then
		local root = entity:FindFirstChild("HumanoidRootPart") or entity.PrimaryPart
		if root and root:IsA("BasePart") then
			return root.CFrame
		end
	end

	local part = entity:FindFirstChildWhichIsA("BasePart", true)
	if part then
		return part.CFrame
	end

	local ok, pivot = pcall(function() return entity:GetPivot() end)
	return ok and pivot or nil
end

local function getZombieAnchorCFrame(model)
	if not model or not model:IsA("Model") then return nil end
	return getEntityAnchorCFrame(model)
end

local function isPositionInZone(pos, zoneName)
	local zoneCF, zoneSize = getZoneBounds(zoneName)
	if not zoneCF or not zoneSize then
		return false
	end

	local localPos = zoneCF:PointToObjectSpace(pos)
	local halfX = zoneSize.X * 0.5 + ZONE_PADDING
	local halfZ = zoneSize.Z * 0.5 + ZONE_PADDING
	local halfY = math.max(zoneSize.Y * 0.5 + 35, 45)

	return math.abs(localPos.X) <= halfX
		and math.abs(localPos.Z) <= halfZ
		and math.abs(localPos.Y) <= halfY
end

local function hasDizzyStar(model)
	if not model then return false end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc.Name == "DizzyStar" then
			if desc:IsA("ParticleEmitter") then
				if desc.Enabled then
					return true
				end
			else
				return true
			end
		end
	end
	return false
end

local function isValidMistyForestZombie(model, zombieType)
	if not model or not model:IsA("Model") then return false end
	if zombieType and zombieType ~= "All" and model.Name ~= zombieType then return false end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then return false end

	local cf = getZombieAnchorCFrame(model)
	if not cf then return false end

	return isPositionInZone(cf.Position, TARGET_ZONE)
end

local function isValidForestIce(entity)
	if not entity or not entity.Parent then return false end
	if entity.Name ~= "Ice" then return false end

	local cf = getEntityAnchorCFrame(entity)
	if not cf then return false end

	return isPositionInZone(cf.Position, TARGET_ZONE)
end

local function findNearestForestIce()
	local lostPresents = workspace:FindFirstChild("LostPresents")
	if not lostPresents then return nil end

	local char = LocalPlayer and LocalPlayer.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = myRoot and myRoot.Position or Vector3.zero

	local bestEntity, bestDist = nil, math.huge
	for _, child in ipairs(lostPresents:GetChildren()) do
		if isValidForestIce(child) then
			local cf = getEntityAnchorCFrame(child)
			if cf then
				local dist = (cf.Position - myPos).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestEntity = child
				end
			end
		end
	end

	return bestEntity
end

local function teleportToEntity(entity, yOffset)
	local targetCF = getEntityAnchorCFrame(entity)
	if not targetCF then return false end

	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return false end

	if hum then hum.Sit = false end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(targetCF.Position + Vector3.new(0, yOffset or 1.5, 0))
	return true
end

local function buildZombieTypeOptions()
	local seen = {}
	local options = {}

	for _, zType in ipairs(DEFAULT_ZOMBIE_TYPES) do
		if not seen[zType] then
			seen[zType] = true
			table.insert(options, zType)
		end
	end

	pcall(function()
		local zombiesFolder = workspace:FindFirstChild("Zombies")
		if zombiesFolder then
			local extra = {}
			for _, child in ipairs(zombiesFolder:GetChildren()) do
				if child:IsA("Model") and not seen[child.Name] then
					local cf = getZombieAnchorCFrame(child)
					if cf and isPositionInZone(cf.Position, TARGET_ZONE) then
						seen[child.Name] = true
						table.insert(extra, child.Name)
					end
				end
			end
			table.sort(extra)
			for _, name in ipairs(extra) do
				table.insert(options, name)
			end
		end
	end)

	if #options == 0 then
		return { "Bruiser" }
	end
	return options
end

local zombieTypeOptions = buildZombieTypeOptions()
selectedZombieType = zombieTypeOptions[1] or "Bruiser"

local function buildZombieSelectOptions()
	local seen = { ["All Zombie"] = true }
	local options = { "All Zombie" }

	for _, zType in ipairs(zombieTypeOptions) do
		if not seen[zType] then
			seen[zType] = true
			table.insert(options, zType)
		end
	end

	pcall(function()
		local zombiesFolder = workspace:FindFirstChild("Zombies")
		if zombiesFolder then
			local extra = {}
			for _, child in ipairs(zombiesFolder:GetChildren()) do
				if child:IsA("Model") and not seen[child.Name] then
					seen[child.Name] = true
					table.insert(extra, child.Name)
				end
			end
			table.sort(extra)
			for _, name in ipairs(extra) do
				table.insert(options, name)
			end
		end
	end)

	return options
end

local function findMyBase()
	local world = workspace:FindFirstChild("World")
	local camp = world and world:FindFirstChild("Camp")
	local bases = camp and camp:FindFirstChild("Bases")
	if not bases then return nil end

	local targetNames = {
		[normalizeName(LocalPlayer.Name)] = true,
		[normalizeName(LocalPlayer.DisplayName)] = true,
	}

	for i = 1, 12 do
		local baseObj = bases:FindFirstChild("Base" .. i)
		if baseObj then
			local banner = baseObj:FindFirstChild("Banner")
			local surfaceGui = banner and banner:FindFirstChild("SurfaceGui")
			if surfaceGui then
				for _, desc in ipairs(surfaceGui:GetDescendants()) do
					if desc:IsA("TextLabel") and targetNames[normalizeName(desc.Text)] then
						return baseObj
					end
				end
			end
		end
	end

	return nil
end

local function getBaseTeleportCFrame(baseObj)
	if not baseObj then return nil end

	if baseObj:IsA("BasePart") then
		return baseObj.CFrame + Vector3.new(0, baseObj.Size.Y * 0.5 + 4, 0)
	end

	local primary = baseObj:FindFirstChild("Spawn") or baseObj:FindFirstChild("Floor") or baseObj:FindFirstChildWhichIsA("BasePart", true)
	if primary and primary:IsA("BasePart") then
		return CFrame.new(primary.Position + Vector3.new(0, primary.Size.Y * 0.5 + 4, 0))
	end

	local ok, pivot = pcall(function() return baseObj:GetPivot() end)
	return ok and (pivot + Vector3.new(0, 5, 0)) or nil
end

local function teleportToMyBase()
	local myBase = findMyBase()
	if not myBase then
		warn("[AutoGrabDizzy] 找不到自己的 Base (Base1~Base12)")
		return false
	end

	local targetCF = getBaseTeleportCFrame(myBase)
	if not targetCF then return false end

	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return false end

	if hum then hum.Sit = false end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = targetCF
	return true
end

local function fireGrabRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local letGo = remotes and remotes:FindFirstChild("LetGo")
	if letGo and letGo:IsA("RemoteEvent") then
		pcall(function()
			letGo:FireServer("grab", nil)
		end)
	end
end

local function findDizzyZombieInMistyForest(zombieType, ignoreSwitched)
	local zombiesFolder = workspace:FindFirstChild("Zombies")
	if not zombiesFolder then return nil end

	local char = LocalPlayer and LocalPlayer.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = myRoot and myRoot.Position or Vector3.zero

	local bestModel, bestDist = nil, math.huge
	for _, child in ipairs(zombiesFolder:GetChildren()) do
		if isValidMistyForestZombie(child, zombieType) and hasDizzyStar(child) then
			if not (ignoreSwitched and dizzySwitchedZombies[child]) then
				local cf = getZombieAnchorCFrame(child)
				if cf then
					local dist = (cf.Position - myPos).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestModel = child
					end
				end
			end
		end
	end
	return bestModel
end

local function findNearestZombieInMistyForest(zombieType, ignoreSwitched)
	local zombiesFolder = workspace:FindFirstChild("Zombies")
	if not zombiesFolder then return nil end

	local char = LocalPlayer and LocalPlayer.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	local myPos = myRoot and myRoot.Position or Vector3.zero

	local bestModel, bestDist = nil, math.huge
	for _, child in ipairs(zombiesFolder:GetChildren()) do
		if isValidMistyForestZombie(child, zombieType) then
			if not (ignoreSwitched and dizzySwitchedZombies[child]) then
				local cf = getZombieAnchorCFrame(child)
				if cf then
					local dist = (cf.Position - myPos).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestModel = child
					end
				end
			end
		end
	end
	return bestModel
end

local function teleportToZombie(zombieModel)
	return teleportToEntity(zombieModel, 1.5)
end

local function teleportToMistyForestZombieOnce(zombieType)
	local target = (selectedZombieModel and selectedZombieModel.Parent and isValidMistyForestZombie(selectedZombieModel, zombieType) and selectedZombieModel)
		or findNearestZombieInMistyForest(zombieType, true)
		or findNearestZombieInMistyForest(zombieType, false)

	if target then
		return teleportToZombie(target)
	end

	local zoneCF, zoneSize = getZoneBounds(TARGET_ZONE)
	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if zoneCF and root then
		local topY = (zoneSize and zoneSize.Y * 0.5 or 0) + 5
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = zoneCF + Vector3.new(0, topY, 0)
		return true
	end
	return false
end

local function clickBottomRight()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local x = math.max(0, vp.X - BOTTOM_RIGHT_MARGIN)
	local y = math.max(0, vp.Y - BOTTOM_RIGHT_MARGIN)

	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.03)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
	end
end

local function pressKeyOnce(keyCode)
	if not VirtualInputManager then return end
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		task.wait(0.04)
		VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
	end)
end

local function waitInterruptible(seconds, isActiveFn)
	local deadline = os.clock() + seconds
	while isActiveFn() and os.clock() < deadline do
		task.wait(0.1)
	end
end

local function isZombieOnGrabCooldown(model)
	local expireAt = recentlyGrabbed[model]
	if not expireAt then return false end
	if os.clock() >= expireAt then
		recentlyGrabbed[model] = nil
		return false
	end
	return true
end

-- Menu & Controls
local autoFeatures = UI:Menu("AutoFeatures", "Auto Features")

local function addMenuControl(controlType, ...)
	local args = { ... }
	local ok, res = pcall(function()
		return autoFeatures[controlType](autoFeatures, table.unpack(args))
	end)
	if not ok then
		warn(("[ValueHatUI] Menu 元件 %s 建立失敗: %s"):format(tostring(controlType), tostring(res)))
		return nil
	end
	return res
end

local zombieSelectOptions = buildZombieSelectOptions()
local selectZombieDropdown = nil

local function refreshSelectZombieDropdown()
	if selectZombieDropdown and selectZombieDropdown.Refresh then
		pcall(function()
			selectZombieDropdown:Refresh(buildZombieSelectOptions(), true)
		end)
	end
end

addMenuControl("Dropdown", "SelectZombieType", "Select Zombie Type", zombieTypeOptions, function(option)
	if option and option ~= "" then
		allZombieMode = false
		selectedZombieType = option
		selectedZombieModel = nil
		table.clear(dizzySwitchedZombies)
		refreshSelectZombieDropdown()
		pcall(function()
			teleportToMistyForestZombieOnce(getEffectiveZombieType())
		end)
	end
end)

addMenuControl("Toggle", "AutoFarmZombie", "Auto Farm Zombie", function(on)
	autoFarmZombie = on
	farmSessionId += 1
	if not on then return end

	local sessionId = farmSessionId
	task.spawn(function()
		while autoFarmZombie and farmSessionId == sessionId do
			pcall(function()
				local filterType = getEffectiveZombieType()
				local target = selectedZombieModel
				if not (target and target.Parent and isValidMistyForestZombie(target, filterType)) then
					target = findNearestZombieInMistyForest(filterType, true)
					if not target then
						table.clear(dizzySwitchedZombies)
						target = findNearestZombieInMistyForest(filterType, false)
					end
				end

				if target and teleportToZombie(target) then
					if hasDizzyStar(target) then
						task.wait(0.15)
						if not autoFarmZombie or farmSessionId ~= sessionId then return end
						teleportToZombie(target)

						-- 出現 dizzy 就換下一個
						dizzySwitchedZombies[target] = true
						if selectedZombieModel == target then
							selectedZombieModel = nil
						end

						task.wait(0.15)
					else
						clickBottomRight()
					end
				end
			end)
			task.wait(0.08)
		end
	end)
end)

addMenuControl("Toggle", "AutoGrabDizzy", "Auto Grab dizzy", function(on)
	autoGrabDizzy = on
	grabSessionId += 1
	if not on then return end

	local sessionId = grabSessionId
	task.spawn(function()
		while autoGrabDizzy and grabSessionId == sessionId do
			pcall(function()
				local filterType = getEffectiveZombieType()
				local dizzyTarget = findDizzyZombieInMistyForest(filterType, false)
					or findDizzyZombieInMistyForest(nil, false)

				if dizzyTarget and not isZombieOnGrabCooldown(dizzyTarget) then
					recentlyGrabbed[dizzyTarget] = os.clock() + 4
					dizzySwitchedZombies[dizzyTarget] = true
					if selectedZombieModel == dizzyTarget then
						selectedZombieModel = nil
					end

					teleportToZombie(dizzyTarget)

					waitInterruptible(2, function()
						return autoGrabDizzy and grabSessionId == sessionId
					end)
					if not autoGrabDizzy or grabSessionId ~= sessionId then return end

					fireGrabRemote()
					task.wait(0.2)
					teleportToMyBase()

					waitInterruptible(1, function()
						return autoGrabDizzy and grabSessionId == sessionId
					end)
				end
			end)
			task.wait(0.1)
		end
	end)
end)

addMenuControl("Toggle", "AutoPresent", "Auto Present", function(on)
	autoPresent = on
	presentSessionId += 1
	if not on then return end

	local sessionId = presentSessionId
	task.spawn(function()
		while autoPresent and presentSessionId == sessionId do
			pcall(function()
				local ice = findNearestForestIce()
				if not ice then return end

				while autoPresent and presentSessionId == sessionId and isValidForestIce(ice) do
					teleportToEntity(ice, 2)
					clickBottomRight()
					task.wait(0.12)
				end

				if not autoPresent or presentSessionId ~= sessionId then return end

				waitInterruptible(2, function()
					return autoPresent and presentSessionId == sessionId
				end)
			end)
			task.wait(0.15)
		end
	end)
end)

addMenuControl("Toggle", "AutoAbility", "Auto abillity", function(on)
	autoAbility = on
	abilitySessionId += 1
	if not on then return end

	local sessionId = abilitySessionId
	local keys = { Enum.KeyCode.R, Enum.KeyCode.Z, Enum.KeyCode.X }

	task.spawn(function()
		while autoAbility and abilitySessionId == sessionId do
			for _, keyCode in ipairs(keys) do
				if not autoAbility or abilitySessionId ~= sessionId then return end
				pressKeyOnce(keyCode)
				waitInterruptible(0.15, function()
					return autoAbility and abilitySessionId == sessionId
				end)
			end
			waitInterruptible(0.25, function()
				return autoAbility and abilitySessionId == sessionId
			end)
		end
	end)
end)

-- 獨立放在主 UI，不放進 AutoFeatures Menu
local okDropdown, dropdownRes = pcall(function()
	return UI:Dropdown("SelectZombie", "Select Zombie", zombieSelectOptions, function(option)
		if not option or option == "" then return end

		if option == "All Zombie" then
			allZombieMode = true
			selectedZombieModel = nil
			table.clear(dizzySwitchedZombies)
			pcall(function()
				teleportToMistyForestZombieOnce("All")
			end)
			return
		end

		allZombieMode = false
		selectedZombieType = option
		selectedZombieModel = nil
		table.clear(dizzySwitchedZombies)
		pcall(function()
			teleportToMistyForestZombieOnce(selectedZombieType)
		end)
	end)
end)
if okDropdown then
	selectZombieDropdown = dropdownRes
else
	warn("[ValueHatUI] 獨立 SelectZombie Dropdown 建立失敗: " .. tostring(dropdownRes))
end

pcall(function()
	UI:Status("Info", "YouTube: ValueHat")
end)
