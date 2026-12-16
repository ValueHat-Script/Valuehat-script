local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Grow a fruit to fight")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local ALL_FRUITS = "All Fruits"

local selectedFruit = ALL_FRUITS
local fruitList = { ALL_FRUITS }
local dropdownRef

local collectEnabled, collectSid = false, 0
local farmEnabled, farmSid = false, 0
local staminaEnabled, staminaSid = false, 0
local activeTween

local function step()
	RunService.Heartbeat:Wait()
end

local function isActive(mode, sid)
	return (mode == "collect" and collectEnabled and collectSid == sid)
		or (mode == "farm" and farmEnabled and farmSid == sid)
		or (mode == "stamina" and staminaEnabled and staminaSid == sid)
end

local function waitCancel(sec, mode, sid)
	local t = os.clock() + (sec or 0)
	repeat step() until (not isActive(mode, sid)) or os.clock() >= t
end

local function getChar()
	local c = LocalPlayer.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 then return c, h, r end
end

local function getPart(obj)
	if not (obj and obj.Parent) then return end
	if obj:IsA("BasePart") then return obj end
	if obj:IsA("Model") and obj.PrimaryPart then return obj.PrimaryPart end
	return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function stopTween()
	if activeTween then
		pcall(function() activeTween:Cancel() end)
		activeTween = nil
	end
end

local function moveTo(pos, sid, speed)
	local _, h, r = getChar()
	if not (h and r and pos) then return false end
	h.Sit, h.PlatformStand = false, false
	stopTween()

	local dist = (pos - r.Position).Magnitude
	if dist <= 1.5 then
		r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		r.CFrame = CFrame.new(pos) * r.CFrame.Rotation
		return true
	end

	local dur = math.clamp(dist / (speed or 45), 0.15, 4)
	local tw = TweenService:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) * r.CFrame.Rotation })
	activeTween = tw

	local done = false
	local conn = tw.Completed:Connect(function() done = true end)
	r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	tw:Play()

	while not done do
		if not isActive("collect", sid) or not getChar() then
			tw:Cancel()
			conn:Disconnect()
			activeTween = nil
			return false
		end
		r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		step()
	end

	conn:Disconnect()
	activeTween = nil
	return isActive("collect", sid)
end

local function scanFruits()
	local folder = Workspace:FindFirstChild("FruitsSauvages")
	local models, names, seenName, seenModel = {}, {}, {}, {}
	if not folder then return models, names end

	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("Model") and not seenModel[d] then
			local p = getPart(d)
			local n = d.Name:match("^%s*(.-)%s*$")
			if p and n and n ~= "" then
				seenModel[d] = true
				table.insert(models, { model = d, part = p, name = n })
				if not seenName[n] then
					seenName[n] = true
					table.insert(names, n)
				end
			end
		end
	end
	table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
	return models, names
end

local function refreshFruits()
	local _, names = scanFruits()
	local list = { ALL_FRUITS }
	for _, n in ipairs(names) do table.insert(list, n) end
	if table.concat(list, "\0") ~= table.concat(fruitList, "\0") then
		fruitList = list
		if type(dropdownRef) == "table" then
			for _, m in ipairs({ "Refresh", "SetOptions", "Update", "SetList" }) do
				if type(dropdownRef[m]) == "function" then
					pcall(dropdownRef[m], dropdownRef, fruitList)
					break
				end
			end
		end
	end
end

local function getMyBasePart()
	local map = Workspace:FindFirstChild("Map")
	local lobby = (map and map:FindFirstChild("Lobby")) or Workspace:FindFirstChild("Lobby")
	local plots = lobby and lobby:FindFirstChild("Plots")
	if not plots then return end

	local p1, p2 = string.lower(LocalPlayer.Name), string.lower(LocalPlayer.DisplayName)
	for _, plot in ipairs(plots:GetChildren()) do
		local base = plot:FindFirstChild("Base")
		local nom = base and base:FindFirstChild("ProprietaireEnclos") and base.ProprietaireEnclos:FindFirstChild("Nom")
		local owner = nom and (nom:IsA("TextLabel") and nom.Text or nom:IsA("ValueBase") and tostring(nom.Value) or nom:GetAttribute("Text"))
		if type(owner) == "string" then
			local c = string.lower((owner:match("^%s*(.-)%s*$") or ""))
			if c ~= "" and (c == p1 or c == p2) then
				return getPart(base) or getPart(plot)
			end
		end
	end
end

local function interactModel(model, pos)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled then
			if type(fireproximityprompt) == "function" then pcall(fireproximityprompt, d) end
		elseif d:IsA("ClickDetector") then
			if type(fireclickdetector) == "function" then pcall(fireclickdetector, d) end
		end
	end
	local folder = Workspace:FindFirstChild("FruitsSauvages")
	if folder and pos then
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				local pp = getPart(d.Parent)
				if not pp or (pp.Position - pos).Magnitude <= 25 then
					if type(fireproximityprompt) == "function" then pcall(fireproximityprompt, d) end
				end
			end
		end
	end
end

local function runAutoCollect(sid)
	while isActive("collect", sid) do
		pcall(function()
			refreshFruits()
			local _, _, r = getChar()
			if not r then return end

			local models = scanFruits()
			local best, bestDist = nil, math.huge
			for _, item in ipairs(models) do
				if item.model.Parent and (selectedFruit == ALL_FRUITS or item.name == selectedFruit) then
					local p = getPart(item.model)
					if p then
						local d = (p.Position - r.Position).Magnitude
						if d < bestDist then bestDist, best = d, item end
					end
				end
			end

			if best and isActive("collect", sid) then
				local p = getPart(best.model)
				local dest = p.Position + Vector3.new(0, p.Size.Y * 0.5 + 3, 0)
				if not moveTo(dest, sid, 45) then return end

				local stayUntil = os.clock() + 1
				repeat
					local _, h, root = getChar()
					local curP = getPart(best.model)
					local holdPos = curP and (curP.Position + Vector3.new(0, curP.Size.Y * 0.5 + 3, 0)) or dest
					if h and root then
						h.Sit, h.PlatformStand = false, false
						root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
						root.CFrame = CFrame.new(holdPos) * root.CFrame.Rotation
					end
					if best.model.Parent then
						interactModel(best.model, curP and curP.Position or holdPos)
					end
					step()
				until (not isActive("collect", sid)) or os.clock() >= stayUntil

				if isActive("collect", sid) then
					local baseP = getMyBasePart()
					if baseP then
						moveTo(baseP.Position + Vector3.new(0, baseP.Size.Y * 0.5 + 3.5, 0), sid, 45)
					end
				end
			end
		end)
		waitCancel(0.15, "collect", sid)
	end
	stopTween()
end

local function getAliveNpc(model)
	local folder = Workspace:FindFirstChild("Ennemis")
	if not (folder and model and model:IsA("Model") and model:IsDescendantOf(folder)) then return end
	if Players:GetPlayerFromCharacter(model) then return end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or getPart(model)
	if root then return hum, root end
end

local function runAutoFarmNpc(sid)
	while isActive("farm", sid) do
		pcall(function()
			local _, _, myRoot = getChar()
			local folder = Workspace:FindFirstChild("Ennemis")
			if not (myRoot and folder) then return end

			local target, bestDist = nil, 300
			local seen = {}
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("Humanoid") and d.Parent and d.Parent:IsA("Model") and not seen[d.Parent] then
					seen[d.Parent] = true
					local _, r = getAliveNpc(d.Parent)
					if r then
						local dist = (r.Position - myRoot.Position).Magnitude
						if dist < bestDist then bestDist, target = dist, d.Parent end
					end
				end
			end

			while target and isActive("farm", sid) do
				local hum, npcRoot = getAliveNpc(target)
				local _, myHum, root = getChar()
				if not (hum and npcRoot) then break end
				if myHum and root then
					myHum.Sit, myHum.PlatformStand = false, false
					local cf = npcRoot.CFrame
					local pos = cf.Position - cf.LookVector * 4.5 + Vector3.new(0, 0.5, 0)
					local look = Vector3.new(cf.Position.X, pos.Y, cf.Position.Z)
					root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
					root.CFrame = (look - pos).Magnitude > 0.05 and CFrame.lookAt(pos, look) or (CFrame.new(pos) * cf.Rotation)
				end
				step()
			end
		end)
		waitCancel(0.1, "farm", sid)
	end
end

local function getMaxStamina()
	local ok, cfg = pcall(function()
		local fs = ReplicatedStorage:FindFirstChild("FruitSystem")
		local hc = fs and fs:FindFirstChild("HuntConfig")
		if hc and hc:IsA("ModuleScript") then
			return require(hc)
		end
	end)
	if ok and type(cfg) == "table" and type(cfg.STAMINA_BASE) == "number" then
		return math.max(cfg.STAMINA_BASE, 100)
	end
	return 100
end

local function refillStamina()
	local maxStamina = getMaxStamina()
	pcall(function()
		if (LocalPlayer:GetAttribute("Stamina") or 0) < maxStamina then
			LocalPlayer:SetAttribute("Stamina", maxStamina)
		end
	end)
end

local function runInfiniteStamina(sid)
	refillStamina()
	local conn = LocalPlayer:GetAttributeChangedSignal("Stamina"):Connect(function()
		if isActive("stamina", sid) then
			refillStamina()
		end
	end)

	while isActive("stamina", sid) do
		refillStamina()
		waitCancel(0.1, "stamina", sid)
	end

	conn:Disconnect()
end

refreshFruits()

for _, m in ipairs({ "Dropdown", "DropDown", "Select", "Selector" }) do
	if type(UI[m]) == "function" then
		local ok, ctrl = pcall(function()
			return UI[m](UI, "SelectFruit", "Select Fruit", fruitList, function(v)
				if type(v) == "table" then v = v.Value or v.Name or v.Text or v[1] end
				selectedFruit = (v and tostring(v) ~= "") and tostring(v) or ALL_FRUITS
			end)
		end)
		if ok then dropdownRef = ctrl; break end
	end
end

UI:Toggle("AutoCollect", "Auto Pickup Fruit", function(v)
	collectEnabled = v == true
	collectSid += 1
	if collectEnabled then
		refreshFruits()
		task.spawn(runAutoCollect, collectSid)
	else
		stopTween()
	end
end)

UI:Toggle("AutoFarmNpc", "Auto Farm NPC", function(v)
	farmEnabled = v == true
	farmSid += 1
	if farmEnabled then
		task.spawn(runAutoFarmNpc, farmSid)
	end
end)

UI:Toggle("InfiniteStamina", "Infinite Stamina", function(v)
	staminaEnabled = v == true
	staminaSid += 1
	if staminaEnabled then
		task.spawn(runInfiniteStamina, staminaSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
