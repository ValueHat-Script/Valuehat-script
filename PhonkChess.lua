-- Part 1: GUI, Sync & Engine
local src = game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua")
local ValueHatUI = loadstring(src)()
assert(ValueHatUI and ValueHatUI.Init, "[ValueHatUI] 載入失敗，請檢查 ValueHatGui7.lua")

local UI = ValueHatUI.Init("Phonk Chess")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local POLL_TICK = 0.15
local LOOP_PULSE_TICK = 0.25
local GC_RESCAN_SEC = 0.50
local FIRE_COOLDOWN = 0.65
local FAST_SEARCH_BUDGET = 0.35
local MAX_SEARCH_NODES = 600
local FORCE_ANY_TURN = false

local HARD_NO_QBRK_PAWN = true
local HARD_NO_QBRK_ROOK = true
local HARD_NO_QBRK_BISHOP = true
local HARD_NO_QBRK_QUEEN = true
local HARD_NO_QBRK_KNIGHT = true
local HARD_NO_QBRK_KING = true

local BAD_TABLES = setmetatable({}, { __mode = "k" })
local function isPlainTable(tbl)
	if type(tbl) ~= "table" or BAD_TABLES[tbl] then return false end
	local okMt, mt = pcall(getmetatable, tbl)
	if okMt and mt ~= nil then
		BAD_TABLES[tbl] = true
		return false
	end
	return true
end

local function safeGet(tbl, key)
	if not isPlainTable(tbl) then return nil end
	local ok, val = pcall(function() return tbl[key] end)
	if not ok then
		BAD_TABLES[tbl] = true
		return nil
	end
	return val
end

local function safeRequire(pathTable)
	local cur = ReplicatedStorage
	for _, name in ipairs(pathTable) do
		if not cur then return nil end
		local okFind, nextObj = pcall(function() return cur:FindFirstChild(name) end)
		if not okFind or not nextObj then return nil end
		cur = nextObj
	end
	local okReq, mod = pcall(require, cur)
	return okReq and mod or nil
end

local MatchRules = safeRequire({ "KnightFork", "MatchRules" })
local ChessBattle = ReplicatedStorage:FindFirstChild("ChessBattle")

local liveMatchId = nil
local plyByMatch = {}
local lastReadyPly = {}

local Bot = {
	enabled = false,
	analyzing = false,
	analyzeStart = 0,
	cachedMatch = nil,
	lastScan = 0,
	lastPly = nil,
	lastStamp = nil,
	lastFireClock = 0,
	lastFiredKey = nil,
	lastFiredPly = nil,
}

local function resetForMatch(id)
	liveMatchId = id
	Bot.cachedMatch = nil
	Bot.lastPly = nil
	Bot.lastStamp = nil
	Bot.lastFiredKey = nil
	Bot.lastFiredPly = nil
end

local function setMatchSync(id, ply)
	if type(id) ~= "number" then return end
	if liveMatchId ~= nil and liveMatchId ~= id then
		for k in pairs(plyByMatch) do plyByMatch[k] = nil end
		for k in pairs(lastReadyPly) do lastReadyPly[k] = nil end
		resetForMatch(id)
	else
		liveMatchId = id
	end
	if type(ply) == "number" then
		local prev = plyByMatch[id]
		if prev == nil or ply >= prev then
			plyByMatch[id] = ply
		end
	end
end

local function sendTurnReady(id, ply)
	if not ChessBattle or type(id) ~= "number" or type(ply) ~= "number" then return end
	if lastReadyPly[id] == ply then return end
	lastReadyPly[id] = ply
	pcall(function() ChessBattle:FireServer("turnReady", id, ply) end)
end

if ChessBattle and type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	pcall(function()
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			if self == ChessBattle and getnamecallmethod() == "FireServer" then
				local args = { ... }
				if args[1] == "move" and type(args[2]) == "number" and type(args[3]) == "number" then
					setMatchSync(args[2], args[3])
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
end

if ChessBattle and ChessBattle:IsA("RemoteEvent") then
	ChessBattle.OnClientEvent:Connect(function(kind, payload, extra)
		local id, ply = nil, nil
		if type(payload) == "table" then
			id = payload.id or payload.matchId or payload.gameId
			local st = payload.state or payload
			if type(st) == "table" and type(st.ply) == "number" then ply = st.ply end
		elseif type(payload) == "number" then
			id = payload
			if type(extra) == "number" then ply = extra end
		elseif type(kind) == "number" then
			id = kind
			if type(payload) == "number" then ply = payload end
		end
		if type(id) == "number" then setMatchSync(id, ply) end
	end)
end

local VAL = { p = 100, n = 340, b = 350, r = 540, q = 1200, k = 20000 }
local KNIGHT = { {1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2} }
local KING = { {1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1} }
local ROOK = { {1,0},{-1,0},{0,1},{0,-1} }
local BISHOP = { {1,1},{1,-1},{-1,1},{-1,-1} }

local function isSq(s) return type(s) == "string" and s:match("^[a-h][1-8]$") ~= nil end
local function fr(s) return string.byte(s, 1) - 96, tonumber(s:sub(2, 2)) or 1 end
local function sqColor(s) local f, r = fr(s); return (f + r) % 2 end
local function sqFR(f, r)
	if f < 1 or f > 8 or r < 1 or r > 8 then return nil end
	return string.char(96 + f) .. tostring(r)
end
local function isBKR(t) return t == "b" or t == "k" or t == "r" end

local function boardStamp(pos)
	local c, h = 0, 0
	for k, v in pairs(pos) do
		if type(k) == "string" and type(v) == "string" then
			c = c + 1
			h = (h * 33 + string.byte(k, 1) * 7 + string.byte(k, 2) * 13 + string.byte(v, 1) * 17 + (string.byte(v, 2) or 0)) % 1000000007
		end
	end
	return tostring(c) .. ":" .. tostring(h)
end

local function findKing(pos, side)
	local t = side .. "k"
	for sq, p in pairs(pos) do if p == t then return sq end end
	return nil
end

local function isAdjacentToKing(pos, sq, kingSide)
	local kSq = findKing(pos, kingSide)
	if not kSq or not isSq(sq) then return false end
	local f1, r1 = fr(sq)
	local f2, r2 = fr(kSq)
	return math.max(math.abs(f1 - f2), math.abs(r1 - r2)) == 1
end

local function buildAttackMap(pos, bySide)
	local map = {}
	local function mark(sq, tag)
		if not sq then return end
		local entry = map[sq] or { any = true }
		entry[tag] = true
		map[sq] = entry
	end
	for sq, p in pairs(pos) do
		if isSq(sq) and type(p) == "string" and p:sub(1, 1) == bySide then
			local t, f, r = p:sub(2, 2), fr(sq)
			if t == "p" then
				local dir = (bySide == "w") and 1 or -1
				mark(sqFR(f - 1, r + dir), "p"); mark(sqFR(f + 1, r + dir), "p")
			elseif t == "n" then
				for _, d in ipairs(KNIGHT) do mark(sqFR(f + d[1], r + d[2]), "n") end
			elseif t == "k" then
				for _, d in ipairs(KING) do mark(sqFR(f + d[1], r + d[2]), "k") end
			elseif t == "b" or t == "r" or t == "q" then
				if t == "b" or t == "q" then
					local tag = (t == "b") and "b" or "q"
					for _, dir in ipairs(BISHOP) do
						for step = 1, 7 do
							local ray = sqFR(f + dir[1] * step, r + dir[2] * step)
							if not ray then break end
							mark(ray, tag); if pos[ray] then break end
						end
					end
				end
				if t == "r" or t == "q" then
					local tag = (t == "r") and "r" or "q"
					for _, dir in ipairs(ROOK) do
						for step = 1, 7 do
							local ray = sqFR(f + dir[1] * step, r + dir[2] * step)
							if not ray then break end
							mark(ray, tag); if pos[ray] then break end
						end
					end
				end
			end
		end
	end
	return map
end

local function isInPawnReachIn1Move(pos, sq, oppSide, oppAtk)
	if oppAtk and oppAtk[sq] and oppAtk[sq].p then return true end
	if not isSq(sq) then return false end
	local f, r = fr(sq)
	local target, dir = oppSide .. "p", (oppSide == "w") and 1 or -1
	for _, df in ipairs({ -1, 1 }) do
		local af = f + df
		local pSq1 = sqFR(af, r - dir * 2)
		if pSq1 and pos[pSq1] == target then
			local midSq = sqFR(af, r - dir)
			if midSq and not pos[midSq] then return true end
		end
		local pSq2 = sqFR(af, r - dir * 3)
		local startRank = (oppSide == "w") and 2 or 7
		if pSq2 and (r - dir * 3) == startRank and pos[pSq2] == target then
			local mid1, mid2 = sqFR(af, r - dir * 2), sqFR(af, r - dir)
			if mid1 and mid2 and not pos[mid1] and not pos[mid2] then return true end
		end
	end
	return false
end

local function isInRookReachIn1Move(pos, sq, oppSide, oppAtk)
	if oppAtk and oppAtk[sq] and oppAtk[sq].r then return true end
	if not isSq(sq) then return false end
	local f, r = fr(sq)
	local target = oppSide .. "r"
	for rSq, p in pairs(pos) do
		if p == target and isSq(rSq) then
			local rf, rr = fr(rSq)
			if rf == f or rr == r then return true end
			local c1 = sqFR(f, rr)
			if c1 and not pos[c1] then
				local stepF, clear = (f > rf) and 1 or -1, true
				for cf = rf + stepF, f - stepF, stepF do
					local cs = sqFR(cf, rr); if cs and pos[cs] then clear = false; break end
				end
				if clear then return true end
			end
			local c2 = sqFR(rf, r)
			if c2 and not pos[c2] then
				local stepR, clear = (r > rr) and 1 or -1, true
				for cr = rr + stepR, r - stepR, stepR do
					local cs = sqFR(rf, cr); if cs and pos[cs] then clear = false; break end
				end
				if clear then return true end
			end
		end
	end
	return false
end

local function isKingInCheck(pos, side, oppAtk)
	local kSq = findKing(pos, side)
	if not kSq then return true end
	local opp = (side == "w") and "b" or "w"
	return (oppAtk or buildAttackMap(pos, opp))[kSq] ~= nil
end

local function materialBalance(pos, side)
	local sum = 0
	for _, p in pairs(pos) do
		if type(p) == "string" then
			local v = VAL[p:sub(2, 2)] or 0
			sum = sum + ((p:sub(1, 1) == side) and v or -v)
		end
	end
	return sum
end

local function isValidPos(pos)
	if not isPlainTable(pos) then return false end
	local c, wk, bk = 0, false, false
	for k, v in pairs(pos) do
		if isSq(k) and type(v) == "string" and #v >= 2 then
			c = c + 1
			if v:sub(1, 2) == "wk" then wk = true end
			if v:sub(1, 2) == "bk" then bk = true end
		end
	end
	return c >= 2 and wk and bk
end

local function matchesLocalPlayer(val)
	local lp = Players.LocalPlayer
	if not lp then return false end
	if typeof(val) == "Instance" and val == lp then return true end
	if type(val) == "number" and val == lp.UserId then return true end
	if type(val) == "string" and (val == lp.Name or val == lp.DisplayName) then return true end
	return false
end

local function detectMySide(matchObj, st)
	for _, c in ipairs({
		safeGet(matchObj, "mySide"), safeGet(matchObj, "side"), safeGet(matchObj, "color"),
		safeGet(st, "mySide"), safeGet(st, "side"), safeGet(st, "turn"),
	}) do
		if type(c) == "string" then
			local low = c:lower()
			if low == "w" or low == "white" then return "w" end
			if low == "b" or low == "black" then return "b" end
		end
	end
	local wp = safeGet(matchObj, "white") or safeGet(matchObj, "w") or safeGet(st, "white")
	local bp = safeGet(matchObj, "black") or safeGet(matchObj, "b") or safeGet(st, "black")
	if matchesLocalPlayer(wp) then return "w" end
	if matchesLocalPlayer(bp) then return "b" end
	local pt = safeGet(matchObj, "players") or safeGet(st, "players")
	if isPlainTable(pt) then
		if matchesLocalPlayer(safeGet(pt, "w") or safeGet(pt, "white")) then return "w" end
		if matchesLocalPlayer(safeGet(pt, "b") or safeGet(pt, "black")) then return "b" end
	end
	return nil
end

local function findMatchGC(targetId)
	Bot.lastScan = os.clock()
	if type(getgc) ~= "function" then return nil end
	local ok, list = pcall(getgc, true)
	if not ok or type(list) ~= "table" then return nil end
	local best, bestScore = nil, -1
	for _, obj in ipairs(list) do
		if isPlainTable(obj) then
			local id = safeGet(obj, "id") or safeGet(obj, "matchId")
			local st = safeGet(obj, "state")
			if type(id) == "number" and isPlainTable(st) and safeGet(st, "result") == nil then
				local pos, ply = safeGet(st, "pos"), tonumber(safeGet(st, "ply"))
				if isValidPos(pos) and type(ply) == "number" then
					local s = 5
					if targetId ~= nil and id == targetId then s += 30
					elseif liveMatchId ~= nil and id == liveMatchId then s += 25
					elseif liveMatchId ~= nil and id ~= liveMatchId then s -= 20 end
					local synced = plyByMatch[id]
					if type(synced) == "number" then s += math.max(-20, 20 - math.abs(ply - synced) * 3) end
					if s > bestScore then bestScore, best = s, obj end
				end
			end
		end
	end
	if best then
		setMatchSync(safeGet(best, "id") or safeGet(best, "matchId"), tonumber(safeGet(safeGet(best, "state"), "ply")))
		Bot.cachedMatch = best
	end
	return best
end

_G.ValueHatChess = {
	UI = UI, Players = Players, ChessBattle = ChessBattle, MatchRules = MatchRules, Bot = Bot,
	POLL_TICK = POLL_TICK, LOOP_PULSE_TICK = LOOP_PULSE_TICK, GC_RESCAN_SEC = GC_RESCAN_SEC,
	FIRE_COOLDOWN = FIRE_COOLDOWN, FAST_SEARCH_BUDGET = FAST_SEARCH_BUDGET, MAX_SEARCH_NODES = MAX_SEARCH_NODES,
	FORCE_ANY_TURN = FORCE_ANY_TURN, VAL = VAL,
	HARD = { HARD_NO_QBRK_PAWN, HARD_NO_QBRK_ROOK, HARD_NO_QBRK_BISHOP, HARD_NO_QBRK_QUEEN, HARD_NO_QBRK_KNIGHT, HARD_NO_QBRK_KING },
	isSq = isSq, sqColor = sqColor, isBKR = isBKR, boardStamp = boardStamp,
	isPlainTable = isPlainTable, safeGet = safeGet, isAdjacentToKing = isAdjacentToKing,
	buildAttackMap = buildAttackMap, isInPawnReachIn1Move = isInPawnReachIn1Move,
	isInRookReachIn1Move = isInRookReachIn1Move, isKingInCheck = isKingInCheck,
	materialBalance = materialBalance, detectMySide = detectMySide, findMatchGC = findMatchGC,
	setMatchSync = setMatchSync, sendTurnReady = sendTurnReady,
	getLiveMatchId = function() return liveMatchId end,
	getPly = function(id) return plyByMatch[id] end,
}
-- Part 2: Search & Loop
local C = _G.ValueHatChess
local UI, ChessBattle, MatchRules, Bot = C.UI, C.ChessBattle, C.MatchRules, C.Bot
local VAL = C.VAL
local HARD_PAWN, HARD_ROOK, HARD_BISHOP, HARD_QUEEN, HARD_KNIGHT, HARD_KING = table.unpack(C.HARD)

local function cloneState(st, plyOverride, sideOverride)
	local pos, rawPos = {}, C.safeGet(st, "pos")
	if C.isPlainTable(rawPos) then
		for k, v in pairs(rawPos) do if C.isSq(k) and type(v) == "string" then pos[k] = v end end
	end
	local ply = (type(plyOverride) == "number") and plyOverride or (tonumber(C.safeGet(st, "ply")) or 0)
	return {
		pos = pos, side = sideOverride or ((ply % 2 == 0) and "w" or "b"), ply = ply,
		rights = tostring(C.safeGet(st, "rights") or "KQkq"),
		ep = C.safeGet(st, "ep"), half = tonumber(C.safeGet(st, "half")) or 0,
		result = C.safeGet(st, "result"),
	}
end

local function generateLegalMoves(state)
	local out = {}
	if not MatchRules or type(MatchRules.moves) ~= "function" or type(MatchRules.advance) ~= "function" then return out end
	local side, opp = state.side, (state.side == "w") and "b" or "w"
	for fromSq, p in pairs(state.pos) do
		if C.isSq(fromSq) and type(p) == "string" and p:sub(1, 1) == side then
			local ok, legal = pcall(MatchRules.moves, state, fromSq)
			if ok and type(legal) == "table" then
				local pType, fromColor = p:sub(2, 2), C.sqColor(fromSq)
				local baseOppAtk = (pType == "q") and C.buildAttackMap(state.pos, opp) or nil
				local wasAtkBishop = baseOppAtk and baseOppAtk[fromSq] and baseOppAtk[fromSq].b or false
				for toSq, mData in pairs(legal) do
					if C.isSq(toSq) and mData and toSq ~= fromSq then
						local promo = (pType == "p" and toSq:match("[18]$")) and "q" or nil
						local okAdv, nextSt = pcall(MatchRules.advance, state, {}, fromSq, toSq, promo)
						if okAdv and type(nextSt) == "table" and C.isPlainTable(nextSt.pos) then
							local oppAtk = C.buildAttackMap(nextSt.pos, opp)
							if not C.isKingInCheck(nextSt.pos, side, oppAtk) then
								table.insert(out, {
									from = fromSq, to = toSq, promo = promo, pType = pType,
									fromColor = fromColor, wasAttackedByBishop = wasAtkBishop,
									target = state.pos[toSq], oppAtk = oppAtk,
									nextState = {
										pos = nextSt.pos, side = opp, ply = (state.ply or 0) + 1,
										rights = nextSt.rights or state.rights or "KQkq",
										ep = nextSt.ep, half = nextSt.half or 0,
									},
								})
							end
						end
					end
				end
			end
		end
	end
	return out
end

local function fastEval(pos, rootSide, oppAtk, rootAtk)
	local score, targets = C.materialBalance(pos, rootSide), 0
	for sq, p in pairs(pos) do
		if C.isSq(sq) and type(p) == "string" then
			local side, t = p:sub(1, 1), p:sub(2, 2)
			if side == rootSide and t ~= "k" then
				local atk = oppAtk[sq]
				if atk then
					local v = VAL[t] or 100
					if atk.p then score -= v * 0.9 elseif atk.n or atk.b then score -= v * 0.65
					elseif atk.r or atk.q then score -= v * 0.55 else score -= v * 0.25 end
				end
			elseif side ~= rootSide and t ~= "k" and rootAtk[sq] then
				targets += 1; score += (VAL[t] or 100) * 0.14
			end
		end
	end
	if targets >= 2 then score += targets * 150 end
	return score
end

local function minimaxFast(state, depth, alpha, beta, maximizing, rootSide, ctx)
	ctx.nodes += 1
	local opp = (rootSide == "w") and "b" or "w"
	local oppAtk = C.buildAttackMap(state.pos, opp)
	if ctx.nodes >= C.MAX_SEARCH_NODES or os.clock() >= ctx.deadline or depth <= 0 then
		return fastEval(state.pos, rootSide, oppAtk, C.buildAttackMap(state.pos, rootSide))
	end
	local moves = generateLegalMoves(state)
	if #moves == 0 then
		return C.isKingInCheck(state.pos, state.side, oppAtk) and (maximizing and -99999999 or 99999999) or 0
	end
	table.sort(moves, function(a, b)
		return ((a.target and VAL[a.target:sub(2, 2)] or 0) + (a.promo and 900 or 0))
			> ((b.target and VAL[b.target:sub(2, 2)] or 0) + (b.promo and 900 or 0))
	end)
	local limit = math.min(#moves, 14)
	if maximizing then
		local best = -math.huge
		for i = 1, limit do
			local s = minimaxFast(moves[i].nextState, depth - 1, alpha, beta, false, rootSide, ctx)
			if s > best then best = s end; if best > alpha then alpha = best end
			if beta <= alpha or ctx.nodes >= C.MAX_SEARCH_NODES then break end
		end
		return best
	else
		local best = math.huge
		for i = 1, limit do
			local s = minimaxFast(moves[i].nextState, depth - 1, alpha, beta, true, rootSide, ctx)
			if s < best then best = s end; if best < beta then beta = best end
			if beta <= alpha or ctx.nodes >= C.MAX_SEARCH_NODES then break end
		end
		return best
	end
end

local function pickBestMove(state, onProgress)
	local side, opp = state.side, (state.side == "w") and "b" or "w"
	local legalMoves = generateLegalMoves(state)
	if #legalMoves == 0 then return nil end
	table.sort(legalMoves, function(a, b)
		return ((a.target and VAL[a.target:sub(2, 2)] or 0) * 4 + (a.promo and 2000 or 0))
			> ((b.target and VAL[b.target:sub(2, 2)] or 0) * 4 + (b.promo and 2000 or 0))
	end)
	local inCheckNow = C.isKingInCheck(state.pos, side)
	local ctx = { nodes = 0, deadline = os.clock() + C.FAST_SEARCH_BUDGET }
	local hardSafeMoves, tradeMoves, mateMoves, fallbackMoves = {}, {}, {}, {}
	for i, m in ipairs(legalMoves) do
		if onProgress and (i % 12 == 1) then onProgress(i, #legalMoves) end
		local nextPos = m.nextState.pos
		local oppAtk = m.oppAtk or C.buildAttackMap(nextPos, opp)
		local sideAtk = C.buildAttackMap(nextPos, side)
		local givesCheck = C.isKingInCheck(nextPos, opp, sideAtk)
		local isMate = givesCheck and (#legalMoves <= 48) and (#generateLegalMoves(m.nextState) == 0)
		local targetType = m.target and m.target:sub(2, 2) or nil
		local isValidTrade = (C.isBKR(m.pType) and C.isBKR(targetType)) or (m.pType == "q" and targetType == "q")
		local isSac = C.isBKR(m.pType) and (targetType == "p" or targetType == "n")
		local closeCheckBlunder = givesCheck and (not isMate) and (m.pType ~= "k") and C.isAdjacentToKing(nextPos, m.to, opp)
		local hitP, hitR, hitB, hitQ, hitN, hitK, queenDanger, threatLoad = false, false, false, false, false, false, false, 0
		for sq2, p2 in pairs(nextPos) do
			if type(p2) == "string" and p2:sub(1, 1) == side then
				local t2 = p2:sub(2, 2)
				if t2 == "q" or t2 == "b" or t2 == "r" or t2 == "k" then
					local pv, atk = VAL[t2] or 500, oppAtk[sq2]
					if atk then
						if t2 == "q" and targetType ~= "q" then queenDanger = true end
						if atk.p or C.isInPawnReachIn1Move(nextPos, sq2, opp, oppAtk) then hitP = true; threatLoad += pv * 4 end
						if atk.r or C.isInRookReachIn1Move(nextPos, sq2, opp, oppAtk) then hitR = true; threatLoad += pv * 3 end
						if atk.b then hitB = true; threatLoad += pv * 3 end
						if atk.q then hitQ = true; threatLoad += pv * 4 end
						if atk.n then hitN = true; threatLoad += pv * 2 end
						if atk.k then hitK = true; threatLoad += pv * 2 end
					end
				end
			end
		end
		local flipBonus = 0
		if m.pType == "q" and m.wasAttackedByBishop then
			if C.sqColor(m.to) ~= m.fromColor and not (oppAtk[m.to] and oppAtk[m.to].b) then flipBonus = 5000000
			else hitB = true; if targetType ~= "q" then queenDanger = true end end
		end
		local blocked = (not isMate) and (closeCheckBlunder or queenDanger or (HARD_PAWN and hitP) or (HARD_ROOK and hitR) or (HARD_BISHOP and hitB) or (HARD_QUEEN and hitQ) or (HARD_KNIGHT and hitN) or (HARD_KING and hitK))
		local searchScore = (os.clock() < ctx.deadline and ctx.nodes < C.MAX_SEARCH_NODES) and minimaxFast(m.nextState, 1, -math.huge, math.huge, false, side, ctx) or fastEval(nextPos, side, oppAtk, sideAtk)
		local entry = {
			from = m.from, to = m.to, promo = m.promo, isMate = isMate, threatLoad = threatLoad,
			queenInDanger = queenDanger, closeCheckBlunder = closeCheckBlunder, isPawnOrKnightSac = isSac,
			score = searchScore + flipBonus + (targetType == "q" and m.pType == "q" and 450000 or (isValidTrade and 350000 or 0))
				+ (inCheckNow and 500000 or 0) + (givesCheck and 4000 or 0) + (m.promo and 9000 or 0)
				+ (targetType and VAL[targetType] or 0) * 14 - threatLoad * 40
				- ((isSac and not isMate) and 2000000 or 0) - (closeCheckBlunder and 5000000 or 0),
		}
		table.insert(fallbackMoves, entry)
		if isMate then table.insert(mateMoves, entry)
		elseif not blocked then table.insert(hardSafeMoves, entry)
		elseif isValidTrade and (not closeCheckBlunder) and (not queenDanger) then table.insert(tradeMoves, entry) end
	end
	for _, pool in ipairs({ mateMoves, hardSafeMoves, tradeMoves }) do
		if #pool > 0 then table.sort(pool, function(a, b) return a.score > b.score end); return pool[1] end
	end
	table.sort(fallbackMoves, function(a, b)
		if a.closeCheckBlunder ~= b.closeCheckBlunder then return not a.closeCheckBlunder end
		if a.queenInDanger ~= b.queenInDanger then return not a.queenInDanger end
		if a.isPawnOrKnightSac ~= b.isPawnOrKnightSac then return not a.isPawnOrKnightSac end
		if a.threatLoad ~= b.threatLoad then return a.threatLoad < b.threatLoad end
		return a.score > b.score
	end)
	return fallbackMoves[1]
end

local statusCtrl
local function setStatus(txt)
	if not statusCtrl then return end
	pcall(function()
		if type(statusCtrl) == "table" and statusCtrl.Set then statusCtrl:Set(txt)
		elseif typeof(statusCtrl) == "Instance" and statusCtrl:IsA("TextLabel") then statusCtrl.Text = txt end
	end)
end

UI:Toggle("AutoPlay", "Auto Play", function(on)
	Bot.enabled = on
	if on then
		Bot.cachedMatch = nil
		task.spawn(function() C.findMatchGC(C.getLiveMatchId()) end)
		setStatus("Auto Play: ON")
	else
		setStatus("Auto Play: OFF")
	end
end)
pcall(function() statusCtrl = UI:Status("Info", "YouTube: ValueHat") end)

task.spawn(function()
	while true do
		task.wait(C.POLL_TICK)
		local ok = pcall(function()
			if not Bot.enabled or not ChessBattle then return end
			if Bot.analyzing and (os.clock() - (Bot.analyzeStart or 0)) > (C.FAST_SEARCH_BUDGET + 1.5) then Bot.analyzing = false end
			local now, match = os.clock(), Bot.cachedMatch
			if (not match) or (now - Bot.lastScan > C.GC_RESCAN_SEC) or C.safeGet(C.safeGet(match, "state"), "result") ~= nil then
				match = C.findMatchGC(C.getLiveMatchId()) or C.findMatchGC(nil)
			end
			local id = (match and (C.safeGet(match, "id") or C.safeGet(match, "matchId"))) or C.getLiveMatchId()
			if type(id) ~= "number" then return end
			local st = match and C.safeGet(match, "state")
			local ply = (st and tonumber(C.safeGet(st, "ply"))) or C.getPly(id)
			if type(ply) ~= "number" then return end
			C.setMatchSync(id, ply)
			C.sendTurnReady(id, ply)
			local pos = st and C.safeGet(st, "pos")
			local stamp = C.isPlainTable(pos) and C.boardStamp(pos) or nil
			local changed = (Bot.lastPly ~= ply) or (stamp ~= nil and stamp ~= Bot.lastStamp)
			if changed then Bot.lastPly, Bot.lastStamp, Bot.lastFiredKey, Bot.lastFiredPly = ply, stamp, nil, nil end
			if (not changed) and (now - Bot.lastFireClock) < C.FIRE_COOLDOWN and Bot.lastFiredPly == ply then return end
			local turnSide = (ply % 2 == 0) and "w" or "b"
			local mySide = C.detectMySide(match, st)
			if (not C.FORCE_ANY_TURN) and mySide ~= nil and mySide ~= turnSide then return end
			if Bot.analyzing or not C.isPlainTable(pos) then return end
			Bot.analyzing, Bot.analyzeStart = true, os.clock()
			local okP, move = pcall(pickBestMove, cloneState(st, ply, turnSide), function(c, t) setStatus("CALC " .. c .. "/" .. t) end)
			Bot.analyzing = false
			if not okP or not move then return end
			local key = move.from .. "->" .. move.to .. (move.promo or "")
			if Bot.lastFiredPly == ply and Bot.lastFiredKey == key and (now - Bot.lastFireClock) < (C.FIRE_COOLDOWN * 2) then return end
			Bot.lastFireClock, Bot.lastFiredPly, Bot.lastFiredKey = os.clock(), ply, key
			setStatus("MOVE: " .. key)
			pcall(function() ChessBattle:FireServer("move", id, ply, move.from, move.to, move.promo) end)
		end)
		if not ok then Bot.analyzing = false end
	end
end)

task.spawn(function()
	while true do
		task.wait(C.LOOP_PULSE_TICK)
		local id = C.getLiveMatchId()
		if Bot.enabled and ChessBattle and type(id) == "number" then C.sendTurnReady(id, C.getPly(id) or 0) end
	end
end)
