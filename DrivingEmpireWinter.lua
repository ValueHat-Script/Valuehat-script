local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Driving empire🎁")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Collect Presents 設定 ====================
local TELEPORT_DELAY = 1.0
local HEIGHT_OFFSET = 2.0
local SPAWNER_FOLDER_NAME = "CollectibleSpawner"
local SCAN_INTERVAL = 0.2

local collectPresentsEnabled, collectPresentsSid = false, 0

-- ==================== Auto Santa 設定 ====================
local SANTA_MODEL_NAME = "SantaSleighStandIn"
local SANTA_UNDER_OFFSET = -5.0 -- 固定在模型下方（studs，負值表示在底下）

local autoSantaEnabled, autoSantaConn = false, nil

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

local function getModelPosition(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return nil
	end
	return getObjectPosition(model)
end

local function isValidSpawnerModel(inst, spawner)
	return inst
		and inst:IsA("Model")
		and inst.Parent ~= nil
		and spawner ~= nil
		and inst:IsDescendantOf(spawner)
		and getModelPosition(inst) ~= nil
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
	until (not (collectPresentsEnabled and collectPresentsSid == sid)) or os.clock() >= waitUntil
end

local function runCollectPresents(sid)
	local visited = {}
	local queue = {}
	local queued = {}
	local currentSpawner = nil
	local connections = {}

	local function disconnectAll()
		for _, conn in ipairs(connections) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		table.clear(connections)
	end

	local function enqueueModel(model)
		if not (collectPresentsEnabled and collectPresentsSid == sid) then return end
		if not model or not model:IsA("Model") then return end
		if visited[model] or queued[model] then return end
		queued[model] = true
		table.insert(queue, model)
	end

	local function bindSpawner(spawner)
		disconnectAll()
		table.clear(queue)
		table.clear(queued)
		currentSpawner = spawner
		if not spawner then return end

		for _, desc in ipairs(spawner:GetDescendants()) do
			if desc:IsA("Model") then
				enqueueModel(desc)
			end
		end

		table.insert(connections, spawner.DescendantAdded:Connect(function(desc)
			if not (collectPresentsEnabled and collectPresentsSid == sid) then return end
			if desc:IsA("Model") then
				enqueueModel(desc)
			elseif desc.Parent and desc.Parent:IsA("Model") and desc.Parent:IsDescendantOf(spawner) then
				enqueueModel(desc.Parent)
			end
		end))
	end

	local function pickNextQueued(myPos)
		local bestIdx, bestModel, bestDist = nil, nil, math.huge

		for i = #queue, 1, -1 do
			local model = queue[i]
			if visited[model] or not isValidSpawnerModel(model, currentSpawner) then
				queued[model] = nil
				table.remove(queue, i)
			else
				local pos = getModelPosition(model)
				if pos then
					local dist = (pos - myPos).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestModel = model
						bestIdx = i
					end
				end
			end
		end

		if bestIdx then
			table.remove(queue, bestIdx)
			queued[bestModel] = nil
		end

		return bestModel
	end

	while collectPresentsEnabled and collectPresentsSid == sid do
		local spawner = Workspace:FindFirstChild(SPAWNER_FOLDER_NAME)
		if spawner ~= currentSpawner then
			bindSpawner(spawner)
		end

		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if spawner and myHRP and myHum then
			local target = pickNextQueued(myHRP.Position)
			if target then
				local pos = getModelPosition(target)
				if pos then
					visited[target] = true
					teleportToPos(myHRP, myHum, pos)
					waitWithSid(TELEPORT_DELAY, sid)
				end
			else
				waitWithSid(SCAN_INTERVAL, sid)
			end
		else
			waitWithSid(0.2, sid)
		end
	end

	disconnectAll()
end

-- ==================== Auto Santa 邏輯 ====================
local function stopAutoSanta()
	if autoSantaConn then
		autoSantaConn:Disconnect()
		autoSantaConn = nil
	end
end

local function startAutoSanta()
	stopAutoSanta()
	autoSantaConn = RunService.Heartbeat:Connect(function()
		if not autoSantaEnabled then
			stopAutoSanta()
			return
		end

		local santa = Workspace:FindFirstChild(SANTA_MODEL_NAME)
		local santaPos = getObjectPosition(santa)
		if not santaPos then return end

		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if not (myHRP and myHum) then return end

		if myHum.Sit then
			myHum.Sit = false
		end
		myHRP.AssemblyLinearVelocity = Vector3.zero
		myHRP.AssemblyAngularVelocity = Vector3.zero
		myHRP.CFrame = CFrame.new(santaPos + Vector3.new(0, SANTA_UNDER_OFFSET, 0))
	end)
end

-- ==================== UI ====================
UI:Toggle("CollectPresents", "Collect Presents", function(v)
	collectPresentsEnabled = v == true
	collectPresentsSid += 1
	if collectPresentsEnabled then
		task.spawn(runCollectPresents, collectPresentsSid)
	end
end)

UI:Toggle("AutoSanta", "Auto Santa", function(v)
	autoSantaEnabled = v == true
	if autoSantaEnabled then
		startAutoSanta()
	else
		stopAutoSanta()
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
