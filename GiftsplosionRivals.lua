local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[Giftsplosion] Rivals")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ==================== Silent Aim 設定 ====================
local MAX_DISTANCE = 200
local DESYNC_OFFSET_Y = -5
local DESYNC_STOP_DELAY = 0.15
local DESYNC_WAIT_DELAY = 0.1
local RESTORE_BIND_NAME = "ValueHat_SilentAim_Restore"

local silentAimEnabled, silentAimSid = false, 0

local state = {
	target = nil,
	currentTarget = nil,
	desyncActive = false,
	heartbeatConn = nil,
	desyncConn = nil,
	stopTask = nil,
	origStartShooting = nil,
	origInput = nil,
	gunModule = nil,
	utilityModule = nil,
	clientItemModule = nil,
	hooked = false,
	savedGunInfo = setmetatable({}, { __mode = "k" }),
}

local function safeRequire(inst)
	if not inst then return nil end
	local ok, mod = pcall(require, inst)
	return ok and mod or nil
end

local function getModules()
	if not state.gunModule then
		local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
		local itemTypes = playerScripts and playerScripts:FindFirstChild("Modules") and playerScripts.Modules:FindFirstChild("ItemTypes")
		state.gunModule = safeRequire(itemTypes and itemTypes:FindFirstChild("Gun"))
	end

	if not state.utilityModule then
		local modules = ReplicatedStorage:FindFirstChild("Modules")
		state.utilityModule = safeRequire(modules and modules:FindFirstChild("Utility"))
	end

	if not state.clientItemModule then
		local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
		local modules = playerScripts and playerScripts:FindFirstChild("Modules")
		local clientClasses = modules and modules:FindFirstChild("ClientReplicatedClasses")
		local fighter = clientClasses and clientClasses:FindFirstChild("ClientFighter")
		state.clientItemModule = safeRequire(fighter and fighter:FindFirstChild("ClientItem"))
	end
end

local function getMyRoot()
	local char = LocalPlayer.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	return (hrp and hrp:IsA("BasePart")) and hrp or nil
end

local function findClosestEnemy()
	local myRoot = getMyRoot()
	if not myRoot then return nil end

	local myTeam = LocalPlayer:GetAttribute("TeamID")
	local closest, closestDist = nil, math.huge

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer then continue end
		if myTeam ~= nil and plr:GetAttribute("TeamID") == myTeam then continue end

		local char = plr.Character
		if not char then continue end

		local root = char:FindFirstChild("HumanoidRootPart")
		local head = char:FindFirstChild("Head")
		local hum = char:FindFirstChildWhichIsA("Humanoid")
		if not (root and head and hum and hum.Health > 0) then continue end

		local dist = (myRoot.Position - root.Position).Magnitude
		if dist <= MAX_DISTANCE and dist < closestDist then
			closestDist = dist
			closest = plr
		end
	end

	return closest
end

local function stopDesync()
	state.desyncActive = false
	state.currentTarget = nil

	if state.stopTask then
		pcall(task.cancel, state.stopTask)
		state.stopTask = nil
	end

	if state.desyncConn then
		state.desyncConn:Disconnect()
		state.desyncConn = nil
	end

	pcall(function()
		RunService:UnbindFromRenderStep(RESTORE_BIND_NAME)
	end)
end

local function startDesync(targetPlr)
	stopDesync()
	if not silentAimEnabled or not targetPlr then return end

	state.desyncActive = true
	state.currentTarget = targetPlr

	state.desyncConn = RunService.Heartbeat:Connect(function()
		if not silentAimEnabled or not state.desyncActive then
			stopDesync()
			return
		end

		local myRoot = getMyRoot()
		local tChar = targetPlr and targetPlr.Character
		local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
		if not (myRoot and tRoot) then
			stopDesync()
			return
		end

		local savedCF = myRoot.CFrame
		local savedVel = myRoot.AssemblyLinearVelocity
		local savedRotVel = myRoot.AssemblyAngularVelocity

		myRoot.CFrame = tRoot.CFrame * CFrame.new(0, DESYNC_OFFSET_Y, 0)

		pcall(function()
			RunService:BindToRenderStep(RESTORE_BIND_NAME, 101, function()
				if myRoot and myRoot.Parent then
					myRoot.CFrame = savedCF
					myRoot.AssemblyLinearVelocity = savedVel
					myRoot.AssemblyAngularVelocity = savedRotVel
				end
				pcall(function()
					RunService:UnbindFromRenderStep(RESTORE_BIND_NAME)
				end)
			end)
		end)
	end)
end

local function backupAndTuneGunInfo(info)
	if type(info) ~= "table" then return end
	if not state.savedGunInfo[info] then
		state.savedGunInfo[info] = {
			ShootRecoil = info.ShootRecoil,
			ShootSpread = info.ShootSpread,
			ProjectileSpeed = info.ProjectileSpeed,
			ShootCooldown = info.ShootCooldown,
			QuickShotCooldown = info.QuickShotCooldown,
		}
	end

	info.ShootRecoil = 0
	info.ShootSpread = 0
	info.ProjectileSpeed = 99999999
	info.ShootCooldown = 0
	info.QuickShotCooldown = 0
end

local function restoreGunInfo()
	for info, orig in pairs(state.savedGunInfo) do
		if type(info) == "table" and type(orig) == "table" then
			pcall(function()
				info.ShootRecoil = orig.ShootRecoil
				info.ShootSpread = orig.ShootSpread
				info.ProjectileSpeed = orig.ProjectileSpeed
				info.ShootCooldown = orig.ShootCooldown
				info.QuickShotCooldown = orig.QuickShotCooldown
			end)
		end
	end
	table.clear(state.savedGunInfo)
end

local function encodeCF(cf)
	local util = state.utilityModule
	if util and type(util.EncodeCFrame) == "function" then
		local ok, encoded = pcall(util.EncodeCFrame, util, cf)
		if ok then return encoded end
	end
	return cf
end

local function ensureHooks()
	if state.hooked then return true end
	getModules()

	local gunMod = state.gunModule
	if not gunMod or type(gunMod.StartShooting) ~= "function" then
		return false
	end

	local origStart = gunMod.StartShooting
	state.origStartShooting = origStart

	gunMod.StartShooting = function(self, ...)
		local results = { origStart(self, ...) }

		if not silentAimEnabled then
			return unpack(results)
		end

		if not self or not self.ClientFighter or not self.ClientFighter.IsLocalPlayer then
			return unpack(results)
		end

		local payload = results[3]
		if type(payload) ~= "table" then
			return unpack(results)
		end

		results[4] = true

		local targetPlr = state.target
		local tChar = targetPlr and targetPlr.Character
		local tHead = tChar and tChar:FindFirstChild("Head")
		if not (targetPlr and tHead) then
			return unpack(results)
		end

		if not state.desyncActive or state.currentTarget ~= targetPlr then
			startDesync(targetPlr)
			task.wait(DESYNC_WAIT_DELAY)
		end

		if state.stopTask then
			pcall(task.cancel, state.stopTask)
			state.stopTask = nil
		end

		local headPos = tHead.Position
		local headCF = tHead.CFrame
		local originPos = headPos - Vector3.new(0, 5, 0)
		local lookCF = CFrame.lookAt(originPos, headPos)
		local randOffset = Vector3.new(math.random(), math.random(), math.random())
		local relCF = headCF:ToObjectSpace(CFrame.new(headPos + randOffset))

		payload[utf8.char(0)] = encodeCF(CFrame.new(originPos, headPos) * CFrame.Angles(lookCF:ToOrientation()))
		payload[utf8.char(1)] = encodeCF(CFrame.new(headPos) * CFrame.Angles(lookCF:ToOrientation()))
		payload[utf8.char(2)] = tHead
		payload[utf8.char(3)] = encodeCF(relCF)

		state.stopTask = task.delay(DESYNC_STOP_DELAY, function()
			stopDesync()
		end)

		return unpack(results)
	end

	local clientItem = state.clientItemModule
	if clientItem and type(clientItem.Input) == "function" then
		local origInput = clientItem.Input
		state.origInput = origInput

		local hookedInput
		if type(hookfunction) == "function" then
			local ok, fn = pcall(hookfunction, origInput, function(...)
				local args = { ... }
				if silentAimEnabled and type(args[1]) == "table" and type(args[1].Info) == "table" then
					backupAndTuneGunInfo(args[1].Info)
				end
				return hookedInput(...)
			end)
			if ok and type(fn) == "function" then
				hookedInput = fn
			end
		end

		if not hookedInput then
			clientItem.Input = function(...)
				local args = { ... }
				if silentAimEnabled and type(args[1]) == "table" and type(args[1].Info) == "table" then
					backupAndTuneGunInfo(args[1].Info)
				end
				return origInput(...)
			end
		end
	end

	state.hooked = true
	return true
end

local function runSilentAim(sid)
	ensureHooks()

	if state.heartbeatConn then
		state.heartbeatConn:Disconnect()
		state.heartbeatConn = nil
	end

	state.heartbeatConn = RunService.Heartbeat:Connect(function()
		if not (silentAimEnabled and silentAimSid == sid) then
			return
		end
		state.target = findClosestEnemy()
	end)

	while silentAimEnabled and silentAimSid == sid do
		RunService.Heartbeat:Wait()
	end

	if state.heartbeatConn then
		state.heartbeatConn:Disconnect()
		state.heartbeatConn = nil
	end
	state.target = nil
	stopDesync()
	restoreGunInfo()
end

-- ==================== UI ====================
UI:Toggle("SilentAim", "Silent Aim", function(v)
	silentAimEnabled = v == true
	silentAimSid += 1

	if silentAimEnabled then
		task.spawn(runSilentAim, silentAimSid)
	else
		state.target = nil
		stopDesync()
		restoreGunInfo()
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
