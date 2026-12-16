local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui7.lua"))().Init("Family zone")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local taskEnabled, taskSid = false, 0

local function getChar()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return hum, root
	end
end

local function getPart(obj)
	if not (obj and obj.Parent) then return end
	if obj:IsA("BasePart") then return obj end
	if obj:IsA("Model") and obj.PrimaryPart then return obj.PrimaryPart end
	return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function waitCancel(sec, sid)
	local t = os.clock() + (sec or 0)
	repeat
		RunService.Heartbeat:Wait()
	until (not (taskEnabled and taskSid == sid)) or os.clock() >= t
end

local function runCompleteTask(sid)
	while taskEnabled and taskSid == sid do
		pcall(function()
			local holidayQuest = Workspace:FindFirstChild("HolidayQuest")
			local collectibles = holidayQuest and holidayQuest:FindFirstChild("Collectibles")
			if not collectibles then return end

			local models = {}
			for _, obj in ipairs(collectibles:GetDescendants()) do
				if obj:IsA("Model") and obj.Parent and getPart(obj) then
					table.insert(models, obj)
				end
			end

			for _, model in ipairs(models) do
				if not (taskEnabled and taskSid == sid) then break end
				local hum, root = getChar()
				local part = getPart(model)
				if hum and root and part and part.Parent then
					hum.Sit, hum.PlatformStand = false, false
					root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
					root.CFrame = CFrame.new(part.Position + Vector3.new(0, 2, 0)) * root.CFrame.Rotation
					waitCancel(0.15, sid)
				end
			end
		end)
		waitCancel(0.2, sid)
	end
end

UI:Toggle("CompleteTask", "Complete Task", function(v)
	taskEnabled = v == true
	taskSid += 1
	if taskEnabled then
		task.spawn(runCompleteTask, taskSid)
	end
end)

UI:Status("Status", "YT & TikTok: ValueHat")
