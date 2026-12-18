local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[GIFTSPLOSION] Dress to impress")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Auto Prompt 設定 ====================
local PROMPT_RADIUS = 10
local PROMPT_SCAN_DELAY = 0.12
local PROMPT_FIRE_COOLDOWN = 0.25

local autoPromptEnabled, autoPromptSid = false, 0
local lastPromptFire = setmetatable({}, { __mode = "k" })

-- ==================== Complete Obby 設定 ====================
local OBBY_TP_DELAY = 0.5
local OBBY_HEIGHT_OFFSET = 2.5

local completeObbyEnabled, completeObbySid = false, 0

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getPromptPosition(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
		return nil
	end
	local parent = prompt.Parent
	if not parent then return nil end

	if parent:IsA("BasePart") then
		return parent.Position
	end
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	if parent:IsA("Model") then
		if parent.PrimaryPart then
			return parent.PrimaryPart.Position
		end
		local ok, pivot = pcall(function()
			return parent:GetPivot().Position
		end)
		if ok and typeof(pivot) == "Vector3" then
			return pivot
		end
	end

	for _, desc in ipairs(parent:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc.Position
		end
	end
	return nil
end

local function triggerNearbyPrompts(myHRP)
	local now = os.clock()
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			local pos = getPromptPosition(desc)
			if pos and (pos - myHRP.Position).Magnitude <= PROMPT_RADIUS then
				local lastAt = lastPromptFire[desc] or 0
				if (now - lastAt) >= PROMPT_FIRE_COOLDOWN then
					lastPromptFire[desc] = now
					pcall(function()
						if typeof(fireproximityprompt) == "function" then
							fireproximityprompt(desc)
						else
							desc:InputHoldBegin()
							task.wait(math.min(desc.HoldDuration or 0, 0.1))
							desc:InputHoldEnd()
						end
					end)
				end
			end
		end
	end
end

local function runAutoPrompt(sid)
	while autoPromptEnabled and autoPromptSid == sid do
		local myHRP = select(1, getCharRig(LocalPlayer.Character))
		if myHRP then
			triggerNearbyPrompts(myHRP)
		end

		local waitUntil = os.clock() + PROMPT_SCAN_DELAY
		repeat
			task.wait(0.05)
		until (not (autoPromptEnabled and autoPromptSid == sid)) or os.clock() >= waitUntil
	end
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

local function getObbyFinish()
	local gameplay = Workspace:FindFirstChild("Gameplay")
	local obby = gameplay and gameplay:FindFirstChild("Obby")
	return obby and obby:FindFirstChild("Finish")
end

local function teleportToPosition(hrp, hum, pos, heightOffset)
	if not (hrp and hum) then return end
	if hum.Sit then
		hum.Sit = false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, heightOffset or OBBY_HEIGHT_OFFSET, 0))
end

local function runCompleteObby(sid)
	while completeObbyEnabled and completeObbySid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		local finish = getObbyFinish()
		local finishPos = getObjectPosition(finish)

		if myHRP and myHum and finishPos then
			teleportToPosition(myHRP, myHum, finishPos, OBBY_HEIGHT_OFFSET)
		end

		local waitUntil = os.clock() + OBBY_TP_DELAY
		repeat
			task.wait(0.1)
		until (not (completeObbyEnabled and completeObbySid == sid)) or os.clock() >= waitUntil
	end
end

-- ==================== UI ====================
UI:Toggle("AutoPrompt", "Auto Prompt", function(v)
	autoPromptEnabled = v == true
	autoPromptSid += 1
	if autoPromptEnabled then
		task.spawn(runAutoPrompt, autoPromptSid)
	end
end)

UI:Toggle("CompleteObby", "Complete Obby", function(v)
	completeObbyEnabled = v == true
	completeObbySid += 1
	if completeObbyEnabled then
		task.spawn(runCompleteObby, completeObbySid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
