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

    -- 📜 可滾動的元件容器
    local ContentContainer = Instance.new("ScrollingFrame")
    ContentContainer.Name = "ContentContainer"
    ContentContainer.Parent = MainFrame
    ContentContainer.BackgroundTransparency = 1
    ContentContainer.BorderSizePixel = 0
    ContentContainer.Position = UDim2.new(0, 0, 0, TITLE_HEIGHT)
    ContentContainer.Size = UDim2.new(1, 0, 1, -TITLE_HEIGHT)
    ContentContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
    ContentContainer.AutomaticCanvasSize = Enum.AutomaticSize.Y
    ContentContainer.ScrollBarThickness = 4
    ContentContainer.ScrollBarImageColor3 = Color3.fromRGB(0, 140, 255)
    ContentContainer.ScrollingDirection = Enum.ScrollingDirection.Y
    ContentContainer.ClipsDescendants = true
    ContentContainer.ZIndex = 3

    -- 📐 自動排版（選單展開時，下面的元件自動讓位）
    local ContentLayout = Instance.new("UIListLayout")
    ContentLayout.Parent = ContentContainer
    ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    ContentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    ContentLayout.Padding = UDim.new(0, 6)

    local ContentPad = Instance.new("UIPadding")
    ContentPad.Parent = ContentContainer
    ContentPad.PaddingTop = UDim.new(0, 10)
    ContentPad.PaddingBottom = UDim.new(0, 10)

    -- 建立順序 = 排列順序
    local orderCounter = 0
    ContentContainer.ChildAdded:Connect(function(child)
        if child:IsA("GuiObject") then
            orderCounter += 1
            child.LayoutOrder = orderCounter
        end
    end)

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
    local currentWidth = 220
    local manualHeight = nil
    local MIN_W, MAX_W = 200, 600
    local MIN_H, MAX_H = TITLE_HEIGHT + 60, 700
    local AUTO_MAX_H = 320

    local function autoHeight()
        return math.min(TITLE_HEIGHT + ContentLayout.AbsoluteContentSize.Y + 20, AUTO_MAX_H)
    end

    local function applySize(tween)
        local h = isCollapsed and TITLE_HEIGHT or (manualHeight or autoHeight())
        local mainSize = UDim2.new(0, currentWidth, 0, h)
        local shadowSize = UDim2.new(0, currentWidth + 50, 0, h + 50)
        if tween then
            local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            TweenService:Create(MainFrame, info, {Size = mainSize}):Play()
            TweenService:Create(Shadow, info, {Size = shadowSize}):Play()
        else
            MainFrame.Size = mainSize
            Shadow.Size = shadowSize
            syncShadow(mainSize)
        end
    end

    local function updateWindowHeight() end

    ContentLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        if not isCollapsed and not manualHeight then
            applySize(true)
        end
    end)

    -- ↘ 右下角縮放把手（無框）
    local ResizeHandle = Instance.new("TextButton")
    ResizeHandle.Name = "ResizeHandle"
    ResizeHandle.Parent = MainFrame
    ResizeHandle.BackgroundTransparency = 1
    ResizeHandle.BorderSizePixel = 0
    ResizeHandle.AnchorPoint = Vector2.new(1, 1)
    ResizeHandle.Position = UDim2.new(1, -3, 1, -3)
    ResizeHandle.Size = UDim2.new(0, 20, 0, 20)
    ResizeHandle.Font = Enum.Font.GothamBold
    ResizeHandle.Text = "◢"
    ResizeHandle.TextColor3 = Color3.fromRGB(255, 255, 255)
    ResizeHandle.TextTransparency = 0.2
    ResizeHandle.TextSize = 14
    ResizeHandle.AutoButtonColor = false
    ResizeHandle.ZIndex = 20

    local resizing, resizeInput, resizeStart, startW, startH = false, nil, nil, 0, 0

    ResizeHandle.InputBegan:Connect(function(input)
        if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not resizeInput then
            resizing = true
            resizeInput = input
            resizeStart = input.Position
            startW = MainFrame.AbsoluteSize.X
            startH = MainFrame.AbsoluteSize.Y
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input == resizeInput then
            resizing, resizeInput = false, nil
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if resizing and (input == resizeInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local dx = input.Position.X - resizeStart.X
            local dy = input.Position.Y - resizeStart.Y
            currentWidth = math.clamp(startW + dx, MIN_W, MAX_W)
            manualHeight = math.clamp(startH + dy, MIN_H, MAX_H)
            applySize(false)
        end
    end)

    ToggleCollapseBtn.MouseButton1Click:Connect(function()
        isCollapsed = not isCollapsed
        ResizeHandle.Visible = not isCollapsed
        applySize(true)
        ToggleCollapseBtn.Text = isCollapsed and "+" or "-"
    end)
    -- ==================== 🛠️ 自動排版元件庫 (固定大小 15) ====================

    local Library = {}
    local nextYPos = 10 

    -- 📂 選單：點開展開，裡面可放開關和按鈕
    function Library:Menu(name, text)
        local menuFrame = Instance.new("Frame")
        menuFrame.Name = name
        menuFrame.Parent = ContentContainer
        menuFrame.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
        menuFrame.BackgroundTransparency = 0.4
        menuFrame.Size = UDim2.new(0.9, 0, 0, 30)
        menuFrame.AutomaticSize = Enum.AutomaticSize.Y
        menuFrame.ZIndex = 4

        local mCorner = Instance.new("UICorner")
        mCorner.CornerRadius = UDim.new(0, 4)
        mCorner.Parent = menuFrame

        local mStroke = Instance.new("UIStroke")
        mStroke.Color = Color3.fromRGB(0, 120, 220)
        mStroke.Thickness = 1.5
        mStroke.Parent = menuFrame

        local mLayout = Instance.new("UIListLayout")
        mLayout.Parent = menuFrame
        mLayout.SortOrder = Enum.SortOrder.LayoutOrder
        mLayout.Padding = UDim.new(0, 4)

        local header = Instance.new("TextButton")
        header.Parent = menuFrame
        header.BackgroundTransparency = 1
        header.Size = UDim2.new(1, 0, 0, 30)
        header.Font = Enum.Font.GothamSemibold
        header.Text = "▶  " .. text
        header.TextColor3 = Color3.fromRGB(255, 255, 255)
        header.TextSize = 15
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.LayoutOrder = 1
        header.ZIndex = 5

        local hPad = Instance.new("UIPadding")
        hPad.PaddingLeft = UDim.new(0, 8)
        hPad.Parent = header

        local body = Instance.new("Frame")
        body.Parent = menuFrame
        body.BackgroundTransparency = 1
        body.Size = UDim2.new(1, 0, 0, 0)
        body.AutomaticSize = Enum.AutomaticSize.Y
        body.Visible = false
        body.LayoutOrder = 2
        body.ZIndex = 5

        local bLayout = Instance.new("UIListLayout")
        bLayout.Parent = body
        bLayout.SortOrder = Enum.SortOrder.LayoutOrder
        bLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        bLayout.Padding = UDim.new(0, 4)

        local bPad = Instance.new("UIPadding")
        bPad.PaddingBottom = UDim.new(0, 6)
        bPad.Parent = body

        local isOpen = false
        header.MouseButton1Click:Connect(function()
            isOpen = not isOpen
            body.Visible = isOpen
            header.Text = (isOpen and "▼  " or "▶  ") .. text
        end)

        local Menu = {}
        local order = 0

        function Menu:Button(bName, bText, callback)
            order += 1
            local frame = Instance.new("Frame")
            frame.Name = bName
            frame.Parent = body
            frame.LayoutOrder = order
            frame.BackgroundColor3 = Color3.fromRGB(22, 38, 68)
            frame.BackgroundTransparency = 0.3
            frame.Size = UDim2.new(0.92, 0, 0, 28)
            frame.ZIndex = 6

            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 4)
            c.Parent = frame

            local btn = Instance.new("TextButton")
            btn.Parent = frame
            btn.BackgroundTransparency = 1
            btn.Size = UDim2.new(1, 0, 1, 0)
            btn.Font = Enum.Font.GothamSemibold
            btn.Text = bText
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
            btn.TextSize = 15
            btn.ZIndex = 7

            btn.MouseButton1Click:Connect(function()
                local info = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                TweenService:Create(frame, info, {BackgroundColor3 = Color3.fromRGB(0, 140, 255), BackgroundTransparency = 0.2}):Play()
                task.delay(0.1, function()
                    TweenService:Create(frame, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(22, 38, 68), BackgroundTransparency = 0.3}):Play()
                end)
                if callback then callback() end
            end)
        end

        function Menu:Toggle(tName, tText, callback)
            order += 1
            local frame = Instance.new("Frame")
            frame.Name = tName
            frame.Parent = body
            frame.LayoutOrder = order
            frame.BackgroundColor3 = Color3.fromRGB(22, 38, 68)
            frame.BackgroundTransparency = 0.3
            frame.Size = UDim2.new(0.92, 0, 0, 28)
            frame.ZIndex = 6

            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, 4)
            c.Parent = frame

            local lbl = Instance.new("TextLabel")
            lbl.Parent = frame
            lbl.BackgroundTransparency = 1
            lbl.Position = UDim2.new(0, 8, 0, 0)
            lbl.Size = UDim2.new(1, -52, 1, 0)
            lbl.Font = Enum.Font.GothamSemibold
            lbl.Text = tText
            lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
            lbl.TextSize = 15
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.ZIndex = 7

            local sw = Instance.new("Frame")
            sw.Parent = frame
            sw.BackgroundColor3 = Color3.fromRGB(24, 40, 70)
            sw.BorderSizePixel = 0
            sw.Position = UDim2.new(1, -38, 0.5, -9)
            sw.Size = UDim2.new(0, 32, 0, 18)
            sw.ZIndex = 7

            local swc = Instance.new("UICorner")
            swc.CornerRadius = UDim.new(1, 0)
            swc.Parent = sw

            local knob = Instance.new("Frame")
            knob.Parent = sw
            knob.BackgroundColor3 = Color3.fromRGB(150, 180, 220)
            knob.BorderSizePixel = 0
            knob.Position = UDim2.new(0, 2, 0.5, -7)
            knob.Size = UDim2.new(0, 14, 0, 14)
            knob.ZIndex = 8

            local kc = Instance.new("UICorner")
            kc.CornerRadius = UDim.new(1, 0)
            kc.Parent = knob

            local state = false
            local click = Instance.new("TextButton")
            click.Parent = frame
            click.BackgroundTransparency = 1
            click.Size = UDim2.new(1, 0, 1, 0)
            click.Text = ""
            click.ZIndex = 9

            click.MouseButton1Click:Connect(function()
                state = not state
                local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                TweenService:Create(knob, info, {
                    Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
                    BackgroundColor3 = state and Color3.fromRGB(0, 220, 110) or Color3.fromRGB(150, 180, 220)
                }):Play()
                if callback then callback(state) end
            end)
        end

        return Menu
    end    function Library:Button(name, text, callback)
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
