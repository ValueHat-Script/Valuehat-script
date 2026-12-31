-- Gui
local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()

local UI = ValueHatUI.Init("Smash rocks for animals")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local function getNetFolder()
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local packages = sharedFolder and sharedFolder:FindFirstChild("Packages")
	return packages and packages:FindFirstChild("Net") or nil
end

-- Instant Animals
local instantAnimals = false
local animalThread = nil

local function getThrowPadCFrame()
	local functional = workspace:FindFirstChild("Functional")
	local throwPad = functional and functional:FindFirstChild("ThrowPad")
	if not throwPad then return nil end

	if throwPad:IsA("BasePart") then
		return throwPad.CFrame + Vector3.new(0, throwPad.Size.Y * 0.5 + 3, 0)
	end
	if throwPad:IsA("Model") then
		local ok, pivot = pcall(function()
			return throwPad:GetPivot()
		end)
		return ok and (pivot + Vector3.new(0, 3, 0)) or nil
	end

	local part = throwPad:FindFirstChildWhichIsA("BasePart", true)
	if part then
		return part.CFrame + Vector3.new(0, part.Size.Y * 0.5 + 3, 0)
	end

	local ok, pivot = pcall(function()
		return throwPad:GetPivot()
	end)
	return ok and (pivot + Vector3.new(0, 3, 0)) or nil
end

local function teleportToThrowPad()
	local targetCF = getThrowPadCFrame()
	if not targetCF then return false end

	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then return false end

	if hum then
		hum.Sit = false
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = targetCF
	return true
end

UI:Toggle("InstantAnimals", "Instant Animals", function(on)
	instantAnimals = on
	if not on then
		animalThread = nil
		return
	end
	if animalThread then return end

	animalThread = task.spawn(function()
		local busy = false
		while instantAnimals do
			if not busy then
				busy = true
				pcall(function()
					teleportToThrowPad()

					local net = getNetFolder()
					if not net then return end

					local requestThrow = net:FindFirstChild("RF/RequestThrow")
					if requestThrow and requestThrow:IsA("RemoteFunction") then
						pcall(function()
							requestThrow:InvokeServer(20, 0, false)
						end)
					end

					local finishThrow = net:FindFirstChild("RE/FinishThrow")
					if finishThrow and finishThrow:IsA("RemoteEvent") then
						pcall(function()
							finishThrow:FireServer("Base")
						end)
					end
				end)
				busy = false
			end
			task.wait(1)
		end
		animalThread = nil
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
		while autoEquipBest do
			local net = getNetFolder()
			local equipRemote = net and net:FindFirstChild("RE/EquipBestAnimals")
			if equipRemote and equipRemote:IsA("RemoteEvent") then
				pcall(function()
					equipRemote:FireServer()
				end)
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
		while autoUpgradeAll do
			local net = getNetFolder()
			if net then
				local pullUpRemote = net:FindFirstChild("RE/RequestPullUpBarUpgrade")
				if pullUpRemote and pullUpRemote:IsA("RemoteEvent") then
					pcall(function()
						pullUpRemote:FireServer()
					end)
				end

				local baseRemote = net:FindFirstChild("RE/RequestBaseUpgrade")
				if baseRemote and baseRemote:IsA("RemoteEvent") then
					pcall(function()
						baseRemote:FireServer()
					end)
				end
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
		while autoTrainBonus do
			local net = getNetFolder()
			local boostRemote = net and net:FindFirstChild("RE/RequestPullUpBarX2Boost")
			if boostRemote and boostRemote:IsA("RemoteEvent") then
				pcall(function()
					boostRemote:FireServer()
				end)
			end
			task.wait(1)
		end
		trainThread = nil
	end)
end)

UI:Status("Info", "YouTube: ValueHat")
