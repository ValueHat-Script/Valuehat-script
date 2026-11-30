local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Throw an Egg Into Space")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer

local autoThrowEnabled = false
local isRunningAutoThrow = false

local equipBestEnabled = false
local isRunningEquipBest = false

local trainBonusEnabled = false
local isRunningTrainBonus = false

local upgradeAllEnabled = false
local isRunningUpgradeAll = false

local START_CFRAME = CFrame.new(
	-134, 2.9980251789093018, -21,
	0.38215944170951843, 0, -0.92409640550613403,
	-0, 1, -0,
	0.92409640550613403, 0, 0.38215944170951843
)

local THROW_PAYLOAD = {
	t = 1.0833683849999716,
	lucky = false,
	frame = 0.02994806051125614,
}

local UPGRADE_ITEMS = {
	"Bench",
}

local function getActRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("Act")
end

local function fireThrowSequence()
	local actRemote = getActRemote()
	if not actRemote or not actRemote:IsA("RemoteEvent") then
		return
	end

	pcall(function()
		actRemote:FireServer("start", START_CFRAME)
		task.wait(0.05)
		actRemote:FireServer("track", "tripleToss", "shown")
		task.wait(0.05)
		actRemote:FireServer("throw", {
			t = THROW_PAYLOAD.t,
			lucky = THROW_PAYLOAD.lucky,
			frame = THROW_PAYLOAD.frame,
		})
	end)
end

local function fireEquipBest()
	local actRemote = getActRemote()
	if not actRemote or not actRemote:IsA("RemoteEvent") then
		return
	end

	pcall(function()
		actRemote:FireServer("equipBest")
	end)
end

local function getTrainBonusButton()
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return nil
	end

	local curlHud = playerGui:FindFirstChild("CurlHud")
	if not curlHud then
		curlHud = playerGui:FindFirstChild("CurlHud", true)
	end
	if not curlHud then
		return nil
	end

	local lift = curlHud:FindFirstChild("Lift")
	if not lift then
		lift = curlHud:FindFirstChild("Lift", true)
	end
	if not lift then
		return nil
	end

	local button = lift:FindFirstChild("Button")
	if not button then
		button = lift:FindFirstChild("Button", true)
	end
	return button
end

local function triggerGuiButton(btn)
	if not btn then
		return
	end

	pcall(function()
		if btn:IsA("TextButton") or btn:IsA("ImageButton") then
			if typeof(getconnections) == "function" then
				for _, conn in ipairs(getconnections(btn.MouseButton1Click)) do
					if conn.Function then
						conn.Function()
					end
				end
				for _, conn in ipairs(getconnections(btn.Activated)) do
					if conn.Function then
						conn.Function()
					end
				end
			end

			if typeof(firesignal) == "function" then
				firesignal(btn.MouseButton1Click)
				firesignal(btn.Activated)
			end
		end

		if GuiService and btn:IsA("GuiObject") then
			GuiService.SelectedObject = btn
		end
	end)
end

local function fireTrainBonus()
	local btn = getTrainBonusButton()
	if btn then
		triggerGuiButton(btn)
	end
end

local function fireUpgradeAll()
	local actRemote = getActRemote()
	if not actRemote or not actRemote:IsA("RemoteEvent") then
		return
	end

	pcall(function()
		actRemote:FireServer("unlock")
		for _, itemName in ipairs(UPGRADE_ITEMS) do
			if not upgradeAllEnabled then
				break
			end
			actRemote:FireServer("upgrade", itemName)
			task.wait(0.05)
		end
	end)
end

local function runAutoThrowLoop()
	if isRunningAutoThrow then
		return
	end
	isRunningAutoThrow = true

	while autoThrowEnabled do
		fireThrowSequence()
		task.wait(0.15)
	end

	isRunningAutoThrow = false
end

local function runEquipBestLoop()
	if isRunningEquipBest then
		return
	end
	isRunningEquipBest = true

	while equipBestEnabled do
		fireEquipBest()
		task.wait(1)
	end

	isRunningEquipBest = false
end

local function runTrainBonusLoop()
	if isRunningTrainBonus then
		return
	end
	isRunningTrainBonus = true

	while trainBonusEnabled do
		fireTrainBonus()
		task.wait(0.25)
	end

	isRunningTrainBonus = false
end

local function runUpgradeAllLoop()
	if isRunningUpgradeAll then
		return
	end
	isRunningUpgradeAll = true

	while upgradeAllEnabled do
		fireUpgradeAll()
		task.wait(0.5)
	end

	isRunningUpgradeAll = false
end

local function onAutoThrowToggle(enabled)
	autoThrowEnabled = enabled
	if enabled and not isRunningAutoThrow then
		task.spawn(runAutoThrowLoop)
	end
end

local function onEquipBestToggle(enabled)
	equipBestEnabled = enabled
	if enabled and not isRunningEquipBest then
		task.spawn(runEquipBestLoop)
	end
end

local function onTrainBonusToggle(enabled)
	trainBonusEnabled = enabled
	if enabled and not isRunningTrainBonus then
		task.spawn(runTrainBonusLoop)
	end
end

local function onUpgradeAllToggle(enabled)
	upgradeAllEnabled = enabled
	if enabled and not isRunningUpgradeAll then
		task.spawn(runUpgradeAllLoop)
	end
end

UI:Toggle("AutoThrowToggle", "Auto Throw", onAutoThrowToggle)
UI:Toggle("EquipBestToggle", "Equip Best", onEquipBestToggle)
UI:Toggle("TrainBonusToggle", "Train Bonus", onTrainBonusToggle)
UI:Toggle("UpgradeAllToggle", "Upgrade All", onUpgradeAllToggle)
UI:Status("Status", "Tik Tok: ValueHat")
