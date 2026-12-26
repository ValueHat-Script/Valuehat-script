local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(game.GetService, game, "VirtualInputManager") and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer

local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local Window = ValueHatUI.Init("Race an egg")

local autoRaceEnabled = false
local raceThread = nil

local equipBestEnabled = false
local equipBestThread = nil

local upgradeAllEnabled = false
local upgradeAllThread = nil
local isUpgradingAll = false

local trainBonusEnabled = false
local trainBonusThread = nil

local cursorGui = nil
local cursorDot = nil
local cursorRing = nil
local cursorLabel = nil
local cursorFollowConn = nil

local function ensureCursorVisual()
	if cursorGui and cursorGui.Parent then
		return
	end

	local parentGui = nil
	if typeof(gethui) == "function" then
		pcall(function()
			parentGui = gethui()
		end)
	end
	if not parentGui then
		parentGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	if not parentGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ValueHatCursorVisualizer"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999999
	gui.Parent = parentGui

	local ring = Instance.new("Frame")
	ring.Name = "ClickRing"
	ring.Size = UDim2.fromOffset(34, 34)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = gui

	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = ring

	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 2
	ringStroke.Color = Color3.fromRGB(120, 255, 190)
	ringStroke.Parent = ring

	local dot = Instance.new("Frame")
	dot.Name = "CursorDot"
	dot.Size = UDim2.fromOffset(12, 12)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromRGB(80, 170, 255)
	dot.BorderSizePixel = 0
	dot.Parent = gui

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot

	local label = Instance.new("TextLabel")
	label.Name = "Coords"
	label.Size = UDim2.fromOffset(130, 20)
	label.Position = UDim2.fromOffset(14, -26)
	label.BackgroundColor3 = Color3.fromRGB(18, 20, 32)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = Color3.fromRGB(235, 245, 255)
	label.Font = Enum.Font.Code
	label.TextSize = 12
	label.Text = "0, 0"
	label.Parent = dot

	local labelCorner = Instance.new("UICorner")
	labelCorner.CornerRadius = UDim.new(0, 6)
	labelCorner.Parent = label

	cursorGui = gui
	cursorRing = ring
	cursorDot = dot
	cursorLabel = label

	if cursorFollowConn then
		cursorFollowConn:Disconnect()
		cursorFollowConn = nil
	end

	cursorFollowConn = UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local pos = input.Position
			if cursorDot then
				cursorDot.Position = UDim2.fromOffset(pos.X, pos.Y)
			end
			if cursorRing then
				cursorRing.Position = UDim2.fromOffset(pos.X, pos.Y)
			end
			if cursorLabel then
				cursorLabel.Text = string.format("%d, %d", math.floor(pos.X), math.floor(pos.Y))
			end
		end
	end)
end

local function showCursorAt(x, y, clickIndex)
	ensureCursorVisual()
	if not cursorDot or not cursorRing or not cursorLabel then
		return
	end

	cursorDot.Position = UDim2.fromOffset(x, y)
	cursorRing.Position = UDim2.fromOffset(x, y)
	cursorRing.Size = UDim2.fromOffset(48, 48)
	cursorLabel.Text = string.format("#%d (%d, %d)", clickIndex, x, y)

	task.spawn(function()
		for i = 1, 6 do
			if not cursorRing then
				break
			end
			local size = 48 - i * 4
			cursorRing.Size = UDim2.fromOffset(math.max(16, size), math.max(16, size))
			task.wait(0.015)
		end
	end)
end

local function getFirePromptFn()
	if typeof(fireproximityprompt) == "function" then
		return fireproximityprompt
	end
	if typeof(getgenv) == "function" then
		local env = getgenv()
		if env and typeof(env.fireproximityprompt) == "function" then
			return env.fireproximityprompt
		end
	end
	return nil
end

local function getFireSignalFn()
	if typeof(firesignal) == "function" then
		return firesignal
	end
	if typeof(getgenv) == "function" then
		local env = getgenv()
		if env and typeof(env.firesignal) == "function" then
			return env.firesignal
		end
	end
	return nil
end

local function triggerPrompt(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	local fireFn = getFirePromptFn()
	if fireFn then
		pcall(fireFn, prompt)
		return
	end
	pcall(function()
		prompt:InputHoldBegin()
		task.wait(math.max(prompt.HoldDuration, 0.05))
		prompt:InputHoldEnd()
	end)
end

local function triggerGuiButton(button)
	if not button or not button:IsA("GuiButton") then
		return
	end
	if not button.Visible then
		return
	end

	local fireSig = getFireSignalFn()
	if fireSig then
		pcall(fireSig, button.Activated)
		pcall(fireSig, button.MouseButton1Click)
		return
	end

	local pos = button.AbsolutePosition + button.AbsoluteSize * 0.5
	local camera = Workspace.CurrentCamera
	local x = math.floor(pos.X)
	local y = math.floor(pos.Y)

	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseMoveEvent(x, y, game)
			task.wait(0.02)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.04)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		return
	end

	local okUser, vu = pcall(function()
		return game:GetService("VirtualUser")
	end)
	if okUser and vu then
		pcall(function()
			vu:CaptureController()
			vu:ClickButton1(Vector2.new(x, y), camera)
		end)
	end
end

local function getPlotsFolder()
	local map = Workspace:FindFirstChild("0_Map")
	local lobby = map and map:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("Plots") or nil
end

local function upgradeAllPlots()
	if isUpgradingAll then
		return
	end
	isUpgradingAll = true

	local ok, err = pcall(function()
		local plotsFolder = getPlotsFolder()
		if not plotsFolder then
			return
		end

		for i = 1, 5 do
			local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(i))
			if plot then
				local hangBarPads = plot:FindFirstChild("HangBarPads")
				local cashPad = hangBarPads and hangBarPads:FindFirstChild("CashPad")
				local top = cashPad and cashPad:FindFirstChild("Top")
				local promptPoint = top and top:FindFirstChild("PromptPoint")
				local padPrompt = promptPoint and promptPoint:FindFirstChild("PadPrompt")
				if padPrompt and padPrompt:IsA("ProximityPrompt") then
					triggerPrompt(padPrompt)
					task.wait(0.05)
				end

				local baseUpgradeRoot = plot:FindFirstChild("BaseUpgrade")
				local baseUpgrade = baseUpgradeRoot and baseUpgradeRoot:FindFirstChild("BaseUpgrade")
				local gamepadPrompt = baseUpgrade and baseUpgrade:FindFirstChild("GamepadPrompt")
				local proximityPrompt = gamepadPrompt and gamepadPrompt:FindFirstChild("ProximityPrompt")
				if proximityPrompt and proximityPrompt:IsA("ProximityPrompt") then
					triggerPrompt(proximityPrompt)
					task.wait(0.05)
				end
			end
		end
	end)

	isUpgradingAll = false
	if not ok then
		warn("[UpgradeAll]", err)
	end
end

local function setUpgradeAll(enabled)
	upgradeAllEnabled = enabled

	if upgradeAllThread then
		pcall(task.cancel, upgradeAllThread)
		upgradeAllThread = nil
	end

	if not enabled then
		return
	end

	upgradeAllThread = task.spawn(function()
		while upgradeAllEnabled do
			upgradeAllPlots()
			task.wait(1)
		end
	end)
end

local function getTrainBonusButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hangBarBoost = playerGui and playerGui:FindFirstChild("HangBarBoost")
	local bonus = hangBarBoost and hangBarBoost:FindFirstChild("Bonus")
	if not bonus then
		return nil
	end
	if bonus:IsA("GuiButton") then
		return bonus
	end
	return bonus:FindFirstChildWhichIsA("GuiButton", true)
end

local function setTrainBonus(enabled)
	trainBonusEnabled = enabled

	if trainBonusThread then
		pcall(task.cancel, trainBonusThread)
		trainBonusThread = nil
	end

	if not enabled then
		return
	end

	trainBonusThread = task.spawn(function()
		while trainBonusEnabled do
			local btn = getTrainBonusButton()
			if btn then
				triggerGuiButton(btn)
			end
			task.wait(0.25)
		end
	end)
end

local function getNetworkFolder()
	local ok, net = pcall(function()
		return ReplicatedStorage:WaitForChild("Modules", 5)
			:WaitForChild("Shared", 5)
			:WaitForChild("Packages", 5)
			:WaitForChild("Network", 5)
	end)
	return ok and net or nil
end

local function fireSellAllPets()
	local netFolder = getNetworkFolder()
	if not netFolder then
		return
	end
	local sellPets = netFolder:FindFirstChild("rev_SellPets")
	if sellPets and sellPets:IsA("RemoteEvent") then
		pcall(function()
			sellPets:FireServer("*")
		end)
	end
end

local function fireEquipBestOnce(netFolder)
	if not netFolder then
		return
	end
	local equipBest = netFolder:FindFirstChild("rev_EquipBest")
	if equipBest and equipBest:IsA("RemoteEvent") then
		pcall(function()
			equipBest:FireServer(1)
		end)
	end
end

local function setEquipBest(enabled)
	equipBestEnabled = enabled

	if equipBestThread then
		pcall(task.cancel, equipBestThread)
		equipBestThread = nil
	end

	if not enabled then
		return
	end

	local netFolder = getNetworkFolder()
	fireEquipBestOnce(netFolder)

	equipBestThread = task.spawn(function()
		while equipBestEnabled do
			task.wait(2)
			if not equipBestEnabled then
				break
			end
			fireEquipBestOnce(netFolder)
		end
	end)
end

local function getLobbyGround()
	local map = Workspace:FindFirstChild("0_Map")
	local lobby = map and map:FindFirstChild("Lobby")
	return lobby and lobby:FindFirstChild("Ground") or nil
end

local function getStartLineCFrame()
	local ground = getLobbyGround()
	local startLine = ground and ground:FindFirstChild("StartLineSkin")
	if not startLine then
		return nil
	end

	if startLine:IsA("BasePart") then
		return startLine.CFrame * CFrame.new(0, startLine.Size.Y * 0.5 + 3, 0)
	elseif startLine:IsA("Model") then
		local ok, cf = pcall(function()
			return startLine:GetPivot()
		end)
		if ok then
			return cf * CFrame.new(0, 3, 0)
		end
	end
	return nil
end

local function isPartInsideBounds(pos, cf, size, padXZ, padY)
	local localPos = cf:PointToObjectSpace(pos)
	local halfX = size.X * 0.5 + padXZ
	local halfY = size.Y * 0.5 + padY
	local halfZ = size.Z * 0.5 + padXZ
	return math.abs(localPos.X) <= halfX
		and math.abs(localPos.Y) <= halfY
		and math.abs(localPos.Z) <= halfZ
end

local function isCharacterOnLobbyGround()
	local ground = getLobbyGround()
	if not ground then
		return false
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end

	local pos = root.Position

	if ground:IsA("BasePart") then
		return isPartInsideBounds(pos, ground.CFrame, ground.Size, 1.5, 10)
	elseif ground:IsA("Model") then
		local ok, cf, size = pcall(function()
			return ground:GetBoundingBox()
		end)
		if ok and typeof(cf) == "CFrame" and typeof(size) == "Vector3" then
			return isPartInsideBounds(pos, cf, size, 1.5, 10)
		end
	end

	for _, desc in ipairs(ground:GetDescendants()) do
		if desc:IsA("BasePart") and isPartInsideBounds(pos, desc.CFrame, desc.Size, 1.5, 10) then
			return true
		end
	end

	return false
end

local function teleportToStartLine()
	local char = LocalPlayer.Character
	if not char then
		return false
	end
	local cf = getStartLineCFrame()
	if not cf then
		return false
	end

	local ok = pcall(function()
		char:PivotTo(cf)
	end)
	if not ok then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = cf
		end
	end
	return true
end

local function clickAtPosition(x, y, camera, clickIndex)
	showCursorAt(x, y, clickIndex)

	if typeof(mousemoverel) == "function" and typeof(mouse1click) == "function" then
		pcall(function()
			if typeof(mousemoveabs) == "function" then
				mousemoveabs(x, y)
			end
			mouse1click()
		end)
		return
	end

	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseMoveEvent(x, y, game)
			task.wait(0.02)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.04)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		return
	end

	local okUser, vu = pcall(function()
		return game:GetService("VirtualUser")
	end)
	if okUser and vu then
		pcall(function()
			vu:CaptureController()
			vu:ClickButton1(Vector2.new(x, y), camera)
		end)
	end
end

local function clickBottomRightFourTimes()
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local margin = 20
	local x = math.max(1, math.floor(viewport.X - margin))
	local y = math.max(1, math.floor(viewport.Y - margin))

	for i = 1, 4 do
		if not autoRaceEnabled then
			break
		end
		clickAtPosition(x, y, camera, i)
		if i < 4 then
			task.wait(0.08)
		end
	end
end

local function fireRaceRemotes(netFolder)
	if not netFolder then
		return
	end
	local raceTap = netFolder:FindFirstChild("rev_RaceTap")
	local raceDone = netFolder:FindFirstChild("rev_RaceDone")

	if raceTap and raceTap:IsA("RemoteEvent") then
		pcall(function()
			raceTap:FireServer()
		end)
	end
	if raceDone and raceDone:IsA("RemoteEvent") then
		pcall(function()
			raceDone:FireServer()
		end)
	end
end

local function runAutoRaceLoop()
	ensureCursorVisual()
	local netFolder = getNetworkFolder()

	while autoRaceEnabled do
		teleportToStartLine()
		task.wait(1.35)
		if not autoRaceEnabled then
			break
		end

		clickBottomRightFourTimes()

		local groundStayElapsed = 0
		local lastTick = os.clock()

		while autoRaceEnabled do
			local now = os.clock()
			local dt = now - lastTick
			lastTick = now

			fireRaceRemotes(netFolder)

			if isCharacterOnLobbyGround() then
				groundStayElapsed += dt
				if groundStayElapsed >= 2 then
					break
				end
			else
				groundStayElapsed = 0
			end

			task.wait()
		end
	end
end

local function setAutoRace(enabled)
	autoRaceEnabled = enabled

	if raceThread then
		pcall(task.cancel, raceThread)
		raceThread = nil
	end

	if not enabled then
		if cursorGui then
			cursorGui.Enabled = false
		end
		return
	end

	if cursorGui then
		cursorGui.Enabled = true
	end
	raceThread = task.spawn(runAutoRaceLoop)
end

Window:Toggle("AutoRace", "Auto Race", function(state)
	setAutoRace(state)
end)

Window:Toggle("EquipBest", "Equip Best", function(state)
	setEquipBest(state)
end)

Window:Toggle("UpgradeAll", "Upgrade All", function(state)
	setUpgradeAll(state)
end)

Window:Toggle("TrainBonus", "Train Bonus", function(state)
	setTrainBonus(state)
end)

Window:Button("SellAll", "Sell All", function()
	task.spawn(fireSellAllPets)
end)

Window:Status("TestStatus", "YT & TikTok: ValueHat")
