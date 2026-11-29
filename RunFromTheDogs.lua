-- ==================== ValueHat Gui 5 初始化 ====================
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Run From The Dogs")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local MIN_HIPHEIGHT = 0
local MAX_HIPHEIGHT = 10
local MIN_SPEED = 50
local MAX_SPEED = 100

local currentHipHeight = nil -- 拖動 Hipheight 滑桿後開始套用（0 ~ 10）
local currentSpeed = nil     -- 拖動 Speed 滑桿後開始套用（50 ~ 100）

-- ==================== 角色與座標輔助函數 ====================
local function getCharacterRoot()
    local charactersFolder = Workspace:FindFirstChild("Characters")
    local myName = LocalPlayer.Name
    local myCharModel = (charactersFolder and charactersFolder:FindFirstChild(myName)) or LocalPlayer.Character
    if not myCharModel then return nil, nil, nil end

    local humanoid = myCharModel:FindFirstChildOfClass("Humanoid")
    local root = myCharModel:FindFirstChild("HumanoidRootPart")
        or (myCharModel:IsA("Model") and myCharModel.PrimaryPart)
        or myCharModel:FindFirstChildWhichIsA("BasePart", true)

    return myCharModel, root, humanoid
end

local function getObjectPosition(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then
        return obj.Position
    elseif obj:IsA("Model") or obj:IsA("WorldModel") then
        if obj.PrimaryPart then
            return obj.PrimaryPart.Position
        end
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or obj:GetPivot().Position
    else
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end
end

local function teleportCharacterTo(targetPos)
    if not targetPos then return false end

    local ok, err = pcall(function()
        local myCharModel, root, humanoid = getCharacterRoot()
        if not myCharModel or not root then return end

        if humanoid and humanoid.Sit then
            humanoid.Sit = false
            task.wait()
        end

        for _, part in ipairs(myCharModel:GetDescendants()) do
            if part:IsA("BasePart") then
                part.AssemblyLinearVelocity = Vector3.zero
                part.AssemblyAngularVelocity = Vector3.zero
            end
        end

        local targetCF = CFrame.new(targetPos) * (root.CFrame - root.CFrame.Position)
        if myCharModel:IsA("Model") then
            myCharModel:PivotTo(targetCF)
        else
            root.CFrame = targetCF
        end
        root.CFrame = targetCF

        for _, part in ipairs(myCharModel:GetDescendants()) do
            if part:IsA("BasePart") then
                part.AssemblyLinearVelocity = Vector3.zero
                part.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end)

    if not ok then
        warn("[TP FinishLine] 傳送錯誤: " .. tostring(err))
        return false
    end
    return true
end

-- ==================== 持續維持 HipHeight 與 WalkSpeed ====================
local function applyCharacterStats()
    local _, _, humanoid = getCharacterRoot()
    if not humanoid then return end

    if currentHipHeight ~= nil and humanoid.HipHeight ~= currentHipHeight then
        humanoid.HipHeight = currentHipHeight
    end

    if currentSpeed ~= nil and humanoid.WalkSpeed ~= currentSpeed then
        humanoid.WalkSpeed = currentSpeed
    end
end

RunService.Heartbeat:Connect(function()
    if currentHipHeight ~= nil or currentSpeed ~= nil then
        pcall(applyCharacterStats)
    end
end)

-- ==================== TP FinishLine 功能 ====================
local function teleportToFinishLine()
    local mapFolder = Workspace:FindFirstChild("Map")
    local markersFolder = mapFolder and mapFolder:FindFirstChild("Markers")
    local finishLine = markersFolder and markersFolder:FindFirstChild("FinishLine")

    if not finishLine then
        warn("[TP FinishLine] 找不到 workspace.Map.Markers.FinishLine！")
        return
    end

    local targetPos = getObjectPosition(finishLine)
    if not targetPos then
        warn("[TP FinishLine] 無法取得 FinishLine 的座標！")
        return
    end

    if teleportCharacterTo(targetPos + Vector3.new(0, 3, 0)) then
        print("[TP FinishLine] 已傳送至 FinishLine！")
    end
end

-- ==================== UI 設定 ====================
local function onHipHeightChanged(val)
    local num = tonumber(val)
    if num ~= nil then
        currentHipHeight = math.clamp(num, MIN_HIPHEIGHT, MAX_HIPHEIGHT)
        applyCharacterStats()
        print("[Hipheight] 已設為: " .. tostring(currentHipHeight))
    end
end

local function onSpeedChanged(val)
    local num = tonumber(val)
    if num ~= nil then
        currentSpeed = math.clamp(math.floor(num + 0.5), MIN_SPEED, MAX_SPEED)
        applyCharacterStats()
        print("[Speed] 已設為: " .. tostring(currentSpeed))
    end
end

local _, _, initHumanoid = getCharacterRoot()
local defaultHipHeight = math.clamp(initHumanoid and initHumanoid.HipHeight or 2, MIN_HIPHEIGHT, MAX_HIPHEIGHT)

UI:Button("TPFinishLineBtn", "TP FinishLine", teleportToFinishLine)
UI:Slider("HipHeightSlider", "Hipheight", MIN_HIPHEIGHT, MAX_HIPHEIGHT, defaultHipHeight, onHipHeightChanged)
UI:Slider("SpeedSlider", "Speed", MIN_SPEED, MAX_SPEED, MIN_SPEED, onSpeedChanged)
UI:Status("Status", "Tik Tok: ValueHat")

print("[ValueHat] TP FinishLine, Hipheight (0~10) & Speed (50~100) script loaded!")
