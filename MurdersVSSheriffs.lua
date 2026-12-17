local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Murders vs sheriffs")

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Collect Gifts 設定 ====================
local TWEEN_SPEED = 45 -- studs / 秒
local ARRIVE_DIST = 3.5
local COLLECT_WAIT = 0.25

local collectGiftsEnabled, collectGiftsSid = false, 0
local activeTween = nil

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

local function getGiftModels()
	local folder = Workspace:FindFirstChild("HuntGiftsClient")
	if not folder then return {} end

	local models = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and getModelPosition(child) then
			table.insert(models, child)
		end
	end
	return models
end

local function pickNearestGiftModel(myHRP)
	local models = getGiftModels()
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

	return bestModel, bestDist
end

local function cancelActiveTween()
	if activeTween then
		pcall(function()
			activeTween:Cancel()
		end)
		activeTween = nil
	end
end

local function tweenToPosition(hrp, hum, targetPos, sid)
	cancelActiveTween()
	if not (hrp and hum) then return false end

	if hum.Sit then
		hum.Sit = false
	end

	local startPos = hrp.Position
	local delta = targetPos - startPos
	local dist = delta.Magnitude
	if dist <= ARRIVE_DIST then
		return true
	end

	local duration = math.max(dist / math.max(TWEEN_SPEED, 1), 0.05)
	local goalCF = CFrame.new(targetPos + Vector3.new(0, 2, 0))

	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	local tween = TweenService:Create(hrp, tweenInfo, { CFrame = goalCF })
	activeTween = tween

	local completed = false
	local conn = tween.Completed:Connect(function()
		completed = true
	end)

	pcall(function()
		tween:Play()
	end)

	while collectGiftsEnabled and collectGiftsSid == sid and not completed do
		local curHRP, curHum = getCharRig(LocalPlayer.Character)
		if not (curHRP and curHum) or curHRP ~= hrp then
			break
		end
		if curHum.Sit then
			curHum.Sit = false
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		task.wait()
	end

	if conn then
		conn:Disconnect()
	end

	if activeTween == tween then
		activeTween = nil
	end

	if not completed and tween.PlaybackState == Enum.PlaybackState.Playing then
		pcall(function()
			tween:Cancel()
		end)
	end

	local endHRP = select(1, getCharRig(LocalPlayer.Character))
	return endHRP and ((endHRP.Position - targetPos).Magnitude <= ARRIVE_DIST + 2.5)
end

local function runCollectGifts(sid)
	while collectGiftsEnabled and collectGiftsSid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if myHRP and myHum then
			local targetModel = pickNearestGiftModel(myHRP)
			if targetModel then
				local targetPos = getModelPosition(targetModel)
				if targetPos then
					tweenToPosition(myHRP, myHum, targetPos, sid)
					if collectGiftsEnabled and collectGiftsSid == sid then
						task.wait(COLLECT_WAIT)
					end
				end
			else
				task.wait(0.25)
			end
		else
			task.wait(0.2)
		end
	end

	cancelActiveTween()
end

-- ==================== UI ====================
UI:Toggle("CollectGifts", "Collect Gifts", function(v)
	collectGiftsEnabled = v == true
	collectGiftsSid += 1
	cancelActiveTween()
	if collectGiftsEnabled then
		task.spawn(runCollectGifts, collectGiftsSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
