local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[GIFTSPLOSION] Grow a garden")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local ACTION_COOLDOWN = 0.25
local TP_SETTLE_DELAY = 0.15
local TP_HEIGHT_OFFSET = 2.0

-- ==================== Find Ornament 設定 ====================
local ORNAMENT_TP_DELAY = 0.35
local ORNAMENT_HEIGHT_OFFSET = 2.0

local lastSellClock = 0
local lastSubmitClock = 0
local isSelling = false

local findOrnamentEnabled, findOrnamentSid = false, 0

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getObjectPosition(obj)
	if not obj or not obj.Parent then return nil end

	if obj:IsA("BasePart") then
		return obj.Position
	end

	if obj:IsA("Model") then
		if obj.PrimaryPart then
			return obj.PrimaryPart.Position
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot().Position
		end)
		if ok and typeof(pivot) == "Vector3" then
			return pivot
		end
	end

	for _, desc in ipairs(obj:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc.Position
		end
	end

	return nil
end

local function teleportToPosition(pos, heightOffset)
	local hrp, hum = getCharRig(LocalPlayer.Character)
	if not (hrp and hum) then return false end

	if hum.Sit then
		hum.Sit = false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, heightOffset or TP_HEIGHT_OFFSET, 0))
	return true
end

local function getSellTargetPart()
	local interaction = Workspace:FindFirstChild("Interaction")
	local eventModel = interaction and interaction:FindFirstChild("Christmas2026EventModel")
	if not eventModel then return nil end

	local ok, children = pcall(function()
		return eventModel:GetChildren()
	end)
	if not ok or type(children) ~= "table" then return nil end

	local entry = children[33]
	if not entry then return nil end

	return entry:FindFirstChild("Trunk5") or entry
end

local function fireSellAll()
	local now = os.clock()
	if isSelling or (now - lastSellClock) < ACTION_COOLDOWN then
		return
	end
	isSelling = true
	lastSellClock = now

	task.spawn(function()
		pcall(function()
			local target = getSellTargetPart()
			if target then
				local pos = getObjectPosition(target)
				if pos then
					teleportToPosition(pos, TP_HEIGHT_OFFSET)
					task.wait(TP_SETTLE_DELAY)
				end
			end

			local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
			local eventsFolder = gameEvents and gameEvents:FindFirstChild("Events")
			local christmasFolder = eventsFolder and eventsFolder:FindFirstChild("Christmas2026Event")
			local remote = christmasFolder and christmasFolder:FindFirstChild("ChristmasSellInventoryRE")

			if remote and remote:IsA("RemoteEvent") then
				remote:FireServer()
			end
		end)
		isSelling = false
	end)
end

local function fireSubmitAll()
	local now = os.clock()
	if (now - lastSubmitClock) < ACTION_COOLDOWN then
		return
	end
	lastSubmitClock = now

	pcall(function()
		local eventFolder = ReplicatedStorage:FindFirstChild("RobloxChristmasEvent")
		local remotesFolder = eventFolder and eventFolder:FindFirstChild("Remotes")
		local remote = remotesFolder and remotesFolder:FindFirstChild("SubmitAll")

		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer()
		end
	end)
end

local function getOrnamentModels()
	local folder = Workspace:FindFirstChild("RobloxChristmasEvent_Local")
	if not folder then return {} end

	local models = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and getObjectPosition(child) then
			table.insert(models, child)
		end
	end
	return models
end

local function waitWithSid(delaySec, sid)
	local waitUntil = os.clock() + delaySec
	repeat
		task.wait(0.05)
	until (not (findOrnamentEnabled and findOrnamentSid == sid)) or os.clock() >= waitUntil
end

local function runFindOrnament(sid)
	while findOrnamentEnabled and findOrnamentSid == sid do
		local hrp = select(1, getCharRig(LocalPlayer.Character))
		if hrp then
			local models = getOrnamentModels()
			if #models > 0 then
				for _, model in ipairs(models) do
					if not (findOrnamentEnabled and findOrnamentSid == sid) then
						break
					end
					local pos = getObjectPosition(model)
					if pos then
						teleportToPosition(pos, ORNAMENT_HEIGHT_OFFSET)
						waitWithSid(ORNAMENT_TP_DELAY, sid)
					end
				end
			else
				waitWithSid(0.3, sid)
			end
		else
			waitWithSid(0.2, sid)
		end
	end
end

-- ==================== UI ====================
UI:Button("SellAll", "Sell All", function()
	fireSellAll()
end)

UI:Button("SubmitAll", "Submit All", function()
	fireSubmitAll()
end)

UI:Toggle("FindOrnament", "Find Ornament", function(v)
	findOrnamentEnabled = v == true
	findOrnamentSid += 1
	if findOrnamentEnabled then
		task.spawn(runFindOrnament, findOrnamentSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
