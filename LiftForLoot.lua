local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local VirtualInputManager = pcall(game.GetService, game, "VirtualInputManager") and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer

local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local Window = ValueHatUI.Init("Lift for loot")

local trainBonusEnabled = false
local trainBonusThread = nil

local autoTapEnabled = false
local autoTapThread = nil

local isSellingLoot = false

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

local function getTrainBonusButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("TrainingBoostGui")
	local circle = gui and gui:FindFirstChild("BoostCircle")
	local target = circle and circle:FindFirstChild("Button")
	if not target then
		return nil
	end
	if target:IsA("GuiButton") then
		return target
	end
	return target:FindFirstChildWhichIsA("GuiButton", true)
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

local function getKnitServiceMember(serviceName, memberType, memberName, className)
	local ok, member = pcall(function()
		return ReplicatedStorage
			:WaitForChild("Packages", 5)
			:WaitForChild("_Index", 5)
			:WaitForChild("acecateer_knit@1.7.2", 5)
			:WaitForChild("knit", 5)
			:WaitForChild("Services", 5)
			:WaitForChild(serviceName, 5)
			:WaitForChild(memberType, 5)
			:WaitForChild(memberName, 5)
	end)
	if ok and member and member:IsA(className) then
		return member
	end
	return nil
end

local function setAutoTap(enabled)
	autoTapEnabled = enabled

	if autoTapThread then
		pcall(task.cancel, autoTapThread)
		autoTapThread = nil
	end

	if not enabled then
		return
	end

	local tapEvent = getKnitServiceMember("LiftService", "RE", "Tap", "RemoteEvent")
	autoTapThread = task.spawn(function()
		while autoTapEnabled do
			local remote = tapEvent or getKnitServiceMember("LiftService", "RE", "Tap", "RemoteEvent")
			if remote then
				pcall(function()
					remote:FireServer()
				end)
			end
			task.wait(0.05)
		end
	end)
end

local function getShopLootCFrame()
	local world = Workspace:FindFirstChild("World_1")
	local env = world and world:FindFirstChild("Enviroment")
	local islands = env and env:FindFirstChild("Enviroment_Islands")
	local shop = islands and islands:FindFirstChild("Shop_Loot_Timber")
	if not shop then
		return nil
	end

	if shop:IsA("BasePart") then
		return shop.CFrame * CFrame.new(0, shop.Size.Y * 0.5 + 3, 0)
	elseif shop:IsA("Model") then
		local ok, cf = pcall(function()
			return shop:GetPivot()
		end)
		if ok then
			return cf * CFrame.new(0, 3, 0)
		end
	end

	local part = shop:FindFirstChildWhichIsA("BasePart", true)
	return part and (part.CFrame * CFrame.new(0, part.Size.Y * 0.5 + 3, 0)) or nil
end

local function teleportCharacter(targetCf)
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local ok = pcall(function()
		char:PivotTo(targetCf)
	end)
	if not ok then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = targetCf
		end
	end
end

local function sellLoot()
	if isSellingLoot then
		return
	end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local shopCf = getShopLootCFrame()
	if not root or not shopCf then
		return
	end

	isSellingLoot = true
	local returnCf = root.CFrame

	local ok, err = pcall(function()
		teleportCharacter(shopCf)
		task.wait(0.25)

		local sellRemote = getKnitServiceMember("SellService", "RF", "SellAll", "RemoteFunction")
		if sellRemote then
			sellRemote:InvokeServer()
		end

		task.wait(0.2)
		teleportCharacter(returnCf)
	end)

	isSellingLoot = false
	if not ok then
		pcall(teleportCharacter, returnCf)
		warn("[SellLoot]", err)
	end
end

Window:Toggle("TrainBonus", "Train Bonus", function(state)
	setTrainBonus(state)
end)

Window:Toggle("AutoTap", "Auto Tap", function(state)
	setAutoTap(state)
end)

Window:Button("SellLoot", "Sell Loot", function()
	task.spawn(sellLoot)
end)

Window:Status("TestStatus", "YT & TikTok: ValueHat")
