local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local UI = ValueHatUI.Init("+1 Animal rampage")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ==================== Config ====================
local ATTACK_INTERVAL = 0.15
local ATTACK_MAX_RANGE = 120
local DEFAULT_ATTACK_DIR = Vector3.new(79.234909057617188, 1.0879999399185181, -100.22087860107422)

local EVOLVE_INTERVAL = 0.35

local state = {
	autoAttack = false,
	autoEvolve = false,
}

-- ==================== Helpers ====================
local function getAttackRemote()
	local rampage = ReplicatedStorage:FindFirstChild("Rampage")
	local attack = rampage and rampage:FindFirstChild("Attack")
	if attack and attack:IsA("RemoteEvent") then
		return attack
	end
	return nil
end

local function getEvolveRemote()
	local rampage = ReplicatedStorage:FindFirstChild("Rampage")
	local evolve = rampage and rampage:FindFirstChild("Evolve")
	if evolve and evolve:IsA("RemoteEvent") then
		return evolve
	end
	return nil
end

local function getLocalHRP()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function getClosestTargetVector(originPos)
	local bestVec = nil
	local bestDist = ATTACK_MAX_RANGE

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
			if hum and hum.Health > 0 and hrp and hrp:IsA("BasePart") then
				local delta = hrp.Position - originPos
				local dist = delta.Magnitude
				if dist <= bestDist then
					bestDist = dist
					bestVec = hrp.Position
				end
			end
		end
	end

	return bestVec
end

-- ==================== Auto Attack Loop ====================
task.spawn(function()
	while true do
		task.wait(ATTACK_INTERVAL)
		if not state.autoAttack then
			continue
		end

		local event = getAttackRemote()
		if not event then
			continue
		end

		local hrp = getLocalHRP()
		local targetVec = hrp and getClosestTargetVector(hrp.Position) or DEFAULT_ATTACK_DIR

		pcall(function()
			event:FireServer("Attack", 1, targetVec)
		end)
	end
end)

-- ==================== Auto Evolve Loop ====================
task.spawn(function()
	while true do
		task.wait(EVOLVE_INTERVAL)
		if not state.autoEvolve then
			continue
		end

		local event = getEvolveRemote()
		if not event then
			continue
		end

		pcall(function()
			event:FireServer("Evolve")
		end)
	end
end)

-- ==================== UI ====================
UI:Toggle("AutoAttackToggle", "Auto Attack", function(enabled)
	state.autoAttack = enabled == true
end)

UI:Toggle("AutoEvolveToggle", "Auto Evolve", function(enabled)
	state.autoEvolve = enabled == true
end)

UI:Status("Info", "YT & TikTok: ValueHat")
