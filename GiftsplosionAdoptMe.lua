local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[GIFTSPLOSION] Adopt me")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Auto Collect Gingerbread 設定 ====================
local COLLECT_DELAY = 0.25
local HEIGHT_OFFSET = 1.5
local TARGET_MODEL_NAME = "GingerbreadRig"

local autoCollectEnabled, autoCollectSid = false, 0

-- ==================== 背景定時 Claim 設定 ====================
local CLAIM_INTERVAL = 1.0
local CLAIM_PILE_NAME = "winter_2026_ice_skating_pile"

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getModelPosition(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return nil
	end
	if model.PrimaryPart then
		return model.PrimaryPart.Position
	end
	local ok, pivot = pcall(function()
		return model:GetPivot().Position
	end)
	if ok and typeof(pivot) == "Vector3" then
		return pivot
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc.Position
		end
	end
	return nil
end

local function getGingerbreadModels()
	local models = {}
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("Model") and desc.Name == TARGET_MODEL_NAME then
			if getModelPosition(desc) then
				table.insert(models, desc)
			end
		end
	end
	return models
end

local function pickNearestGingerbread(myHRP)
	local models = getGingerbreadModels()
	local bestModel, bestDist = nil, math.huge

	for _, model in ipairs(models) do
		local pos = getModelPosition(model)
		if pos then
			local dist = (pos - myHRP.Position).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestModel = model
			end
		end
	end

	return bestModel
end

local function teleportToPos(hrp, hum, pos)
	if not (hrp and hum) then return end
	if hum.Sit then
		hum.Sit = false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, HEIGHT_OFFSET, 0))
end

local function waitWithSid(delaySec, sid)
	local waitUntil = os.clock() + delaySec
	repeat
		task.wait(0.05)
	until (not (autoCollectEnabled and autoCollectSid == sid)) or os.clock() >= waitUntil
end

local function runAutoCollectGingerbread(sid)
	while autoCollectEnabled and autoCollectSid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if myHRP and myHum then
			local target = pickNearestGingerbread(myHRP)
			if target then
				local pos = getModelPosition(target)
				if pos then
					teleportToPos(myHRP, myHum, pos)
					waitWithSid(COLLECT_DELAY, sid)
				end
			else
				waitWithSid(0.3, sid)
			end
		else
			waitWithSid(0.2, sid)
		end
	end
end

-- ==================== 背景每秒執行 Claim ====================
task.spawn(function()
	while true do
		pcall(function()
			local netFolder = ReplicatedStorage:FindFirstChild("adoptme_new_net")
			local event = netFolder and netFolder:FindFirstChild("CurrencyPiles/Claim")
			if event and event:IsA("RemoteFunction") then
				event:InvokeServer(CLAIM_PILE_NAME)
			end
		end)
		task.wait(CLAIM_INTERVAL)
	end
end)

-- ==================== UI ====================
UI:Toggle("AutoCollectGingerbread", "Auto Collect Gingerbread", function(v)
	autoCollectEnabled = v == true
	autoCollectSid += 1
	if autoCollectEnabled then
		task.spawn(runAutoCollectGingerbread, autoCollectSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
