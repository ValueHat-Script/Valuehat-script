local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Steal a divine eggs")

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ==================== 設定 ====================
local AREA_COUNT = 22
local PROMPT_RADIUS = 5             -- 觸發角色周圍幾 studs 內的 Prompt
local TP_HEIGHT_OFFSET = 3          -- 飛到 Creature Model / SafeZone 上方的高度偏移
local TWEEN_SPEED = 90              -- studs / 秒（可用 UI 滑桿調整 50~150）
local CRUISE_HEIGHT_OFFSET = 32     -- 遠距離分段抬高量，避免穿地
local MIN_FAR_DIST = 45             -- 超過此距離才走「抬升 -> 橫移 -> 降落」
local ARRIVE_DIST = 3.5             -- 視為抵達的距離門檻
local SETTLE_WAIT = 0.2             -- 抵達後先等一下，讓伺服器收到新位置
local PROMPT_WAIT = 0.8             -- 最多等幾秒讓 Prompt 出現，出現了就立刻觸發
local FIRE_PASSES = 3               -- 最多重複觸發幾輪
local FIRE_INTERVAL = 0.12          -- 每輪之間的間隔
local AFTER_FIRE_WAIT = 0.2         -- 觸發完等一下再飛回
local VISIT_COOLDOWN = 3            -- 處理過的 Model 幾秒內不再選
local LOOP_DELAY = 0.25
local RETRY_WAIT = 1.0              -- 區域內沒有 Model 時的重試間隔
local FALLBACK_SCAN_INTERVAL = 3    -- 附近找不到 Prompt 時，才每幾秒掃一次整個 Creatures 資料夾
local EQUIP_BEST_INTERVAL = 15      -- Equip Best 開啟時的補呼叫間隔（秒）
local UPGRADE_ALL_INTERVAL = 10     -- Upgrade All 開啟時的補呼叫間隔（秒）

-- 判斷 Model 在哪個 Region（只做區域歸屬判斷，不作為移動目標）
local REGION_MARGIN_XZ = 8          -- Region 水平邊界外擴
local REGION_MARGIN_Y = 80          -- Region 垂直邊界外擴（Region 可能是很薄的平面）
local NEAREST_LIMIT = 200           -- 不在任何 Region 內時，距離最近 Region 中心不超過這個值才算
local BOUNDS_TTL = 5                -- Region 範圍的快取秒數

local selectedArea = 1
local autoStealEnabled, autoStealSid = false, 0
local equipBestEnabled, equipBestSid = false, 0
local upgradeAllEnabled, upgradeAllSid = false, 0
local activeTween = nil
local visited = setmetatable({}, { __mode = "k" })

local function alive(sid)
	return autoStealEnabled and autoStealSid == sid
end

local function isGuardianModel(model)
	if not model then
		return false
	end
	return string.find(string.lower(model.Name), "guardian", 1, true) ~= nil
end

-- ==================== 遠端呼叫 ====================
local function getActionRemote()
	local net = ReplicatedStorage:FindFirstChild("WildboundNet")
	local action = net and net:FindFirstChild("Action")
	if action and action:IsA("RemoteFunction") then
		return action
	end
	return nil
end

local function invokeEquipBest()
	local action = getActionRemote()
	if action then
		pcall(function()
			action:InvokeServer("EquipBest", nil)
		end)
	end
end

local function runEquipBest(sid)
	while equipBestEnabled and equipBestSid == sid do
		invokeEquipBest()
		local untilT = os.clock() + EQUIP_BEST_INTERVAL
		repeat
			task.wait(0.2)
		until (not (equipBestEnabled and equipBestSid == sid)) or os.clock() >= untilT
	end
end

local function invokeUpgradeAll()
	local action = getActionRemote()
	if not action then
		return
	end
	local targets = { "SpeedStation", "Pen" }
	for _, name in ipairs(targets) do
		pcall(function()
			action:InvokeServer("Upgrade", name)
		end)
	end
end

local function runUpgradeAll(sid)
	while upgradeAllEnabled and upgradeAllSid == sid do
		invokeUpgradeAll()
		local untilT = os.clock() + UPGRADE_ALL_INTERVAL
		repeat
			task.wait(0.2)
		until (not (upgradeAllEnabled and upgradeAllSid == sid)) or os.clock() >= untilT
	end
end

-- ==================== 角色 ====================
local function getCharRig()
	local char = LocalPlayer.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function waitWithSid(sec, sid)
	if sec <= 0 then
		return
	end
	local untilT = os.clock() + sec
	repeat
		task.wait(0.05)
	until (not alive(sid)) or os.clock() >= untilT
end

-- ==================== 位置（只信已載入的零件） ====================
local function getLoadedPosition(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj.Position
	end
	if obj:IsA("Model") then
		local ok, cf = pcall(obj.GetBoundingBox, obj)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
	end
	local part = obj:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

local function getLoadedCFrame(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj.CFrame
	end
	if obj:IsA("Attachment") then
		return obj.WorldCFrame
	end
	if obj:IsA("Model") then
		local ok, cf = pcall(obj.GetBoundingBox, obj)
		if ok and typeof(cf) == "CFrame" then
			return cf
		end
		local pivotOk, pivot = pcall(obj.GetPivot, obj)
		if pivotOk and typeof(pivot) == "CFrame" then
			return pivot
		end
	end
	local part = obj:FindFirstChildWhichIsA("BasePart", true)
	return part and part.CFrame or nil
end

local function getSafeZoneCF()
	local world = Workspace:FindFirstChild("WildboundWorld")
	local home = world and world:FindFirstChild("Home")
	local safeZone = home and home:FindFirstChild("SafeZone")
	if not safeZone then
		return nil
	end
	local cf = getLoadedCFrame(safeZone)
	if not cf then
		return nil
	end
	return cf * CFrame.new(0, TP_HEIGHT_OFFSET, 0)
end

local function getPromptPosition(prompt)
	local parent = prompt.Parent
	if not parent then
		return nil
	end
	if parent:IsA("BasePart") then
		return parent.Position
	end
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return getLoadedPosition(parent)
end

-- ==================== Region（僅用於位置判斷） ====================
local function getRegionsFolder()
	local world = Workspace:FindFirstChild("WildboundWorld")
	return world and world:FindFirstChild("Regions") or nil
end

local function findRegion(n)
	local folder = getRegionsFolder()
	if not folder then
		return nil
	end

	for _, child in ipairs(folder:GetChildren()) do
		local num = tonumber(string.match(child.Name, "%d+"))
		if num == n then
			return child
		end
	end

	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		local na = tonumber(string.match(a.Name, "%d+"))
		local nb = tonumber(string.match(b.Name, "%d+"))
		if na and nb then
			return na < nb
		end
		return a.Name < b.Name
	end)
	return list[n]
end

local function computeBounds(obj)
	if obj:IsA("BasePart") then
		return obj.CFrame, obj.Size
	end
	if obj:IsA("Model") then
		local ok, cf, size = pcall(obj.GetBoundingBox, obj)
		if ok then
			return cf, size
		end
	end

	local minV, maxV
	for _, p in ipairs(obj:GetDescendants()) do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local half = Vector3.new(
				math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
				math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
				math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
			) / 2
			local lo, hi = cf.Position - half, cf.Position + half
			minV = minV and Vector3.new(math.min(minV.X, lo.X), math.min(minV.Y, lo.Y), math.min(minV.Z, lo.Z)) or lo
			maxV = maxV and Vector3.new(math.max(maxV.X, hi.X), math.max(maxV.Y, hi.Y), math.max(maxV.Z, hi.Z)) or hi
		end
	end
	if not minV then
		return nil
	end
	return CFrame.new((minV + maxV) / 2), maxV - minV
end

local boundsCache = {}

local function getRegionBounds(n)
	local c = boundsCache[n]
	local now = os.clock()
	if c and c.obj.Parent and now - c.t < BOUNDS_TTL then
		return c.cf, c.size
	end

	local obj = findRegion(n)
	if not obj then
		boundsCache[n] = nil
		return nil
	end

	local cf, size = computeBounds(obj)
	if not cf then
		return nil
	end
	boundsCache[n] = { obj = obj, cf = cf, size = size, t = now }
	return cf, size
end

local function isInsideBounds(pos, cf, size)
	local rel = cf:PointToObjectSpace(pos)
	return math.abs(rel.X) <= size.X / 2 + REGION_MARGIN_XZ
		and math.abs(rel.Y) <= size.Y / 2 + REGION_MARGIN_Y
		and math.abs(rel.Z) <= size.Z / 2 + REGION_MARGIN_XZ
end

local function detectRegion(pos)
	local bestIn, bestInDist = nil, math.huge
	local bestNear, bestNearDist = nil, math.huge

	for n = 1, AREA_COUNT do
		local cf, size = getRegionBounds(n)
		if cf then
			local flat = Vector3.new(pos.X - cf.Position.X, 0, pos.Z - cf.Position.Z).Magnitude
			if isInsideBounds(pos, cf, size) then
				if flat < bestInDist then
					bestIn, bestInDist = n, flat
				end
			end
			if flat < bestNearDist then
				bestNear, bestNearDist = n, flat
			end
		end
	end

	if bestIn then
		return bestIn
	end
	if bestNear and bestNearDist <= NEAREST_LIMIT then
		return bestNear
	end
	return nil
end

-- ==================== Creatures（實際移動目標） ====================
local function getCreaturesFolder()
	return Workspace:FindFirstChild("WildboundClientCreatures")
end

local function getCreaturesInArea(area)
	local folder = getCreaturesFolder()
	if not folder then
		return {}
	end

	local hrp = getCharRig()
	local from = hrp and hrp.Position or Vector3.zero
	local list, now = {}, os.clock()

	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") and not isGuardianModel(m) then
			local t = visited[m]
			if not (t and now - t < VISIT_COOLDOWN) then
				local pos = getLoadedPosition(m)
				if pos and detectRegion(pos) == area then
					list[#list + 1] = { model = m, pos = pos, dist = (pos - from).Magnitude }
				end
			end
		end
	end

	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	return list
end

-- ==================== Tween Move 與固定位置 ====================
local function setTweenPhysicsLock(char, hrp, hum, locked)
	if not (char and hrp and hum) then
		return
	end

	if locked then
		hum.PlatformStand = true
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Physics)
		end)

		local bv = hrp:FindFirstChild("_AutoStealVel")
		if not bv then
			bv = Instance.new("BodyVelocity")
			bv.Name = "_AutoStealVel"
			bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
			bv.Velocity = Vector3.zero
			bv.Parent = hrp
		end

		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				if part:GetAttribute("_OrigCanCollide") == nil then
					part:SetAttribute("_OrigCanCollide", part.CanCollide)
				end
				part.CanCollide = false
			end
		end

		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	else
		local bv = hrp:FindFirstChild("_AutoStealVel")
		if bv then
			bv:Destroy()
		end

		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				local orig = part:GetAttribute("_OrigCanCollide")
				if orig ~= nil then
					part.CanCollide = orig
					part:SetAttribute("_OrigCanCollide", nil)
				end
			end
		end

		hum.PlatformStand = false
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
end

local function cancelActiveTween()
	if activeTween then
		pcall(function()
			activeTween:Cancel()
		end)
		activeTween = nil
	end

	local char = LocalPlayer.Character
	local hrp, hum = getCharRig()
	if char and hrp and hum then
		setTweenPhysicsLock(char, hrp, hum, false)
	elseif char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				local orig = part:GetAttribute("_OrigCanCollide")
				if orig ~= nil then
					part.CanCollide = orig
					part:SetAttribute("_OrigCanCollide", nil)
				end
			end
		end
		local fallbackHRP = char:FindFirstChild("HumanoidRootPart")
		local bv = fallbackHRP and fallbackHRP:FindFirstChild("_AutoStealVel")
		if bv then
			bv:Destroy()
		end
		local fallbackHum = char:FindFirstChildOfClass("Humanoid")
		if fallbackHum then
			fallbackHum.PlatformStand = false
		end
	end
end

local function tweenStepToCF(goalCF, sid, speedOverride)
	local char = LocalPlayer.Character
	local hrp, hum = getCharRig()
	if not (char and hrp and hum) then
		return false
	end

	if hum.Sit then
		hum.Sit = false
	end

	local dist = (goalCF.Position - hrp.Position).Magnitude
	if dist <= ARRIVE_DIST then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.CFrame = goalCF
		return true
	end

	setTweenPhysicsLock(char, hrp, hum, true)

	local speed = math.clamp(tonumber(speedOverride or TWEEN_SPEED) or 90, 50, 150)
	local duration = math.max(dist / speed, 0.05)
	local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), { CFrame = goalCF })
	activeTween = tween

	local completed = false
	local conn = tween.Completed:Connect(function()
		completed = true
	end)

	pcall(function()
		tween:Play()
	end)

	while alive(sid) and not completed do
		local curHRP, curHum = getCharRig()
		if not (curHRP and curHum) or curHRP ~= hrp then
			break
		end
		if curHum.Sit then
			curHum.Sit = false
		end
		curHum.PlatformStand = true
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		task.wait(0.05)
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

	local endHRP = getCharRig()
	local arrived = endHRP and ((endHRP.Position - goalCF.Position).Magnitude <= ARRIVE_DIST + 4.0)
	if arrived and endHRP then
		endHRP.AssemblyLinearVelocity = Vector3.zero
		endHRP.AssemblyAngularVelocity = Vector3.zero
		endHRP.CFrame = goalCF
	end

	return arrived == true
end

local function tweenToCF(goalCF, sid)
	cancelActiveTween()

	local hrp, hum = getCharRig()
	if not (hrp and hum) then
		return false
	end

	local dist = (goalCF.Position - hrp.Position).Magnitude
	local ok = true

	if dist > MIN_FAR_DIST then
		local rot = hrp.CFrame.Rotation
		local cruiseY = math.max(hrp.Position.Y, goalCF.Position.Y) + CRUISE_HEIGHT_OFFSET

		ok = tweenStepToCF(CFrame.new(hrp.Position.X, cruiseY, hrp.Position.Z) * rot, sid, math.min(TWEEN_SPEED * 1.25, 150))
		if not ok or not alive(sid) then
			cancelActiveTween()
			return false
		end

		ok = tweenStepToCF(CFrame.new(goalCF.Position.X, cruiseY, goalCF.Position.Z) * rot, sid, TWEEN_SPEED)
		if not ok or not alive(sid) then
			cancelActiveTween()
			return false
		end

		ok = tweenStepToCF(goalCF, sid, math.min(TWEEN_SPEED * 1.1, 150))
	else
		ok = tweenStepToCF(goalCF, sid, TWEEN_SPEED)
	end

	cancelActiveTween()
	return ok
end

local function holdAt(cf)
	local conn = RunService.Heartbeat:Connect(function()
		local hrp = getCharRig()
		if hrp then
			hrp.CFrame = cf
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end)
	return function()
		conn:Disconnect()
	end
end

-- ==================== Prompt（周圍 5 studs） ====================
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude

local lastFallbackScan = 0

local function addIfNear(inst, center, seen, list)
	if inst:IsA("ProximityPrompt") and inst.Enabled and not seen[inst] then
		local p = getPromptPosition(inst)
		if p and (p - center).Magnitude <= PROMPT_RADIUS then
			seen[inst] = true
			list[#list + 1] = inst
		end
	end
end

local function gatherPrompts(center, model)
	local seen, list = {}, {}

	if model and model.Parent then
		for _, d in ipairs(model:GetDescendants()) do
			addIfNear(d, center, seen, list)
		end
	end

	overlapParams.FilterDescendantsInstances = { LocalPlayer.Character }
	local parts = Workspace:GetPartBoundsInRadius(center, PROMPT_RADIUS, overlapParams)
	for _, part in ipairs(parts) do
		for _, c in ipairs(part:GetChildren()) do
			if c:IsA("ProximityPrompt") then
				addIfNear(c, center, seen, list)
			elseif c:IsA("Attachment") then
				for _, cc in ipairs(c:GetChildren()) do
					addIfNear(cc, center, seen, list)
				end
			end
		end
	end

	if #list == 0 and os.clock() - lastFallbackScan >= FALLBACK_SCAN_INTERVAL then
		lastFallbackScan = os.clock()
		local folder = getCreaturesFolder()
		if folder then
			for _, d in ipairs(folder:GetDescendants()) do
				addIfNear(d, center, seen, list)
			end
		end
	end

	return list
end

local function firePrompt(prompt)
	pcall(function()
		prompt.HoldDuration = 0
	end)

	local ok = false
	if type(fireproximityprompt) == "function" then
		ok = pcall(fireproximityprompt, prompt)
	end
	if not ok then
		task.spawn(function()
			pcall(function()
				prompt:InputHoldBegin()
				task.wait(0.05)
				prompt:InputHoldEnd()
			end)
		end)
	end
end

-- ==================== Auto Steal ====================
local function stealOne(item, sid)
	local model = item.model
	if not model or not model.Parent or isGuardianModel(model) then
		return
	end

	local pos = getLoadedPosition(model) or item.pos
	if not pos then
		return
	end
	visited[model] = os.clock()

	local hrp = getCharRig()
	if not hrp then
		return
	end

	local destCF = CFrame.new(pos + Vector3.new(0, TP_HEIGHT_OFFSET, 0)) * hrp.CFrame.Rotation
	if not tweenToCF(destCF, sid) then
		return
	end

	local stopHold = holdAt(destCF)

	local ok, err = pcall(function()
		waitWithSid(SETTLE_WAIT, sid)

		local prompts = {}
		local t0 = os.clock()
		while alive(sid) do
			prompts = gatherPrompts(destCF.Position, model)
			if #prompts > 0 or os.clock() - t0 >= PROMPT_WAIT then
				break
			end
			task.wait(0.05)
		end

		for pass = 1, FIRE_PASSES do
			if not alive(sid) or #prompts == 0 then
				break
			end
			local fired = 0
			for _, p in ipairs(prompts) do
				if p.Parent and p.Enabled then
					firePrompt(p)
					fired += 1
				end
			end
			if fired == 0 then
				break
			end
			waitWithSid(FIRE_INTERVAL, sid)
			if pass < FIRE_PASSES then
				prompts = gatherPrompts(destCF.Position, model)
			end
		end

		waitWithSid(AFTER_FIRE_WAIT, sid)
	end)

	stopHold()
	if not ok then
		warn("[Auto Steal] 錯誤:", err)
	end

	local safeZoneCF = getSafeZoneCF()
	if safeZoneCF and alive(sid) then
		tweenToCF(safeZoneCF, sid)
	end
end

local warnedNoRegion = false

local function runAutoSteal(sid)
	while alive(sid) do
		if not getRegionBounds(selectedArea) then
			if not warnedNoRegion then
				warnedNoRegion = true
				warn(string.format("[Auto Steal] 找不到 workspace.WildboundWorld.Regions 的第 %d 個 Region", selectedArea))
			end
			waitWithSid(RETRY_WAIT, sid)
		else
			warnedNoRegion = false
			local list = getCreaturesInArea(selectedArea)
			if #list == 0 then
				waitWithSid(RETRY_WAIT, sid)
			else
				local ok, err = pcall(stealOne, list[1], sid)
				if not ok then
					warn("[Auto Steal] 錯誤:", err)
				end
				waitWithSid(LOOP_DELAY, sid)
			end
		end
	end
	cancelActiveTween()
end

-- ==================== UI ====================
local AREA_OPTIONS = {}
for i = 1, AREA_COUNT do
	AREA_OPTIONS[i] = "Area " .. i
end

local hasDropdown = pcall(function()
	UI:Dropdown("SelectArea", "Select Area", AREA_OPTIONS, function(selected)
		local id = tonumber(string.match(tostring(selected), "%d+"))
		if id and id >= 1 and id <= AREA_COUNT then
			selectedArea = id
			print("[Auto Steal] 選擇區域:", id)
		end
	end)
end)

if not hasDropdown then
	UI:Slider("SelectArea", "Select Area", 1, AREA_COUNT, selectedArea, function(value)
		selectedArea = math.clamp(math.floor(tonumber(value) or 1), 1, AREA_COUNT)
	end)
end

UI:Slider("Speed", "Speed", 50, 150, TWEEN_SPEED, function(value)
	TWEEN_SPEED = math.clamp(tonumber(value) or 90, 50, 150)
end)

UI:Toggle("AutoStealToggle", "Auto Steal", function(enabled)
	autoStealEnabled = enabled == true
	autoStealSid += 1
	cancelActiveTween()
	if autoStealEnabled then
		task.spawn(runAutoSteal, autoStealSid)
	end
end)

UI:Toggle("EquipBestToggle", "Equip Best", function(enabled)
	equipBestEnabled = enabled == true
	equipBestSid += 1
	if equipBestEnabled then
		task.spawn(runEquipBest, equipBestSid)
	end
end)

UI:Toggle("UpgradeAllToggle", "Upgrade All", function(enabled)
	upgradeAllEnabled = enabled == true
	upgradeAllSid += 1
	if upgradeAllEnabled then
		task.spawn(runUpgradeAll, upgradeAllSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
