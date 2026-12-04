local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Gold Hunters 2.0")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local autoDigEnabled = false
local isRunningAutoDig = false
local locationBeamIndex = 1

local PROMPT_RADIUS = 5
local DIG_WAIT = 0.25
local LOOP_DELAY = 0.3

local function getScanningStand()
	local scannerFolder = Workspace:FindFirstChild("[WGC Integration] Scanner")
	if not scannerFolder then
		scannerFolder = Workspace:FindFirstChild("[WGC Integration] Scanner", true)
	end
	if not scannerFolder then
		return nil
	end

	local podiums = scannerFolder:FindFirstChild("scanningpodiums")
		or scannerFolder:FindFirstChild("ScanningPodiums")
		or scannerFolder:FindFirstChild("scanningpodiums", true)
		or scannerFolder:FindFirstChild("ScanningPodiums", true)

	if podiums then
		local stand = podiums:FindFirstChild("ScanningStand") or podiums:FindFirstChild("ScanningStand", true)
		if stand then
			return stand
		end
	end

	return scannerFolder:FindFirstChild("ScanningStand", true)
end

local function getObjectCFrame(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") or obj:IsA("WorldModel") then
		if obj.PrimaryPart then
			return obj.PrimaryPart.CFrame
		end
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
		local ok, pivot = pcall(function()
			return obj:GetPivot()
		end)
		if ok and pivot then
			return pivot
		end
	else
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	end
	return nil
end

local function getLocationBeams()
	local beams = {}
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc.Name == "Location Beam" and getObjectCFrame(desc) ~= nil then
			table.insert(beams, desc)
		end
	end
	return beams
end

local function getPromptWorldPosition(prompt)
	local parent = prompt.Parent
	if not parent then
		return nil
	end
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Model") then
		local cf = getObjectCFrame(parent)
		return cf and cf.Position
	else
		local cf = getObjectCFrame(parent)
		if cf then
			return cf.Position
		end
		local part = parent:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.Position
		end
	end
	return nil
end

local function firePromptSafe(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
		return
	end
	pcall(function()
		if fireproximityprompt then
			fireproximityprompt(prompt)
		else
			prompt:InputHoldBegin()
			task.wait(math.clamp(prompt.HoldDuration or 0, 0, 0.2))
			prompt:InputHoldEnd()
		end
	end)
end

local function triggerPromptsWithinRadius(centerPos, radius)
	if not centerPos then
		return 0
	end
	local triggered = 0
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Enabled then
			local pos = getPromptWorldPosition(desc)
			if pos and (pos - centerPos).Magnitude <= radius then
				firePromptSafe(desc)
				triggered += 1
			end
		end
	end
	return triggered
end

local function triggerNearbyPrompts(fallbackPos, targetObj)
	if targetObj and targetObj.Parent then
		for _, desc in ipairs(targetObj:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Enabled then
				firePromptSafe(desc)
			end
		end
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local anchorPos = (root and root.Parent and root.Position) or fallbackPos

	triggerPromptsWithinRadius(anchorPos, PROMPT_RADIUS)
	if fallbackPos and anchorPos and (anchorPos - fallbackPos).Magnitude > 0.05 then
		triggerPromptsWithinRadius(fallbackPos, PROMPT_RADIUS)
	end
end

local function teleportToTarget(targetObj)
	local targetCF = getObjectCFrame(targetObj)
	if not targetCF then
		return nil
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root then
		return nil
	end

	local destCF = targetCF + Vector3.new(0, 3, 0)
	local ok = pcall(function()
		if humanoid and humanoid.Sit then
			humanoid.Sit = false
			task.wait()
		end
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end
		end
		root.CFrame = destCF
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)

	return ok and destCF.Position or nil
end

local function performScanOnce()
	local stand = getScanningStand()
	if not stand then
		return
	end

	local standCF = getObjectCFrame(stand)
	local standPos = standCF and standCF.Position
	local tpPos = teleportToTarget(stand)

	triggerNearbyPrompts(tpPos or standPos, stand)
end

local function runAutoDigLoop()
	if isRunningAutoDig then
		return
	end
	isRunningAutoDig = true

	while autoDigEnabled do
		local beams = getLocationBeams()
		if #beams > 0 then
			if locationBeamIndex > #beams then
				locationBeamIndex = 1
			end
			local targetBeam = beams[locationBeamIndex]
			locationBeamIndex += 1

			if targetBeam and targetBeam.Parent then
				local beamCF = getObjectCFrame(targetBeam)
				local beamPos = beamCF and beamCF.Position
				local tpPos = teleportToTarget(targetBeam)

				triggerNearbyPrompts(tpPos or beamPos, targetBeam)
				task.wait(DIG_WAIT)
				if autoDigEnabled then
					triggerNearbyPrompts(tpPos or beamPos, targetBeam)
				end
			end
		end

		task.wait(LOOP_DELAY)
	end

	isRunningAutoDig = false
end

local function onScanButtonClicked()
	task.spawn(performScanOnce)
end

local function onAutoDigToggle(state)
	autoDigEnabled = state
	if state and not isRunningAutoDig then
		task.spawn(runAutoDigLoop)
	end
end

UI:Button("ScanButton", "Scan", onScanButtonClicked)
UI:Toggle("AutoDigToggle", "Auto Dig", onAutoDigToggle)
UI:Status("Status", "Tik Tok: ValueHat")
