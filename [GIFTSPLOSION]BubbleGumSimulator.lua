local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Bubble gum simulator")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Collect Presents 設定 ====================
local TELEPORT_DELAY = 3
local HEIGHT_OFFSET = 2.0

local collectPresentsEnabled, collectPresentsSid = false, 0

-- ==================== Collect Golden Gifts 設定 ====================
local GOLDEN_DELAY = 3
local GOLDEN_NAMES = { "GoldenGift1", "GoldenGift2", "GoldenGift3" }

local collectGoldenEnabled, collectGoldenSid = false, 0

-- ==================== Auto Give Gift 設定 ====================
local GIVE_GIFT_DELAY = 1.0
local GIVE_GIFT_HEIGHT_OFFSET = 2.0

local autoGiveGiftEnabled, autoGiveGiftSid = false, 0

-- ==================== TP Back 設定 ====================
local TP_BACK_POS = Vector3.new(87, 9, -29)
local TP_BACK_HEIGHT_OFFSET = 2.0

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getObjectPosition(obj)
	if not obj or not obj.Parent then return nil end

	if obj:IsA("BasePart") then
		return obj.Position
	end

	if obj:IsA("Model") then
		if obj.PrimaryPart then
			return obj.PrimaryPart.Position
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot().Position
		end)
		if ok and typeof(pivot) == "Vector3" then
			return pivot
		end
	end

	for _, desc in ipairs(obj:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc.Position
		end
	end

	return nil
end

local function getPresentObjects()
	local eventFolder = Workspace:FindFirstChild("RobloxEvent26")
	local presentsFolder = eventFolder and eventFolder:FindFirstChild("Presents")
	if not presentsFolder then return {} end

	local list = {}
	for _, child in ipairs(presentsFolder:GetChildren()) do
		if getObjectPosition(child) then
			table.insert(list, child)
		end
	end
	return list
end

local function getGoldenGiftObjects()
	local eventFolder = Workspace:FindFirstChild("RobloxEvent26")
	if not eventFolder then return {} end

	local list = {}
	for _, name in ipairs(GOLDEN_NAMES) do
		local obj = eventFolder:FindFirstChild(name)
		if obj and getObjectPosition(obj) then
			table.insert(list, obj)
		end
	end
	return list
end

local function getGiveGiftActivations()
	local christmasFolder = Workspace:FindFirstChild("Christmas26")
	local giveGiftsFolder = christmasFolder and christmasFolder:FindFirstChild("GiveGifts")
	if not giveGiftsFolder then return {} end

	local entries = {}
	for _, folder in ipairs(giveGiftsFolder:GetChildren()) do
		if folder:IsA("Folder") or folder:IsA("Model") then
			local activation = folder:FindFirstChild("Activation")
			if activation and getObjectPosition(activation) then
				table.insert(entries, {
					order = tonumber(folder.Name) or math.huge,
					name = folder.Name,
					target = activation,
				})
			end
		end
	end

	table.sort(entries, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.name < b.name
	end)

	local list = {}
	for _, entry in ipairs(entries) do
		table.insert(list, entry.target)
	end
	return list
end

local function teleportToPosition(hrp, hum, pos, heightOffset)
	if not (hrp and hum) then return end
	if hum.Sit then
		hum.Sit = false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, heightOffset or HEIGHT_OFFSET, 0))
end

local function waitWithSid(delaySec, isActiveFn)
	local waitUntil = os.clock() + delaySec
	repeat
		task.wait(0.1)
	until (not isActiveFn()) or os.clock() >= waitUntil
end

local function runCollectPresents(sid)
	while collectPresentsEnabled and collectPresentsSid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if myHRP and myHum then
			local presents = getPresentObjects()
			if #presents > 0 then
				for _, obj in ipairs(presents) do
					if not (collectPresentsEnabled and collectPresentsSid == sid) then
						break
					end
					local curHRP, curHum = getCharRig(LocalPlayer.Character)
					if not (curHRP and curHum) then
						break
					end
					local pos = getObjectPosition(obj)
					if pos then
						teleportToPosition(curHRP, curHum, pos, HEIGHT_OFFSET)
						waitWithSid(TELEPORT_DELAY, function()
							return collectPresentsEnabled and collectPresentsSid == sid
						end)
					end
				end
			else
				task.wait(0.3)
			end
		else
			task.wait(0.2)
		end
	end
end

local function runCollectGoldenGifts(sid)
	while collectGoldenEnabled and collectGoldenSid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if myHRP and myHum then
			local gifts = getGoldenGiftObjects()
			if #gifts > 0 then
				for _, obj in ipairs(gifts) do
					if not (collectGoldenEnabled and collectGoldenSid == sid) then
						break
					end
					local curHRP, curHum = getCharRig(LocalPlayer.Character)
					if not (curHRP and curHum) then
						break
					end
					local pos = getObjectPosition(obj)
					if pos then
						teleportToPosition(curHRP, curHum, pos, HEIGHT_OFFSET)
						waitWithSid(GOLDEN_DELAY, function()
							return collectGoldenEnabled and collectGoldenSid == sid
						end)
					end
				end
			else
				task.wait(0.3)
			end
		else
			task.wait(0.2)
		end
	end
end

local function runAutoGiveGift(sid)
	while autoGiveGiftEnabled and autoGiveGiftSid == sid do
		local myHRP, myHum = getCharRig(LocalPlayer.Character)
		if myHRP and myHum then
			local activations = getGiveGiftActivations()
			if #activations > 0 then
				for _, activation in ipairs(activations) do
					if not (autoGiveGiftEnabled and autoGiveGiftSid == sid) then
						break
					end
					local curHRP, curHum = getCharRig(LocalPlayer.Character)
					if not (curHRP and curHum) then
						break
					end
					local pos = getObjectPosition(activation)
					if pos then
						teleportToPosition(curHRP, curHum, pos, GIVE_GIFT_HEIGHT_OFFSET)
						waitWithSid(GIVE_GIFT_DELAY, function()
							return autoGiveGiftEnabled and autoGiveGiftSid == sid
						end)
					end
				end
			else
				task.wait(0.5)
			end
		else
			task.wait(0.2)
		end
	end
end

-- ==================== UI ====================
UI:Toggle("CollectPresents", "Collect Presents", function(v)
	collectPresentsEnabled = v == true
	collectPresentsSid += 1
	if collectPresentsEnabled then
		task.spawn(runCollectPresents, collectPresentsSid)
	end
end)

UI:Toggle("CollectGoldenGifts", "Collect Golden Gifts", function(v)
	collectGoldenEnabled = v == true
	collectGoldenSid += 1
	if collectGoldenEnabled then
		task.spawn(runCollectGoldenGifts, collectGoldenSid)
	end
end)

UI:Toggle("AutoGiveGift", "Auto Give Gift", function(v)
	autoGiveGiftEnabled = v == true
	autoGiveGiftSid += 1
	if autoGiveGiftEnabled then
		task.spawn(runAutoGiveGift, autoGiveGiftSid)
	end
end)

UI:Button("TPBack", "TP Back", function()
	local myHRP, myHum = getCharRig(LocalPlayer.Character)
	if myHRP and myHum then
		teleportToPosition(myHRP, myHum, TP_BACK_POS, TP_BACK_HEIGHT_OFFSET)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
