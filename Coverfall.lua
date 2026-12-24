local ValueHatUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))()
local UI = ValueHatUI.Init("Coverfall")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ==================== Config ====================
local MIN_FOV = 20
local MAX_FOV = 200
local DEFAULT_FOV = 150

local MIN_AIMBOT_POWER = 0.05
local MAX_AIMBOT_POWER = 1.00
local DEFAULT_AIMBOT_POWER = 0.25

local AIM_PART = "Head"

local state = {
	aimbot = false,
	showFov = true,
	fovRadius = DEFAULT_FOV,
	aimbotPower = DEFAULT_AIMBOT_POWER,
	noclip = false,
}

local noclipConn = nil

-- ==================== FOV Circle ====================
local fovCircle = nil
if Drawing ~= nil then
	local ok, circle = pcall(function()
		return Drawing.new("Circle")
	end)
	if ok and circle then
		circle.Visible = false
		circle.Radius = state.fovRadius
		circle.Color = Color3.fromRGB(255, 255, 255)
		circle.Thickness = 1.5
		circle.NumSides = 64
		circle.Transparency = 0.85
		circle.Filled = false
		fovCircle = circle
	end
end

-- ==================== Helpers ====================
local function getChar()
	return LocalPlayer.Character
end

local function isValidTarget(plr)
	if not plr or plr == LocalPlayer then
		return false
	end
	return true
end

local function getTargetPart(plr)
	local char = plr.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local part = char:FindFirstChild(AIM_PART) or char:FindFirstChild("HumanoidRootPart")
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function getClosestTargetInFov()
	Camera = Workspace.CurrentCamera
	if not Camera then
		return nil
	end

	local screenCenter = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	local bestPart = nil
	local bestDist = state.fovRadius

	for _, plr in ipairs(Players:GetPlayers()) do
		if isValidTarget(plr) then
			local targetPart = getTargetPart(plr)
			if targetPart then
				local screenPos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
				if onScreen and screenPos.Z > 0 then
					local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
					if dist <= bestDist then
						bestDist = dist
						bestPart = targetPart
					end
				end
			end
		end
	end

	return bestPart
end

-- ==================== Noclip ====================
local function setCharacterCollide(char, canCollide)
	if not char then
		return
	end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") and desc.CanCollide ~= canCollide then
			desc.CanCollide = canCollide
		end
	end
end

local function setNoclipEnabled(enabled)
	state.noclip = enabled == true

	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end

	if not state.noclip then
		setCharacterCollide(getChar(), true)
		return
	end

	noclipConn = RunService.Stepped:Connect(function()
		if not state.noclip then
			return
		end
		setCharacterCollide(getChar(), false)
	end)
end

LocalPlayer.CharacterAdded:Connect(function(char)
	char:WaitForChild("HumanoidRootPart", 5)
	char:WaitForChild("Humanoid", 5)
	if state.noclip then
		setNoclipEnabled(true)
	end
end)

-- ==================== Aimbot Loop ====================
RunService.RenderStepped:Connect(function()
	Camera = Workspace.CurrentCamera
	if not Camera then
		return
	end

	if fovCircle then
		fovCircle.Position = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
		fovCircle.Radius = state.fovRadius
		fovCircle.Visible = state.aimbot and state.showFov
	end

	if not state.aimbot then
		return
	end

	local targetPart = getClosestTargetInFov()
	if targetPart then
		local desiredCFrame = CFrame.new(Camera.CFrame.Position, targetPart.Position)
		local alpha = math.clamp(state.aimbotPower, 0, 1)
		Camera.CFrame = Camera.CFrame:Lerp(desiredCFrame, alpha)
	end
end)

-- ==================== UI ====================
UI:Toggle("AimbotToggle", "Aimbot", function(enabled)
	state.aimbot = enabled == true
	if fovCircle and not state.aimbot then
		fovCircle.Visible = false
	end
end)

UI:Slider("AimbotPowerSlider", "Aimbot Power", MIN_AIMBOT_POWER, MAX_AIMBOT_POWER, DEFAULT_AIMBOT_POWER, function(value)
	state.aimbotPower = tonumber(value) or DEFAULT_AIMBOT_POWER
end)

UI:Toggle("ShowFovToggle", "Show FOV", function(enabled)
	state.showFov = enabled == true
	if fovCircle then
		fovCircle.Visible = state.aimbot and state.showFov
	end
end)

UI:Slider("FovSlider", "FOV", MIN_FOV, MAX_FOV, DEFAULT_FOV, function(value)
	state.fovRadius = tonumber(value) or DEFAULT_FOV
	if fovCircle then
		fovCircle.Radius = state.fovRadius
	end
end)

UI:Toggle("NoclipToggle", "Noclip", setNoclipEnabled)

UI:Status("Info", "YT & TikTok: ValueHat")
