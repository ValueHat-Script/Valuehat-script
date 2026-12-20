local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[GIFTSPLOSION] Steal an egg")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- ==================== 設定 ====================
local speed = 40                    -- 前進速度（studs/秒），可由 Speed 滑桿修改
local MAX_WALL_DIST = 80            -- 往左右偵測牆壁的最遠距離
local RAY_HEIGHTS = { -1, 1.5 }     -- 偵測高度（相對於 HumanoidRootPart），取最近的那一個
local CENTER_RATE = 8               -- 置中修正的反應速度，越大越快回到中間
local LATERAL_SPEED = 30            -- 置中時左右移動的最大速度（studs/秒）
local CENTER_DEADZONE = 0.15        -- 偏離中線小於這個距離就不修正，避免左右抖動
local FRONT_MARGIN = 2              -- 離前方牆壁保留的距離
local STOP_AT_FRONT_WALL = true     -- 前方有牆就停，避免穿牆
local FOLLOW_CORRIDOR = true        -- 依兩側牆面方向自動轉向，彎道也能跟著走
local TURN_RATE = 4                 -- 轉向跟隨的速度
local MAX_DT = 0.05                 -- 單幀最大時間，避免卡頓時一幀走太遠
local FILTER_REFRESH = 1            -- 重新整理射線排除清單的間隔（秒）

-- ==================== 坡道／地形抬升設定 ====================
local SLOPE_RAY_UP = 6              -- 往下打射線的起點高度（相對於 HumanoidRootPart）
local SLOPE_RAY_DIST = 18           -- 往下偵測地形的最大距離
local SLOPE_CLEARANCE = 0.35        -- 腳底與地形的緩衝，減少擦坡卡住
local SLOPE_LIFT_RATE = 0           -- 0 = 瞬間抬升（防陡坡卡住）；>0 為平滑跟隨速度
local MAX_SLOPE_LIFT = 28           -- 單次允許往上抬升的最大高度差
local SLOPE_LOOKAHEAD_TIME = 0.18   -- 往前預判坡道的時間（秒）
local WALL_SLOPE_NORMAL_Y = 0.65    -- 法線 Y 大於此值視為可走的斜坡/地面，不當成牆

-- ==================== 狀態 ====================
local raceEnabled = false
local conn = nil
local forward = Vector3.new(0, 0, -1)
local halfWidth = nil               -- 兩牆之間的半寬，只偵測到一面牆時用來維持距離
local lastMode = nil
local savedAutoRotate = true
local filterT = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true  -- 忽略不可碰撞的零件（觸發區、特效）

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
groundParams.RespectCanCollide = true

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hum, root
end

-- 射線排除所有玩家的角色，避免把其他玩家當成牆
local function refreshFilter(char)
	local list = {}
	if char then
		list[#list + 1] = char
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			list[#list + 1] = p.Character
		end
	end
	rayParams.FilterDescendantsInstances = list
	groundParams.FilterDescendantsInstances = list
end

-- 在多個高度打射線，回傳最近的「牆」（排除斜坡/地板）
local function castWall(basePos, dir, dist)
	local best = nil
	for _, h in ipairs(RAY_HEIGHTS) do
		local res = Workspace:Raycast(basePos + Vector3.new(0, h, 0), dir * dist, rayParams)
		if res and res.Normal.Y < WALL_SLOPE_NORMAL_Y and math.abs(res.Normal.Y) < 0.65 then
			if not best or res.Distance < best.Distance then
				best = res
			end
		end
	end
	return best
end

-- 牆面的行進方向（法線轉 90 度），並對齊目前的前進方向
local function wallTangent(normal)
	local n = Vector3.new(normal.X, 0, normal.Z).Unit
	local t = Vector3.new(-n.Z, 0, n.X)
	if t:Dot(forward) < 0 then
		t = -t
	end
	return t
end

local function rayGroundY(originPos)
	local hit = Workspace:Raycast(originPos + Vector3.new(0, SLOPE_RAY_UP, 0), Vector3.new(0, -SLOPE_RAY_DIST, 0), groundParams)
	if not hit then
		return nil
	end
	return hit.Position.Y
end

-- 只在地形往上高於目前腳底時把角色往上抬，不往下壓、不卡地板
local function applySlopeLift(pos, moveDir, moveDist, hum, root, dt)
	local hipOffset = hum.HipHeight + (root.Size.Y * 0.5)
	local currentFootY = pos.Y - hipOffset

	local curGroundY = rayGroundY(pos)
	local lookDist = math.max(moveDist, speed * SLOPE_LOOKAHEAD_TIME)
	local aheadPos = pos + moveDir * lookDist
	local aheadGroundY = rayGroundY(aheadPos)

	local groundY = curGroundY
	if aheadGroundY and (not groundY or aheadGroundY > groundY) then
		groundY = aheadGroundY
	end

	if not groundY then
		return pos.Y, false
	end

	local targetFootY = groundY + SLOPE_CLEARANCE
	local liftNeeded = targetFootY - currentFootY

	if liftNeeded <= 0 or liftNeeded > MAX_SLOPE_LIFT then
		return pos.Y, false
	end

	local targetY = pos.Y + liftNeeded
	if SLOPE_LIFT_RATE <= 0 then
		return targetY, true
	end

	local alpha = math.min(1, SLOPE_LIFT_RATE * dt)
	return pos.Y + (targetY - pos.Y) * alpha, true
end

-- ==================== 每幀移動 ====================
local function step(dt)
	local char, hum, root = getCharacterParts()
	if not root then
		return
	end
	dt = math.min(dt, MAX_DT)

	if hum.Sit then
		hum.Sit = false
	end

	local now = os.clock()
	if now - filterT > FILTER_REFRESH then
		filterT = now
		refreshFilter(char)
	end

	local pos = root.Position
	local right = forward:Cross(Vector3.yAxis)

	local leftHit = castWall(pos, -right, MAX_WALL_DIST)
	local rightHit = castWall(pos, right, MAX_WALL_DIST)

	-- lateral > 0 代表要往右移
	local lateral = 0
	local mode = "none"

	if leftHit and rightHit then
		mode = "both"
		local l, r = leftHit.Distance, rightHit.Distance
		halfWidth = (l + r) / 2
		lateral = (r - l) / 2                         -- 右牆比較遠就往右，反之往左

		-- 依兩側牆面方向調整前進方向（兩面牆方向一致才採用）
		if FOLLOW_CORRIDOR then
			local tl = wallTangent(leftHit.Normal)
			local tr = wallTangent(rightHit.Normal)
			if tl:Dot(tr) > 0.9 then
				local dir = tl + tr
				if dir.Magnitude > 0.01 then
					dir = dir.Unit
					if dir:Dot(forward) > 0.5 then
						forward = forward:Lerp(dir, math.min(1, TURN_RATE * dt)).Unit
					end
				end
			end
		end
	elseif halfWidth and leftHit then
		mode = "left"
		lateral = halfWidth - leftHit.Distance        -- 只看到左牆：維持跟左牆原本的距離
	elseif halfWidth and rightHit then
		mode = "right"
		lateral = rightHit.Distance - halfWidth       -- 只看到右牆：維持跟右牆原本的距離
	end

	if mode ~= lastMode then
		lastMode = mode
		print("[Auto Race] 牆壁偵測:", mode == "both" and "兩側都有" or mode == "none" and "沒有偵測到牆" or ("只有" .. (mode == "left" and "左側" or "右側")))
	end

	if math.abs(lateral) < CENTER_DEADZONE then
		lateral = 0
	end
	local maxLat = LATERAL_SPEED * dt
	local latStep = math.clamp(lateral * math.min(1, CENTER_RATE * dt), -maxLat, maxLat)

	-- 前進距離；前方有牆就停在牆前
	local fwdStep = speed * dt
	if STOP_AT_FRONT_WALL then
		local front = castWall(pos, forward, fwdStep + FRONT_MARGIN)
		if front then
			fwdStep = math.max(0, front.Distance - FRONT_MARGIN)
		end
	end

	local deltaVec = forward * fwdStep + right * latStep
	local moveDist = deltaVec.Magnitude
	local moveDir = moveDist > 1e-4 and (deltaVec / moveDist) or forward

	-- 先做上坡預判抬升，再套用水平位移，降低先撞坡再卡住的機率
	local preLiftY, lifted = applySlopeLift(pos, moveDir, moveDist, hum, root, dt)
	local newPos = Vector3.new(pos.X, preLiftY, pos.Z) + deltaVec

	root.CFrame = CFrame.lookAt(newPos, newPos + forward)

	local v = root.AssemblyLinearVelocity
	local vy = lifted and math.max(0, v.Y) or v.Y
	root.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
	root.AssemblyAngularVelocity = Vector3.zero
end

local function startRace()
	if conn then
		conn:Disconnect()
		conn = nil
	end

	local char, hum, root = getCharacterParts()
	if not root then
		return
	end

	-- 以目前面對的方向當作賽道前進方向
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	forward = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)

	halfWidth = nil
	lastMode = nil
	refreshFilter(char)
	filterT = os.clock()

	savedAutoRotate = hum.AutoRotate
	hum.AutoRotate = false

	conn = RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Auto Race] 錯誤:", err)
		end
	end)
end

local function stopRace()
	if conn then
		conn:Disconnect()
		conn = nil
	end

	local _, hum, root = getCharacterParts()
	if hum then
		hum.AutoRotate = savedAutoRotate ~= false
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- 重生後，如果 Auto Race 還開著，重新鎖定方向並繼續
LocalPlayer.CharacterAdded:Connect(function()
	if raceEnabled then
		task.wait(0.5)
		if raceEnabled then
			startRace()
		end
	end
end)

-- ==================== UI ====================
UI:Toggle("AutoRaceToggle", "Auto Race", function(enabled)
	raceEnabled = enabled
	if enabled then
		startRace()
	else
		stopRace()
	end
end)

UI:Slider("SpeedSlider", "Speed", 10, 300, speed, function(value)
	speed = tonumber(value) or speed
end)

UI:Status("Status", "YT & TikTok: ValueHat")
