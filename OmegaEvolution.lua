local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/ValueHat-Script/Valuehat-script/refs/heads/main/ValueHatGui5.lua"))().Init("Omega Evolution")

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local selectedAreaName = nil
local autoStealEnabled = false
local isRunningAutoSteal = false
local processedTargets = setmetatable({}, { __mode = "k" })

local PROMPT_RADIUS = 8

local function equipBest()
    pcall(function()
        local network = ReplicatedStorage:FindFirstChild("Network")
        local equipBestRemote = network and network:FindFirstChild("Backpack: EquipBest")
        if equipBestRemote and equipBestRemote:IsA("RemoteFunction") then
            equipBestRemote:InvokeServer()
        end
    end)
end

local function getAreasFolder()
    local objectsFolder = Workspace:FindFirstChild("__OBJECTS")
    if objectsFolder and objectsFolder:FindFirstChild("Areas") then
        return objectsFolder.Areas
    end
    for _, desc in ipairs(Workspace:GetDescendants()) do
        if desc.Name == "Areas" and desc:FindFirstChild("GuardAreas") then
            return desc
        end
    end
    return nil
end

local function getGuardAreasFolder()
    local areasFolder = getAreasFolder()
    if areasFolder and areasFolder:FindFirstChild("GuardAreas") then
        return areasFolder.GuardAreas
    end
    return Workspace:FindFirstChild("GuardAreas", true)
end

local function getStartAreaObject()
    local areasFolder = getAreasFolder()
    if areasFolder and areasFolder:FindFirstChild("StartArea") then
        return areasFolder.StartArea
    end
    return Workspace:FindFirstChild("StartArea", true)
end

local function getTargetFolder34()
    local ok, children = pcall(function()
        return Workspace:GetChildren()
    end)
    if not ok or type(children) ~= "table" then
        return nil
    end
    return children[34]
end

local function getAreaNames()
    local guardAreas = getGuardAreasFolder()
    local names = {}
    if guardAreas then
        for _, child in ipairs(guardAreas:GetChildren()) do
            table.insert(names, child.Name)
        end
    end
    table.sort(names)
    return names
end

local function getCharacterRootAndCF()
    local charactersFolder = Workspace:FindFirstChild("Characters")
    local myChar = (charactersFolder and charactersFolder:FindFirstChild(LocalPlayer.Name)) or LocalPlayer.Character
    if not myChar then
        for _, desc in ipairs(Workspace:GetDescendants()) do
            if desc:IsA("Model") and desc.Name == LocalPlayer.Name and desc:FindFirstChildOfClass("Humanoid") then
                myChar = desc
                break
            end
        end
    end
    if not myChar then return nil, nil, nil end

    local humanoid = myChar:FindFirstChildOfClass("Humanoid")
    local root = myChar:FindFirstChild("HumanoidRootPart")
        or myChar:FindFirstChild("Torso")
        or myChar:FindFirstChild("UpperTorso")
        or (myChar:IsA("Model") and myChar.PrimaryPart)
        or myChar:FindFirstChildWhichIsA("BasePart", true)

    if not root then return myChar, nil, humanoid end
    return myChar, root.CFrame, humanoid
end

local function getObjectCFrameAndPos(obj)
    if not obj then return nil, nil end
    if obj:IsA("BasePart") then
        return obj.CFrame, obj.Position
    elseif obj:IsA("Model") or obj:IsA("WorldModel") then
        if obj.PrimaryPart then
            return obj.PrimaryPart.CFrame, obj.PrimaryPart.Position
        end
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        if part then
            return part.CFrame, part.Position
        end
        local pivot = obj:GetPivot()
        return pivot, pivot.Position
    else
        local part = obj:FindFirstChildWhichIsA("BasePart", true)
        if part then
            return part.CFrame, part.Position
        end
    end
    return nil, nil
end

local function teleportToCFrame(targetCF)
    if not targetCF then return false end
    local ok = pcall(function()
        local myChar, _, humanoid = getCharacterRootAndCF()
        if not myChar then return end

        local root = myChar:FindFirstChild("HumanoidRootPart")
            or myChar:FindFirstChild("Torso")
            or myChar:FindFirstChild("UpperTorso")
            or (myChar:IsA("Model") and myChar.PrimaryPart)
            or myChar:FindFirstChildWhichIsA("BasePart", true)
        if not root then return end

        if humanoid and humanoid.Sit then
            humanoid.Sit = false
            task.wait()
        end

        for _, desc in ipairs(myChar:GetDescendants()) do
            if desc:IsA("BasePart") then
                desc.AssemblyLinearVelocity = Vector3.zero
                desc.AssemblyAngularVelocity = Vector3.zero
            end
        end

        if myChar:IsA("Model") then
            myChar:PivotTo(targetCF)
        else
            root.CFrame = targetCF
        end
        root.CFrame = targetCF

        for _, desc in ipairs(myChar:GetDescendants()) do
            if desc:IsA("BasePart") then
                desc.AssemblyLinearVelocity = Vector3.zero
                desc.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end)
    return ok
end

local function getReturnCFrame(fallbackCF)
    local startArea = getStartAreaObject()
    if startArea then
        local cf, pos = getObjectCFrameAndPos(startArea)
        if cf and pos then
            return CFrame.new(pos + Vector3.new(0, 3, 0)) * (cf - cf.Position)
        end
    end
    return fallbackCF
end

local function getAreaParts(areaName)
    if not areaName then return {} end
    local guardAreas = getGuardAreasFolder()
    if not guardAreas then return {} end

    local areaObj = guardAreas:FindFirstChild(areaName)
    if not areaObj then return {} end

    local parts = {}
    if areaObj:IsA("BasePart") then
        table.insert(parts, areaObj)
    end
    for _, desc in ipairs(areaObj:GetDescendants()) do
        if desc:IsA("BasePart") then
            table.insert(parts, desc)
        end
    end
    return parts
end

local function isPositionInsidePartBounds(pos, part, padding)
    local pad = padding or 8
    local localPos = part.CFrame:PointToObjectSpace(pos)
    local halfX = part.Size.X * 0.5 + pad
    local halfY = part.Size.Y * 0.5 + pad
    local halfZ = part.Size.Z * 0.5 + pad
    return math.abs(localPos.X) <= halfX
        and math.abs(localPos.Y) <= halfY
        and math.abs(localPos.Z) <= halfZ
end

local function isModelInSelectedArea(modelPos, areaName)
    if not modelPos then return false end
    if not areaName or areaName == "" then
        return true
    end

    local areaParts = getAreaParts(areaName)
    if #areaParts == 0 then
        return true
    end

    for _, part in ipairs(areaParts) do
        if isPositionInsidePartBounds(modelPos, part, 12) then
            return true
        end
    end

    local sum = Vector3.zero
    for _, part in ipairs(areaParts) do
        sum += part.Position
    end
    local center = sum / #areaParts
    local maxRadius = 0
    for _, part in ipairs(areaParts) do
        local d = (part.Position - center).Magnitude + math.max(part.Size.X, part.Size.Z)
        if d > maxRadius then
            maxRadius = d
        end
    end

    return (modelPos - center).Magnitude <= math.max(maxRadius, 60)
end

local function triggerSingleNearbyPrompt(centerPos, radius)
    local closestPrompt = nil
    local closestDist = radius

    for _, desc in ipairs(Workspace:GetDescendants()) do
        if desc:IsA("ProximityPrompt") and desc.Enabled then
            local promptPos = nil
            local parent = desc.Parent
            if parent and parent:IsA("BasePart") then
                promptPos = parent.Position
            elseif parent and parent:IsA("Attachment") then
                promptPos = parent.WorldPosition
            elseif parent and parent:IsA("Model") then
                local _, p = getObjectCFrameAndPos(parent)
                promptPos = p
            end

            if promptPos then
                local dist = (promptPos - centerPos).Magnitude
                if dist <= closestDist then
                    closestDist = dist
                    closestPrompt = desc
                end
            end
        end
    end

    if closestPrompt then
        pcall(function()
            if fireproximityprompt then
                fireproximityprompt(closestPrompt)
            else
                closestPrompt:InputHoldBegin()
                task.wait(closestPrompt.HoldDuration > 0 and closestPrompt.HoldDuration or 0.05)
                closestPrompt:InputHoldEnd()
            end
        end)
        return true
    end

    return false
end

local function collectEggSlotCandidates(container)
    local candidates = {}
    if not container then return candidates end

    for _, desc in ipairs(container:GetDescendants()) do
        if desc:IsA("Model") then
            local _, p = getObjectCFrameAndPos(desc)
            if p then
                table.insert(candidates, desc)
            end
        end
    end

    if #candidates == 0 then
        for _, child in ipairs(container:GetChildren()) do
            local _, p = getObjectCFrameAndPos(child)
            if p then
                table.insert(candidates, child)
            end
        end
    end

    return candidates
end

local function findNextModelInArea()
    local targetFolder = getTargetFolder34()
    if not targetFolder then return nil end

    local sources = collectEggSlotCandidates(targetFolder)
    for _, itemObj in ipairs(sources) do
        if itemObj and itemObj.Parent and not processedTargets[itemObj] then
            local cf, pos = getObjectCFrameAndPos(itemObj)
            if cf and pos and isModelInSelectedArea(pos, selectedAreaName) then
                return {
                    obj = itemObj,
                    cf = cf,
                    pos = pos,
                }
            end
        end
    end

    return nil
end

local function runAutoStealLoop()
    if isRunningAutoSteal then return end
    isRunningAutoSteal = true

    while autoStealEnabled do
        pcall(function()
            local target = findNextModelInArea()
            if target and target.obj and target.obj.Parent then
                processedTargets[target.obj] = true

                local _, originCF = getCharacterRootAndCF()
                local targetCF = CFrame.new(target.pos + Vector3.new(0, 2.5, 0)) * (target.cf - target.cf.Position)

                teleportToCFrame(targetCF)
                task.wait(0.5)
                triggerSingleNearbyPrompt(target.pos, PROMPT_RADIUS)
                task.wait(0.1)

                local returnCF = getReturnCFrame(originCF)
                if returnCF then
                    teleportToCFrame(returnCF)
                end
            end
        end)
        task.wait(0.25)
    end

    isRunningAutoSteal = false
end

local areaList = getAreaNames()
if #areaList > 0 then
    selectedAreaName = areaList[1]
end

local function onSelectArea(areaName)
    selectedAreaName = areaName
    table.clear(processedTargets)
end

local function onAutoStealToggle(enabled)
    autoStealEnabled = enabled
    if enabled then
        table.clear(processedTargets)
        if not isRunningAutoSteal then
            task.spawn(runAutoStealLoop)
        end
    end
end

UI:Dropdown("SelectAreaDropdown", "Select Area", areaList, function(val)
    onSelectArea(val)
end)

UI:Toggle("AutoStealToggle", "Auto Steal", onAutoStealToggle)
UI:Button("EquipBestButton", "Equip Best", function()
    equipBest()
end)
UI:Status("Status", "Tik Tok: ValueHat")
