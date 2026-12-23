local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local UI = ValueHatUI.Init("The bleak")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ==================== Config ====================
local PICKUP_COLOR = Color3.fromRGB(255, 205, 55)
local PLAYER_COLOR = Color3.fromRGB(60, 180, 255)
local MONSTER_COLOR = Color3.fromRGB(255, 65, 95)
local REFRESH_INTERVAL = 0.5

local AUTO_PICKUP_RADIUS = 12
local AUTO_GATE_RADIUS = 30
local AUTO_GRAB_RADIUS = 10
local AUTO_GRAB_COOLDOWN = 0.5
local AUTO_CHECK_INTERVAL = 0.15
local PROMPT_COOLDOWN = 0.75

local MIN_SPEED = 0
local MAX_SPEED = 1000
local DEFAULT_SPEED = 30

local espState = {
	pickups = false,
	players = false,
	monsters = false,
}

local autoState = {
	pickup = false,
	gate = false,
	grab = false,
}

local speedState = {
	enabled = false,
	value = DEFAULT_SPEED,
}

local visuals = {
	pickups = {},
	players = {},
	monsters = {},
}

local connections = {
	pickups = {},
	players = {},
	monsters = {},
}

local promptCooldowns = setmetatable({}, { __mode = "k" })
local velocityConn = nil
local lastGrabTime = 0

-- ==================== Shared Helpers ====================
local function getAdorneePart(inst)
	if not inst or not inst.Parent then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart
			or inst:FindFirstChild("HumanoidRootPart")
			or inst:FindFirstChild("Head")
			or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function getObjectPosition(inst)
	if not inst or not inst.Parent then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Attachment") then
		return inst.WorldPosition
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(inst.GetBoundingBox, inst)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
	end
	local part = getAdorneePart(inst)
	return part and part.Position or nil
end

local function getLocalRig()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getLocalHRP()
	return select(1, getLocalRig())
end

local function getMonsterRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local monster = remotes and remotes:FindFirstChild("Monster")
	if monster and monster:IsA("RemoteEvent") then
		return monster
	end
	return nil
end

local function getClosestPlayer(originPos, maxDist)
	local bestPlr, bestPos, bestDist = nil, nil, maxDist

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then
				local dist = (hrp.Position - originPos).Magnitude
				if dist <= bestDist then
					bestDist = dist
					bestPlr = plr
					bestPos = hrp.Position
				end
			end
		end
	end

	return bestPlr, bestPos, bestDist
end

local function firePrompt(prompt)
	if not prompt or not prompt.Parent or not prompt.Enabled then
		return
	end
	local now = os.clock()
	local last = promptCooldowns[prompt]
	if last and now - last < PROMPT_COOLDOWN then
		return
	end
	promptCooldowns[prompt] = now

	pcall(function()
		prompt.HoldDuration = 0
	end)

	local ok = false
	if type(fireproximityprompt) == "function" then
		ok = pcall(fireproximityprompt, prompt)
	end
	if not ok then
		task.spawn(function()
			pcall(function()
				prompt:InputHoldBegin()
				task.wait(0.05)
				prompt:InputHoldEnd()
			end)
		end)
	end
end

local function triggerPromptsInObject(obj, originPos, maxDist)
	if not obj or not obj.Parent then
		return
	end
	for _, desc in ipairs(obj:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			local pPos = getObjectPosition(desc.Parent)
			if not maxDist or (pPos and (pPos - originPos).Magnitude <= maxDist) then
				firePrompt(desc)
			end
		end
	end
end

-- ==================== Velocity Speed ====================
local function stopSpeedLoop()
	if velocityConn then
		velocityConn:Disconnect()
		velocityConn = nil
	end
end

local function setSpeedEnabled(enabled)
	speedState.enabled = enabled == true
	stopSpeedLoop()

	if not speedState.enabled then
		return
	end

	velocityConn = RunService.Heartbeat:Connect(function()
		if not speedState.enabled then
			return
		end
		local hrp, hum = getLocalRig()
		if not hrp or not hum then
			return
		end
		local moveDir = hum.MoveDirection
		local vel = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(
			moveDir.X * speedState.value,
			vel.Y,
			moveDir.Z * speedState.value
		)
	end)
end

-- ==================== Shared ESP Visuals ====================
local function clearCategoryConnections(category)
	for _, conn in ipairs(connections[category]) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections[category])
end

local function removeESP(category, key)
	local entry = visuals[category][key]
	if not entry then
		return
	end
	if entry.highlight then
		pcall(function()
			entry.highlight:Destroy()
		end)
	end
	if entry.billboard then
		pcall(function()
			entry.billboard:Destroy()
		end)
	end
	visuals[category][key] = nil
end

local function clearCategoryVisuals(category)
	for key in pairs(visuals[category]) do
		removeESP(category, key)
	end
end

local function createESP(category, key, targetInst, labelText, color, yOffset)
	if visuals[category][key] then
		return
	end
	local adornee = getAdorneePart(targetInst)
	if not adornee then
		return
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "_VH_ESP_HL"
	highlight.Adornee = targetInst
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.65
	highlight.OutlineTransparency = 0.1
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = targetInst

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "_VH_ESP_Tag"
	billboard.Adornee = adornee
	billboard.Size = UDim2.new(0, 160, 0, 36)
	billboard.StudsOffset = Vector3.new(0, yOffset or 3, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = adornee

	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.TextColor3 = color
	textLabel.TextStrokeColor3 = Color3.fromRGB(15, 15, 20)
	textLabel.TextStrokeTransparency = 0.2
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextSize = 13
	textLabel.Text = labelText
	textLabel.Parent = billboard

	visuals[category][key] = {
		target = targetInst,
		adornee = adornee,
		baseLabel = labelText,
		highlight = highlight,
		billboard = billboard,
		label = textLabel,
	}
end

-- ==================== Pickups / Gates / Monster Helpers ====================
local function getPickupsFolder()
	local map = Workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("Pickups") or nil
end

local function getGatesFolder()
	local map = Workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("Gates") or nil
end

local function getPlayerMonsterModel(plr)
	if not plr or plr == LocalPlayer then
		return nil
	end
	local char = plr.Character
	if char and char:FindFirstChild("MonsterBody") then
		return char
	end
	local wsModel = Workspace:FindFirstChild(plr.Name)
	if wsModel and wsModel:FindFirstChild("MonsterBody") then
		return wsModel
	end
	return nil
end

local function syncPickupsESP()
	if not espState.pickups then
		return
	end
	local folder = getPickupsFolder()
	if not folder then
		clearCategoryVisuals("pickups")
		return
	end

	local active = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			active[child] = true
			createESP("pickups", child, child, child.Name, PICKUP_COLOR, 2.5)
		end
	end

	for key in pairs(visuals.pickups) do
		if not active[key] then
			removeESP("pickups", key)
		end
	end
end

local function setPickupsESP(enabled)
	espState.pickups = enabled == true
	clearCategoryConnections("pickups")
	clearCategoryVisuals("pickups")

	if not espState.pickups then
		return
	end

	syncPickupsESP()

	local function bindFolder(folder)
		if not folder then
			return
		end
		table.insert(connections.pickups, folder.ChildAdded:Connect(function(child)
			if espState.pickups and child:IsA("Model") then
				task.wait(0.05)
				createESP("pickups", child, child, child.Name, PICKUP_COLOR, 2.5)
			end
		end))
		table.insert(connections.pickups, folder.ChildRemoved:Connect(function(child)
			removeESP("pickups", child)
		end))
	end

	local folder = getPickupsFolder()
	if folder then
		bindFolder(folder)
	else
		table.insert(connections.pickups, Workspace.DescendantAdded:Connect(function(desc)
			if not espState.pickups then
				return
			end
			if desc.Name == "Pickups" and desc.Parent and desc.Parent.Name == "Map" and desc.Parent.Parent == Workspace then
				bindFolder(desc)
				syncPickupsESP()
			end
		end))
	end
end

-- ==================== Player ESP ====================
local function attachPlayerESP(plr)
	if plr == LocalPlayer or not espState.players then
		return
	end
	local char = plr.Character
	if char and char.Parent then
		local display = plr.DisplayName ~= "" and plr.DisplayName or plr.Name
		createESP("players", plr, char, display, PLAYER_COLOR, 3.2)
	end
end

local function syncPlayersESP()
	if not espState.players then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = plr.Character
			local entry = visuals.players[plr]
			if not char or not char.Parent then
				removeESP("players", plr)
			elseif not entry or entry.target ~= char then
				removeESP("players", plr)
				attachPlayerESP(plr)
			end
		end
	end
end

local function setPlayersESP(enabled)
	espState.players = enabled == true
	clearCategoryConnections("players")
	clearCategoryVisuals("players")

	if not espState.players then
		return
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			attachPlayerESP(plr)
			table.insert(connections.players, plr.CharacterAdded:Connect(function()
				if espState.players then
					task.wait(0.1)
					attachPlayerESP(plr)
				end
			end))
			table.insert(connections.players, plr.CharacterRemoving:Connect(function()
				removeESP("players", plr)
			end))
		end
	end

	table.insert(connections.players, Players.PlayerAdded:Connect(function(plr)
		if plr == LocalPlayer or not espState.players then
			return
		end
		table.insert(connections.players, plr.CharacterAdded:Connect(function()
			if espState.players then
				task.wait(0.1)
				attachPlayerESP(plr)
			end
		end))
		table.insert(connections.players, plr.CharacterRemoving:Connect(function()
			removeESP("players", plr)
		end))
	end))

	table.insert(connections.players, Players.PlayerRemoving:Connect(function(plr)
		removeESP("players", plr)
	end))
end

-- ==================== Monster ESP ====================
local function syncMonstersESP()
	if not espState.monsters then
		return
	end

	local active = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local monsterModel = getPlayerMonsterModel(plr)
			if monsterModel then
				active[plr] = true
				local entry = visuals.monsters[plr]
				if entry and entry.target ~= monsterModel then
					removeESP("monsters", plr)
				end
				local display = plr.DisplayName ~= "" and plr.DisplayName or plr.Name
				createESP("monsters", plr, monsterModel, "[Monster] " .. display, MONSTER_COLOR, 4.0)
			end
		end
	end

	for plr in pairs(visuals.monsters) do
		if not active[plr] then
			removeESP("monsters", plr)
		end
	end
end

local function setMonstersESP(enabled)
	espState.monsters = enabled == true
	clearCategoryConnections("monsters")
	clearCategoryVisuals("monsters")

	if not espState.monsters then
		return
	end

	syncMonstersESP()

	table.insert(connections.monsters, Workspace.DescendantAdded:Connect(function(desc)
		if espState.monsters and desc.Name == "MonsterBody" then
			task.defer(syncMonstersESP)
		end
	end))

	table.insert(connections.monsters, Workspace.DescendantRemoving:Connect(function(desc)
		if espState.monsters and desc.Name == "MonsterBody" then
			task.defer(syncMonstersESP)
		end
	end))

	table.insert(connections.monsters, Players.PlayerRemoving:Connect(function(plr)
		removeESP("monsters", plr)
	end))
end

-- ==================== Auto Features Loops ====================
task.spawn(function()
	while true do
		task.wait(AUTO_CHECK_INTERVAL)
		local myHRP = getLocalHRP()
		if not myHRP then
			continue
		end
		local myPos = myHRP.Position

		if autoState.pickup then
			local pickupsFolder = getPickupsFolder()
			if pickupsFolder then
				for _, child in ipairs(pickupsFolder:GetChildren()) do
					if child:IsA("Model") then
						local objPos = getObjectPosition(child)
						if objPos and (objPos - myPos).Magnitude <= AUTO_PICKUP_RADIUS then
							triggerPromptsInObject(child, myPos, AUTO_PICKUP_RADIUS + 4)
						end
					end
				end
			end
		end

		if autoState.gate then
			local gatesFolder = getGatesFolder()
			if gatesFolder then
				for _, child in ipairs(gatesFolder:GetChildren()) do
					local objPos = getObjectPosition(child)
					if objPos and (objPos - myPos).Magnitude <= AUTO_GATE_RADIUS then
						triggerPromptsInObject(child, myPos, AUTO_GATE_RADIUS + 4)
					end
				end
			end
		end

		if autoState.grab then
			local now = os.clock()
			if now - lastGrabTime >= AUTO_GRAB_COOLDOWN then
				local _, targetPos = getClosestPlayer(myPos, AUTO_GRAB_RADIUS)
				if targetPos then
					local monsterRemote = getMonsterRemote()
					if monsterRemote then
						local delta = targetPos - myPos
						local dir = delta.Magnitude > 1e-4 and delta.Unit or Vector3.new(0, 0, -1)
						lastGrabTime = now
						pcall(function()
							monsterRemote:FireServer("Grab", dir, nil)
						end)
					end
				end
			end
		end
	end
end)

-- ==================== Distance Refresh Loop ====================
task.spawn(function()
	local lastScan = 0
	while true do
		task.wait(0.2)
		local now = os.clock()
		if now - lastScan >= REFRESH_INTERVAL then
			lastScan = now
			if espState.pickups then
				syncPickupsESP()
			end
			if espState.players then
				syncPlayersESP()
			end
			if espState.monsters then
				syncMonstersESP()
			end
		end

		local myHRP = getLocalHRP()
		if myHRP then
			for _, cat in ipairs({ "pickups", "players", "monsters" }) do
				for _, entry in pairs(visuals[cat]) do
					if entry.adornee and entry.adornee.Parent and entry.label then
						local dist = math.floor((entry.adornee.Position - myHRP.Position).Magnitude)
						entry.label.Text = string.format("%s [%dm]", entry.baseLabel, dist)
					end
				end
			end
		end
	end
end)

-- ==================== UI ====================
local espMenu = UI:Menu("ESPSelect", "ESP Select")
espMenu:Toggle("PickupESP", "Pickups ESP", setPickupsESP)
espMenu:Toggle("PlayerESP", "Player ESP", setPlayersESP)
espMenu:Toggle("MonsterESP", "Monster ESP", setMonstersESP)

local autoMenu = UI:Menu("AutoFeatures", "Auto Features")
autoMenu:Toggle("AutoPickup", "Auto Pickup", function(enabled)
	autoState.pickup = enabled == true
end)
autoMenu:Toggle("AutoGate", "Auto Gate", function(enabled)
	autoState.gate = enabled == true
end)
autoMenu:Toggle("AutoGrab", "Auto Grab", function(enabled)
	autoState.grab = enabled == true
end)

UI:Input("SpeedInput", "Speed", tostring(DEFAULT_SPEED), function(text)
	local num = tonumber(text)
	if num then
		speedState.value = math.clamp(num, MIN_SPEED, MAX_SPEED)
	end
end)

UI:Toggle("SpeedToggle", "Speed", setSpeedEnabled)

UI:Status("Info", "YT & TikTok: ValueHat")
