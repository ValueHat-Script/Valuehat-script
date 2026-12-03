local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Untitled Monkey Game")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer

local enabled = false
local speed = 40
local connection
local root
local humanoid

local autoGrabAttackEnabled = false
local isRunningAutoGrabAttack = false

local playerEspEnabled = false
local espRenderConnection = nil
local espPlayerConnections = {}
local espObjects = {}

local GRAB_ATTACK_DELAY = 0.05
local DEFAULT_GRAB_DIR = Vector3.new(0.10846837610006332, -0.20581696927547455, -0.97256052494049072)

local ESP_FOLDER_NAME = "ValueHat_PlayerESP"
local ESP_FILL_COLOR = Color3.fromRGB(0, 255, 130)
local ESP_OUTLINE_COLOR = Color3.fromRGB(255, 255, 255)

local function getEspContainer()
	local parentTarget = nil
	pcall(function()
		if gethui then
			parentTarget = gethui()
		elseif CoreGui then
			parentTarget = CoreGui
		end
	end)
	if not parentTarget then
		parentTarget = player:FindFirstChildOfClass("PlayerGui")
	end
	if not parentTarget then
		return nil
	end

	local folder = parentTarget:FindFirstChild(ESP_FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = ESP_FOLDER_NAME
		folder.Parent = parentTarget
	end
	return folder
end

local function clearPlayerEsp(targetPlayer)
	local data = espObjects[targetPlayer]
	if data then
		if data.Highlight then
			data.Highlight:Destroy()
		end
		if data.Billboard then
			data.Billboard:Destroy()
		end
		espObjects[targetPlayer] = nil
	end
end

local function applyPlayerEsp(targetPlayer, char)
	if not playerEspEnabled or not targetPlayer or targetPlayer == player then
		return
	end
	if not char or not char.Parent then
		return
	end

	clearPlayerEsp(targetPlayer)

	local container = getEspContainer()
	if not container then
		return
	end

	local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
	if not head then
		return
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = targetPlayer.Name .. "_Highlight"
	highlight.Adornee = char
	highlight.FillColor = (targetPlayer.TeamColor and targetPlayer.TeamColor.Color) or ESP_FILL_COLOR
	highlight.OutlineColor = ESP_OUTLINE_COLOR
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = container

	local billboard = Instance.new("BillboardGui")
	billboard.Name = targetPlayer.Name .. "_Tag"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(180, 42)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 1000
	billboard.Parent = container

	local label = Instance.new("TextLabel")
	label.Name = "Info"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.Text = targetPlayer.DisplayName
	label.Parent = billboard

	espObjects[targetPlayer] = {
		Highlight = highlight,
		Billboard = billboard,
		Label = label,
	}
end

local function unbindPlayerEspEvents(targetPlayer)
	local conns = espPlayerConnections[targetPlayer]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		espPlayerConnections[targetPlayer] = nil
	end
	clearPlayerEsp(targetPlayer)
end

local function bindPlayerEspEvents(targetPlayer)
	if not targetPlayer or targetPlayer == player then
		return
	end

	unbindPlayerEspEvents(targetPlayer)
	espPlayerConnections[targetPlayer] = {}

	local charAddedConn = targetPlayer.CharacterAdded:Connect(function(newChar)
		if not playerEspEnabled then
			return
		end
		newChar:WaitForChild("HumanoidRootPart", 5)
		if playerEspEnabled and newChar.Parent then
			applyPlayerEsp(targetPlayer, newChar)
		end
	end)

	local charRemovingConn = targetPlayer.CharacterRemoving:Connect(function()
		clearPlayerEsp(targetPlayer)
	end)

	table.insert(espPlayerConnections[targetPlayer], charAddedConn)
	table.insert(espPlayerConnections[targetPlayer], charRemovingConn)

	if targetPlayer.Character then
		applyPlayerEsp(targetPlayer, targetPlayer.Character)
	end
end

local function stopPlayerEsp()
	playerEspEnabled = false

	if espRenderConnection then
		espRenderConnection:Disconnect()
		espRenderConnection = nil
	end

	for targetPlayer in pairs(espPlayerConnections) do
		unbindPlayerEspEvents(targetPlayer)
	end

	for targetPlayer in pairs(espObjects) do
		clearPlayerEsp(targetPlayer)
	end

	local container = getEspContainer()
	if container then
		container:Destroy()
	end
end

local function startPlayerEsp()
	stopPlayerEsp()
	playerEspEnabled = true

	for _, targetPlayer in ipairs(Players:GetPlayers()) do
		if targetPlayer ~= player then
			bindPlayerEspEvents(targetPlayer)
		end
	end

	espPlayerConnections["_PlayerAdded"] = {
		Players.PlayerAdded:Connect(function(newPlayer)
			if playerEspEnabled and newPlayer ~= player then
				bindPlayerEspEvents(newPlayer)
			end
		end),
		Players.PlayerRemoving:Connect(function(leavingPlayer)
			unbindPlayerEspEvents(leavingPlayer)
		end),
	}

	espRenderConnection = RunService.RenderStepped:Connect(function()
		if not playerEspEnabled then
			return
		end

		local myPos = root and root.Parent and root.Position
		for targetPlayer, data in pairs(espObjects) do
			local char = targetPlayer.Character
			local targetHum = char and char:FindFirstChildOfClass("Humanoid")
			local targetRoot = char and char:FindFirstChild("HumanoidRootPart")

			if not char or not char.Parent or not targetRoot then
				if data.Billboard then
					data.Billboard.Enabled = false
				end
			else
				if data.Billboard then
					data.Billboard.Enabled = true
				end
				if data.Label then
					local hpText = targetHum and string.format("%d/%d", math.floor(targetHum.Health), math.floor(targetHum.MaxHealth)) or "?"
					local distText = myPos and string.format("%dm", math.floor((targetRoot.Position - myPos).Magnitude)) or "?m"
					data.Label.Text = string.format("%s (@%s)\nHP: %s | %s", targetPlayer.DisplayName, targetPlayer.Name, hpText, distText)
				end
			end
		end
	end)
end

local function getRemotesFolder()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		return remotes
	end
	return ReplicatedStorage:FindFirstChild("Remotes", true)
end

local function getKillRemote()
	local remotes = getRemotesFolder()
	if remotes then
		local remote = remotes:FindFirstChild("Kill")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("Kill", true)
end

local function getMonsterPowerRemote()
	local remotes = getRemotesFolder()
	if remotes then
		local remote = remotes:FindFirstChild("MonsterPower")
		if remote then
			return remote
		end
	end
	return ReplicatedStorage:FindFirstChild("MonsterPower", true)
end

local function fireGrabAndAttack()
	local currentDir = DEFAULT_GRAB_DIR
	if root and root.Parent then
		currentDir = root.CFrame.LookVector
	end

	local killRemote = getKillRemote()
	if killRemote and killRemote:IsA("RemoteEvent") then
		pcall(function()
			killRemote:FireServer({
				Kind = "Grab",
				Press = true,
				Dir = currentDir,
			})
		end)
	end

	local monsterPowerRemote = getMonsterPowerRemote()
	if monsterPowerRemote and monsterPowerRemote:IsA("RemoteEvent") then
		pcall(function()
			monsterPowerRemote:FireServer({
				Kind = "Attack",
			})
		end)
	end
end

local function runAutoGrabAttackLoop()
	if isRunningAutoGrabAttack then
		return
	end
	isRunningAutoGrabAttack = true

	while autoGrabAttackEnabled do
		fireGrabAndAttack()
		task.wait(GRAB_ATTACK_DELAY)
	end

	isRunningAutoGrabAttack = false
end

local function bindCharacter(char)
	if not char then
		return
	end
	humanoid = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid")
	root = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart")
end

if player.Character then
	task.spawn(bindCharacter, player.Character)
end

player.CharacterAdded:Connect(bindCharacter)

local function stopVelocity()
	enabled = false
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

local function startVelocity()
	if connection then
		connection:Disconnect()
		connection = nil
	end

	enabled = true
	connection = RunService.Heartbeat:Connect(function()
		if not enabled then
			return
		end
		if not root or not root.Parent or not humanoid or humanoid.Health <= 0 then
			return
		end

		local moveDirection = humanoid.MoveDirection
		local velocity = root.AssemblyLinearVelocity

		root.AssemblyLinearVelocity = Vector3.new(
			moveDirection.X * speed,
			velocity.Y,
			moveDirection.Z * speed
		)
	end)
end

local function onSpeedChanged(value)
	local num = tonumber(value)
	if num then
		speed = math.clamp(num, 40, 200)
	end
end

local function onSpeedToggle(state)
	if state then
		startVelocity()
	else
		stopVelocity()
	end
end

local function onAutoGrabAttackToggle(state)
	autoGrabAttackEnabled = state
	if state and not isRunningAutoGrabAttack then
		task.spawn(runAutoGrabAttackLoop)
	end
end

local function onPlayerEspToggle(state)
	if state then
		startPlayerEsp()
	else
		stopPlayerEsp()
	end
end

UI:Slider("SpeedSlider", "Speed", 40, 200, speed, onSpeedChanged)
UI:Toggle("SpeedToggle", "Speed Control", onSpeedToggle)
UI:Toggle("AutoGrabAttackToggle", "Auto Grab & Attack", onAutoGrabAttackToggle)
UI:Toggle("PlayerEspToggle", "Player ESP", onPlayerEspToggle)
UI:Status("Status", "Tik Tok: ValueHat")
