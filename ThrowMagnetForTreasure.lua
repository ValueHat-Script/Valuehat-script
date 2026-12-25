local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local UI_URL = "https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"

local okFetch, src = pcall(function()
	return game:HttpGet(UI_URL)
end)
if not okFetch or type(src) ~= "string" or #src == 0 then
	warn("[The bleak] HttpGet failed:", src)
	return
end

local loader, loadErr = loadstring(src)
if not loader then
	warn("[The bleak] loadstring failed:", loadErr)
	return
end

local okMod, ValueHatUI = pcall(loader)
if not okMod or type(ValueHatUI) ~= "table" or type(ValueHatUI.Init) ~= "function" then
	warn("[The bleak] ValueHatGui7 invalid:", ValueHatUI)
	return
end

local okUI, UI = pcall(ValueHatUI.Init, "Throw magnet for treasure")
if not okUI or not UI then
	warn("[The bleak] UI.Init failed:", UI)
	return
end

-- ==================== Config ====================
local INSTANT_ITEM_INTERVAL = 0.08
local EQUIP_BEST_INTERVAL = 0.5
local TRAIN_BONUS_INTERVAL = 0.5

local state = {
	instantItem = false,
	equipBest = false,
	trainBonus = false,
}

-- ==================== Helpers ====================
local function getActionRemote()
	local tmft = ReplicatedStorage:FindFirstChild("TMFT")
	local remotes = tmft and tmft:FindFirstChild("Remotes")
	local action = remotes and remotes:FindFirstChild("Action")
	if action and action:IsA("RemoteFunction") then
		return action
	end
	return nil
end

local function invokeAction(action, method, payload)
	pcall(function()
		action:InvokeServer(method, payload)
	end)
end

local function getTrainBonusCircle()
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	local benchBonus = playerGui and playerGui:FindFirstChild("TMFT_BenchBonus")
	local root = benchBonus and benchBonus:FindFirstChild("Root")
	local badge = root and root:FindFirstChild("Badge")
	return badge and badge:FindFirstChild("Circle") or nil
end

local function fireGuiSignals(obj)
	if not obj then
		return false
	end

	local fired = false
	local getConn = rawget(_G, "getconnections") or (type(getconnections) == "function" and getconnections)
	local fireSig = rawget(_G, "firesignal") or (type(firesignal) == "function" and firesignal)

	if type(getConn) == "function" then
		for _, signalName in ipairs({ "MouseButton1Click", "Activated", "MouseButton1Down" }) do
			local ok, conns = pcall(getConn, obj[signalName])
			if ok and type(conns) == "table" and #conns > 0 then
				for _, conn in ipairs(conns) do
					if type(fireSig) == "function" then
						pcall(fireSig, obj[signalName])
					elseif type(conn.Function) == "function" then
						pcall(conn.Function)
					end
				end
				fired = true
			end
		end
	end

	if not fired and obj:IsA("GuiButton") and type(fireSig) == "function" then
		pcall(fireSig, obj.Activated)
		pcall(fireSig, obj.MouseButton1Click)
		fired = true
	end

	return fired
end

local function triggerTrainBonus()
	local circle = getTrainBonusCircle()
	if not circle then
		return
	end

	-- 優先觸發 Circle 本身或其父層按鈕訊號
	if fireGuiSignals(circle) then
		return
	end

	local parent = circle.Parent
	while parent and parent:IsA("GuiObject") do
		if fireGuiSignals(parent) then
			return
		end
		parent = parent.Parent
	end
end

-- ==================== Loops ====================
task.spawn(function()
	while true do
		task.wait(INSTANT_ITEM_INTERVAL)
		if not state.instantItem then
			continue
		end

		local action = getActionRemote()
		if not action then
			continue
		end

		local now = workspace:GetServerTimeNow()
		if type(now) ~= "number" or now <= 0 then
			now = os.clock()
		end

		invokeAction(action, "CastBegin", nil)
		invokeAction(action, "LuckState", nil)
		invokeAction(action, "Lucky", {
			a = "state",
		})
		invokeAction(action, "OfferMark", {
			src = "hud_meter",
			o = "ultra1",
			s = "view",
		})
		invokeAction(action, "CastRelease", {
			t = now,
			d = "phone",
		})
	end
end)

task.spawn(function()
	while true do
		task.wait(EQUIP_BEST_INTERVAL)
		if not state.equipBest then
			continue
		end

		local action = getActionRemote()
		if not action then
			continue
		end

		invokeAction(action, "EquipBest", nil)
	end
end)

task.spawn(function()
	while true do
		task.wait(TRAIN_BONUS_INTERVAL)
		if not state.trainBonus then
			continue
		end

		triggerTrainBonus()
	end
end)

-- ==================== UI ====================
UI:Toggle("InstantItemToggle", "Instant Item", function(enabled)
	state.instantItem = enabled == true
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	state.equipBest = enabled == true
end)

UI:Toggle("TrainBonusToggle", "Train Bonus", function(enabled)
	state.trainBonus = enabled == true
end)

UI:Button("SellAllButton", "Sell All", function()
	local action = getActionRemote()
	if not action then
		return
	end
	invokeAction(action, "SellAll", {
		confirm = true,
	})
end)

UI:Status("Info", "YT & TikTok: ValueHat")
