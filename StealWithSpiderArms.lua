-- ==================== ValueHat Gui 5 初始化 ====================
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Steal With Spider Arms")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local selectedZoneIndex = 1
local autoStealEnabled = false
local autoHatchEnabled = false
local upgradeTrainerEnabled = false
local isRunningAutoSteal = false
local isRunningPutEggs = false
local isRunningAutoHatch = false
local isRunningUpgradeTrainer = false

-- 移動速度、停留時間與觸發半徑設定
local DEFAULT_TWEEN_SPEED = 200
local MIN_TWEEN_SPEED = 10
local MAX_TWEEN_SPEED = 5000
local tweenSpeed = DEFAULT_TWEEN_SPEED -- 預設每秒移動 200 Studs，可由輸入框自訂
local ARRIVAL_WAIT_TIME = 0.5 -- 到達蛋位置後停留等待 0.5 秒
local SAFE_ZONE_WAIT_TIME = 1.0 -- 回到 SafeZoneSign 後等待 1 秒再進行下一輪
local PUT_EGGS_DELAY = 0.25 -- Auto Steal 開啟時重複執行 PutEggs 的間隔（秒）
local HATCH_LOOP_DELAY = 0.35 -- Auto Hatch 每輪掃描間隔（秒）
local UPGRADE_TRAINER_DELAY = 0.3 -- Upgrade Trainer 觸發間隔（秒）
local PROMPT_RADIUS = 5       -- 觸發周圍 ProximityPrompt 的半徑（Studs）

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

local function getSafeZonePosition()
    local mapFolder = Workspace:FindFirstChild("Map")
    local safeZoneSign = mapFolder and mapFolder:FindFirstChild("SafeZoneSign", true)
    if not safeZoneSign then return nil end
    local pos = getObjectPosition(safeZoneSign)
    if pos then
        return pos + Vector3.new(0, 3, 0)
    end
    return nil
end

-- ==================== 區域 Floor 範圍判斷 ====================
local function getZoneFolder(zoneNum)
    local mapFolder = Workspace:FindFirstChild("Map")
    local courseFolder = mapFolder and mapFolder:FindFirstChild("Course")
    if not courseFolder then return nil end

    local prefix = "Zone" .. tostring(zoneNum) .. "_"
    for _, child in ipairs(courseFolder:GetChildren()) do
        if child.Name == ("Zone" .. tostring(zoneNum)) or string.sub(child.Name, 1, #prefix) == prefix then
            return child
        end
    end
    return nil
end

local function getZoneFloorParts(zoneNum)
    local zoneFolder = getZoneFolder(zoneNum)
    if not zoneFolder then return {} end

    local floorObj = zoneFolder:FindFirstChild("Floor", true)
    if not floorObj then return {} end

    local parts = {}
    if floorObj:IsA("BasePart") then
        table.insert(parts, floorObj)
    else
        for _, desc in ipairs(floorObj:GetDescendants()) do
            if desc:IsA("BasePart") then
                table.insert(parts, desc)
            end
        end
    end
    return parts
end

-- 判斷世界座標是否在指定 Floor Part 範圍內（XZ 水平邊界 + 上方 35 Studs 高度容差）
local function isPositionOnFloor(worldPos, floorParts)
    if not worldPos or #floorParts == 0 then return false end

    for _, part in ipairs(floorParts) do
        local localPos = part.CFrame:PointToObjectSpace(worldPos)
        local halfX = part.Size.X * 0.5 + 1.5
        local halfZ = part.Size.Z * 0.5 + 1.5
        local minY = -(part.Size.Y * 0.5 + 5)
        local maxY = (part.Size.Y * 0.5 + 35)

        if math.abs(localPos.X) <= halfX
            and math.abs(localPos.Z) <= halfZ
            and localPos.Y >= minY
            and localPos.Y <= maxY then
            return true
        end
    end

    return false
end

local function findEggInSelectedZone(zoneNum)
    local eggsFolder = Workspace:FindFirstChild("Eggs")
    if not eggsFolder then return nil end

    local floorParts = getZoneFloorParts(zoneNum)
    if #floorParts == 0 then
        warn(string.format("[Auto Steal] 找不到 Zone %d 的 Floor！", zoneNum))
        return nil
    end

    for _, egg in ipairs(eggsFolder:GetChildren()) do
        local eggPos = getObjectPosition(egg)
        if eggPos and isPositionOnFloor(eggPos, floorParts) then
            return egg, eggPos
        end
    end

    return nil
end

-- ==================== 固定速度 Tween 移動與 Prompt 觸發 ====================
local function tweenCharacterTo(targetPos)
    if not targetPos then return false end

    local ok, err = pcall(function()
        local myCharModel, root, humanoid = getCharacterRoot()
        if not myCharModel or not root then return end

        if humanoid and humanoid.Sit then
            humanoid.Sit = false
            task.wait()
        end

        local speed = math.clamp(tonumber(tweenSpeed) or DEFAULT_TWEEN_SPEED, MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
        local targetCF = CFrame.new(targetPos) * (root.CFrame - root.CFrame.Position)
        local distance = (root.Position - targetPos).Magnitude
        local duration = distance / speed

        for _, part in ipairs(myCharModel:GetDescendants()) do
            if part:IsA("BasePart") then
                part.AssemblyLinearVelocity = Vector3.zero
                part.AssemblyAngularVelocity = Vector3.zero
            end
        end

        local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
        local tween = TweenService:Create(root, tweenInfo, { CFrame = targetCF })
        local finished = false

        tween.Completed:Connect(function()
            finished = true
        end)

        tween:Play()
        while not finished do
            if not autoStealEnabled then
                tween:Cancel()
                break
            end
            task.wait()
        end

        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    if not ok then
        warn("[Auto Steal] Tween 移動錯誤: " .. tostring(err))
        return false
    end
    return true
end

local function firePromptSafe(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then return end
    pcall(function()
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            prompt:InputHoldBegin()
            task.wait(prompt.HoldDuration or 0)
            prompt:InputHoldEnd()
        end
    end)
end

local function getPromptWorldPosition(prompt)
    local parent = prompt.Parent
    if not parent then return nil end
    if parent:IsA("Attachment") then
        return parent.WorldPosition
    elseif parent:IsA("BasePart") then
        return parent.Position
    elseif parent:IsA("Model") then
        return getObjectPosition(parent)
    end
    return nil
end

local function triggerPromptsWithinRadius(centerPos, radius)
    if not centerPos then return 0 end
    local triggered = 0

    for _, desc in ipairs(Workspace:GetDescendants()) do
        if desc:IsA("ProximityPrompt") and desc.Enabled then
            local pos = getPromptWorldPosition(desc)
            if pos and (pos - centerPos).Magnitude <= radius then
                firePromptSafe(desc)
                triggered = triggered + 1
            end
        end
    end

    return triggered
end

-- ==================== Auto Steal 主循環與 PutEggs 並行循環 ====================
local function getPetActionRemote()
    local petGame = ReplicatedStorage:FindFirstChild("PetGame")
    local remotes = petGame and petGame:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild("Action")
end

local function firePutEggs()
    pcall(function()
        local actionRemote = getPetActionRemote()
        if actionRemote then
            actionRemote:FireServer("PutEggs")
        end
    end)
end

local function runPutEggsLoop()
    if isRunningPutEggs then return end
    isRunningPutEggs = true

    while autoStealEnabled do
        firePutEggs()
        task.wait(PUT_EGGS_DELAY)
    end

    isRunningPutEggs = false
end

local function syncAutoStealSubLoops()
    if autoStealEnabled and not isRunningPutEggs then
        task.spawn(runPutEggsLoop)
    end
end

local function runAutoStealStep()
    if isRunningAutoSteal then return end
    isRunningAutoSteal = true

    pcall(function()
        local _, root = getCharacterRoot()
        if not root then return end

        local targetEgg, eggPos = findEggInSelectedZone(selectedZoneIndex)
        if not targetEgg or not eggPos then
            return
        end

        local fallbackPos = root.Position

        print(string.format("[Auto Steal] 在 Zone %d 發現 %s，以速度 %d 前往...", selectedZoneIndex, targetEgg.Name, tweenSpeed))
        tweenCharacterTo(eggPos + Vector3.new(0, 3, 0))
        if not autoStealEnabled then return end

        -- 到達蛋位置後停留等待 0.5 秒，期間確保觸發周圍 5 Studs 內的 ProximityPrompt
        local elapsed = 0
        local totalTriggered = 0
        while elapsed < ARRIVAL_WAIT_TIME do
            if not autoStealEnabled then return end

            local _, curRoot = getCharacterRoot()
            local checkPos = curRoot and curRoot.Position or eggPos
            local count = triggerPromptsWithinRadius(checkPos, PROMPT_RADIUS)
            if count == 0 then
                count = triggerPromptsWithinRadius(eggPos, PROMPT_RADIUS)
            end
            if count > totalTriggered then
                totalTriggered = count
            end

            local step = math.min(0.1, ARRIVAL_WAIT_TIME - elapsed)
            task.wait(step)
            elapsed += step
        end

        local safePos = getSafeZonePosition() or fallbackPos
        print(string.format("[Auto Steal] 等待 %.1f 秒完成（觸發 %d 個 Prompt），以速度 %d 返回 SafeZoneSign...", ARRIVAL_WAIT_TIME, totalTriggered, tweenSpeed))
        if not autoStealEnabled then return end

        tweenCharacterTo(safePos)
        if not autoStealEnabled then return end

        print(string.format("[Auto Steal] 已返回 SafeZoneSign，等待 %.1f 秒後進行下一輪...", SAFE_ZONE_WAIT_TIME))
        task.wait(SAFE_ZONE_WAIT_TIME)
    end)

    isRunningAutoSteal = false
end

task.spawn(function()
    while true do
        if autoStealEnabled then
            syncAutoStealSubLoops()
            if not isRunningAutoSteal then
                runAutoStealStep()
                task.wait(0.1)
            else
                task.wait(0.1)
            end
        else
            task.wait(0.2)
        end
    end
end)

-- ==================== Auto Hatch 系統 ====================
local function getHatchActionRemote()
    return getPetActionRemote()
end

local function textMatchesLocalPlayer(rawText)
    if type(rawText) ~= "string" then return false end
    local trimmed = string.match(rawText, "^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then return false end

    local lowerText = string.lower(trimmed)
    local lowerName = string.lower(LocalPlayer.Name)
    local lowerDisplay = string.lower(LocalPlayer.DisplayName)

    if lowerText == lowerName or lowerText == lowerDisplay then
        return true
    end
    if string.find(lowerText, lowerName, 1, true) then
        return true
    end
    if lowerDisplay ~= "" and string.find(lowerText, lowerDisplay, 1, true) then
        return true
    end
    return false
end

local function doesBaseBelongToLocalPlayer(baseFolder)
    if not baseFolder then return false end

    local ownerTag = baseFolder:FindFirstChild("OwnerTag")
    local tagObj = ownerTag and ownerTag:FindFirstChild("Tag")
    local ownerNameObj = tagObj and tagObj:FindFirstChild("OwnerName")

    local searchRoots = {}
    if ownerNameObj then
        table.insert(searchRoots, ownerNameObj)
    elseif tagObj then
        table.insert(searchRoots, tagObj)
    elseif ownerTag then
        table.insert(searchRoots, ownerTag)
    end

    for _, rootObj in ipairs(searchRoots) do
        if rootObj:IsA("TextLabel") or rootObj:IsA("TextButton") or rootObj:IsA("TextBox") then
            if textMatchesLocalPlayer(rootObj.Text) then
                return true
            end
        end
        if rootObj:IsA("StringValue") and textMatchesLocalPlayer(rootObj.Value) then
            return true
        end
        for _, desc in ipairs(rootObj:GetDescendants()) do
            if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
                if textMatchesLocalPlayer(desc.Text) then
                    return true
                end
            elseif desc:IsA("StringValue") and textMatchesLocalPlayer(desc.Value) then
                return true
            end
        end
    end

    return false
end

local function findMyBaseFolder()
    local mapFolder = Workspace:FindFirstChild("Map")
    local basesFolder = mapFolder and mapFolder:FindFirstChild("Bases")
    if not basesFolder then return nil end

    for i = 1, 7 do
        local baseFolder = basesFolder:FindFirstChild("Base" .. tostring(i))
        if baseFolder and doesBaseBelongToLocalPlayer(baseFolder) then
            return baseFolder
        end
    end

    for _, child in ipairs(basesFolder:GetChildren()) do
        if doesBaseBelongToLocalPlayer(child) then
            return child
        end
    end

    return nil
end

local function runAutoHatchStep()
    if isRunningAutoHatch then return end
    isRunningAutoHatch = true

    pcall(function()
        local actionRemote = getHatchActionRemote()
        if not actionRemote then return end

        local myBase = findMyBaseFolder()
        if not myBase then return end

        local growingEggsFolder = myBase:FindFirstChild("GrowingEggs")
        if not growingEggsFolder then return end

        local eggModels = {}
        for _, child in ipairs(growingEggsFolder:GetChildren()) do
            if child:IsA("Model") then
                local num = tonumber(child.Name)
                if num then
                    table.insert(eggModels, { model = child, index = num })
                end
            end
        end

        table.sort(eggModels, function(a, b)
            return a.index < b.index
        end)

        for _, entry in ipairs(eggModels) do
            if not autoHatchEnabled then break end
            if entry.model and entry.model.Parent then
                actionRemote:FireServer("Hatch", entry.index)
                task.wait(0.08)
            end
        end
    end)

    isRunningAutoHatch = false
end

task.spawn(function()
    while true do
        if autoHatchEnabled and not isRunningAutoHatch then
            runAutoHatchStep()
            task.wait(HATCH_LOOP_DELAY)
        else
            task.wait(0.2)
        end
    end
end)

-- ==================== Upgrade Trainer 系統 ====================
local function getUpgradeTrainerRemote()
    local basesFolder = ReplicatedStorage:FindFirstChild("Bases")
    local remotesFolder = basesFolder and basesFolder:FindFirstChild("Remotes")
    return remotesFolder and remotesFolder:FindFirstChild("UpgradeTrainer")
end

local function runUpgradeTrainerStep()
    if isRunningUpgradeTrainer then return end
    isRunningUpgradeTrainer = true

    pcall(function()
        local remote = getUpgradeTrainerRemote()
        if remote then
            remote:FireServer()
        end
    end)

    isRunningUpgradeTrainer = false
end

task.spawn(function()
    while true do
        if upgradeTrainerEnabled and not isRunningUpgradeTrainer then
            runUpgradeTrainerStep()
            task.wait(UPGRADE_TRAINER_DELAY)
        else
            task.wait(0.2)
        end
    end
end)

-- ==================== UI 設定 ====================
local zoneOptions = {}
for i = 1, 12 do
    table.insert(zoneOptions, "Zone " .. tostring(i))
end

local function onZoneSelected(selected)
    if type(selected) == "number" then
        selectedZoneIndex = selected
    elseif type(selected) == "string" then
        local num = tonumber(string.match(selected, "%d+"))
        if num then
            selectedZoneIndex = num
        end
    end
    print("[Sele Zone] 已選擇 Zone " .. tostring(selectedZoneIndex))
end

local function onSpeedInput(val)
    local str = tostring(val or "")
    local num = tonumber(string.match(str, "%d+%.?%d*") or str)
    if num and num > 0 then
        tweenSpeed = math.clamp(math.floor(num + 0.5), MIN_TWEEN_SPEED, MAX_TWEEN_SPEED)
        print("[Tween Speed] 速度已設為: " .. tostring(tweenSpeed))
    else
        warn("[Tween Speed] 請輸入有效的正數速度，維持目前速度: " .. tostring(tweenSpeed))
    end
end

local function onAutoStealToggle(enabled)
    autoStealEnabled = enabled
    if enabled then
        syncAutoStealSubLoops()
        print(string.format("[Auto Steal] 已開啟（目標: Zone %d，速度: %d，等待: %.1fs，回安全區等: %.1fs，同步 PutEggs）", selectedZoneIndex, tweenSpeed, ARRIVAL_WAIT_TIME, SAFE_ZONE_WAIT_TIME))
    else
        print("[Auto Steal] 已關閉（PutEggs 已停止）")
    end
end

local function onAutoHatchToggle(enabled)
    autoHatchEnabled = enabled
    if enabled then
        print("[Auto Hatch] 已開啟")
    else
        print("[Auto Hatch] 已關閉")
    end
end

local function onUpgradeTrainerToggle(enabled)
    upgradeTrainerEnabled = enabled
    if enabled then
        print("[Upgrade Trainer] 已開啟")
    else
        print("[Upgrade Trainer] 已關閉")
    end
end

local function createSpeedInputBox()
    local methods = { "TextBox", "Input", "Textbox" }
    for _, methodName in ipairs(methods) do
        local fn = UI[methodName]
        if type(fn) == "function" then
            local ok = pcall(function()
                fn(UI, "TweenSpeedInput", "Tween Speed", tostring(DEFAULT_TWEEN_SPEED), onSpeedInput)
            end)
            if ok then return end
            pcall(function()
                fn(UI, "TweenSpeedInput", "Tween Speed", onSpeedInput)
            end)
            return
        end
    end
end

UI:Dropdown("SeleZoneDropdown", "Select Zone", zoneOptions, onZoneSelected)
createSpeedInputBox()
UI:Toggle("AutoStealToggle", "Auto Steal", onAutoStealToggle)
UI:Toggle("AutoHatchToggle", "Auto Hatch", onAutoHatchToggle)
UI:Toggle("UpgradeTrainerToggle", "Upgrade Trainer", onUpgradeTrainerToggle)
UI:Status("Status", "Tik Tok: ValueHat")

print("[ValueHat] Sele Zone, Speed InputBox, Auto Steal, Auto Hatch & Upgrade Trainer script loaded!")
