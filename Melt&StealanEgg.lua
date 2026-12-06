local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Melt & Steal an Egg")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local selectedZoneName = nil
local autoMeltEnabled = false
local equipBestEnabled = false
local isRunningAutoMelt = false
local isRunningEquipBest = false

local TWEEN_SPEED = 28
local DISAPPEAR_WAIT_SECONDS = 3
local LOOP_DELAY = 0.25
local EQUIP_BEST_INTERVAL = 2.5
local POSITION_TOLERANCE = 4
local NEARBY_PROMPT_RADIUS = 5
local PROMPT_COOLDOWN = 0.6
local RETURN_OFFSET = Vector3.new(-4, 3, 21)

local recentPromptTriggered = {}

local function triggerEquipBestOnce()
	pcall(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local pets = remotes and remotes:FindFirstChild("Pets")
		local equipBest = pets and pets:FindFirstChild("EquipBest")
		if equipBest and equipBest:IsA("RemoteFunction") then
			equipBest:InvokeServer()
		elseif equipBest and equipBest:IsA("RemoteEvent") then
			equipBest:FireServer()
		end
	end)
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		triggerEquipBestOnce()
		local elapsed = 0
		while equipBestEnabled and elapsed < EQUIP_BEST_INTERVAL do
			task.wait(0.2)
			elapsed += 0.2
		end
	end

	isRunningEquipBest = false
end

local function applyTweenSpeed(speedVal)
	if type(speedVal) ~= "number" then
		return
	end
	TWEEN_SPEED = math.clamp(speedVal, 15, 80)
end

local function getZonesFolder()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return nil
	end
	return mapFolder:FindFirstChild("Zones")
end

local function getZoneList()
	local zonesFolder = getZonesFolder()
	local list = {}
	if not zonesFolder then
		return list
	end
	for _, child in ipairs(zonesFolder:GetChildren()) do
		if child:IsA("Folder") or child:IsA("Model") or #child:GetChildren() > 0 then
			table.insert(list, child.Name)
		end
	end
	table.sort(list)
	return list
end

local function resolveZoneInstance(zoneName)
	local zonesFolder = getZonesFolder()
	if not zonesFolder or not zoneName then
		return nil
	end
	local direct = zonesFolder:FindFirstChild(zoneName)
	if direct then
		return direct
	end
	local lowerTarget = string.lower(zoneName)
	for _, child in ipairs(zonesFolder:GetChildren()) do
		if string.find(string.lower(child.Name), lowerTarget, 1, true) then
			return child
		end
	end
	return nil
end

local function collectBaseParts(container, outList)
	if not container then
		return
	end
	if container:IsA("BasePart") then
		table.insert(outList, container)
		return
	end
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("BasePart") then
			table.insert(outList, desc)
		end
	end
end

local function getZoneGroundParts(zoneObj)
	if not zoneObj then
		return {}
	end
	local parts = {}
	local groundObj = zoneObj:FindFirstChild("Ground") or zoneObj:FindFirstChild("Ground", true)
	if groundObj then
		collectBaseParts(groundObj, parts)
	end
	if #parts == 0 then
		collectBaseParts(zoneObj, parts)
	end
	return parts
end

local function getModelWorldCFrame(model)
	if not model or not model.Parent then
		return nil
	end
	if model:IsA("Model") then
		if model.PrimaryPart then
			return model.PrimaryPart.CFrame
		end
		local ok, pivot = pcall(function()
			return model:GetPivot()
		end)
		if ok and pivot then
			return pivot
		end
		local part = model:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	elseif model:IsA("BasePart") then
		return model.CFrame
	else
		local part = model:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	end
	return nil
end

local function isPositionInPartBounds(pos, part, tolerance)
	if not pos or not part or not part.Parent then
		return false
	end
	local localPos = part.CFrame:PointToObjectSpace(pos)
	local halfSize = part.Size * 0.5
	local tol = tolerance or 0
	return math.abs(localPos.X) <= (halfSize.X + tol)
		and math.abs(localPos.Z) <= (halfSize.Z + tol)
		and math.abs(localPos.Y) <= (halfSize.Y + tol + 25)
end

local function isEggInSelectedZone(eggModel, groundParts)
	local eggCF = getModelWorldCFrame(eggModel)
	if not eggCF or not groundParts or #groundParts == 0 then
		return false
	end
	for _, part in ipairs(groundParts) do
		if isPositionInPartBounds(eggCF.Position, part, POSITION_TOLERANCE) then
			return true
		end
	end
	return false
end

local function getEggsInSelectedZone()
	local zoneObj = resolveZoneInstance(selectedZoneName)
	if not zoneObj then
		return {}
	end
	local groundParts = getZoneGroundParts(zoneObj)
	if #groundParts == 0 then
		return {}
	end

	local eggsFolder = Workspace:FindFirstChild("Eggs")
	if not eggsFolder then
		return {}
	end

	local matched = {}
	for _, child in ipairs(eggsFolder:GetChildren()) do
		if child:IsA("Model") and isEggInSelectedZone(child, groundParts) then
			table.insert(matched, child)
		end
	end
	return matched
end

local function getRootPart()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart")
end

local function getPromptWorldPosition(prompt)
	if not prompt or not prompt.Parent then
		return nil
	end
	local parent = prompt.Parent
	if parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("Model") then
		local cf = getModelWorldCFrame(parent)
		return cf and cf.Position or nil
	else
		local part = parent:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position or nil
	end
end

local function firePrompt(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
		return false
	end
	local ok = pcall(function()
		if type(fireproximityprompt) == "function" then
			fireproximityprompt(prompt)
		else
			prompt:InputHoldBegin()
			task.wait(math.clamp(prompt.HoldDuration or 0, 0, 0.25))
			prompt:InputHoldEnd()
		end
	end)
	return ok
end

local function triggerNearbyPrompts(radius, ignoreCooldown)
	local root = getRootPart()
	if not root then
		return false
	end

	local maxDist = radius or NEARBY_PROMPT_RADIUS
	local now = os.clock()
	local triggeredAny = false

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if not autoMeltEnabled then
			break
		end
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			local lastTime = recentPromptTriggered[desc]
			if ignoreCooldown or not lastTime or (now - lastTime) >= PROMPT_COOLDOWN then
				local pos = getPromptWorldPosition(desc)
				if pos and (pos - root.Position).Magnitude <= maxDist then
					recentPromptTriggered[desc] = now
					if firePrompt(desc) then
						triggeredAny = true
					end
				end
			end
		end
	end

	return triggeredAny
end

local function holdStillInPlace()
	local root = getRootPart()
	local char = LocalPlayer.Character
	if not root or not char then
		return
	end
	pcall(function()
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)
end

local function stayAndTriggerNearbyAfterModelGone(waitSeconds)
	local totalWait = waitSeconds or DISAPPEAR_WAIT_SECONDS
	local deadline = os.clock() + totalWait

	while autoMeltEnabled and os.clock() < deadline do
		holdStillInPlace()
		task.wait(0.1)
	end

	if not autoMeltEnabled then
		return false
	end

	holdStillInPlace()
	local triggered = triggerNearbyPrompts(NEARBY_PROMPT_RADIUS, true)
	task.wait(0.15)
	return triggered
end

local function tweenToCFrame(destCF)
	local root = getRootPart()
	if not root or not destCF then
		return false
	end

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Sit then
		hum.Sit = false
		task.wait()
	end

	local prevPlatformStand = hum and hum.PlatformStand or false

	for attempt = 1, 2 do
		if not autoMeltEnabled then
			break
		end
		root = getRootPart()
		if not root then
			return false
		end

		local dist = (root.Position - destCF.Position).Magnitude
		if dist <= 2.5 then
			pcall(function()
				root.CFrame = destCF
			end)
			return true
		end

		local duration = math.max(dist / math.max(TWEEN_SPEED, 1), 0.12)

		pcall(function()
			if hum then
				hum.PlatformStand = true
			end
			for _, desc in ipairs(char:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.AssemblyLinearVelocity = Vector3.zero
					desc.AssemblyAngularVelocity = Vector3.zero
				end
			end

			local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
			local tween = TweenService:Create(root, tweenInfo, { CFrame = destCF })
			tween:Play()
			tween.Completed:Wait()
		end)

		root = getRootPart()
		if root and (root.Position - destCF.Position).Magnitude <= 3.5 then
			break
		end
		task.wait(0.05)
	end

	pcall(function()
		if hum then
			hum.PlatformStand = prevPlatformStand
		end
		root = getRootPart()
		if root then
			for _, desc in ipairs(char:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.AssemblyLinearVelocity = Vector3.zero
					desc.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
	end)

	return true
end

local function findActivePrompt(eggModel)
	if not eggModel or not eggModel.Parent then
		return nil
	end
	for _, desc in ipairs(eggModel:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			return desc
		end
	end
	return nil
end

local function waitAndTriggerEggPrompt(eggModel)
	while autoMeltEnabled do
		if not eggModel or not eggModel.Parent then
			stayAndTriggerNearbyAfterModelGone(DISAPPEAR_WAIT_SECONDS)
			return true
		end

		holdStillInPlace()
		triggerNearbyPrompts(NEARBY_PROMPT_RADIUS, false)

		local prompt = findActivePrompt(eggModel)
		if prompt then
			task.wait(0.1)
			firePrompt(prompt)
			return true
		end
		task.wait(0.1)
	end

	return false
end

local function processSingleEgg(eggModel, returnCF)
	local eggCF = getModelWorldCFrame(eggModel)
	if not eggCF then
		return
	end

	local targetCF = (eggCF * CFrame.new(0, 0, 4)) + Vector3.new(0, 2, 0)
	tweenToCFrame(targetCF)

	if not autoMeltEnabled then
		return
	end

	if not eggModel or not eggModel.Parent then
		stayAndTriggerNearbyAfterModelGone(DISAPPEAR_WAIT_SECONDS)
	else
		waitAndTriggerEggPrompt(eggModel)
	end

	if returnCF and autoMeltEnabled then
		tweenToCFrame(returnCF)
		local root = getRootPart()
		if root and (root.Position - returnCF.Position).Magnitude > 3.5 then
			pcall(function()
				root.CFrame = returnCF
			end)
		end
	end
end

local function runAutoMeltLoop()
	if isRunningAutoMelt then
		return
	end
	isRunningAutoMelt = true

	while autoMeltEnabled do
		triggerNearbyPrompts(NEARBY_PROMPT_RADIUS, false)

		if selectedZoneName then
			local eggs = getEggsInSelectedZone()
			for _, eggModel in ipairs(eggs) do
				if not autoMeltEnabled then
					break
				end
				triggerNearbyPrompts(NEARBY_PROMPT_RADIUS, false)
				if eggModel and eggModel.Parent then
					local root = getRootPart()
					local returnCF = root and CFrame.new(root.Position + RETURN_OFFSET) or nil
					processSingleEgg(eggModel, returnCF)
				end
				task.wait(0.15)
			end
		end
		task.wait(LOOP_DELAY)
	end

	isRunningAutoMelt = false
end

local function onSelectAreaChanged(option)
	if type(option) == "table" then
		selectedZoneName = option.Value or option.Name or option.Text or tostring(option)
	elseif type(option) == "string" then
		selectedZoneName = option
	end
end

local function onAutoMeltToggle(state)
	autoMeltEnabled = state
	if state and not isRunningAutoMelt then
		task.spawn(runAutoMeltLoop)
	end
end

local function onEquipBestToggle(state)
	equipBestEnabled = state
	if state and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end

local function onTweenSpeedChanged(val)
	if type(val) == "number" then
		applyTweenSpeed(val)
	end
end

local zoneOptions = getZoneList()
if #zoneOptions > 0 then
	selectedZoneName = zoneOptions[1]
end

if type(UI.Dropdown) == "function" then
	pcall(UI.Dropdown, UI, "SelectArea", "Select Area", zoneOptions, onSelectAreaChanged)
elseif type(UI.Selector) == "function" then
	pcall(UI.Selector, UI, "SelectArea", "Select Area", zoneOptions, onSelectAreaChanged)
end

UI:Toggle("AutoMeltToggle", "Auto Melt", onAutoMeltToggle)
UI:Toggle("EquipBestToggle", "Equip Best", onEquipBestToggle)
if type(UI.Slider) == "function" then
	pcall(UI.Slider, UI, "TweenSpeedSlider", "Tween Speed", 15, 80, 28, onTweenSpeedChanged)
end
UI:Status("Status", "Tik Tok: ValueHat")
