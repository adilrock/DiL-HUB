local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local player = S.player
local randomString = F.randomString

Hub.THEME = {
    BG = Color3.fromRGB(22, 25, 32),
    CARD = Color3.fromRGB(34, 39, 50),
    CARD_ROW = Color3.fromRGB(43, 49, 62),
    PRIMARY = Color3.fromRGB(0, 125, 255),
    CYAN_TEXT = Color3.fromRGB(56, 189, 248),
    SECONDARY = Color3.fromRGB(16, 195, 105),
    WARNING = Color3.fromRGB(240, 150, 20),
    DANGER = Color3.fromRGB(220, 50, 60),
    PURPLE = Color3.fromRGB(148, 88, 245),
    TEXT = Color3.fromRGB(245, 247, 250),
    SUBTEXT = Color3.fromRGB(180, 190, 205),
    PLACEHOLDER = Color3.fromRGB(135, 145, 160),
    LIGHT = Color3.fromRGB(30, 35, 45),
    DARK_LIGHT = Color3.fromRGB(52, 60, 76)
}
local THEME = Hub.THEME

local function getMinimizedLogo()
    if getcustomasset and isfile then
        if isfile(S.LOCAL_ICON_FILENAME) then
            local ok, res = pcall(getcustomasset, S.LOCAL_ICON_FILENAME)
            if ok and res and res ~= "" then return res, true end
        elseif isfile(S.SAVE_FOLDER .. "/" .. S.LOCAL_ICON_FILENAME) then
            local ok, res = pcall(getcustomasset, S.SAVE_FOLDER .. "/" .. S.LOCAL_ICON_FILENAME)
            if ok and res and res ~= "" then return res, true end
        end
    end
    return S.CUSTOM_ICON_ASSET_ID, false
end

local gui = Instance.new("ScreenGui")
gui.Name = randomString(math.random(11, 16))
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end)
gui.DisplayOrder = math.random(12500, 48000)
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function mountGuiSafely(targetGui)
    local mounted = false
    if type(gethui) == "function" then
        pcall(function()
            local hui = gethui()
            if hui then
                targetGui.Parent = hui
                mounted = (targetGui.Parent ~= nil)
            end
        end)
    end
    if not mounted then
        pcall(function()
            targetGui.Parent = Svc.CoreGui
            mounted = (targetGui.Parent ~= nil)
        end)
    end
    if not mounted then
        targetGui.Name = "TouchGui"
        targetGui.DisplayOrder = 15
        targetGui.Parent = player:WaitForChild("PlayerGui")
    end
end
mountGuiSafely(gui)

F.TrackConn(gui:GetPropertyChangedSignal("Enabled"):Connect(function()
    if Hub.Alive and not gui.Enabled then
        gui.Enabled = true
    end
end))

local espContainer = Instance.new("Folder", gui)
espContainer.Name = randomString(10)

UI.gui = gui
UI.espContainer = espContainer
UI.__headerUpgraded = true

local activeNotifs = {}

local function restackNotifications()
    for i = #activeNotifs, 1, -1 do
        local item = activeNotifs[i]
        if not item.frame or not item.frame.Parent then
            table.remove(activeNotifs, i)
        end
    end
    local count = #activeNotifs
    for idx, item in ipairs(activeNotifs) do
        if not item.closing and item.frame and item.frame.Parent then
            local slotOffset = (count - idx) * 60
            local targetPos = UDim2.new(1, -220, 0.82, -slotOffset)
            if item.tween then
                pcall(function() item.tween:Cancel() end)
            end
            local okTw, tw = pcall(function()
                return Svc.TweenService:Create(
                    item.frame,
                    TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    { Position = targetPos }
                )
            end)
            if okTw and tw then
                item.tween = tw
                tw:Play()
            else
                item.frame.Position = targetPos
            end
        end
    end
end

F.Notify = function(title, text, duration)
    if not Hub.Alive or not gui or not gui.Parent then return end
    task.spawn(function()
        local notifFrame = Instance.new("Frame", gui)
        notifFrame.Name = randomString(8)
        notifFrame.Size = UDim2.new(0, 205, 0, 54)
        notifFrame.Position = UDim2.new(1, 16, 0.82, 0)
        notifFrame.BackgroundColor3 = THEME.BG
        notifFrame.BorderSizePixel = 0
        notifFrame.ZIndex = 50
        Instance.new("UICorner", notifFrame).CornerRadius = UDim.new(0, 10)

        local stroke = Instance.new("UIStroke", notifFrame)
        stroke.Color = THEME.PRIMARY; stroke.Thickness = 1.4

        local tLabel = Instance.new("TextLabel", notifFrame)
        tLabel.Size = UDim2.new(1, -12, 0.4, 0); tLabel.Position = UDim2.new(0, 6, 0, 3)
        tLabel.Text = tostring(title or ""); tLabel.TextColor3 = THEME.CYAN_TEXT
        tLabel.Font = Enum.Font.GothamBold; tLabel.TextSize = 11; tLabel.BackgroundTransparency = 1
        tLabel.TextTruncate = Enum.TextTruncate.AtEnd; tLabel.ZIndex = 51

        local dLabel = Instance.new("TextLabel", notifFrame)
        dLabel.Size = UDim2.new(1, -12, 0.55, 0); dLabel.Position = UDim2.new(0, 6, 0.42, 0)
        dLabel.Text = tostring(text or ""); dLabel.TextColor3 = THEME.TEXT; dLabel.TextWrapped = true
        dLabel.Font = Enum.Font.Gotham; dLabel.TextSize = 9; dLabel.BackgroundTransparency = 1
        dLabel.ZIndex = 51

        if #activeNotifs >= 4 then
            local oldest = table.remove(activeNotifs, 1)
            if oldest then
                oldest.closing = true
                if oldest.tween then pcall(function() oldest.tween:Cancel() end) end
                if oldest.frame then pcall(function() oldest.frame:Destroy() end) end
            end
        end

        local entry = { frame = notifFrame, tween = nil, closing = false }
        table.insert(activeNotifs, entry)
        restackNotifications()

        task.wait(duration or 3)

        if not entry.closing then
            entry.closing = true
            for i = #activeNotifs, 1, -1 do
                if activeNotifs[i] == entry then
                    table.remove(activeNotifs, i)
                    break
                end
            end
            restackNotifications()
        end

        if notifFrame and notifFrame.Parent then
            if entry.tween then
                pcall(function() entry.tween:Cancel() end)
            end
            local curYScale = notifFrame.Position.Y.Scale
            local curYOff = notifFrame.Position.Y.Offset
            local exitPos = UDim2.new(1, 16, curYScale, curYOff)
            local okOut, outTw = pcall(function()
                return Svc.TweenService:Create(
                    notifFrame,
                    TweenInfo.new(0.36, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
                    { Position = exitPos }
                )
            end)
            if okOut and outTw then
                entry.tween = outTw
                outTw:Play()
                task.wait(0.38)
            end
            if notifFrame and notifFrame.Parent then
                pcall(function() notifFrame:Destroy() end)
            end
        end
    end)
end

local function getScreenBoundsForElement(guiObj)
    local cam = Svc.Workspace.CurrentCamera or S.camera
    local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)

    local screenOriginX, screenOriginY = 0, 0
    if gui and gui.Parent then
        screenOriginX = gui.AbsolutePosition.X
        screenOriginY = gui.AbsolutePosition.Y
    else
        local okIn, tlInset = pcall(function() return Svc.GuiService:GetGuiInset() end)
        if okIn and tlInset then
            screenOriginX = -tlInset.X
            screenOriginY = -tlInset.Y
        end
    end

    local absSize = guiObj.AbsoluteSize
    local isSmallIcon = (absSize.X <= 70 and absSize.Y <= 70)

    local minX = screenOriginX + (isSmallIcon and 4 or (-absSize.X + 75))
    local maxX = screenOriginX + (isSmallIcon and math.max(4, vp.X - absSize.X - 4) or (vp.X - 75))
    local minY = screenOriginY
    local maxY = screenOriginY + math.max(20, vp.Y - (isSmallIcon and (absSize.Y + 4) or 42))

    return minX, maxX, minY, maxY
end

F.clampGuiToViewport = function(guiObj)
    if not guiObj or not guiObj.Parent then return end
    local minX, maxX, minY, maxY = getScreenBoundsForElement(guiObj)

    local absPos = guiObj.AbsolutePosition
    local targetAbsX = math.clamp(absPos.X, minX, maxX)
    local targetAbsY = math.clamp(absPos.Y, minY, maxY)

    local deltaScreenX = targetAbsX - absPos.X
    local deltaScreenY = targetAbsY - absPos.Y

    if math.abs(deltaScreenX) > 0.5 or math.abs(deltaScreenY) > 0.5 then
        local curPos = guiObj.Position
        guiObj.Position = UDim2.new(
            curPos.X.Scale,
            curPos.X.Offset + deltaScreenX,
            curPos.Y.Scale,
            curPos.Y.Offset + deltaScreenY
        )
    end
end

F.makeDraggable = function(triggerObj, moveObj, onInteractCallback)
    moveObj = moveObj or triggerObj
    local activeDragInput = nil
    local dragStart, startPos, startAbsPos = nil, nil, nil

    triggerObj.InputBegan:Connect(function(input)
        if activeDragInput then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activeDragInput = input
            dragStart = input.Position
            startPos = moveObj.Position
            startAbsPos = moveObj.AbsolutePosition
            if onInteractCallback then onInteractCallback() end

            local stateConn
            stateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
                if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                    if activeDragInput == input then activeDragInput = nil end
                    if stateConn then stateConn:Disconnect() end
                end
            end)
        end
    end)

    F.TrackConn(Svc.UIS.InputChanged:Connect(function(input)
        if not activeDragInput then return end
        local isSameTouch = (input == activeDragInput)
        local isMouseMove = (activeDragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
        if not (isSameTouch or isMouseMove) then return end

        local minX, maxX, minY, maxY = getScreenBoundsForElement(moveObj)

        local rawDx = input.Position.X - dragStart.X
        local rawDy = input.Position.Y - dragStart.Y
        local clampedDx = math.clamp(startAbsPos.X + rawDx, minX, maxX) - startAbsPos.X
        local clampedDy = math.clamp(startAbsPos.Y + rawDy, minY, maxY) - startAbsPos.Y

        moveObj.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + clampedDx,
            startPos.Y.Scale,
            startPos.Y.Offset + clampedDy
        )
        if onInteractCallback then onInteractCallback() end
    end))

    F.TrackConn(Svc.UIS.InputEnded:Connect(function(input)
        if input == activeDragInput then
            activeDragInput = nil
        end
    end))
end

local MIN_MAIN_W, MIN_MAIN_H = 265, 240
local MAX_MAIN_W, MAX_MAIN_H = 540, 640

local isTouchDevice = Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled
local currentMainW = isTouchDevice and 286 or 290
local currentMainH = isTouchDevice and 350 or 415
local userManuallyResizedMain = false

local main = Instance.new("Frame", gui)
main.Name = randomString(10)
main.Size = UDim2.new(0, currentMainW, 0, currentMainH)
main.AnchorPoint = Vector2.new(0, 0)
main.BackgroundColor3 = THEME.BG
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)

local mainStroke = Instance.new("UIStroke", main)
mainStroke.Color = THEME.DARK_LIGHT; mainStroke.Thickness = 1.5

local uiScale = Instance.new("UIScale", main)
UI.main = main
UI.uiScale = uiScale

local function centerMainWindow()
    local sc = uiScale.Scale
    main.Position = UDim2.new(0.5, -math.floor((currentMainW * sc) * 0.5), 0.5, -math.floor((currentMainH * sc) * 0.5))
end

local logoAssetUrl, isLocalLogo = getMinimizedLogo()

local icon = Instance.new("TextButton", gui)
icon.Name = randomString(8)
icon.Size = UDim2.new(0, 48, 0, 48)
icon.Position = UDim2.new(0, 20, 0.5, -24)
icon.BackgroundColor3 = THEME.BG
icon.BackgroundTransparency = 1
icon.BorderSizePixel = 0
icon.Text = ""
icon.AutoButtonColor = false
icon.Visible = false
Instance.new("UICorner", icon).CornerRadius = UDim.new(0, 12)
UI.icon = icon

local iconFallbackTxt = Instance.new("TextLabel", icon)
iconFallbackTxt.Size = UDim2.new(1, 0, 1, 0)
iconFallbackTxt.BackgroundTransparency = 1
iconFallbackTxt.Text = "DiL"
iconFallbackTxt.TextColor3 = THEME.CYAN_TEXT
iconFallbackTxt.Font = Enum.Font.GothamBold
iconFallbackTxt.TextSize = 13
iconFallbackTxt.Visible = false

local iconImg = Instance.new("ImageLabel", icon)
iconImg.Size = UDim2.new(1, 0, 1, 0)
iconImg.Position = UDim2.new(0, 0, 0, 0)
iconImg.BackgroundTransparency = 1
iconImg.Image = logoAssetUrl
iconImg.ScaleType = Enum.ScaleType.Fit
iconImg.ZIndex = 2

local function isLogoTextureReady()
    if isLocalLogo then return true end
    if iconImg.IsLoaded then return true end
    local ok, sz = pcall(function() return iconImg.ContentImageSize end)
    if ok and typeof(sz) == "Vector2" and sz.X > 0 and sz.Y > 0 then
        return true
    end
    return false
end

local function hideIconFallback()
    iconFallbackTxt.Visible = false
    icon.BackgroundTransparency = 1
end

if not isLocalLogo then
    iconImg:GetPropertyChangedSignal("IsLoaded"):Connect(function()
        if isLogoTextureReady() then hideIconFallback() end
    end)
end

local baseResponsiveScale = 1.0

F.getFloatingScale = function()
    return math.min(baseResponsiveScale, 1.0)
end

local function getDynamicMaxMainDimensions()
    local cam = Svc.Workspace.CurrentCamera or S.camera
    local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
    local sc = math.max(uiScale.Scale, 0.5)
    local maxW = math.clamp(math.floor((vp.X - 16) / sc), MIN_MAIN_W, MAX_MAIN_W)
    local maxH = math.clamp(math.floor((vp.Y - 10) / sc), MIN_MAIN_H, MAX_MAIN_H)
    return maxW, maxH
end

local isFirstScaleInit = true
local function updateResponsiveScale()
    local cam = Svc.Workspace.CurrentCamera or S.camera
    S.camera = cam
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local minAxis = math.min(vp.X, vp.Y)

    if vp.Y < 520 or isTouchDevice then
        baseResponsiveScale = math.clamp(minAxis / 460, 0.78, 0.92)
        if not userManuallyResizedMain then
            currentMainW = 286
            currentMainH = math.clamp(math.floor((vp.Y * 0.78) / baseResponsiveScale), MIN_MAIN_H, 360)
        end
    elseif minAxis < 800 then
        baseResponsiveScale = 0.95
        if not userManuallyResizedMain then
            currentMainW = 288
            currentMainH = 395
        end
    else
        baseResponsiveScale = 1.02
        if not userManuallyResizedMain then
            currentMainW = 290
            currentMainH = 415
        end
    end

    uiScale.Scale = baseResponsiveScale
    local maxW, maxH = getDynamicMaxMainDimensions()
    currentMainW = math.clamp(currentMainW, MIN_MAIN_W, maxW)
    currentMainH = math.clamp(currentMainH, MIN_MAIN_H, maxH)
    main.Size = UDim2.new(0, currentMainW, 0, currentMainH)

    if isFirstScaleInit then
        isFirstScaleInit = false
        centerMainWindow()
    end

    if UI.chatScale then UI.chatScale.Scale = math.min(baseResponsiveScale, 1.0) end
    if UI.inspectScale then UI.inspectScale.Scale = math.min(baseResponsiveScale, 1.0) end

    task.defer(function()
        F.clampGuiToViewport(main)
        F.clampGuiToViewport(icon)
        if UI.chatWindow then F.clampGuiToViewport(UI.chatWindow) end
        if UI.inspectWindow then F.clampGuiToViewport(UI.inspectWindow) end
    end)
end
updateResponsiveScale()

local camViewportConn = nil
local function bindCameraViewport(cam)
    if camViewportConn then pcall(function() camViewportConn:Disconnect() end); camViewportConn = nil end
    if cam then
        camViewportConn = F.TrackConn(cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale))
    end
end
bindCameraViewport(S.camera)

F.TrackConn(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if Svc.Workspace.CurrentCamera then
        S.camera = Svc.Workspace.CurrentCamera
        updateResponsiveScale()
        bindCameraViewport(S.camera)
    end
end))

local mainResizeHandle = Instance.new("TextButton", main)
mainResizeHandle.Size = UDim2.new(0, 24, 0, 24)
mainResizeHandle.AnchorPoint = Vector2.new(1, 1)
mainResizeHandle.Position = UDim2.new(1, -2, 1, -2)
mainResizeHandle.BackgroundTransparency = 1
mainResizeHandle.Text = "◢"
mainResizeHandle.TextColor3 = THEME.CYAN_TEXT
mainResizeHandle.Font = Enum.Font.GothamBold
mainResizeHandle.TextSize = 14
mainResizeHandle.ZIndex = 25

local activeResizeInput, mainResizeStartPos, startMainSize = nil, nil, nil
mainResizeHandle.InputBegan:Connect(function(input)
    if activeResizeInput then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        activeResizeInput = input
        mainResizeStartPos = input.Position
        startMainSize = Vector2.new(currentMainW, currentMainH)
        userManuallyResizedMain = true

        local stateConn
        stateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                if activeResizeInput == input then activeResizeInput = nil end
                if stateConn then stateConn:Disconnect() end
            end
        end)
    end
end)

F.TrackConn(Svc.UIS.InputChanged:Connect(function(input)
    if not activeResizeInput then return end
    local isSame = (input == activeResizeInput) or (activeResizeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
    if not isSame then return end

    local delta = input.Position - mainResizeStartPos
    local sc = math.max(uiScale.Scale, 0.5)
    local maxW, maxH = getDynamicMaxMainDimensions()

    currentMainW = math.clamp(math.floor(startMainSize.X + (delta.X / sc)), MIN_MAIN_W, maxW)
    currentMainH = math.clamp(math.floor(startMainSize.Y + (delta.Y / sc)), MIN_MAIN_H, maxH)
    main.Size = UDim2.new(0, currentMainW, 0, currentMainH)
    F.clampGuiToViewport(main)
end))

F.TrackConn(Svc.UIS.InputEnded:Connect(function(input)
    if input == activeResizeInput then activeResizeInput = nil end
end))

local headerFrame = Instance.new("Frame", main)
headerFrame.Size = UDim2.new(1, -40, 0, 62)
headerFrame.BackgroundTransparency = 1
headerFrame.Active = true
F.makeDraggable(headerFrame, main)

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1, -80, 0, 24)
title.Position = UDim2.new(0, 40, 0, 6)
title.Text = "DiL HUB v1.0"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Center
title.TextYAlignment = Enum.TextYAlignment.Center
title.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
title.TextStrokeTransparency = 0.42
title.ZIndex = 5
UI.titleLabel = title

local min = Instance.new("TextButton", main)
min.AnchorPoint = Vector2.new(1, 0)
min.Size = UDim2.new(0, 24, 0, 24)
min.Position = UDim2.new(1, -8, 0, 6)
min.Text = "-"
min.BackgroundColor3 = THEME.PRIMARY
min.TextColor3 = Color3.new(1, 1, 1)
min.Font = Enum.Font.GothamBold
min.TextSize = 14
min.ZIndex = 6
Instance.new("UICorner", min).CornerRadius = UDim.new(0, 7)

local headerBadge = Instance.new("Frame", main)
headerBadge.Name = randomString(9)
headerBadge.Size = UDim2.new(1, -16, 0, 22)
headerBadge.Position = UDim2.new(0, 8, 0, 34)
headerBadge.BackgroundColor3 = Color3.fromRGB(10, 16, 26)
headerBadge.BackgroundTransparency = 0.04
headerBadge.BorderSizePixel = 0
headerBadge.Active = false
headerBadge.ZIndex = 4
Instance.new("UICorner", headerBadge).CornerRadius = UDim.new(0, 6)
local badgeStroke = Instance.new("UIStroke", headerBadge)
badgeStroke.Color = Color3.fromRGB(72, 202, 255)
badgeStroke.Thickness = 1.15
badgeStroke.Transparency = 0.28

local midSep = Instance.new("Frame", headerBadge)
midSep.AnchorPoint = Vector2.new(0.5, 0.5)
midSep.Size = UDim2.new(0, 1, 0, 12)
midSep.Position = UDim2.new(0.5, 0, 0.5, 0)
midSep.BackgroundColor3 = Color3.fromRGB(72, 202, 255)
midSep.BackgroundTransparency = 0.55
midSep.BorderSizePixel = 0
midSep.ZIndex = 5

local serverLabel = Instance.new("TextLabel", headerBadge)
serverLabel.Size = UDim2.new(0.5, -16, 1, 0)
serverLabel.Position = UDim2.new(0, 10, 0, 0)
serverLabel.BackgroundTransparency = 1
serverLabel.RichText = true
serverLabel.Font = Enum.Font.GothamBold
serverLabel.TextSize = 11
serverLabel.TextColor3 = Color3.fromRGB(245, 250, 255)
serverLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
serverLabel.TextStrokeTransparency = 0.18
serverLabel.TextXAlignment = Enum.TextXAlignment.Left
serverLabel.TextYAlignment = Enum.TextYAlignment.Center
serverLabel.TextWrapped = false
serverLabel.ZIndex = 5
UI.serverLabel = serverLabel

local playersLabel = Instance.new("TextLabel", headerBadge)
playersLabel.AnchorPoint = Vector2.new(1, 0)
playersLabel.Size = UDim2.new(0.5, -16, 1, 0)
playersLabel.Position = UDim2.new(1, -10, 0, 0)
playersLabel.BackgroundTransparency = 1
playersLabel.RichText = true
playersLabel.Font = Enum.Font.GothamBold
playersLabel.TextSize = 11
playersLabel.TextColor3 = Color3.fromRGB(245, 250, 255)
playersLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
playersLabel.TextStrokeTransparency = 0.18
playersLabel.TextXAlignment = Enum.TextXAlignment.Right
playersLabel.TextYAlignment = Enum.TextYAlignment.Center
playersLabel.TextWrapped = false
playersLabel.ZIndex = 5

F.updateServerHeaderInfo = function()
    if not serverLabel or not serverLabel.Parent then return end
    local curP = #Svc.Players:GetPlayers()
    local maxP = tonumber(Svc.Players.MaxPlayers) or 0
    local countHex = (maxP > 0 and (curP / maxP) >= 0.85) and "#FFD84D" or "#4DFF88"
    local sid = tostring(S.serverId or "Unknown")
    local fontSz = (headerBadge.AbsoluteSize.X > 0 and headerBadge.AbsoluteSize.X < 272) and 10 or 11
    serverLabel.TextSize = fontSz
    playersLabel.TextSize = fontSz
    serverLabel.Text = string.format('<font color="#7DD3FC">ID:</font> <font color="#FFFFFF">%s</font>', sid)
    playersLabel.Text = string.format('<font color="#7DD3FC">PLAYERS:</font> <font color="%s">%d/%d</font>', countHex, curP, maxP)
end
F.updateServerHeaderInfo()
task.defer(F.updateServerHeaderInfo)

F.TrackConn(headerBadge:GetPropertyChangedSignal("AbsoluteSize"):Connect(F.updateServerHeaderInfo))
F.TrackConn(Svc.Players.PlayerAdded:Connect(function() task.defer(F.updateServerHeaderInfo) end))
F.TrackConn(Svc.Players.PlayerRemoving:Connect(function() task.defer(F.updateServerHeaderInfo) end))

local iconPressPos = nil
local iconWasDragged = false

icon.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        iconPressPos = input.Position
        iconWasDragged = false
    end
end)
F.TrackConn(Svc.UIS.InputChanged:Connect(function(input)
    if iconPressPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        if (input.Position - iconPressPos).Magnitude > 10 then
            iconWasDragged = true
        end
    end
end))
F.TrackConn(Svc.UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        task.defer(function() iconPressPos = nil end)
    end
end))
F.makeDraggable(icon, icon)

min.MouseButton1Click:Connect(function()
    main.Visible = false
    hideIconFallback()
    icon.Visible = true
    F.clampGuiToViewport(icon)

    if not isLocalLogo then
        task.delay(1.5, function()
            if Hub.Alive and icon and icon.Visible and not isLogoTextureReady() then
                iconFallbackTxt.Visible = true
                icon.BackgroundTransparency = 0.15
            end
        end)
    end
end)

icon.MouseButton1Click:Connect(function()
    if iconWasDragged then
        iconWasDragged = false
        return
    end
    main.Visible = true
    icon.Visible = false
    F.clampGuiToViewport(main)
end)

F.TrackConn(Svc.UIS.InputBegan:Connect(function(input, gpe)
    if not gpe and input.KeyCode == Enum.KeyCode.RightControl then
        if main.Visible then
            main.Visible = false
            hideIconFallback()
            icon.Visible = true
            F.clampGuiToViewport(icon)
        else
            centerMainWindow()
            main.Visible = true
            icon.Visible = false
            F.clampGuiToViewport(main)
        end
    end
end))

local tabs = Instance.new("Frame", main)
tabs.Size = UDim2.new(1, 0, 0, 30)
tabs.Position = UDim2.new(0, 0, 0, 62)
tabs.BackgroundColor3 = THEME.LIGHT
tabs.BorderSizePixel = 0
UI.tabs = tabs

local pages = Instance.new("Frame", main)
pages.Size = UDim2.new(1, 0, 1, -96)
pages.Position = UDim2.new(0, 0, 0, 94)
pages.BackgroundTransparency = 1
UI.pages = pages

local tabEntries = {}

local function refreshTabLayout()
    local total = #tabEntries
    if total == 0 then return end
    local wScale = 1 / total
    local fontSz = (total > 4) and 9 or 10
    for idx, item in ipairs(tabEntries) do
        item.btn.Size = UDim2.new(wScale, 0, 1, 0)
        item.btn.Position = UDim2.new((idx - 1) * wScale, 0, 0, 0)
        item.btn.TextSize = fontSz
    end
end

F.switchTab = function(targetKey)
    for idx, item in ipairs(tabEntries) do
        local isMatch = (item.name == targetKey) or (idx == targetKey) or (item.page == targetKey)
        item.page.Visible = isMatch
        item.btn.BackgroundColor3 = isMatch and THEME.PRIMARY or THEME.CARD
        item.btn.TextColor3 = isMatch and Color3.new(1, 1, 1) or THEME.SUBTEXT
    end
end

F.registerTab = function(tabName, exactCanvasY)
    local key = tostring(tabName)
    if Hub.Tabs[key] then
        if exactCanvasY then
            Hub.Tabs[key].CanvasSize = UDim2.new(0, 0, 0, exactCanvasY)
        end
        return Hub.Tabs[key]
    end

    local b = Instance.new("TextButton", tabs)
    b.Text = key
    b.BackgroundColor3 = THEME.CARD
    b.TextColor3 = THEME.SUBTEXT
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.BorderSizePixel = 0

    local sf = Instance.new("ScrollingFrame", pages)
    sf.Size = UDim2.new(1, 0, 1, 0)
    sf.BackgroundTransparency = 1
    sf.BorderSizePixel = 0
    sf.CanvasSize = UDim2.new(0, 0, 0, exactCanvasY or 400)
    sf.ScrollBarThickness = 3
    sf.ScrollBarImageColor3 = THEME.PRIMARY
    sf.Visible = false

    local entry = { name = key, btn = b, page = sf }
    table.insert(tabEntries, entry)
    Hub.Tabs[key] = sf

    b.MouseButton1Click:Connect(function()
        F.switchTab(sf)
    end)

    refreshTabLayout()
    if #tabEntries == 1 then
        F.switchTab(sf)
    end

    return sf
end

UI.playerPage = F.registerTab("PLAYER", 424)
UI.tpPage = F.registerTab("TELEPORT", 504)
UI.teleportPage = UI.tpPage
UI.summitPage = F.registerTab("SUMMIT", 315)
UI.miscPage = F.registerTab("MISC", 524)

return true
