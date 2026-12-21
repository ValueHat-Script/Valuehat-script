--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()

local Window = ValueHatUI.Init("Mouse hide & seek")

local espEnabled = false
local espEntries: { [Player]: { highlight: Highlight, billboard: BillboardGui, nameLabel: TextLabel } } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local globalConnections: { RBXScriptConnection } = {}
local renderConnection: RBXScriptConnection? = nil

local function clearPlayerESP(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end

	local entry = espEntries[player]
	if entry then
		entry.highlight:Destroy()
		entry.billboard:Destroy()
		espEntries[player] = nil
	end
end

local function createBillboard(head: BasePart, playerName: string): (BillboardGui, TextLabel)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "ValueHatESP_Tag"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(180, 36)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(120, 255, 190)
	label.TextStrokeTransparency = 0.2
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = playerName
	label.Parent = billboard

	billboard.Parent = head
	return billboard, label
end

local function attachCharacterESP(player: Player, character: Model)
	if not espEnabled or player == LocalPlayer then
		return
	end

	local old = espEntries[player]
	if old then
		old.highlight:Destroy()
		old.billboard:Destroy()
		espEntries[player] = nil
	end

	local head = character:WaitForChild("Head", 5)
	if not head or not head:IsA("BasePart") then
		return
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "ValueHatESP_Highlight"
	highlight.Adornee = character
	highlight.FillColor = Color3.fromRGB(80, 140, 255)
	highlight.FillTransparency = 0.65
	highlight.OutlineColor = Color3.fromRGB(170, 110, 255)
	highlight.OutlineTransparency = 0.1
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character

	local billboard, nameLabel = createBillboard(head, player.DisplayName)

	espEntries[player] = {
		highlight = highlight,
		billboard = billboard,
		nameLabel = nameLabel,
	}
end

local function hookPlayer(player: Player)
	if player == LocalPlayer then
		return
	end

	local conns: { RBXScriptConnection } = {}
	table.insert(conns, player.CharacterAdded:Connect(function(character)
		attachCharacterESP(player, character)
	end))
	table.insert(conns, player.CharacterRemoving:Connect(function()
		local entry = espEntries[player]
		if entry then
			entry.highlight:Destroy()
			entry.billboard:Destroy()
			espEntries[player] = nil
		end
	end))
	playerConnections[player] = conns

	if player.Character then
		task.spawn(attachCharacterESP, player, player.Character)
	end
end

local function updateESP(enabled: boolean)
	espEnabled = enabled

	if not enabled then
		if renderConnection then
			renderConnection:Disconnect()
			renderConnection = nil
		end
		for _, conn in ipairs(globalConnections) do
			conn:Disconnect()
		end
		table.clear(globalConnections)

		for player in pairs(espEntries) do
			clearPlayerESP(player)
		end
		for player in pairs(playerConnections) do
			clearPlayerESP(player)
		end
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end

	table.insert(globalConnections, Players.PlayerAdded:Connect(hookPlayer))
	table.insert(globalConnections, Players.PlayerRemoving:Connect(clearPlayerESP))

	renderConnection = RunService.RenderStepped:Connect(function()
		local myChar = LocalPlayer.Character
		local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?

		for player, entry in pairs(espEntries) do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if char and root and myRoot then
				local dist = math.floor((root.Position - myRoot.Position).Magnitude)
				entry.nameLabel.Text = string.format("%s [%dm]", player.DisplayName, dist)
			else
				entry.nameLabel.Text = player.DisplayName
			end
		end
	end)
end

local DEFAULT_SPEED = 16
local targetSpeed = DEFAULT_SPEED
local speedEnabled = false
local speedCharConn: RBXScriptConnection? = nil

local function applyWalkSpeed(character: Model?)
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if speedEnabled then targetSpeed else DEFAULT_SPEED
	end
end

local function setSpeedEnabled(enabled: boolean)
	speedEnabled = enabled
	applyWalkSpeed(LocalPlayer.Character)

	if speedCharConn then
		speedCharConn:Disconnect()
		speedCharConn = nil
	end

	if enabled then
		speedCharConn = LocalPlayer.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
			if humanoid and speedEnabled then
				humanoid.WalkSpeed = targetSpeed
			end
		end)
	end
end

local noclipEnabled = false
local noclipConn: RBXScriptConnection? = nil
local savedCollisions: { [BasePart]: boolean } = {}

local function restoreNoclipCollisions()
	for part, canCollide in pairs(savedCollisions) do
		if part and part.Parent then
			part.CanCollide = canCollide
		end
	end
	table.clear(savedCollisions)
end

local function setNoclip(enabled: boolean)
	noclipEnabled = enabled

	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end

	if not enabled then
		restoreNoclipCollisions()
		return
	end

	noclipConn = RunService.Stepped:Connect(function()
		local character = LocalPlayer.Character
		if not character then
			return
		end
		for _, desc in ipairs(character:GetDescendants()) do
			if desc:IsA("BasePart") then
				if savedCollisions[desc] == nil then
					savedCollisions[desc] = desc.CanCollide
				end
				desc.CanCollide = false
			end
		end
	end)
end

local infJumpEnabled = false
local infJumpConn: RBXScriptConnection? = nil
local jumpCooldown = false

local function setInfJump(enabled: boolean)
	infJumpEnabled = enabled

	if infJumpConn then
		infJumpConn:Disconnect()
		infJumpConn = nil
	end

	if not enabled then
		return
	end

	infJumpConn = UserInputService.JumpRequest:Connect(function()
		if not infJumpEnabled or jumpCooldown then
			return
		end
		local character = LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			jumpCooldown = true
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			task.delay(0.08, function()
				jumpCooldown = false
			end)
		end
	end)
end

Window:Toggle("PlayerESP", "Player ESP", function(state: boolean)
	updateESP(state)
end)

Window:Slider("WalkSpeedSlider", "Speed", 16, 120, DEFAULT_SPEED, function(value: number)
	targetSpeed = value
	setSpeedEnabled(value > DEFAULT_SPEED)
	applyWalkSpeed(LocalPlayer.Character)
end)

Window:Toggle("NoclipToggle", "Noclip", function(state: boolean)
	setNoclip(state)
end)

Window:Toggle("InfJumpToggle", "Inf Jump", function(state: boolean)
	setInfJump(state)
end)

Window:Status("TestStatus", "YT & TikTok: ValueHat")
  
