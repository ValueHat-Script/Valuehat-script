local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Last warzone")

-- ==================== 設定 ====================
local FIRE_RATE_LEVEL = 100000   -- 遊戲讀取 fireRateLevel 時看到的值
local DAMAGE_LEVEL = 10000       -- 遊戲讀取 damageLevel 時看到的值
local SCAN_INTERVAL = 3          -- 每隔幾秒掃描一次（找新的 profile 表）

local enabled, enabledSid = false, 0
local patched = {}               -- { profile, backing, origMt }，關閉時用來還原

-- ==================== 找 profile 表 ====================
-- 已經被我們處理過的表，原始欄位已被清空，rawget 會是 nil，所以不會被重複找到
local function findProfileTable()
	if not getgc then
		return nil
	end

	for _, obj in ipairs(getgc(true)) do
		if type(obj) == "table"
			and rawget(obj, "fireRateLevel") ~= nil
			and rawget(obj, "damageLevel") ~= nil
			and rawget(obj, "revenueLevel") ~= nil
			and rawget(obj, "coins") ~= nil
		then
			return obj
		end
	end

	return nil
end

-- ==================== 套用 / 還原 ====================
local function patch(profile)
	local backing = table.clone(profile)             -- 真實資料存在這裡，寫入也會寫到這裡
	local origMt = getmetatable(profile)
	local origIndex = type(origMt) == "table" and rawget(origMt, "__index") or nil

	table.clear(profile)

	local mt = {}
	mt.__index = function(t, k)
		if k == "fireRateLevel" then
			return FIRE_RATE_LEVEL
		end
		if k == "damageLevel" then
			return DAMAGE_LEVEL
		end

		local v = backing[k]
		if v == nil and origIndex then
			if type(origIndex) == "function" then
				return origIndex(t, k)
			end
			return origIndex[k]
		end
		return v
	end
	mt.__newindex = function(_, k, v)
		backing[k] = v                               -- 遊戲寫入的值照常保存，不會丟失
	end

	local ok, err = pcall(setmetatable, profile, mt)
	if not ok then
		-- 失敗就把資料放回去，避免讓遊戲少了整份資料
		for k, v in pairs(backing) do
			rawset(profile, k, v)
		end
		error(err)
	end

	patched[#patched + 1] = { profile = profile, backing = backing, origMt = origMt }
end

local function restoreAll()
	for _, e in ipairs(patched) do
		pcall(setmetatable, e.profile, e.origMt)
		for k, v in pairs(e.backing) do
			rawset(e.profile, k, v)                  -- 寫回真實資料（包含遊戲期間更新過的值）
		end
	end
	table.clear(patched)
end

-- ==================== 迴圈 ====================
local function waitSid(sec, sid)
	local untilT = os.clock() + sec
	repeat
		task.wait(0.1)
	until not (enabled and enabledSid == sid) or os.clock() >= untilT
end

local function run(sid)
	if not getgc then
		warn("[Max Fire Rate & Damage] 這個執行器不支援 getgc")
		return
	end

	local warnedNotFound = false

	while enabled and enabledSid == sid do
		local ok, profile = pcall(findProfileTable)
		if ok and profile then
			local pk, err = pcall(patch, profile)
			if pk then
				warnedNotFound = false
				warn(string.format("[Max Fire Rate & Damage] 已套用，fireRateLevel = %s，damageLevel = %s", FIRE_RATE_LEVEL, DAMAGE_LEVEL))
			else
				warn("[Max Fire Rate & Damage] 套用失敗:", err)
			end
		elseif not warnedNotFound and #patched == 0 then
			warnedNotFound = true
			warn("[Max Fire Rate & Damage] 還沒找到 profile 表，會繼續找")
		end

		waitSid(SCAN_INTERVAL, sid)
	end
end

-- ==================== UI ====================
UI:Toggle("MaxFireRateDamageToggle", "Max Fire Rate & Damage", function(v)
	enabled = v == true
	enabledSid += 1

	if enabled then
		task.spawn(run, enabledSid)
	else
		restoreAll()
		warn("[Max Fire Rate & Damage] 已關閉並還原")
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
