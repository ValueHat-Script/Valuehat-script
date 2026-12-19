local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("[GIFTSPLOSION] Ink game")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== Item ESP 設定 ====================
local ESP_REFRESH_DELAY = 0.25
local itemEspEnabled, itemEspSid = false, 0
local itemEspObjects = {}

-- ==================== AssemblyLinearVelocity Speed 設定 ====================
local velocitySpeed = 30
local velocityEnabled, velocitySid = false, 0

local function getCharRig(char)
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hrp:IsA("BasePart") and hum.Health > 0 then
		return hrp, hum
	end
	return nil
end

local function getModelAdornee(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return nil
	end
	if model.PrimaryPart and model.PrimaryPart:IsA("BasePart") then
		return model.PrimaryPart
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			return desc
		end
	end
	return nil
end

local function clearItemESP()
	for model, data in pairs(itemEspObjects) do
		if data then
			if data.highlight then
				pcall(function() data.highlight:Destroy() end)
			end
			if data.billboard then
				pcall(function() data.billboard:Destroy() end)
			end
		end
		itemEspObjects[model] = nil
	end
end

local function ensureItemESP(model, adornee)
	local data = itemEspObjects[model]
	if data then
		if data.highlight and data.highlight.Adornee ~= model then
			data.highlight.Adornee = model
		end
		if data.billboard and data.billboard.Adornee ~= adornee then
			data.billboard.Adornee = adornee
		end
		return data
	end

	local hl = Instance.new("Highlight")
	hl.Name = "ValueHat_ItemESP_Highlight"
	hl.FillColor = Color3.fromRGB(255, 200, 40)
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 0.55
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = model
	hl.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Name = "ValueHat_ItemESP_Tag"
	bb.Size = UDim2.fromOffset(150, 34)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = adornee
	bb.Parent = adornee

	local label = Instance.new("TextLabel")
	label.Name = "ItemLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 245, 160)
	label.TextStrokeTransparency = 0.25
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.TextWrapped = true
	label.Parent = bb

	data = {
		highlight = hl,
		billboard = bb,
		label = label,
	}
	itemEspObjects[model] = data
	return data
end

local function refreshItemESP()
	local folder = Workspace:FindFirstChild("Effects")
	if not folder then
		clearItemESP()
		return
	end

	local myHRP = select(1, getCharRig(LocalPlayer.Character))
	local activeModels = {}

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			local adornee = getModelAdornee(child)
			if adornee then
				activeModels[child] = true
				local data = ensureItemESP(child, adornee)
				if data and data.label then
					local distText = ""
					if myHRP then
						distText = string.format(" | %.0fm", (adornee.Position - myHRP.Position).Magnitude)
					end
					data.label.Text = string.format("%s%s", child.Name, distText)
				end
			end
		end
	end

	for model in pairs(itemEspObjects) do
		if not activeModels[model] then
			local data = itemEspObjects[model]
			if data then
				if data.highlight then pcall(function() data.highlight:Destroy() end) end
				if data.billboard then pcall(function() data.billboard:Destroy() end) end
			end
			itemEspObjects[model] = nil
		end
	end
end

local function runItemESP(sid)
	while itemEspEnabled and itemEspSid == sid do
		pcall(refreshItemESP)
		local waitUntil = os.clock() + ESP_REFRESH_DELAY
		repeat
			task.wait(0.05)
		until (not (itemEspEnabled and itemEspSid == sid)) or os.clock() >= waitUntil
	end
	clearItemESP()
end

local function runVelocitySpeed(sid)
	while velocityEnabled and velocitySid == sid do
		pcall(function()
			local hrp, hum = getCharRig(LocalPlayer.Character)
			if not (hrp and hum) then return end

			local moveDir = hum.MoveDirection
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(
				moveDir.X * velocitySpeed,
				vel.Y,
				moveDir.Z * velocitySpeed
			)
		end)

		RunService.Heartbeat:Wait()
	end
end

-- ==================== UI ====================
UI:Toggle("ItemESP", "Item ESP", function(v)
	itemEspEnabled = v == true
	itemEspSid += 1
	if itemEspEnabled then
		task.spawn(runItemESP, itemEspSid)
	else
		clearItemESP()
	end
end)

UI:Slider("VelocitySpeedSlider", "Speed", 20, 100, velocitySpeed, function(val)
	velocitySpeed = math.clamp(tonumber(val) or 30, 20, 100)
end)

UI:Toggle("VelocitySpeed", "Velocity Speed", function(v)
	velocityEnabled = v == true
	velocitySid += 1
	if velocityEnabled then
		task.spawn(runVelocitySpeed, velocitySid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
