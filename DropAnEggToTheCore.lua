local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local UI = ValueHatUI.Init("Drop an egg to the core")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local instantPetEnabled = false
local upgradeAllEnabled = false
local equipBestEnabled = false

local function doInstantPet()
	pcall(function()
		ReplicatedStorage.Remotes.Drop:InvokeServer(
			0.96698937411460795,
			Vector3.new(-73.504737854003906, 0, 22.254688262939453)
		)
	end)

	pcall(function()
		ReplicatedStorage.Remotes.Show:FireServer("done", {})
	end)
end

local function doUpgradeAll()
	pcall(function()
		ReplicatedStorage.Remotes.Action:InvokeServer("buyTrail", nil)
	end)
	pcall(function()
		ReplicatedStorage.Remotes.Action:InvokeServer("buySlot", nil)
	end)
end

local function doEquipBest()
	pcall(function()
		ReplicatedStorage.Remotes.Action:InvokeServer("equipBest", nil)
	end)
end

local function doSellAll()
	pcall(function()
		ReplicatedStorage.Remotes.Action:InvokeServer("sellUnequipped", nil)
	end)
end

local function startInstantPet()
	task.spawn(function()
		while instantPetEnabled do
			doInstantPet()
			task.wait()
		end
	end)
end

local function startUpgradeAll()
	task.spawn(function()
		while upgradeAllEnabled do
			doUpgradeAll()
			task.wait(0.3)
		end
	end)
end

local function startEquipBest()
	task.spawn(function()
		while equipBestEnabled do
			doEquipBest()
			task.wait(0.5)
		end
	end)
end

UI:Toggle("InstantPetToggle", "Instant Pet", function(enabled)
	instantPetEnabled = enabled == true
	if instantPetEnabled then
		startInstantPet()
		print("[Instant Pet] 已開啟")
	else
		print("[Instant Pet] 已關閉")
	end
end)

UI:Toggle("UpgradeAllToggle", "Upgrade All", function(enabled)
	upgradeAllEnabled = enabled == true
	if upgradeAllEnabled then
		startUpgradeAll()
		print("[Upgrade All] 已開啟")
	else
		print("[Upgrade All] 已關閉")
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	equipBestEnabled = enabled == true
	if equipBestEnabled then
		startEquipBest()
		print("[Equip Best] 已開啟")
	else
		print("[Equip Best] 已關閉")
	end
end)

UI:Button("SellAllButton", "Sell All", function()
	doSellAll()
	print("[Sell All] 已執行")
end)

UI:Status("Status", "YT &  ̷T̷i̷k̷T̷o̷k̷: ValueHat")

print("[ValueHat] Script loaded!")
