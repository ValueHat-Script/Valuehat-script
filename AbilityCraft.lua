local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Ability craft")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

-- ==================== Auto Hit & Stick Behind 設定 ====================
local HIT_DELAY = 0.12
local CLICK_X = 608
local CLICK_Y = 240
local MAX_TARGET_DIST = 120
local BEHIND_DISTANCE = 4.2
local HEIGHT_OFFSET = 0.5

local autoHitEnabled, autoHitSid = false, 0
local currentTarget = nil

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function isValidTarget(plr, myHRP)
	if not plr or plr == LocalPlayer or plr.Parent ~= Players then
		return false
	end
	local tHRP, tHum = getCharRig(plr.Character)
	if not tHRP or not tHum or tHum.Health <= 0 then
		return false
	end
	if (tHRP.Position - myHRP.Position).Magnitude > MAX_TARGET_DIST then
		return false
	end
	return true
end

local function pickNextTarget(myHRP)
	local bestPlr, bestDist = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if isValidTarget(plr, myHRP) then
			local tHRP = select(1, getCharRig(plr.Character))
			local dist = (tHRP.Position - myHRP.Position).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestPlr = plr
			end
		end
	end
	return bestPlr
end

local function stickBehindTarget(myHRP, myHum, targetHRP)
	local lookDir = targetHRP.CFrame.LookVector
	local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
	if flatLook.Magnitude < 1e-4 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	local behindPos = targetHRP.Position - (flatLook * BEHIND_DISTANCE) + Vector3.new(0, HEIGHT_OFFSET, 0)
	local aimPos = targetHRP.Position + Vector3.new(0, HEIGHT_OFFSET * 0.5, 0)

	if myHum.Sit then
		myHum.Sit = false
	end
	myHRP.AssemblyLinearVelocity = Vector3.zero
	myHRP.AssemblyAngularVelocity = Vector3.zero
	myHRP.CFrame = CFrame.lookAt(behindPos, aimPos)
end

local function pulseHit()
	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(CLICK_X, CLICK_Y, 0, true, game, 1)
		task.wait(0.025)
		VirtualInputManager:SendMouseButtonEvent(CLICK_X, CLICK_Y, 0, false, game, 1)
	end)
end

local function runAutoHit(sid)
	currentTarget = nil
	local lastHitClock = 0

	while autoHitEnabled and autoHitSid == sid do
		pcall(function()
			local myHRP, myHum = getCharRig(LocalPlayer.Character)
			if not (myHRP and myHum) then
				currentTarget = nil
				return
			end

			if not isValidTarget(currentTarget, myHRP) then
				currentTarget = pickNextTarget(myHRP)
			end

			if not currentTarget then
				return
			end

			local targetHRP, targetHum = getCharRig(currentTarget.Character)
			if not (targetHRP and targetHum) or targetHum.Health <= 0 then
				currentTarget = pickNextTarget(myHRP)
				return
			end

			stickBehindTarget(myHRP, myHum, targetHRP)

			if (os.clock() - lastHitClock) >= HIT_DELAY then
				lastHitClock = os.clock()
				pulseHit()
			end
		end)

		RunService.Heartbeat:Wait()
	end

	currentTarget = nil
end

-- ==================== UI ====================
UI:Toggle("AutoHit", "Auto Hit", function(v)
	autoHitEnabled = v == true
	autoHitSid += 1
	if autoHitEnabled then
		task.spawn(runAutoHit, autoHitSid)
	else
		currentTarget = nil
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
