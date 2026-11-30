-- =====================================================================
-- ⚡ VALUEHAT UI LIBRARY (Fixed TextSize 15, Title Auto-Scale - Part 1)
-- =====================================================================

local ValueHatUI = {}

function ValueHatUI.Init(titleText)
    local CoreGui = game:GetService("CoreGui")
    local TweenService = game:GetService("TweenService")
    local Players = game:GetService("Players")
    local UserInputService = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")
    local LocalPlayer = Players.LocalPlayer

    if CoreGui:FindFirstChild("TechCyberGui") then
        CoreGui.TechCyberGui:Destroy()
    end

    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "TechCyberGui"
    ScreenGui.Parent = CoreGui
    ScreenGui.ResetOnSpawn = false

    local TITLE_HEIGHT = 32
    local INITIAL_HEIGHT = TITLE_HEIGHT + 20 

    local Shadow = Instance.new("ImageLabel")
    Shadow.Name = "Shadow"
    Shadow.Parent = ScreenGui
    Shadow.BackgroundTransparency = 1
    Shadow.Image = "rbxassetid://6014261993"
    Shadow.ImageColor3 = Color3.fromRGB(0, 140, 255)
    Shadow.ImageTransparency = 0.35
    Shadow.ScaleType = Enum.ScaleType.Slice
    Shadow.SliceCenter = Rect.new(49, 49, 450, 450)
    Shadow.ZIndex = 0
    Shadow.Position = UDim2.new(0.5, -135, 0.5, -INITIAL_HEIGHT / 2 - 25)
    Shadow.Size = UDim2.new(0, 270, 0, INITIAL_HEIGHT + 50)

    local MainFrame = Instance.new("Frame")
    MainFrame.Name = "MainFrame"
    MainFrame.Parent = ScreenGui
    MainFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 26)
    MainFrame.BackgroundTransparency = 0.08
    MainFrame.BorderSizePixel = 0
    MainFrame.Position = UDim2.new(0.5, -110, 0.5, -INITIAL_HEIGHT / 2)
    MainFrame.Size = UDim2.new(0, 220, 0, INITIAL_HEIGHT)
    MainFrame.Active = true
    MainFrame.Draggable = false
    MainFrame.ClipsDescendants = true
    MainFrame.ZIndex = 1

    local UICorner = Instance.new("UICorner")
    UICorner.CornerRadius = UDim.new(0, 6)
    UICorner.Parent = MainFrame

    -- 🌟 均勻鋪滿粒子 + 旋轉 Emoji（固定直欄，只往上飄，頂部慢慢淡出）
    local BgAnimLayer = Instance.new("Frame")
    BgAnimLayer.Name = "BgAnimLayer"
    BgAnimLayer.Parent = MainFrame
    BgAnimLayer.BackgroundTransparency = 1
    BgAnimLayer.Position = UDim2.new(0, 0, 0, TITLE_HEIGHT)
    BgAnimLayer.Size = UDim2.new(1, 0, 1, -TITLE_HEIGHT)
    BgAnimLayer.ClipsDescendants = true
    BgAnimLayer.ZIndex = 2

    local rng = Random.new()
    local particles = {}
    local PARTICLE_COUNT = 18
    local EMOJI_COUNT = 9
    local TOTAL = PARTICLE_COUNT + EMOJI_COUNT
    local GUI_WIDTH = 220
    local lastH = 20

    -- 洗牌：X 與 Y 各自獨立配位，保證平均分佈、不聚堆
    local function shuffled(n)
        local t = {}
        for i = 1, n do t[i] = i end
        for i = n, 2, -1 do
            local j = rng:NextInteger(1, i)
            t[i], t[j] = t[j], t[i]
        end
        return t
    end

    local xSlots = shuffled(TOTAL)
    local ySlots = shuffled(TOTAL)

    local function slotX(idx, size)
        local slotW = GUI_WIDTH / TOTAL
        local x = (xSlots[idx] - 0.5) * slotW - size / 2
        return math.clamp(x, 0, GUI_WIDTH - size)
    end

    local function slotYFrac(idx)
        return (ySlots[idx] - 0.5) / TOTAL
    end

    for i = 1, PARTICLE_COUNT do
        local pSize = rng:NextInteger(5, 12)
        local dot = Instance.new("Frame")
        dot.Name = "BgDot_" .. i
        dot.Parent = BgAnimLayer
        dot.BackgroundColor3 = (i % 2 == 0) and Color3.fromRGB(0, 185, 255) or Color3.fromRGB(140, 200, 255)
        dot.BackgroundTransparency = rng:NextNumber(0.5, 0.75)
        dot.BorderSizePixel = 0
        dot.Size = UDim2.new(0, pSize, 0, pSize)
        dot.Position = UDim2.new(0, slotX(i, pSize), 0, slotYFrac(i) * lastH)
        dot.ZIndex = 2

        local dotCorner = Instance.new("UICorner")
        dotCorner.CornerRadius = UDim.new(1, 0)
        dotCorner.Parent = dot

        table.insert(particles, {
            kind = "dot",
            ui = dot,
            x = slotX(i, pSize),
            vy = -rng:NextNumber(30, 48),
            rotSpeed = 0,
            baseTrans = dot.BackgroundTransparency,
            phase = rng:NextNumber(0, math.pi * 2),
            speed = rng:NextNumber(1.4, 2.6)
        })
    end

    local emojiList = {"⚡", "📃", "💎"}

    for i = 1, EMOJI_COUNT do
        local idx = PARTICLE_COUNT + i
        local eSize = rng:NextInteger(14, 20)
        local icon = Instance.new("TextLabel")
        icon.Name = "BgEmoji_" .. i
        icon.Parent = BgAnimLayer
        icon.BackgroundTransparency = 1
        icon.Text = emojiList[((i - 1) % #emojiList) + 1]
        icon.TextColor3 = Color3.fromRGB(255, 255, 255)
        icon.TextScaled = true
        local stableTrans = rng:NextNumber(0.25, 0.42)
        icon.TextTransparency = stableTrans
        icon.Size = UDim2.new(0, eSize, 0, eSize)
        icon.Position = UDim2.new(0, slotX(idx, eSize), 0, slotYFrac(idx) * lastH)
        icon.Rotation = rng:NextInteger(0, 360)
        icon.ZIndex = 2

        local spinDir = (i % 2 == 0) and 1 or -1

        table.insert(particles, {
            kind = "emoji",
            ui = icon,
            x = slotX(idx, eSize),
            vy = -rng:NextNumber(28, 44),
            rotSpeed = spinDir * rng:NextNumber(65, 145),
            baseTrans = stableTrans,
            phase = rng:NextNumber(0, math.pi * 2),
            speed = rng:NextNumber(1.3, 2.4)
        })
    end

    task.spawn(function()
        local elapsed = 0
        while MainFrame.Parent do
            local rawDt = RunService.RenderStepped:Wait()
            local dt = math.min(rawDt, 0.05)
            elapsed += dt
            local h = math.max(BgAnimLayer.AbsoluteSize.Y, 1)

            -- 視窗長高時，Y 位置按比例拉開，維持均勻鋪滿
            if h > 40 and math.abs(h - lastH) > 0.5 then
                local ratio = h / lastH
                for _, p in ipairs(particles) do
                    p.ui.Position = UDim2.new(0, p.x, 0, p.ui.Position.Y.Offset * ratio)
                end
                lastH = h
            end

            local span = h + 18

            for _, p in ipairs(particles) do
                local curY = p.ui.Position.Y.Offset + p.vy * dt

                -- 循環包覆：保留原本的間距，不會在底部或頂部聚堆
                if curY <= -p.ui.Size.Y.Offset - 4 then
                    curY += span
                elseif curY > h + 14 then
                    curY -= span
                end

                p.ui.Position = UDim2.new(0, p.x, 0, curY)

                if p.rotSpeed ~= 0 then
                    p.ui.Rotation = (p.ui.Rotation + p.rotSpeed * dt) % 360
                end

                if p.kind == "emoji" then
                    local fadeZone = 28
                    if curY < fadeZone then
                        local t = 1 - math.clamp(curY / fadeZone, 0, 1)
                        p.ui.TextTransparency = p.baseTrans + (1 - p.baseTrans) * t
                    else
                        p.ui.TextTransparency = p.baseTrans
                    end
                else
                    local topFade = 0
                    if curY < 16 then
                        topFade = (1 - math.clamp(curY / 16, 0, 1)) * 0.35
                    end
                    local wave = math.sin(elapsed * p.speed + p.phase) * 0.1
                    p.ui.BackgroundTransparency = math.clamp(p.baseTrans + wave + topFade, 0.38, 0.95)
                end
            end
        end
    end)

    local UIStroke = Instance.new("UIStroke")
    UIStroke.Parent = MainFrame
    UIStroke.Color = Color3.fromRGB(0, 110, 230)
    UIStroke.Transparency = 0
    UIStroke.Thickness = 1.5

    local TitleBar = Instance.new("Frame")
    TitleBar.Parent = MainFrame
    TitleBar.BackgroundColor3 = Color3.fromRGB(16, 24, 44)
    TitleBar.BackgroundTransparency = 0.15
    TitleBar.Size = UDim2.new(1, 0, 0, TITLE_HEIGHT)
    TitleBar.ZIndex = 4

    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 6)
    TitleCorner.Parent = TitleBar

    local TitleStroke = Instance.new("UIStroke")
    TitleStroke.Parent = TitleBar
    TitleStroke.Color = Color3.fromRGB(0, 100, 200)
    TitleStroke.Transparency = 0.3
    TitleStroke.Thickness = 1

    local TitleLabel = Instance.new("TextLabel")
    TitleLabel.Parent = TitleBar
    TitleLabel.BackgroundTransparency = 1
    TitleLabel.Position = UDim2.new(0, 8, 0, 4)
    TitleLabel.Size = UDim2.new(0.7, 0, 1, -8)
    TitleLabel.Font = Enum.Font.LuckiestGuy
    TitleLabel.Text = titleText or "⚡ VALUEHAT"
    TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    TitleLabel.TextScaled = true -- 🌟 標題保持自動縮放
    TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
    TitleLabel.ZIndex = 5

    local function syncShadow(targetSize)
        Shadow.Position = UDim2.new(MainFrame.Position.X.Scale, MainFrame.Position.X.Offset - 25, MainFrame.Position.Y.Scale, MainFrame.Position.Y.Offset - 25)
        Shadow.Size = UDim2.new(targetSize.X.Scale, targetSize.X.Offset + 50, targetSize.Y.Scale, targetSize.Y.Offset + 50)
    end
    syncShadow(MainFrame.Size)

    local dragging, dragStart, startPos, activeInput = false, nil, nil, nil
    TitleBar.InputBegan:Connect(function(input)
        if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not activeInput then
            dragging, activeInput, dragStart, startPos = true, input, input.Position, MainFrame.Position
        end
    end)
    UserInputService.InputEnded:Connect(function(input) if input == activeInput then dragging, activeInput = false, nil end end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == activeInput then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            syncShadow(MainFrame.Size)
        end
    end)

    local ContentContainer = Instance.new("Frame")
    ContentContainer.Name = "ContentContainer"
    ContentContainer.Parent = MainFrame
    ContentContainer.BackgroundTransparency = 1
    ContentContainer.Position = UDim2.new(0, 0, 0, TITLE_HEIGHT)
    ContentContainer.Size = UDim2.new(1, 0, 1, -TITLE_HEIGHT)
    ContentContainer.ClipsDescendants = false
    ContentContainer.ZIndex = 3

    local ToggleCollapseBtn = Instance.new("TextButton")
    ToggleCollapseBtn.Parent = TitleBar
    ToggleCollapseBtn.BackgroundColor3 = Color3.fromRGB(20, 60, 130)
    ToggleCollapseBtn.BackgroundTransparency = 0.2
    ToggleCollapseBtn.Position = UDim2.new(1, -26, 0.5, -10)
    ToggleCollapseBtn.Size = UDim2.new(0, 20, 0, 20)
    ToggleCollapseBtn.Font = Enum.Font.GothamBold
    ToggleCollapseBtn.Text = "-"
    ToggleCollapseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    ToggleCollapseBtn.TextSize = 14
    ToggleCollapseBtn.ZIndex = 5

    local TCBRCorner = Instance.new("UICorner")
    TCBRCorner.CornerRadius = UDim.new(0, 4)
    TCBRCorner.Parent = ToggleCollapseBtn

    local isCollapsed = false
    local currentHeight = 10 

    local function updateWindowHeight(addedHeight)
        currentHeight = currentHeight + addedHeight + 6 
        local targetHeight = TITLE_HEIGHT + currentHeight + 10
        
        local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        if not isCollapsed then
            TweenService:Create(MainFrame, tweenInfo, {Size = UDim2.new(0, 220, 0, targetHeight)}):Play()
            TweenService:Create(Shadow, tweenInfo, {Size = UDim2.new(0, 270, 0, targetHeight + 50)}):Play()
        end
    end

    ToggleCollapseBtn.MouseButton1Click:Connect(function()
        isCollapsed = not isCollapsed
        local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local targetHeight = isCollapsed and TITLE_HEIGHT or (TITLE_HEIGHT + currentHeight + 10)
        
        TweenService:Create(MainFrame, tweenInfo, {Size = UDim2.new(0, 220, 0, targetHeight)}):Play()
        TweenService:Create(Shadow, tweenInfo, {Size = UDim2.new(0, 270, 0, targetHeight + 50)}):Play()
        ToggleCollapseBtn.Text = isCollapsed and "+" or "-"
    end)
    -- ==================== 🛠️ 自動排版元件庫 (固定大小 15) ====================

    local Library = {}
    local nextYPos = 10    function Library:Button(name, text, callback)
        local compHeight = 30
        local btnContainer = Instance.new("Frame")
        btnContainer.Name = name .. "_Container"
        btnContainer.Parent = ContentContainer
        btnContainer.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        btnContainer.BackgroundTransparency = 0.4
        btnContainer.Position = UDim2.new(0.05, 0, 0, nextYPos)
        btnContainer.Size = UDim2.new(0.9, 0, 0, compHeight)
        btnContainer.ZIndex = 4

        local containerCorner = Instance.new("UICorner")
        containerCorner.CornerRadius = UDim.new(0, 4)
        containerCorner.Parent = btnContainer

        local btnStroke = Instance.new("UIStroke")
        btnStroke.Parent = btnContainer
        btnStroke.Color = Color3.fromRGB(0, 120, 220)
        btnStroke.Thickness = 1.5

        local btn = Instance.new("TextButton")
        btn.Name = name
        btn.Parent = btnContainer
        btn.BackgroundTransparency = 1
        btn.Position = UDim2.new(0, 6, 0, 4)
        btn.Size = UDim2.new(1, -12, 1, -8)
        btn.Font = Enum.Font.GothamSemibold
        btn.Text = text
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.TextScaled = false
        btn.TextSize = 15
        btn.ZIndex = 5

        btn.MouseButton1Click:Connect(function()
            local flashInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            local resetInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            TweenService:Create(btnContainer, flashInfo, {
                BackgroundColor3 = Color3.fromRGB(0, 140, 255),
                BackgroundTransparency = 0.2
            }):Play()
            task.delay(0.1, function()
                TweenService:Create(btnContainer, resetInfo, {
                    BackgroundColor3 = Color3.fromRGB(16, 28, 52),
                    BackgroundTransparency = 0.4
                }):Play()
            end)
            if callback then callback() end
        end)

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    function Library:Toggle(name, text, callback)
        local compHeight = 30
        local toggleFrame = Instance.new("Frame")
        toggleFrame.Name = name
        toggleFrame.Parent = ContentContainer
        toggleFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        toggleFrame.BackgroundTransparency = 0.4
        toggleFrame.Position = UDim2.new(0.05, 0, 0, nextYPos)
        toggleFrame.Size = UDim2.new(0.9, 0, 0, compHeight)
        toggleFrame.ZIndex = 4

        local tfCorner = Instance.new("UICorner")
        tfCorner.CornerRadius = UDim.new(0, 4)
        tfCorner.Parent = toggleFrame

        local tfStroke = Instance.new("UIStroke")
        tfStroke.Parent = toggleFrame
        tfStroke.Color = Color3.fromRGB(0, 120, 220)
        tfStroke.Thickness = 1.5

        local label = Instance.new("TextLabel")
        label.Parent = toggleFrame
        label.BackgroundTransparency = 1
        label.Position = UDim2.new(0, 8, 0, 4)
        label.Size = UDim2.new(0.65, 0, 1, -8)
        label.Font = Enum.Font.GothamSemibold
        label.Text = text
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextScaled = false
        label.TextSize = 15
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 5

        local switchBg = Instance.new("Frame")
        switchBg.Parent = toggleFrame
        switchBg.BackgroundColor3 = Color3.fromRGB(24, 40, 70)
        switchBg.BackgroundTransparency = 0.25
        switchBg.BorderSizePixel = 0
        switchBg.Position = UDim2.new(1, -38, 0.5, -9)
        switchBg.Size = UDim2.new(0, 32, 0, 18)
        switchBg.ZIndex = 5

        local sbCorner = Instance.new("UICorner")
        sbCorner.CornerRadius = UDim.new(1, 0)
        sbCorner.Parent = switchBg

        local knob = Instance.new("Frame")
        knob.Parent = switchBg
        knob.BackgroundColor3 = Color3.fromRGB(150, 180, 220)
        knob.BorderSizePixel = 0
        knob.Position = UDim2.new(0, 2, 0.5, -7)
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.ZIndex = 6

        local knobCorner = Instance.new("UICorner")
        knobCorner.CornerRadius = UDim.new(1, 0)
        knobCorner.Parent = knob

        local state = false
        local clickBtn = Instance.new("TextButton")
        clickBtn.Parent = toggleFrame
        clickBtn.BackgroundTransparency = 1
        clickBtn.Size = UDim2.new(1, 0, 1, 0)
        clickBtn.Text = ""
        clickBtn.ZIndex = 7

        clickBtn.MouseButton1Click:Connect(function()
            state = not state
            local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            if state then
                TweenService:Create(switchBg, tweenInfo, {BackgroundColor3 = Color3.fromRGB(24, 40, 70)}):Play()
                TweenService:Create(knob, tweenInfo, {
                    Position = UDim2.new(1, -16, 0.5, -7), 
                    BackgroundColor3 = Color3.fromRGB(0, 220, 110)
                }):Play()
            else
                TweenService:Create(switchBg, tweenInfo, {BackgroundColor3 = Color3.fromRGB(24, 40, 70)}):Play()
                TweenService:Create(knob, tweenInfo, {
                    Position = UDim2.new(0, 2, 0.5, -7), 
                    BackgroundColor3 = Color3.fromRGB(150, 180, 220)
                }):Play()
            end
            callback(state)
        end)

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    function Library:Dropdown(name, text, options, callback)
        local compHeight = 30
        local dropFrame = Instance.new("Frame")
        dropFrame.Name = name
        dropFrame.Parent = ContentContainer
        dropFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        dropFrame.BackgroundTransparency = 0.4
        dropFrame.Position = UDim2.new(0.05, 0, 0, nextYPos)
        dropFrame.Size = UDim2.new(0.9, 0, 0, compHeight)
        dropFrame.ClipsDescendants = false
        dropFrame.ZIndex = 6

        local dfCorner = Instance.new("UICorner")
        dfCorner.CornerRadius = UDim.new(0, 4)
        dfCorner.Parent = dropFrame

        local dfStroke = Instance.new("UIStroke")
        dfStroke.Parent = dropFrame
        dfStroke.Color = Color3.fromRGB(0, 120, 220)
        dfStroke.Thickness = 1.5

        local label = Instance.new("TextLabel")
        label.Parent = dropFrame
        label.BackgroundTransparency = 1
        label.Position = UDim2.new(0, 8, 0, 4)
        label.Size = UDim2.new(1, -30, 1, -8)
        label.Font = Enum.Font.GothamSemibold
        label.Text = text .. ": " .. options[1]
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextScaled = false
        label.TextSize = 15
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 7

        local arrow = Instance.new("TextLabel")
        arrow.Parent = dropFrame
        arrow.BackgroundTransparency = 1
        arrow.Position = UDim2.new(1, -22, 0, 0)
        arrow.Size = UDim2.new(0, 20, 0, 30)
        arrow.Font = Enum.Font.GothamBold
        arrow.Text = "▼"
        arrow.TextColor3 = Color3.fromRGB(255, 255, 255)
        arrow.TextSize = 15
        arrow.ZIndex = 7

        local isOpen = false
        local optionHeight = 28
        local maxVisibleOptions = 4
        local totalListHeight = #options * optionHeight
        local maxListHeight = maxVisibleOptions * optionHeight
        local finalShowHeight = totalListHeight > maxListHeight and maxListHeight or totalListHeight
        local totalFrameHeight = 30 + finalShowHeight

        local listContainer = Instance.new("ScrollingFrame")
        listContainer.Parent = dropFrame
        listContainer.BackgroundColor3 = Color3.fromRGB(14, 24, 44)
        listContainer.BackgroundTransparency = 0.2
        listContainer.BorderSizePixel = 0
        listContainer.Position = UDim2.new(0, 0, 0, 30)
        listContainer.Size = UDim2.new(1, 0, 0, 0)
        listContainer.CanvasSize = UDim2.new(0, 0, 0, totalListHeight + 10)
        listContainer.ScrollBarThickness = 8
        listContainer.ScrollingDirection = Enum.ScrollingDirection.Y
        listContainer.AutomaticCanvasSize = Enum.AutomaticSize.None
        listContainer.Visible = false
        listContainer.ZIndex = 12

        local listStroke = Instance.new("UIStroke")
        listStroke.Parent = listContainer
        listStroke.Color = Color3.fromRGB(0, 120, 220)
        listStroke.Thickness = 1

        local uiListLayout = Instance.new("UIListLayout")
        uiListLayout.Parent = listContainer
        uiListLayout.SortOrder = Enum.SortOrder.LayoutOrder
        uiListLayout.Padding = UDim.new(0, 2)

        for i, opt in ipairs(options) do
            local optBtn = Instance.new("TextButton")
            optBtn.Parent = listContainer
            optBtn.BackgroundColor3 = Color3.fromRGB(22, 38, 68)
            optBtn.BackgroundTransparency = 0.3
            optBtn.BorderSizePixel = 0
            optBtn.Size = UDim2.new(1, -6, 0, optionHeight - 2)
            optBtn.Font = Enum.Font.Gotham
            optBtn.Text = opt
            optBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            optBtn.TextScaled = false
            optBtn.TextSize = 15
            optBtn.LayoutOrder = i
            optBtn.ZIndex = 13

            local optCorner = Instance.new("UICorner")
            optCorner.CornerRadius = UDim.new(0, 3)
            optCorner.Parent = optBtn

            optBtn.MouseButton1Click:Connect(function()
                label.Text = text .. ": " .. opt
                isOpen = false
                listContainer.Visible = false
                TweenService:Create(dropFrame, TweenInfo.new(0.2), {Size = UDim2.new(0.9, 0, 0, 30)}):Play()
                TweenService:Create(listContainer, TweenInfo.new(0.2), {Size = UDim2.new(1, 0, 0, 0)}):Play()
                arrow.Text = "▼"
                callback(opt)
            end)
        end

        local mainBtn = Instance.new("TextButton")
        mainBtn.Parent = dropFrame
        mainBtn.BackgroundTransparency = 1
        mainBtn.Size = UDim2.new(1, 0, 0, 30)
        mainBtn.Text = ""
        mainBtn.ZIndex = 8

        mainBtn.MouseButton1Click:Connect(function()
            isOpen = not isOpen
            local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            if isOpen then
                listContainer.Visible = true
                TweenService:Create(dropFrame, tweenInfo, {Size = UDim2.new(0.9, 0, 0, totalFrameHeight)}):Play()
                TweenService:Create(listContainer, tweenInfo, {Size = UDim2.new(1, 0, 0, finalShowHeight)}):Play()
                arrow.Text = "▲"
            else
                TweenService:Create(dropFrame, tweenInfo, {Size = UDim2.new(0.9, 0, 0, 30)}):Play()
                local tw = TweenService:Create(listContainer, tweenInfo, {Size = UDim2.new(1, 0, 0, 0)})
                tw:Play()
                tw.Completed:Wait()
                if not isOpen then listContainer.Visible = false end
                arrow.Text = "▼"
            end
        end)

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    function Library:Slider(name, text, min, max, default, callback)
        local compHeight = 40
        local sliderFrame = Instance.new("Frame")
        sliderFrame.Name = name
        sliderFrame.Parent = ContentContainer
        sliderFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        sliderFrame.BackgroundTransparency = 0.4
        sliderFrame.Position = UDim2.new(0.05, 0, 0, nextYPos)
        sliderFrame.Size = UDim2.new(0.9, 0, 0, compHeight)
        sliderFrame.ZIndex = 4

        local sfCorner = Instance.new("UICorner")
        sfCorner.CornerRadius = UDim.new(0, 4)
        sfCorner.Parent = sliderFrame

        local sfStroke = Instance.new("UIStroke")
        sfStroke.Parent = sliderFrame
        sfStroke.Color = Color3.fromRGB(0, 120, 220)
        sfStroke.Thickness = 1.5

        local label = Instance.new("TextLabel")
        label.Parent = sliderFrame
        label.BackgroundTransparency = 1
        label.Position = UDim2.new(0, 8, 0, 2)
        label.Size = UDim2.new(1, -16, 0, 16)
        label.Font = Enum.Font.GothamSemibold
        label.Text = text .. ": " .. default
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextScaled = false
        label.TextSize = 15
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 5

        local track = Instance.new("Frame")
        track.Parent = sliderFrame
        track.BackgroundColor3 = Color3.fromRGB(24, 40, 70)
        track.BackgroundTransparency = 0.25
        track.BorderSizePixel = 0
        track.Position = UDim2.new(0, 10, 0, 24)
        track.Size = UDim2.new(1, -20, 0, 6)
        track.ZIndex = 5

        local trackCorner = Instance.new("UICorner")
        trackCorner.CornerRadius = UDim.new(1, 0)
        trackCorner.Parent = track

        local fill = Instance.new("Frame")
        fill.Parent = track
        fill.BackgroundColor3 = Color3.fromRGB(0, 220, 110)
        fill.BorderSizePixel = 0
        local initialPercent = (default - min) / (max - min)
        fill.Size = UDim2.new(initialPercent, 0, 1, 0)
        fill.ZIndex = 6

        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(1, 0)
        fillCorner.Parent = fill

        local sliderKnob = Instance.new("Frame")
        sliderKnob.Parent = track
        sliderKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        sliderKnob.BorderSizePixel = 0
        sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
        sliderKnob.Position = UDim2.new(initialPercent, 0, 0.5, 0)
        sliderKnob.Size = UDim2.new(0, 14, 0, 14)
        sliderKnob.ZIndex = 7

        local knobCorner = Instance.new("UICorner")
        knobCorner.CornerRadius = UDim.new(1, 0)
        knobCorner.Parent = sliderKnob

        local sliderDragging = false
        local sliderInput = nil

        local function updateSlider(input)
            local pos = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            local value = math.floor(min + ((max - min) * pos))
            fill.Size = UDim2.new(pos, 0, 1, 0)
            sliderKnob.Position = UDim2.new(pos, 0, 0.5, 0)
            label.Text = text .. ": " .. value
            callback(value)
        end

        track.InputBegan:Connect(function(input)
            if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not sliderInput then
                sliderDragging = true
                sliderInput = input
                updateSlider(input)
            end
        end)
        UserInputService.InputEnded:Connect(function(input)
            if input == sliderInput then
                sliderDragging = false
                sliderInput = nil
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if sliderDragging and input == sliderInput then
                updateSlider(input)
            end
        end)

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    function Library:Input(name, titleText, placeholder, callback)
        local compHeight = 45
        local inputFrame = Instance.new("Frame")
        inputFrame.Name = name
        inputFrame.Parent = ContentContainer
        inputFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        inputFrame.BackgroundTransparency = 0.4
        inputFrame.Position = UDim2.new(0.05, 0, 0, nextYPos)
        inputFrame.Size = UDim2.new(0.9, 0, 0, compHeight)
        inputFrame.ZIndex = 4

        local ifCorner = Instance.new("UICorner")
        ifCorner.CornerRadius = UDim.new(0, 4)
        ifCorner.Parent = inputFrame

        local ifStroke = Instance.new("UIStroke")
        ifStroke.Parent = inputFrame
        ifStroke.Color = Color3.fromRGB(0, 120, 220)
        ifStroke.Thickness = 1.5

        local titleLabel = Instance.new("TextLabel")
        titleLabel.Parent = inputFrame
        titleLabel.BackgroundTransparency = 1
        titleLabel.Position = UDim2.new(0, 8, 0, 2)
        titleLabel.Size = UDim2.new(1, -16, 0, 16)
        titleLabel.Font = Enum.Font.GothamSemibold
        titleLabel.Text = titleText
        titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        titleLabel.TextScaled = false
        titleLabel.TextSize = 15
        titleLabel.TextXAlignment = Enum.TextXAlignment.Left
        titleLabel.ZIndex = 5

        local textBox = Instance.new("TextBox")
        textBox.Parent = inputFrame
        textBox.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
        textBox.BackgroundTransparency = 0.35
        textBox.BorderSizePixel = 0
        textBox.Position = UDim2.new(0, 6, 0, 20)
        textBox.Size = UDim2.new(1, -12, 0, 20)
        textBox.Font = Enum.Font.Gotham
        textBox.PlaceholderText = placeholder
        textBox.PlaceholderColor3 = Color3.fromRGB(180, 180, 180)
        textBox.Text = ""
        textBox.TextColor3 = Color3.fromRGB(255, 255, 255)
        textBox.TextScaled = false
        textBox.TextSize = 15
        textBox.TextXAlignment = Enum.TextXAlignment.Left
        textBox.ZIndex = 5

        local tbCorner = Instance.new("UICorner")
        tbCorner.CornerRadius = UDim.new(0, 3)
        tbCorner.Parent = textBox

        textBox.FocusLost:Connect(function(enterPressed)
            callback(textBox.Text, enterPressed)
        end)

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    function Library:Status(name, text)
        local compHeight = 22
        local statusContainer = Instance.new("Frame")
        statusContainer.Name = name .. "_Container"
        statusContainer.Parent = ContentContainer
        statusContainer.BackgroundColor3 = Color3.fromRGB(14, 22, 40)
        statusContainer.BackgroundTransparency = 0.45
        statusContainer.Position = UDim2.new(0.05, 0, 0, nextYPos)
        statusContainer.Size = UDim2.new(0.9, 0, 0, compHeight)
        statusContainer.ZIndex = 4

        local scCorner = Instance.new("UICorner")
        scCorner.CornerRadius = UDim.new(0, 4)
        scCorner.Parent = statusContainer

        local scStroke = Instance.new("UIStroke")
        scStroke.Parent = statusContainer
        scStroke.Color = Color3.fromRGB(0, 150, 255)
        scStroke.Thickness = 1.5

        local statusLabel = Instance.new("TextLabel")
        statusLabel.Name = name
        statusLabel.Parent = statusContainer
        statusLabel.BackgroundTransparency = 1
        statusLabel.Position = UDim2.new(0, 8, 0, 0)
        statusLabel.Size = UDim2.new(1, -16, 1, 0)
        statusLabel.Font = Enum.Font.Code
        statusLabel.Text = text
        statusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        statusLabel.TextScaled = false
        statusLabel.TextSize = 15
        statusLabel.TextXAlignment = Enum.TextXAlignment.Left
        statusLabel.ZIndex = 5

        updateWindowHeight(compHeight)
        nextYPos = nextYPos + compHeight + 6
    end

    return Library
end

return ValueHatUI
