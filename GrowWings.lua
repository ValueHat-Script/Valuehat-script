-- ValueHat gui 7
local UI = loadstring(game:HttpGet('https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua'))().Init("Grow Wings")

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local autoCatch = false
local equipBestPet = false
local autoGrowWings = false

local isRunningEquipBestPet = false
local isRunningAutoGrowWings = false

local minRarity = "Common"   -- 由選單設定
local skip = {}              -- 抓失敗的寵物，20 秒內不再選
local status = "Idle"

local EQUIP_BEST_PET_DELAY = 1.5
local AUTO_GROW_WINGS_DELAY = 1.0

-- 在獨立 thread 呼叫遊戲模組（直接呼叫可能掉執行器權限）
local function side(fn, ...)
	local res
	task.spawn(function(...) res = table.pack(pcall(fn, ...)) end, ...)
	local t0 = os.clock()
	while not res do
		if os.clock() - t0 > 15 then return nil end
		task.wait()
	end
	if not res[1] then return nil end
	return table.unpack(res, 2, res.n)
end

local GW = RS:WaitForChild("GrowWings", 30)
local Remotes = GW:WaitForChild("Remotes", 10)
local Runtime = GW:WaitForChild("Runtime", 10)
local Config = side(require, GW.Shared:WaitForChild("Config"))
if not Config then warn("[Auto Catch] 讀不到 Config") return end

----------------------------------------------------------------- 基本工具
local function hrp() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function P(k) return LP:GetAttribute(k) end
local function state() return P("FlightState") or "Grounded" end
local function carrying() return (P("CarryCount") or 0) > 0 end
local function now() return workspace:GetServerTimeNow() end
local function fireR(n, ...)
	local r = Remotes:FindFirstChild(n)
	if not r then return end
	local args = { ... }
	pcall(function()
		if r:IsA("RemoteEvent") then
			r:FireServer(table.unpack(args))
		elseif r:IsA("RemoteFunction") then
			r:InvokeServer(table.unpack(args))
		end
	end)
end
local function invokeR(n, ...)
	local r = Remotes:FindFirstChild(n)
	if not r then return nil end
	local args = { ... }
	local ok, ret = pcall(function()
		if r:IsA("RemoteFunction") then
			return r:InvokeServer(table.unpack(args))
		elseif r:IsA("RemoteEvent") then
			r:FireServer(table.unpack(args))
		end
	end)
	return ok and ret or nil
end

local function waitWithCancel(shouldContinue, delaySec)
	local elapsed = 0
	while shouldContinue() and elapsed < delaySec do
		local step = math.min(0.15, delaySec - elapsed)
		task.wait(step)
		elapsed += step
	end
end

local function runEquipBestPetLoop()
	if isRunningEquipBestPet then return end
	isRunningEquipBestPet = true
	while equipBestPet do
		invokeR("PetAction", "PenBest")
		waitWithCancel(function() return equipBestPet end, EQUIP_BEST_PET_DELAY)
	end
	isRunningEquipBestPet = false
end

local function runAutoGrowWingsLoop()
	if isRunningAutoGrowWings then return end
	isRunningAutoGrowWings = true
	while autoGrowWings do
		fireR("Molt")
		waitWithCancel(function() return autoGrowWings end, AUTO_GROW_WINGS_DELAY)
	end
	isRunningAutoGrowWings = false
end

----------------------------------------------------------------- 稀有度
local RARITY = Config.RarityOrder                    -- 低到高，來自遊戲
local RANK = {}
for i, r in ipairs(RARITY) do RANK[r] = i end        -- 名稱 -> 等級數字

local function rarityOf(sp)
	local s = Config.Species[sp]
	return s and s.Rarity or "Common"
end
local function mutated(m) return m ~= nil and m ~= "" and m ~= "None" end
local function income(p) return side(Config.PetIncome, p.S, p.Z, p.M) or 0 end

----------------------------------------------------------------- 移動（沿地面走，不在空中長距離傳送）
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local function groundY(x, z, from)
	rp.FilterDescendantsInstances = {LP.Character, workspace:FindFirstChild("GWClientPets"), workspace:FindFirstChild("GWFeathers")}
	local hit = workspace:Raycast(Vector3.new(x, (from or 0) + 60, z), Vector3.new(0, -400, 0), rp)
	return hit and hit.Position.Y + 3 or (Config.World.GroundY or 0) + 3
end
local function place(pos)
	local root = hrp()
	if root then root.CFrame = CFrame.new(pos) root.AssemblyLinearVelocity = Vector3.zero end
end
local function waitGrounded(t)
	local t0 = os.clock()
	while state() ~= "Grounded" and os.clock() - t0 < (t or 8) do task.wait(0.1) end
	return state() == "Grounded"
end
local function hopTo(x, z, close)
	for _ = 1, 200 do
		local root = hrp()
		if not root then return false end
		local d = Vector3.new(x - root.Position.X, 0, z - root.Position.Z)
		if d.Magnitude <= (close or 3) then return true end
		local step = d.Magnitude > 40 and d.Unit * 40 or d
		local nx, nz = root.Position.X + step.X, root.Position.Z + step.Z
		place(Vector3.new(nx, groundY(nx, nz, root.Position.Y), nz))
		task.wait(0.07)
	end
	return false
end
local function myPen()
	local w = workspace:FindFirstChild("GrowWingsWorld")
	local pens = w and w:FindFirstChild("MainIsland")
	pens = pens and pens:FindFirstChild("Pens")
	if not pens then return nil end
	for _, p in ipairs(pens:GetChildren()) do
		if p:GetAttribute("PenIndex") == P("PenIndex") then return p end
	end
end
local function homePoint()
	local pen = myPen()
	local dir = pen and Vector3.new(pen:GetPivot().Position.X, 0, pen:GetPivot().Position.Z) or Vector3.new(-50, 0, -20)
	dir = dir.Magnitude > 1 and dir.Unit or Vector3.xAxis
	return dir * 55
end

----------------------------------------------------------------- 找目標（稀有度過濾在這裡）
local function climbCost(y)
	local fl = Config.Stamina or {}
	local h = math.max(0, y - (Config.World.GroundY or 0))
	return h * (fl.ClimbCostPerStud or 1.67) * (side(Config.ThinAirAt, y) or 1)
end
local function petPos(cfg)
	local cp = workspace:FindFirstChild("GWClientPets")
	local m = cp and cp:FindFirstChild(cfg.Name)
	if m then local ok, cf = pcall(m.GetPivot, m) if ok then return cf.Position end end
	local x, y, z = cfg:GetAttribute("CX"), cfg:GetAttribute("CY"), cfg:GetAttribute("CZ")
	return x and Vector3.new(x, y, z) or nil
end
local function catchable(cfg)
	local st = cfg:GetAttribute("State")
	local me, t = LP.UserId, now()
	if st == "Dropped" then
		if cfg:GetAttribute("DroppedBy") == me and t - (cfg:GetAttribute("DT0") or 0) < 1.5 then return false end
	elseif st ~= "Wild" then return false end
	local rf = cfg:GetAttribute("ReservedFor")
	if rf and rf ~= me and (cfg:GetAttribute("ReservedUntil") or math.huge) > t then return false end
	local to = cfg:GetAttribute("TutorialOwner")
	if to and to ~= me then return false end
	if cfg:GetAttribute("Roost") and cfg:GetAttribute("OwnerUserId") ~= me then return false end
	return true
end

local function wildList()
	local out = {}
	local petsFolder = Runtime:FindFirstChild("Pets")
	for _, cfg in ipairs(petsFolder and petsFolder:GetChildren() or {}) do
		if catchable(cfg) and not (skip[cfg.Name] and skip[cfg.Name] > os.clock()) then
			local sp = cfg:GetAttribute("Species")
			local p = {
				id = cfg.Name, cfg = cfg, S = sp,
				Z = cfg:GetAttribute("Size") or 1,
				M = cfg:GetAttribute("Mutation") or "None",
				r = rarityOf(sp),
				mine = cfg:GetAttribute("Roost") == true,   -- 自己 Roost 的訪客，不受稀有度過濾
			}
			-- 稀有度過濾：寵物等級 >= 選單選的最低等級
			local ok = p.mine or (RANK[p.r] or 1) >= (RANK[minRarity] or 1)
			if ok then
				p.pos = petPos(cfg)
				-- 體力保護：爬升成本要小於目前體力的 80%
				if p.pos and climbCost(p.pos.Y) < (P("Stamina") or 0) * 0.8 then out[#out + 1] = p end
			end
		end
	end
	return out
end

-- 挑最稀有的；同稀有度突變優先，再看收入，最後看距離
local function pickTarget()
	local list = wildList()
	local root = hrp()
	if not root or #list == 0 then return nil end
	local best, bs
	for _, p in ipairs(list) do
		local dist = (p.pos - root.Position).Magnitude
		local s = p.mine and 1e18
			or (RANK[p.r] or 1) * 1e9 + (mutated(p.M) and 1e8 or 0) + income(p) - dist
		if not bs or s > bs then best, bs = p, s end
	end
	return best
end

----------------------------------------------------------------- 抓取與入庫
local function catchOne(t)
	local before = P("CarryCount") or 0
	status = string.format("Catching %s %s", t.r, t.S)

	-- 先在地面走到寵物正下方，再直接往上
	if state() == "Grounded" then
		local pos = petPos(t.cfg) or t.pos
		hopTo(pos.X, pos.Z, 6)
		task.wait(0.2)
	end
	for _ = 1, 4 do
		local pos = petPos(t.cfg) or t.pos
		place(pos + Vector3.new(0, 2.5, 0))
		fireR("Catch", t.id)
		task.wait(0.25)
		if (P("CarryCount") or 0) > before then return true end   -- 抱的數量增加 = 成功
		if not catchable(t.cfg) or state() == "Exhausted" then break end
	end
	skip[t.id] = os.clock() + 20
	return false
end

local function bankHome()
	status = "Taking the pet home…"
	if state() ~= "Grounded" then
		local root = hrp()
		-- 只往下降一小段；抱著寵物長距離傳送，伺服器會讓寵物掉落
		if root and state() == "Flying" then
			place(Vector3.new(root.Position.X, groundY(root.Position.X, root.Position.Z, root.Position.Y), root.Position.Z))
		end
		if not waitGrounded(8) then return end
	end
	local h = homePoint()
	hopTo(h.X, h.Z, 4)
	local t0 = os.clock()
	while carrying() and os.clock() - t0 < 4 do task.wait(0.1) end
end

----------------------------------------------------------------- 主迴圈
local wasOn = false
task.spawn(function()
	while true do
		task.wait(0.15)
		pcall(function()
			if not autoCatch then
				-- 剛關閉且手上有寵物：先帶回家
				if wasOn and carrying() then bankHome() end
				wasOn = false
				status = "Idle"
				return
			end
			wasOn = true

			local full = (P("CarryCount") or 0) >= (P("CarryCap") or 1)
			if carrying() and full then bankHome() return end
			if state() == "Exhausted" then status = "Exhausted, resting…" return end

			-- 空中體力 < 25%：先降落補體力
			if state() ~= "Grounded" and (P("Stamina") or 0) < (P("MaxStamina") or 1) * 0.25 then
				status = "Low stamina, landing…"
				waitGrounded(6)
				return
			end

			local t = pickTarget()
			if t then
				-- 抓成功後，抱滿或沒有下一個目標就回家入庫
				if catchOne(t) and ((P("CarryCount") or 0) >= (P("CarryCap") or 1) or not pickTarget()) then
					bankHome()
				end
			elseif carrying() then
				bankHome()
			else
				status = "No " .. minRarity .. "+ pets to catch"
			end
		end)
	end
end)

----------------------------------------------------------------- GUI
UI:Dropdown("RarityDropdown", "Lowest Rarity", RARITY, function(selected)
	minRarity = selected
	print("[Auto Catch] 最低稀有度:", selected)
end)

UI:Toggle("AutoCatchToggle", "Auto Catch", function(enabled)
	autoCatch = enabled
	print("[Auto Catch]", enabled and "已開啟" or "已關閉")
end)

UI:Toggle("EquipBestPetToggle", "Equip Best Pet", function(enabled)
	equipBestPet = enabled
	print("[Equip Best Pet]", enabled and "已開啟" or "已關閉")
	if enabled and not isRunningEquipBestPet then
		task.spawn(runEquipBestPetLoop)
	end
end)

UI:Toggle("AutoGrowWingsToggle", "Auto Grow Wings", function(enabled)
	autoGrowWings = enabled
	print("[Auto Grow Wings]", enabled and "已開啟" or "已關閉")
	if enabled and not isRunningAutoGrowWings then
		task.spawn(runAutoGrowWingsLoop)
	end
end)

UI:Status("Status", "Tik Tok: ValueHat")
