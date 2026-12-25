local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local UI_URL = "https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"

local okFetch, src = pcall(function()
	return game:HttpGet(UI_URL)
end)
if not okFetch or type(src) ~= "string" or #src == 0 then
	warn("[The bleak] HttpGet failed:", src)
	return
end

local loader, loadErr = loadstring(src)
if not loader then
	warn("[The bleak] loadstring failed:", loadErr)
	return
end

local okMod, ValueHatUI = pcall(loader)
if not okMod or type(ValueHatUI) ~= "table" or type(ValueHatUI.Init) ~= "function" then
	warn("[The bleak] ValueHatGui7 invalid:", ValueHatUI)
	return
end

local okUI, UI = pcall(ValueHatUI.Init, "Sneaky thief")
if not okUI or not UI then
	warn("[The bleak] UI.Init failed:", UI)
	return
end

-- ==================== Config ====================
local ESP_FOLDER_NAME = "_ClientLooseLoot"
local UPDATE_INTERVAL = 0.25
local MAX_ESP_DISTANCE = 150 -- studs; hide Highlight & tag beyond this distance
local TP_HEIGHT_OFFSET = 3.5

local VAN_COLLIDER_PATH = { "Spawn", "Van", "Colliders", "HullCollider1" }

local RARITY_OPTIONS = {
	"Junk",
	"Common",
	"Uncommon",
	"Rare",
	"Exceptional",
}

local RARITY_COLORS = {
	junk = Color3.fromRGB(150, 150, 155),
	common = Color3.fromRGB(190, 195, 205),
	uncommon = Color3.fromRGB(85, 215, 115),
	rare = Color3.fromRGB(70, 155, 255),
	exceptional = Color3.fromRGB(255, 195, 50),
}
local DEFAULT_COLOR = Color3.fromRGB(235, 235, 245)

local state = {
	itemEsp = false,
	selectedRarity = "Junk",
	noclip = false,
	infJump = false,
}

local espEntries = {} -- [Model] = { highlight, billboard, label, conns }
local visitedLoot = setmetatable({}, { __mode = "k" }) -- [Model] = true (已傳送過的物品)
local folderConns = {}
local activeFolder = nil
local noclipConn = nil
local infJumpConn = nil
local originalCollide = {} -- [BasePart] = boolean

-- ==================== Helpers ====================
local function getInstanceByPath(root, pathList)
	local cur = root
	for _, name in ipairs(pathList) do
		cur = cur and cur:FindFirstChild(name)
		if not cur then
			return nil
		end
	end
	return cur
end

local function getModelRarity(model)
	local raw = model:GetAttribute("Rarity")
	if type(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

local function normalizeRarity(model)
	return getModelRarity(model) or "Unknown"
end

local function getRarityColor(rarity)
	local key = string.lower(tostring(rarity))
	return RARITY_COLORS[key] or DEFAULT_COLOR
end

local function formatLootName(model)
	return (model.Name:gsub("^LooseLoot_", ""):gsub("__", " "):gsub("_", " "))
end

local function getAdornee(model)
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

local function getOriginPosition()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

local function getInstancePosition(inst)
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		if ok and cf then
			return cf.Position
		end
	end
	local part = inst:FindFirstChildWhichIsA("BasePart", true)
	return part and part.Position or nil
end

local function getModelPosition(model)
	return getInstancePosition(model)
end

local function teleportCharacterTo(targetPos)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hrp or not hrp:IsA("BasePart") then
		warn("[The bleak] Character/HumanoidRootPart not found")
		return false
	end

	local dest = CFrame.new(targetPos + Vector3.new(0, TP_HEIGHT_OFFSET, 0))
	local okPivot = pcall(function()
		char:PivotTo(dest)
	end)
	if not okPivot then
		pcall(function()
			hrp.CFrame = dest
		end)
	end
	return true
end

local function setNoclipEnabled(enabled)
	state.noclip = enabled == true

	if state.noclip then
		if noclipConn then
			return
		end
		noclipConn = RunService.Stepped:Connect(function()
			if not state.noclip then
				return
			end
			local char = LocalPlayer.Character
			if not char then
				return
			end
			for _, desc in ipairs(char:GetDescendants()) do
				if desc:IsA("BasePart") then
					if originalCollide[desc] == nil then
						originalCollide[desc] = desc.CanCollide
					end
					if desc.CanCollide then
						desc.CanCollide = false
					end
				end
			end
		end)
	else
		if noclipConn then
			noclipConn:Disconnect()
			noclipConn = nil
		end
		for part, canCollide in pairs(originalCollide) do
			if part and part.Parent then
				pcall(function()
					part.CanCollide = canCollide
				end)
			end
		end
		table.clear(originalCollide)
	end
end

local function setInfJumpEnabled(enabled)
	state.infJump = enabled == true

	if state.infJump then
		if infJumpConn then
			return
		end
		infJumpConn = UserInputService.JumpRequest:Connect(function()
			if not state.infJump then
				return
			end
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end)
	else
		if infJumpConn then
			infJumpConn:Disconnect()
			infJumpConn = nil
		end
	end
end

local function resolveRaritySelection(raw)
	if type(raw) == "table" then
		raw = raw.Value or raw.Selected or raw.Option or raw[1]
	end
	if type(raw) == "number" then
		local idx = math.clamp(math.floor(raw), 1, #RARITY_OPTIONS)
		return RARITY_OPTIONS[idx]
	end
	if type(raw) == "string" then
		local lower = string.lower(raw:match("^%s*(.-)%s*$") or "")
		for _, opt in ipairs(RARITY_OPTIONS) do
			if string.lower(opt) == lower then
				return opt
			end
		end
	end
	return nil
end

local function findClosestLootByRarity(targetRarity)
	local folder = Workspace:FindFirstChild(ESP_FOLDER_NAME)
	if not folder then
		return nil, nil
	end

	local expected = string.lower(tostring(targetRarity or ""))
	if expected == "" then
		return nil, nil
	end

	local origin = getOriginPosition()
	local bestModel = nil
	local bestPos = nil
	local bestDist = math.huge

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and not visitedLoot[child] then
			local attr = getModelRarity(child)
			if attr and string.lower(attr) == expected then
				local pos = getModelPosition(child)
				if pos then
					local dist = (pos - origin).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestModel = child
						bestPos = pos
					end
				end
			end
		end
	end

	return bestModel, bestPos
end

local function teleportToRarityItem()
	local rarity = state.selectedRarity
	local model, targetPos = findClosestLootByRarity(rarity)
	if not model or not targetPos then
		warn(string.format("[The bleak] No unvisited Model with Rarity == '%s' in workspace.%s", tostring(rarity), ESP_FOLDER_NAME))
		return
	end
	visitedLoot[model] = true
	print(string.format("[The bleak] TP Item -> %s (Rarity=%s)", model.Name, tostring(getModelRarity(model))))
	teleportCharacterTo(targetPos)
end

local function teleportToVan()
	local collider = getInstanceByPath(Workspace, VAN_COLLIDER_PATH)
	if not collider then
		warn("[The bleak] workspace.Spawn.Van.Colliders.HullCollider1 not found")
		return
	end

	local targetPos = getInstancePosition(collider)
	if not targetPos then
		warn("[The bleak] Could not resolve position for HullCollider1")
		return
	end

	teleportCharacterTo(targetPos)
end

local function clearModelEsp(model)
	local entry = espEntries[model]
	if not entry then
		return
	end

	for _, conn in ipairs(entry.conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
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

	espEntries[model] = nil
end

local function clearAllEsp()
	for model in pairs(espEntries) do
		clearModelEsp(model)
	end
	for _, conn in ipairs(folderConns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(folderConns)
	activeFolder = nil
end

local function setEntryVisible(entry, visible)
	if entry.highlight and entry.highlight.Enabled ~= visible then
		entry.highlight.Enabled = visible
	end
	if entry.billboard and entry.billboard.Enabled ~= visible then
		entry.billboard.Enabled = visible
	end
end

local function updateEntryVisual(model, entry)
	local pos = getModelPosition(model)
	if not pos then
		setEntryVisible(entry, false)
		return
	end

	local dist = (pos - getOriginPosition()).Magnitude
	if dist > MAX_ESP_DISTANCE then
		setEntryVisible(entry, false)
		return
	end

	setEntryVisible(entry, true)

	local rarity = normalizeRarity(model)
	local color = getRarityColor(rarity)

	if entry.highlight then
		entry.highlight.FillColor = color
		entry.highlight.OutlineColor = color
	end

	if entry.label then
		entry.label.TextColor3 = color
		entry.label.Text = string.format("%s (%s)", formatLootName(model), rarity)
	end
end

local function ensureModelEsp(model)
	if not state.itemEsp or not model:IsA("Model") or not model.Parent then
		return
	end

	local entry = espEntries[model]
	if not entry then
		local adornee = getAdornee(model)
		if not adornee then
			return
		end

		local highlight = Instance.new("Highlight")
		highlight.Name = "ValueHat_ItemESP"
		highlight.Adornee = model
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.FillTransparency = 0.65
		highlight.OutlineTransparency = 0.1
		highlight.Enabled = false
		highlight.Parent = model

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "ValueHat_ItemESP_Tag"
		billboard.Adornee = adornee
		billboard.AlwaysOnTop = true
		billboard.Size = UDim2.new(0, 180, 0, 26)
		billboard.StudsOffset = Vector3.new(0, 2.2, 0)
		billboard.Enabled = false
		billboard.Parent = model

		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextStrokeTransparency = 0.25
		label.Parent = billboard

		local conns = {}
		table.insert(conns, model:GetAttributeChangedSignal("Rarity"):Connect(function()
			local cur = espEntries[model]
			if cur then
				updateEntryVisual(model, cur)
			end
		end))
		table.insert(conns, model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				clearModelEsp(model)
			end
		end))

		entry = {
			highlight = highlight,
			billboard = billboard,
			label = label,
			conns = conns,
		}
		espEntries[model] = entry
	end

	updateEntryVisual(model, entry)
end

local function bindFolder(folder)
	if activeFolder == folder and #folderConns > 0 then
		return
	end

	for _, conn in ipairs(folderConns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(folderConns)
	activeFolder = folder

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			ensureModelEsp(child)
		end
	end

	table.insert(folderConns, folder.ChildAdded:Connect(function(child)
		if state.itemEsp and child:IsA("Model") then
			task.defer(function()
				if state.itemEsp and child.Parent == folder then
					ensureModelEsp(child)
				end
			end)
		end
	end))

	table.insert(folderConns, folder.ChildRemoved:Connect(function(child)
		clearModelEsp(child)
	end))
end

local function addRarityDropdown()
	local onSelect = function(a, b)
		local resolved = resolveRaritySelection(a) or resolveRaritySelection(b)
		if resolved then
			state.selectedRarity = resolved
			print("[The bleak] Selected Rarity:", resolved)
		end
	end

	if type(UI.Dropdown) == "function" then
		local ok = pcall(function()
			UI:Dropdown("SelectRarityDropdown", "Select Rarity", RARITY_OPTIONS, onSelect)
		end)
		if ok then
			return
		end
	end

	if type(UI.Select) == "function" then
		local ok = pcall(function()
			UI:Select("SelectRarityDropdown", "Select Rarity", RARITY_OPTIONS, onSelect)
		end)
		if ok then
			return
		end
	end

	if type(UI.Button) == "function" then
		local idx = 1
		pcall(function()
			UI:Button("SelectRarityBtn", "Select Rarity: " .. RARITY_OPTIONS[idx], function()
				idx = (idx % #RARITY_OPTIONS) + 1
				state.selectedRarity = RARITY_OPTIONS[idx]
				print("[The bleak] Selected Rarity:", state.selectedRarity)
			end)
		end)
	end
end

-- ==================== Loop ====================
task.spawn(function()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		if not state.itemEsp then
			return
		end
		elapsed += dt
		if elapsed < UPDATE_INTERVAL then
			return
		end
		elapsed = 0

		local folder = Workspace:FindFirstChild(ESP_FOLDER_NAME)
		if not folder then
			return
		end

		bindFolder(folder)

		for model, entry in pairs(espEntries) do
			if not model.Parent then
				clearModelEsp(model)
			else
				updateEntryVisual(model, entry)
			end
		end
	end)
end)

-- ==================== UI ====================
UI:Toggle("ItemEspToggle", "Item ESP", function(enabled)
	state.itemEsp = enabled == true
	if state.itemEsp then
		local folder = Workspace:FindFirstChild(ESP_FOLDER_NAME)
		if folder then
			bindFolder(folder)
		end
	else
		clearAllEsp()
	end
end)

UI:Toggle("NoclipToggle", "Noclip", function(enabled)
	setNoclipEnabled(enabled)
end)

UI:Toggle("InfJumpToggle", "Inf Jump", function(enabled)
	setInfJumpEnabled(enabled)
end)

addRarityDropdown()

if type(UI.Button) == "function" then
	pcall(function()
		UI:Button("TpItemButton", "TP Item", function()
			teleportToRarityItem()
		end)
	end)
	pcall(function()
		UI:Button("TpVanButton", "TP Van", function()
			teleportToVan()
		end)
	end)
else
	warn("[The bleak] UI:Button not found in ValueHatGui7")
end

UI:Status("Info", "YT & TikTok: ValueHat")
