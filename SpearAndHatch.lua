-- Gui
local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()

local UI = ValueHatUI.Init("Spear and hatch")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

-- Auto Throw
local autoThrow = false
local throwThread = nil

UI:Toggle("AutoThrow", "Auto Throw", function(on)
	autoThrow = on
	if not on then
		throwThread = nil
		return
	end
	if throwThread then return end

	throwThread = task.spawn(function()
		while autoThrow do
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local throwRequest = remotes and remotes:FindFirstChild("ThrowRequest")
			local throwReturn = remotes and remotes:FindFirstChild("ThrowReturn")

			if throwRequest and throwRequest:IsA("RemoteEvent") then
				pcall(function()
					throwRequest:FireServer(math.huge, nil)
				end)
			end

			if throwReturn and throwReturn:IsA("RemoteEvent") then
				pcall(function()
					throwReturn:FireServer("plot")
				end)
			end

			task.wait(0.1)
		end
		throwThread = nil
	end)
end)

-- Equip Best
local autoEquipBest = false
local equipThread = nil

UI:Toggle("EquipBest", "Equip Best", function(on)
	autoEquipBest = on
	if not on then
		equipThread = nil
		return
	end
	if equipThread then return end

	equipThread = task.spawn(function()
		local busy = false
		while autoEquipBest do
			if not busy then
				busy = true
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local petInventory = remotes and remotes:FindFirstChild("PetInventory")
				if petInventory and petInventory:IsA("RemoteFunction") then
					pcall(function()
						petInventory:InvokeServer("EquipBest", nil, false)
					end)
				end
				busy = false
			end
			task.wait(1)
		end
		equipThread = nil
	end)
end)

-- Upgrade All
local autoUpgradeAll = false
local upgradeThread = nil

UI:Toggle("UpgradeAll", "Upgrade All", function(on)
	autoUpgradeAll = on
	if not on then
		upgradeThread = nil
		return
	end
	if upgradeThread then return end

	upgradeThread = task.spawn(function()
		local busy = false
		while autoUpgradeAll do
			if not busy then
				busy = true
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local machineUpgrade = remotes and remotes:FindFirstChild("MachineUpgrade")
				local plotUpgrade = remotes and remotes:FindFirstChild("PlotUpgrade")

				if machineUpgrade and machineUpgrade:IsA("RemoteFunction") then
					pcall(function()
						machineUpgrade:InvokeServer("Buy")
					end)
				end

				if plotUpgrade and plotUpgrade:IsA("RemoteEvent") then
					pcall(function()
						plotUpgrade:FireServer("buy", 1)
					end)
				end
				busy = false
			end
			task.wait(0.5)
		end
		upgradeThread = nil
	end)
end)

-- Train Bonus
local autoTrainBonus = false
local trainThread = nil

UI:Toggle("TrainBonus", "Train Bonus", function(on)
	autoTrainBonus = on
	if not on then
		trainThread = nil
		return
	end
	if trainThread then return end

	trainThread = task.spawn(function()
		local busy = false
		while autoTrainBonus do
			if not busy then
				busy = true
				pcall(function()
					local playerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
					local bubbles = playerGui and playerGui:FindFirstChild("TrainingBubbles")
					if not bubbles then return end

					local target = bubbles:FindFirstChild("BubbleFloat")
					target = target and target:FindFirstChild("PivotY")
					target = target and target:FindFirstChild("PivotX")
					target = target and target:FindFirstChild("Bubble")
					target = target and target:FindFirstChild("Hit")
					if not target then return end

					local button = target:IsA("GuiButton") and target or target:FindFirstChildWhichIsA("GuiButton", true)
					if button and firesignal then
						firesignal(button.MouseButton1Click)
						firesignal(button.Activated)
					elseif target:IsA("BindableEvent") then
						target:Fire()
					end
				end)
				busy = false
			end
			task.wait(0.25)
		end
		trainThread = nil
	end)
end)

UI:Status("Info", "YouTube: ValueHat")
