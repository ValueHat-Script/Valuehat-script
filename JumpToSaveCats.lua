-- Gui
local src = game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua")
local ValueHatUI = loadstring(src)()
assert(ValueHatUI and ValueHatUI.Init, "[ValueHatUI] 載入失敗，請檢查 ValueHatGui7.lua")

local UI = ValueHatUI.Init("Jump to save cats")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer

local ZONES = {}
for i = 1, 15 do
	table.insert(ZONES, string.format("Z%02d", i))
end

-- ==================== 設定 ====================
local CAT_RADIUS = 30             -- 偵測角色周圍幾 studs 內的貓
local THROW_COOLDOWN = 0.65       -- 每次執行 remote 後的間隔
local MAX_WAIT_PER_CAT = 25       -- 同一隻貓最多嘗試幾秒，超過就暫時略過
local BLACKLIST_TIME = 30         -- 被略過的貓幾秒內不再處理
local MAX_STOP_TIME = 40          -- 每個物件最多停留幾秒
local EMPTY_CONFIRM = 0.6         -- 周圍連續這麼久沒有貓，才換下一個物件
local SETTLE_WAIT = 0.3           -- 傳送後先等一下，讓貓和地形載入
local ANCHOR_HEIGHT = 4           -- 傳送時高於物件的距離
local DEDUPE_DIST = 6             -- 這個距離內重疊的物件只算一個
local PASS_DELAY = 1              -- 全部物件跑完一輪後的等待秒數

local EQUIP_BEST_COOLDOWN = 2.5   -- Equip Best 迴圈間隔
local UPGRADE_ALL_COOLDOWN = 1.5  -- Upgrade All 迴圈間隔
local TRAIN_BONUS_COOLDOWN = 0.25 -- Train Bonus 點擊間隔

local selectedZone = ZONES[1]
local autoCat = false
local catSessionId = 0
local spawnCFrame = nil

local equipBestEnabled = false
local equipBestSessionId = 0

local upgradeAllEnabled = false
local upgradeAllSessionId = 0

local trainBonusEnabled = false
local trainBonusSessionId = 0

local anchorCache = {}            -- [zone] = { Vector3, ... }，載入過的物件位置
local firstTry = setmetatable({}, { __mode = "k" })
local blacklist = setmetatable({}, { __mode = "k" })
local warned = {}

local function alive(sid)
	return autoCat and catSessionId == sid
end

local function equipBestAlive(sid)
	return equipBestEnabled and equipBestSessionId == sid
end

local function upgradeAllAlive(sid)
	return upgradeAllEnabled and upgradeAllSessionId == sid
end

local function trainBonusAlive(sid)
	return trainBonusEnabled and trainBonusSessionId == sid
end

-- ==================== 工具 ====================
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

local function getInstancePos(inst)
	if not inst or not inst.Parent then
		return nil
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		if ok and cf then
			return cf.Position
		end
		local part = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position or nil
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function waitCond(sec, pred)
	local untilT = os.clock() + sec
	repeat
		task.wait(0.05)
	until (not pred()) or os.clock() >= untilT
end

local function waitSid(sec, sid)
	waitCond(sec, function()
		return alive(sid)
	end)
end

local function isModelGone(model)
	if not model or not model.Parent then
		return true
	end
	local ok, inWorkspace = pcall(function()
		return model:IsDescendantOf(workspace)
	end)
	return not ok or not inWorkspace
end

local function captureSpawnCFrame()
	local hrp = getCharRig()
	if hrp then
		spawnCFrame = hrp.CFrame
	end
end

local function returnToSpawn()
	local hrp = getCharRig()
	if hrp and spawnCFrame then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = spawnCFrame
	end
end

-- ==================== Remotes ====================
local REMOTE_BASE = { "Packages", "_Index", "leifstout_networker@0.3.1", "networker", "_remotes" }

local remoteCache = {}

local function getServiceRemote(serviceName)
	local cached = remoteCache[serviceName]
	if cached and cached.Parent then
		return cached
	end

	local cur = ReplicatedStorage
	for _, name in ipairs(REMOTE_BASE) do
		cur = cur and cur:FindFirstChild(name)
	end
	local svc = cur and cur:FindFirstChild(serviceName)
	local remote = svc and svc:FindFirstChild("RemoteFunction")
	if remote and remote:IsA("RemoteFunction") then
		remoteCache[serviceName] = remote
		return remote
	end
	return nil
end

local function getCatRemote()
	return getServiceRemote("CatTameService")
end

local function invokeService(serviceName, methodName, ...)
	local remote = getServiceRemote(serviceName)
	if not remote then
		return false, nil
	end
	local args = { ... }
	local ok, res = pcall(function()
		return remote:InvokeServer(methodName, table.unpack(args))
	end)
	return ok, res
end

local function throwAt(remote, model)
	pcall(function()
		remote:InvokeServer("requestThrow", model)
	end)
end

-- ==================== Train Bonus UI 觸發 ====================
local function getTapBubble()
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local trampolineGui = playerGui:FindFirstChild("TrampolineGui")
	if not trampolineGui then
		return nil
	end
	local tapBubble = trampolineGui:FindFirstChild("TapBubble")
	if not tapBubble then
		return nil
	end
	if tapBubble:IsA("GuiButton") then
		return tapBubble
	end
	return tapBubble:FindFirstChildWhichIsA("GuiButton", true) or tapBubble
end

local function triggerTapBubble(target)
	if not target or not target.Parent then
		return false
	end

	if target:IsA("GuiButton") and target.Visible then
		if type(firesignal) == "function" then
			local fired = false
			for _, sigName in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
				local sig = target[sigName]
				if sig then
					local ok = pcall(function()
						firesignal(sig)
					end)
					if ok then
						fired = true
					end
				end
			end
			if fired then
				return true
			end
		end

		if VirtualInputManager then
			local pos = target.AbsolutePosition
			local size = target.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				local x = pos.X + size.X * 0.5
				local y = pos.Y + size.Y * 0.5
				local ok = pcall(function()
					VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
					VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
				end)
				if ok then
					return true
				end
			end
		end
	end

	return false
end

-- ==================== 這個 Zone 的所有相關物件 ====================
local function refreshAnchors(zone)
	local list = anchorCache[zone]
	if not list then
		list = {}
		anchorCache[zone] = list
	end

	local tree = workspace:FindFirstChild("Kitty_Tree")
	if not tree then
		return list
	end

	for _, obj in ipairs(tree:GetDescendants()) do
		if obj.Name:match("^(Z%d%d)") == zone then
			local pos = getInstancePos(obj)
			if pos then
				local duplicate = false
				for _, p in ipairs(list) do
					if (p - pos).Magnitude <= DEDUPE_DIST then
						duplicate = true
						break
					end
				end
				if not duplicate then
					list[#list + 1] = pos
				end
			end
		end
	end

	return list
end

-- 由近到遠排序（每次都從目前位置出發，找下一個最近的），減少來回距離
local function orderAnchors(list)
	local hrp = getCharRig()
	local from = hrp and hrp.Position or Vector3.zero

	local remaining = table.clone(list)
	local ordered = {}
	while #remaining > 0 do
		local bestIdx, bestDist = 1, math.huge
		for i, p in ipairs(remaining) do
			local d = (p - from).Magnitude
			if d < bestDist then
				bestIdx, bestDist = i, d
			end
		end
		local p = table.remove(remaining, bestIdx)
		ordered[#ordered + 1] = p
		from = p
	end
	return ordered
end

-- ==================== 傳送與固定位置 ====================
local function teleportTo(pos)
	local hrp, hum = getCharRig()
	if not (hrp and hum) then
		return nil
	end
	if hum.Sit then
		hum.Sit = false
	end

	local cf = CFrame.new(pos + Vector3.new(0, ANCHOR_HEIGHT, 0)) * hrp.CFrame.Rotation
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = cf
	return cf
end

-- 每幀固定在指定位置並清速度，偵測與執行 remote 期間不會被拉走。回傳 stop 函式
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

local function requestStream(pos)
	task.spawn(function()
		pcall(function()
			LocalPlayer:RequestStreamAroundAsync(pos, 2)
		end)
	end)
end

-- ==================== 偵測角色周圍的貓 ====================
local function catsAround()
	local hrp = getCharRig()
	local folder = workspace:FindFirstChild("WildCats")
	if not (hrp and folder) then
		return {}
	end

	local now = os.clock()
	local list = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			local bl = blacklist[child]
			if not (bl and now < bl) then
				local pos = getInstancePos(child)
				if pos then
					local dist = (pos - hrp.Position).Magnitude
					if dist <= CAT_RADIUS then
						list[#list + 1] = { model = child, dist = dist }
					end
				end
			end
		end
	end

	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	return list
end

-- ==================== 處理單一物件 ====================
local function visitAnchor(pos, remote, sid)
	local cf = teleportTo(pos)
	if not cf then
		return
	end

	local stop = holdAt(cf)
	local ok, err = pcall(function()
		requestStream(cf.Position)
		waitSid(SETTLE_WAIT, sid)

		local t0 = os.clock()
		local emptySince = nil

		while alive(sid) and os.clock() - t0 < MAX_STOP_TIME do
			local cats = catsAround()

			if #cats == 0 then
				emptySince = emptySince or os.clock()
				if os.clock() - emptySince >= EMPTY_CONFIRM then
					break                                   -- 這個物件周圍沒有貓了，換下一個
				end
				task.wait(0.1)
			else
				emptySince = nil
				for _, item in ipairs(cats) do
					if not alive(sid) then
						break
					end
					local m = item.model
					if not isModelGone(m) then
						firstTry[m] = firstTry[m] or os.clock()
						if os.clock() - firstTry[m] > MAX_WAIT_PER_CAT then
							blacklist[m] = os.clock() + BLACKLIST_TIME   -- 一直抓不掉，暫時略過
						else
							throwAt(remote, m)
							task.wait(THROW_COOLDOWN)
						end
					end
				end
			end
		end
	end)

	stop()
	if not ok then
		warn("[Auto Cat] 錯誤:", err)
	end
end

-- ==================== Auto Cat ====================
local function runAutoCat(sid)
	while alive(sid) do
		local remote = getCatRemote()
		if not remote then
			if not warned.remote then
				warned.remote = true
				warn("[Auto Cat] 找不到 CatTameService 的 RemoteFunction")
			end
			waitSid(1, sid)
		else
			warned.remote = nil

			local zone = selectedZone
			local anchors = refreshAnchors(zone)

			if #anchors == 0 then
				if not warned[zone] then
					warned[zone] = true
					warn(string.format("[Auto Cat] 在 Kitty_Tree 找不到名稱屬於 %s 的物件（Model 或 Part）", zone))
				end
				waitSid(1, sid)
			else
				warned[zone] = nil
				local ordered = orderAnchors(anchors)
				print(string.format("[Auto Cat] %s：共 %d 個物件", zone, #ordered))

				for i, pos in ipairs(ordered) do
					if not alive(sid) or selectedZone ~= zone then
						break
					end
					visitAnchor(pos, remote, sid)
				end

				if alive(sid) then
					returnToSpawn()
					waitSid(PASS_DELAY, sid)
				end
			end
		end
	end

	-- 只有真的關閉開關才傳回出發點，快速關開時不會干擾新的流程
	if not autoCat then
		returnToSpawn()
	end
end

-- ==================== Equip Best ====================
local function runEquipBest(sid)
	while equipBestAlive(sid) do
		if not getServiceRemote("AnimalsService") then
			if not warned.animals then
				warned.animals = true
				warn("[Equip Best] 找不到 AnimalsService 的 RemoteFunction")
			end
		else
			warned.animals = nil
			invokeService("AnimalsService", "requestEquipBest")
		end
		waitCond(EQUIP_BEST_COOLDOWN, function()
			return equipBestAlive(sid)
		end)
	end
end

-- ==================== Upgrade All ====================
local function runUpgradeAll(sid)
	while upgradeAllAlive(sid) do
		if not getServiceRemote("PlaypenService") and not warned.playpen then
			warned.playpen = true
			warn("[Upgrade All] 找不到 PlaypenService 的 RemoteFunction")
		elseif getServiceRemote("PlaypenService") then
			warned.playpen = nil
		end

		if not getServiceRemote("TrampolineService") and not warned.trampoline then
			warned.trampoline = true
			warn("[Upgrade All] 找不到 TrampolineService 的 RemoteFunction")
		elseif getServiceRemote("TrampolineService") then
			warned.trampoline = nil
		end

		invokeService("PlaypenService", "requestSlotUpgrade")
		if not upgradeAllAlive(sid) then
			break
		end
		invokeService("TrampolineService", "requestUpgrade")

		waitCond(UPGRADE_ALL_COOLDOWN, function()
			return upgradeAllAlive(sid)
		end)
	end
end

-- ==================== Train Bonus ====================
local function runTrainBonus(sid)
	while trainBonusAlive(sid) do
		local tapBubble = getTapBubble()
		if not tapBubble then
			if not warned.tapBubble then
				warned.tapBubble = true
				warn("[Train Bonus] 找不到 PlayerGui.TrampolineGui.TapBubble")
			end
			waitCond(0.6, function()
				return trainBonusAlive(sid)
			end)
		else
			warned.tapBubble = nil
			triggerTapBubble(tapBubble)
			waitCond(TRAIN_BONUS_COOLDOWN, function()
				return trainBonusAlive(sid)
			end)
		end
	end
end

-- ==================== UI ====================
local zoneIndex = 1
local hasDropdown = pcall(function()
	UI:Dropdown("SelectZone", "Select Zone", ZONES, function(chosen)
		if type(chosen) == "table" then
			chosen = chosen.Value or chosen.Name or chosen.Text or chosen[1]
		end
		if type(chosen) == "string" and table.find(ZONES, chosen) then
			selectedZone = chosen
			print("[Auto Cat] 選擇區域:", chosen)
		end
	end)
end)

if not hasDropdown then
	pcall(function()
		UI:Button("SelectZone", "Select Zone: " .. selectedZone, function()
			zoneIndex = (zoneIndex % #ZONES) + 1
			selectedZone = ZONES[zoneIndex]
			print("[Auto Cat] 選擇區域:", selectedZone)
		end)
	end)
end

UI:Toggle("AutoCat", "Auto Cat", function(on)
	autoCat = on == true
	catSessionId += 1
	if autoCat then
		captureSpawnCFrame()
		task.spawn(runAutoCat, catSessionId)
	end
end)

UI:Toggle("EquipBest", "Equip Best", function(on)
	equipBestEnabled = on == true
	equipBestSessionId += 1
	if equipBestEnabled then
		task.spawn(runEquipBest, equipBestSessionId)
	end
end)

UI:Toggle("UpgradeAll", "Upgrade All", function(on)
	upgradeAllEnabled = on == true
	upgradeAllSessionId += 1
	if upgradeAllEnabled then
		task.spawn(runUpgradeAll, upgradeAllSessionId)
	end
end)

UI:Toggle("TrainBonus", "Train Bonus", function(on)
	trainBonusEnabled = on == true
	trainBonusSessionId += 1
	if trainBonusEnabled then
		task.spawn(runTrainBonus, trainBonusSessionId)
	end
end)

pcall(function()
	UI:Status("Info", "YouTube: ValueHat")
end)
