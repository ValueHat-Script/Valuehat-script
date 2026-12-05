local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Fight in a Town")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

local autoDodgeEnabled = false
local playerEspEnabled = false
local targetPlayerEnabled = false
local currentTargetPlayer = nil

local velocitySpeed = 30
local velocityConnection = nil
local currentCharacter = nil
local currentRoot = nil
local currentHumanoid = nil

local espObjects = {}

local BACK_DISTANCE = 3.5
local TARGET_MAX_DISTANCE = 13

local function bindVelocityCharacter(char)
	currentCharacter = char
	if not char then
		currentHumanoid = nil
		currentRoot = nil
		return
	end
	currentHumanoid = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
	currentRoot = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 10)
end

if LocalPlayer.Character then
	task.spawn(bindVelocityCharacter, LocalPlayer.Character)
end

LocalPlayer.CharacterAdded:Connect(function(char)
	bindVelocityCharacter(char)
end)

local function startVelocitySpeed()
	if velocityConnection then
		return
	end
	velocityConnection = RunService.Heartbeat:Connect(function()
		local char = currentCharacter or LocalPlayer.Character
		local humanoid = currentHumanoid or (char and char:FindFirstChildOfClass("Humanoid"))
		local root = currentRoot or (char and char:FindFirstChild("HumanoidRootPart"))
		if not root or not humanoid or humanoid.Health <= 0 then
			return
		end

		local moveDirection = humanoid.MoveDirection
		local velocity = root.AssemblyLinearVelocity

		root.AssemblyLinearVelocity = Vector3.new(
			moveDirection.X * velocitySpeed,
			velocity.Y,
			moveDirection.Z * velocitySpeed
		)
	end)
end

local function applyVelocitySpeed(speedVal)
	if type(speedVal) ~= "number" then
		return
	end
	velocitySpeed = math.clamp(speedVal, 30, 70)
	startVelocitySpeed()
end

local function getDistanceToPlayer(plr)
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local targetChar = plr and plr.Character
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	if not myRoot or not targetRoot then
		return nil
	end
	return (targetRoot.Position - myRoot.Position).Magnitude
end

local function isValidTargetPlayer(plr)
	if not plr or plr == LocalPlayer or plr.Parent ~= Players then
		return false
	end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum then
		return false
	end
	if hum.Health <= 0 then
		return false
	end
	local dist = getDistanceToPlayer(plr)
	if not dist or dist > TARGET_MAX_DISTANCE then
		return false
	end
	return true
end

local function pickRandomTargetPlayer()
	local candidates = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if isValidTargetPlayer(plr) then
			table.insert(candidates, plr)
		end
	end

	if #candidates == 0 then
		return nil
	end

	if #candidates > 1 and currentTargetPlayer then
		for i = #candidates, 1, -1 do
			if candidates[i] == currentTargetPlayer then
				table.remove(candidates, i)
				break
			end
		end
	end

	return candidates[math.random(1, #candidates)]
end

local function stickBehindTargetPlayer()
	if not targetPlayerEnabled then
		return
	end

	if not isValidTargetPlayer(currentTargetPlayer) then
		currentTargetPlayer = pickRandomTargetPlayer()
	end

	if not currentTargetPlayer then
		return
	end

	local targetRoot = currentTargetPlayer.Character and currentTargetPlayer.Character:FindFirstChild("HumanoidRootPart")
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")

	if not targetRoot or not myRoot or not myHum or myHum.Health <= 0 then
		return
	end

	local behindPos = targetRoot.Position - (targetRoot.CFrame.LookVector * BACK_DISTANCE)
	local lookCF = CFrame.lookAt(behindPos, targetRoot.Position)

	pcall(function()
		if myHum.Sit then
			myHum.Sit = false
		end
		myRoot.AssemblyLinearVelocity = Vector3.zero
		myRoot.AssemblyAngularVelocity = Vector3.zero
		myRoot.CFrame = lookCF
	end)
end

local function clearEspForPlayer(plr)
	local entry = espObjects[plr]
	if entry then
		if entry.highlight then
			pcall(function()
				entry.highlight:Destroy()
			end)
		end
		if entry.billboard then
			pcall(function()
				entry.billboard:Destroy()
			end)
		end
		espObjects[plr] = nil
	end
end

local function clearAllEsp()
	for plr in pairs(espObjects) do
		clearEspForPlayer(plr)
	end
end

local function ensureEspForPlayer(plr)
	if plr == LocalPlayer or not playerEspEnabled then
		return nil
	end
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not (head or root) then
		return nil
	end

	local entry = espObjects[plr]
	if not entry or entry.char ~= char then
		clearEspForPlayer(plr)

		local highlight = Instance.new("Highlight")
		highlight.Name = "ValueHatEspHighlight"
		highlight.FillColor = Color3.fromRGB(255, 75, 75)
		highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
		highlight.FillTransparency = 0.55
		highlight.OutlineTransparency = 0
		highlight.Adornee = char
		highlight.Parent = char

		local adorneePart = head or root
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "ValueHatEspTag"
		billboard.Size = UDim2.new(0, 160, 0, 36)
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.AlwaysOnTop = true
		billboard.Adornee = adorneePart
		billboard.Parent = adorneePart

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeTransparency = 0.2
		label.Font = Enum.Font.LuckiestGuy
		label.TextSize = 14
		label.Text = plr.DisplayName
		label.Parent = billboard

		entry = {
			char = char,
			highlight = highlight,
			billboard = billboard,
			label = label,
			adornee = adorneePart,
		}
		espObjects[plr] = entry
	end

	return entry
end

RunService.RenderStepped:Connect(function()
	if targetPlayerEnabled then
		stickBehindTargetPlayer()
	end

	if not playerEspEnabled then
		if next(espObjects) ~= nil then
			clearAllEsp()
		end
		return
	end

	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local entry = ensureEspForPlayer(plr)
			if entry and entry.label then
				local targetRoot = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if myRoot and targetRoot then
					local dist = math.floor((myRoot.Position - targetRoot.Position).Magnitude)
					entry.label.Text = string.format("%s [%d]", plr.DisplayName, dist)
				else
					entry.label.Text = plr.DisplayName
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(plr)
	clearEspForPlayer(plr)
	if plr == currentTargetPlayer then
		currentTargetPlayer = nil
	end
end)

local function initAutoDodge()
	local RAD = 13
	local SWM = false
	local SWH = false
	local FMN = 0.2
	local BIA = 0.5
	local MRG = 0.0
	local GOF = 0.0
	local KND = 3

	local KNW = {
		["Basic"] = true,
		["Martial Artist"] = true,
		["Skilled Fighter"] = true,
		["Peak A Boo"] = true,
		["Street Fighter"] = true,
		["Kung Fu"] = true,
	}

	local DIRS = {
		["Street Fighter"] = {
			M1 = {[4] = "back"},
			Heavy = {[2] = "back"},
		},
		["Martial Artist"] = {
			Heavy = {[2] = "back"},
		},
	}

	local DIR = {
		left = 1,
		right = 2,
		back = 3,
	}

	local KNM = {
		[1] = "M1",
		[2] = "Heavy",
	}

	local function req(obj)
		if not obj then
			return nil
		end
		local suc, res = pcall(require, obj)
		if suc then
			return res
		end
		return nil
	end

	local shr = ReplicatedStorage:WaitForChild("Shared", 10)
	if not shr then
		return
	end

	local sty = req(shr:FindFirstChild("Styles"))
	local cfg = req(shr:FindFirstChild("Config"))
	local pdt = req(shr:FindFirstChild("PlayerData"))

	local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts") or LocalPlayer:WaitForChild("PlayerScripts", 10)
	local clientFolder = playerScripts and (playerScripts:FindFirstChild("Client") or playerScripts:WaitForChild("Client", 10))
	local ctl = clientFolder and (clientFolder:FindFirstChild("Controllers") or clientFolder:WaitForChild("Controllers", 10))
	if not ctl then
		return
	end

	local cmb = req(ctl:FindFirstChild("CombatController"))
	local crc = req(ctl:FindFirstChild("CharacterReplicationController"))
	if not sty or not cmb or not crc then
		return
	end

	local wvc = cfg and cfg.Combat and cfg.Combat.Weave or {}
	local TIM = wvc.Time or 0.25
	local grb = cfg and cfg.Combat and cfg.Combat.Grab or {}

	local function gGrb(knd)
		if knd == 2 then
			local win = grb.Dive and grb.Dive.Window
			return win and win[1] or 0.199
		end
		local win = grb.Window
		return win and win[1] or 0.2
	end

	local function fRem()
		local pkt = req(shr:FindFirstChild("Packets"))
		if pkt and pkt.CombatSwung then
			return pkt
		end
		local cdc = ReplicatedStorage:FindFirstChild("CharacterCodec", true)
		if not cdc then
			return nil
		end
		for _, mod in ipairs(cdc.Parent:GetChildren()) do
			if mod:IsA("ModuleScript") and mod ~= cdc and mod.Name ~= "Config" then
				local res = req(mod)
				if type(res) == "table" and res.CombatSwung then
					return res
				end
			end
		end
		return nil
	end

	local function gPng()
		local suc, val = pcall(function()
			return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		if suc and type(val) == "number" then
			return val / 1000
		end
		return 0.08
	end

	local function gRt(plr)
		return plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	end

	local function gMdl(id)
		local suc, res = pcall(crc.getModel, id)
		if suc then
			return res
		end
		return nil
	end

	local function gMe()
		local suc, res = pcall(crc.getLocal)
		if suc and res then
			return res.id
		end
		return nil
	end

	local function gPos(id, mdl)
		local suc, rem = pcall(crc.getRemote, id)
		if suc and rem and rem.x then
			return Vector3.new(rem.x, rem.y, rem.z)
		end
		local rot = mdl and mdl:FindFirstChild("HumanoidRootPart")
		return rot and rot.Position or nil
	end

	local function gSty(plr)
		local nam = nil
		if pdt and pdt.get then
			local suc, res = pcall(pdt.get, plr, "Style")
			if suc then
				nam = res
			end
		end
		if not nam and plr then
			local dat = plr:FindFirstChild("Data")
			local val = dat and dat:FindFirstChild("Style")
			if val then
				nam = val.Value
			end
		end
		if nam and sty.exists(nam) then
			return nam
		end
		return sty.Default
	end

	local function isFcg(mdl, apos)
		local mrt = gRt(LocalPlayer)
		local rot = mdl and mdl:FindFirstChild("HumanoidRootPart")
		if not mrt or not rot then
			return false
		end
		local dir = mrt.Position - apos
		if dir.Magnitude < 0.01 then
			return true
		end
		return rot.CFrame.LookVector:Dot(dir.Unit) >= FMN
	end

	local function inRng(apos, ext)
		local mrt = gRt(LocalPlayer)
		if not mrt or not apos then
			return false
		end
		return (apos - mrt.Position).Magnitude <= RAD + ext
	end

	local function gStarts(stl, knm, idx)
		local ent = sty.get(stl) or sty.get(sty.Default)
		local wns = ent.windows[knm]
		local lst = wns and (wns[idx] or wns[#wns])
		local spd = math.max(ent.stats.Speed or 1, 0.2)
		local res = {}
		if not lst then
			return res
		end
		for pos = 1, #lst, 2 do
			table.insert(res, lst[pos] / spd)
		end
		return res
	end

	local function sFrI(idx, swp)
		local odd = (idx % 2) == 1
		if swp then
			odd = not odd
		end
		return odd and 1 or 2
	end

	local function gDir(stl, knm, idx, swp)
		local ovr = DIRS[stl] and DIRS[stl][knm] and DIRS[stl][knm][idx]
		if ovr then
			return DIR[ovr]
		end
		local mov = sty.moveOf(stl, knm, idx)
		if mov and (mov.lunge or mov.finish) then
			return 3
		end
		if not KNW[stl] and mov and mov.knock then
			local kno = mov.knock
			if kno.way == "Away" and (kno.distance or 0) >= KND then
				return 3
			end
		end
		return sFrI(idx, swp)
	end

	local function dge(way)
		if not autoDodgeEnabled then
			return
		end
		if not cmb.canAct() then
			return
		end
		pcall(cmb.weave, way)
	end

	local function sched(apos, lst, way, off)
		if not autoDodgeEnabled then
			return
		end
		local png = gPng()
		for _, tim in ipairs(lst) do
			local wtt = tim - TIM * BIA - png - off
			if wtt <= 0 then
				dge(way)
			else
				task.delay(wtt, function()
					if autoDodgeEnabled and inRng(apos, 3) then
						dge(way)
					end
				end)
			end
		end
	end

	local lEv = {}
	local function dup(key)
		local now = os.clock()
		local lst = lEv[key]
		lEv[key] = now
		return lst ~= nil and now - lst < 0.05
	end

	local rms = fRem()
	if not rms then
		return
	end

	if rms.CombatSwung and rms.CombatSwung.listen then
		rms.CombatSwung:listen(function(dat)
			if not autoDodgeEnabled then
				return
			end
			local me = gMe()
			if me and dat.entity == me then
				return
			end
			local knm = KNM[dat.kind]
			if not knm then
				return
			end
			local mdl = gMdl(dat.entity)
			if not mdl then
				return
			end
			local plr = Players:GetPlayerFromCharacter(mdl)
			if plr == LocalPlayer then
				return
			end
			local apos = gPos(dat.entity, mdl)
			if not apos or not inRng(apos, 0) or not isFcg(mdl, apos) then
				return
			end
			if dup(tostring(dat.entity) .. knm .. tostring(dat.index) .. tostring(dat.pitch)) then
				return
			end
			local stl = plr and gSty(plr) or sty.Default
			local way = gDir(stl, knm, dat.index, dat.kind == 1 and SWM or SWH)
			sched(apos, gStarts(stl, knm, dat.index), way, MRG)
		end)
	end

	if rms.GrabTried and rms.GrabTried.listen then
		rms.GrabTried:listen(function(dat)
			if not autoDodgeEnabled then
				return
			end
			local me = gMe()
			if me and dat.id == me then
				return
			end
			local mdl = gMdl(dat.id)
			if not mdl then
				return
			end
			if Players:GetPlayerFromCharacter(mdl) == LocalPlayer then
				return
			end
			local apos = gPos(dat.id, mdl)
			if not apos or not inRng(apos, 0) or not isFcg(mdl, apos) then
				return
			end
			if dup("grab" .. tostring(dat.id)) then
				return
			end
			sched(apos, {gGrb(dat.kind)}, 3, GOF)
		end)
	end
end

local function onTargetPlayerToggle(state)
	targetPlayerEnabled = state
	if state then
		currentTargetPlayer = pickRandomTargetPlayer()
	else
		currentTargetPlayer = nil
	end
end

local function onAutoDodgeToggle(state)
	autoDodgeEnabled = state
end

local function onPlayerEspToggle(state)
	playerEspEnabled = state
	if not state then
		clearAllEsp()
	end
end

local function onSpeedChanged(val)
	if type(val) == "number" then
		applyVelocitySpeed(val)
	end
end

task.spawn(initAutoDodge)

UI:Toggle("TargetPlayerToggle", "Target Player", onTargetPlayerToggle)
UI:Toggle("AutoDodgeToggle", "Auto Dodge", onAutoDodgeToggle)
UI:Toggle("PlayerEspToggle", "Player ESP", onPlayerEspToggle)
if type(UI.Slider) == "function" then
	pcall(UI.Slider, UI, "SpeedSlider", "Speed", 30, 70, 30, onSpeedChanged)
end
UI:Status("Status", "Tik Tok: ValueHat")
