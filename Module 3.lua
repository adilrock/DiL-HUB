local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local player = S.player
local randomString = F.randomString
local gui = UI.gui

local TextSvc = nil
pcall(function()
    local raw = game:GetService("TextService")
    TextSvc = (cloneref and cloneref(raw)) or raw
end)

F.createButton = function(parent, text, y, customColor)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(0.9, 0, 0, 29); b.Position = UDim2.new(0.05, 0, 0, y)
    b.BackgroundColor3 = customColor or THEME.CARD
    b.TextTransparency = 1; b.Text = text; b.AutoButtonColor = true
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

    local btnStroke = Instance.new("UIStroke", b)
    btnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; btnStroke.Color = THEME.DARK_LIGHT; btnStroke.Thickness = 1.2

    local titleLbl = Instance.new("TextLabel", b)
    titleLbl.Size = UDim2.new(1, -16, 1, 0); titleLbl.Position = UDim2.new(0, 10, 0, 0)
    titleLbl.BackgroundTransparency = 1; titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextSize = 10
    titleLbl.TextColor3 = THEME.TEXT; titleLbl.RichText = true

    local badge = Instance.new("TextLabel", b)
    badge.Size = UDim2.new(0, 44, 0, 20); badge.Position = UDim2.new(1, -50, 0.5, -10)
    badge.Font = Enum.Font.GothamBold; badge.TextSize = 9; badge.TextColor3 = Color3.new(1, 1, 1); badge.Visible = false
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 6)

    local function updateButtonAppearance(rawText)
        local clean = tostring(rawText):gsub("<[^>]+>", "")

        if clean:find("Admin Guard:") then
            local gLabel, gVal = clean:match("^(.-):%s*(.+)$")
            gVal = gVal or "Notify"
            b.BackgroundColor3 = THEME.CARD
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Size = UDim2.new(1, -92, 1, 0); titleLbl.Position = UDim2.new(0, 12, 0, 0)
            titleLbl.Text = gLabel or "🛡️ Admin Guard"
            badge.Visible = true; badge.Size = UDim2.new(0, 74, 0, 20); badge.Position = UDim2.new(1, -80, 0.5, -10); badge.Text = gVal
            if gVal == "Auto-Hop" then
                badge.BackgroundColor3 = THEME.SECONDARY; btnStroke.Color = THEME.SECONDARY; btnStroke.Thickness = 1.3; btnStroke.Transparency = 0.15
            elseif gVal == "Notify" then
                badge.BackgroundColor3 = THEME.WARNING; btnStroke.Color = THEME.WARNING; btnStroke.Thickness = 1.3; btnStroke.Transparency = 0.2
            else
                badge.BackgroundColor3 = THEME.DANGER; btnStroke.Color = THEME.DARK_LIGHT; btnStroke.Thickness = 1.2; btnStroke.Transparency = 0
            end
            return
        end

        local featureName, stateStr = clean:match("^(.-):%s*(ON)$")
        if not featureName then featureName, stateStr = clean:match("^(.-):%s*(OFF)$") end

        if featureName and stateStr then
            b.BackgroundColor3 = THEME.CARD
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Size = UDim2.new(1, -64, 1, 0); titleLbl.Position = UDim2.new(0, 12, 0, 0)
            titleLbl.Text = featureName
            badge.Visible = true; badge.Size = UDim2.new(0, 44, 0, 20); badge.Position = UDim2.new(1, -50, 0.5, -10); badge.Text = stateStr
            if stateStr == "ON" then
                badge.BackgroundColor3 = THEME.SECONDARY; btnStroke.Color = THEME.SECONDARY; btnStroke.Thickness = 1.4; btnStroke.Transparency = 0.1
            else
                badge.BackgroundColor3 = THEME.DANGER; btnStroke.Color = THEME.DARK_LIGHT; btnStroke.Thickness = 1.2; btnStroke.Transparency = 0
            end
        elseif clean:find("^Speed Mode:") then
            local modeVal = clean:match("^Speed Mode:%s*(.+)$") or "CFrame Bypass"
            b.BackgroundColor3 = THEME.CARD
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Size = UDim2.new(1, -110, 1, 0); titleLbl.Position = UDim2.new(0, 12, 0, 0)
            titleLbl.Text = "Speed Mode"
            badge.Visible = true; badge.Size = UDim2.new(0, 92, 0, 20); badge.Position = UDim2.new(1, -98, 0.5, -10); badge.Text = modeVal
            badge.BackgroundColor3 = (modeVal == "Humanoid") and THEME.PRIMARY or THEME.WARNING
            btnStroke.Color = badge.BackgroundColor3; btnStroke.Thickness = 1.3; btnStroke.Transparency = 0.2
        elseif clean:find("^Teleport Mode:") then
            local modeVal = clean:match("^Teleport Mode:%s*(.+)$") or "Tween (Safer)"
            b.BackgroundColor3 = THEME.CARD
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Size = UDim2.new(1, -118, 1, 0); titleLbl.Position = UDim2.new(0, 12, 0, 0)
            titleLbl.Text = "Teleport Mode"
            badge.Visible = true; badge.Size = UDim2.new(0, 100, 0, 20); badge.Position = UDim2.new(1, -106, 0.5, -10); badge.Text = modeVal
            badge.BackgroundColor3 = (modeVal == "Tween (Safer)") and THEME.SECONDARY or THEME.PURPLE
            btnStroke.Color = badge.BackgroundColor3; btnStroke.Thickness = 1.3; btnStroke.Transparency = 0.2
        else
            b.BackgroundColor3 = customColor or THEME.PRIMARY
            titleLbl.TextXAlignment = Enum.TextXAlignment.Center
            titleLbl.Size = UDim2.new(1, -8, 1, 0); titleLbl.Position = UDim2.new(0, 4, 0, 0)
            titleLbl.Text = tostring(rawText); badge.Visible = false
            btnStroke.Color = Color3.new(1, 1, 1); btnStroke.Transparency = 0.82
        end
    end

    updateButtonAppearance(text)
    b:GetPropertyChangedSignal("Text"):Connect(function() updateButtonAppearance(b.Text) end)
    return b
end

local enhancedTextBoxes = setmetatable({}, { __mode = "k" })
local proxyGui = nil
local proxyBox = nil
local proxyActiveTb = nil
local proxyLeaveCb = nil
local proxySyncing = false
local proxyForcePlayerGui = false
local nativeFocusUnsupported = false

local function isGuiChainVisible(obj)
    local curr = obj
    while curr and curr ~= gui do
        if curr:IsA("GuiObject") and not curr.Visible then
            return false
        end
        curr = curr.Parent
    end
    return curr == gui and gui.Enabled ~= false
end

local function ensureProxyTextBox(usePlayerGui)
    if not proxyGui or not proxyGui.Parent then
        proxyGui = Instance.new("ScreenGui")
        proxyGui.Name = randomString(11)
        proxyGui.ResetOnSpawn = false
        proxyGui.IgnoreGuiInset = true
        pcall(function() proxyGui.ScreenInsets = Enum.ScreenInsets.None end)
        proxyGui.DisplayOrder = 2147483640

        proxyBox = Instance.new("TextBox", proxyGui)
        proxyBox.Name = randomString(8)
        proxyBox.Size = UDim2.new(0, 2, 0, 2)
        proxyBox.Position = UDim2.new(0, -4000, 0, -4000)
        proxyBox.BackgroundTransparency = 1
        proxyBox.TextTransparency = 1
        proxyBox.BorderSizePixel = 0
        proxyBox.ClearTextOnFocus = false
        proxyBox.MultiLine = false
        proxyBox.TextEditable = true
        proxyBox.Text = ""
        enhancedTextBoxes[proxyBox] = true

        proxyBox:GetPropertyChangedSignal("Text"):Connect(function()
            if proxySyncing or not proxyActiveTb then return end
            if proxyActiveTb.Parent == nil then return end
            proxySyncing = true
            proxyActiveTb.Text = proxyBox.Text
            proxySyncing = false
        end)

        proxyBox.FocusLost:Connect(function(enterPressed)
            local prevLeave = proxyLeaveCb
            proxyActiveTb = nil
            proxyLeaveCb = nil
            if prevLeave then
                pcall(prevLeave, enterPressed)
            end
        end)
    end

    local mounted = false
    if not usePlayerGui then
        pcall(function()
            if proxyGui.Parent ~= Svc.CoreGui then
                proxyGui.Parent = Svc.CoreGui
            end
            mounted = (proxyGui.Parent == Svc.CoreGui)
        end)
    end
    if not mounted then
        pcall(function()
            local pg = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 2)
            if pg and proxyGui.Parent ~= pg then
                proxyGui.Name = "TouchGui"
                proxyGui.Parent = pg
            end
        end)
    end
    return proxyBox
end

F.TrackConn({
    Disconnect = function()
        proxyActiveTb = nil
        proxyLeaveCb = nil
        if proxyGui then
            pcall(function() proxyGui:Destroy() end)
            proxyGui = nil
            proxyBox = nil
        end
    end
})

local function enhanceTextBoxFocus(tb, shouldAutoClear, strokeObj)
    if not tb or not tb:IsA("TextBox") or enhancedTextBoxes[tb] then return end
    enhancedTextBoxes[tb] = true

    local origPlaceholder = tb.PlaceholderText
    local boxStroke = strokeObj or tb:FindFirstChildOfClass("UIStroke")
    local origStrokeColor = (boxStroke and boxStroke.Color) or THEME.DARK_LIGHT
    local origStrokeThick = (boxStroke and boxStroke.Thickness) or 1
    tb.ClearTextOnFocus = false

    local caret = Instance.new("Frame", tb)
    caret.Name = randomString(6)
    caret.Size = UDim2.new(0, 2, 0, (tb.TextSize or 10) + 3)
    caret.AnchorPoint = Vector2.new(0, 0.5)
    caret.Position = UDim2.new(0.5, 0, 0.5, 0)
    caret.BackgroundColor3 = THEME.CYAN_TEXT
    caret.BorderSizePixel = 0
    caret.Visible = false
    caret.ZIndex = tb.ZIndex + 2

    local clickBtn = Instance.new("TextButton", tb)
    clickBtn.Name = randomString(7)
    clickBtn.Size = UDim2.new(1, 0, 1, 0)
    clickBtn.Position = UDim2.new(0, 0, 0, 0)
    clickBtn.BackgroundTransparency = 1
    clickBtn.Text = ""
    clickBtn.AutoButtonColor = false
    clickBtn.ZIndex = tb.ZIndex + 3

    local focusToken = 0
    local usingProxyVisual = false

    local function updateCaretPosition()
        if not caret or not caret.Parent then return end
        local txt = tb.Text or ""
        local fontSz = tb.TextSize or 10
        local textW = 0
        if #txt > 0 and TextSvc then
            local okSz, bounds = pcall(function()
                return TextSvc:GetTextSize(txt, fontSz, tb.Font, Vector2.new(2000, 100))
            end)
            if okSz and bounds then
                textW = bounds.X
            end
        end
        caret.Size = UDim2.new(0, 2, 0, fontSz + 3)
        local absW = tb.AbsoluteSize.X
        if tb.TextXAlignment == Enum.TextXAlignment.Left then
            local padObj = tb:FindFirstChildOfClass("UIPadding")
            local leftOff = (padObj and padObj.PaddingLeft.Offset) or 8
            local maxLeft = (absW > 16) and (absW - 6) or 220
            caret.Position = UDim2.new(0, math.min(leftOff + textW + 1, maxLeft), 0.5, 0)
        elseif tb.TextXAlignment == Enum.TextXAlignment.Right then
            caret.Position = UDim2.new(1, -6, 0.5, 0)
        else
            local halfW = math.floor(textW * 0.5)
            local maxHalf = (absW > 20) and (math.floor(absW * 0.5) - 6) or 110
            caret.Position = UDim2.new(0.5, math.min(halfW + 1, maxHalf), 0.5, 0)
        end
    end

    local function leaveVisualFocus()
        focusToken = focusToken + 1
        usingProxyVisual = false
        if caret and caret.Parent then caret.Visible = false end
        if tb and tb.Parent then tb.PlaceholderText = origPlaceholder end
        if boxStroke and boxStroke.Parent then
            boxStroke.Color = origStrokeColor
            boxStroke.Thickness = origStrokeThick
        end
        if clickBtn and clickBtn.Parent then clickBtn.Visible = true end
    end

    local function enterVisualFocus(showCustomCaret)
        focusToken = focusToken + 1
        local myToken = focusToken
        usingProxyVisual = (showCustomCaret == true)
        if boxStroke and boxStroke.Parent then
            boxStroke.Color = THEME.PRIMARY
            boxStroke.Thickness = 1.6
        end
        if usingProxyVisual then
            tb.PlaceholderText = ""
            updateCaretPosition()
            caret.Visible = true
            task.spawn(function()
                local elapsed = 0
                local blinkOn = true
                while Hub.Alive and myToken == focusToken and usingProxyVisual and tb.Parent ~= nil do
                    task.wait(0.15)
                    if myToken ~= focusToken or not usingProxyVisual then break end
                    if not isGuiChainVisible(tb) then
                        if proxyActiveTb == tb and proxyBox then
                            pcall(function() proxyBox:ReleaseFocus() end)
                        end
                        leaveVisualFocus()
                        break
                    end
                    elapsed = elapsed + 0.15
                    if elapsed >= 0.48 then
                        elapsed = 0
                        blinkOn = not blinkOn
                        if caret and caret.Parent then caret.Visible = blinkOn end
                    end
                end
            end)
        end
    end

    tb:GetPropertyChangedSignal("Text"):Connect(function()
        if proxyActiveTb == tb and not proxySyncing and proxyBox and proxyBox.Text ~= tb.Text then
            proxySyncing = true
            proxyBox.Text = tb.Text
            pcall(function() proxyBox.CursorPosition = #proxyBox.Text + 1 end)
            proxySyncing = false
        end
        if usingProxyVisual then
            updateCaretPosition()
            if caret and caret.Parent then caret.Visible = true end
        end
    end)

    tb.Focused:Connect(function()
        if proxyActiveTb == tb then return end
        enterVisualFocus(false)
        if not shouldAutoClear and clickBtn and clickBtn.Parent then
            clickBtn.Visible = false
        end
    end)

    tb.FocusLost:Connect(function()
        if proxyActiveTb == tb then return end
        leaveVisualFocus()
    end)

    local lastActivateTick = 0
    local function activateBox()
        local now = os.clock()
        if (now - lastActivateTick) < 0.08 then return end
        lastActivateTick = now
        if not Hub.Alive or not tb.Parent or not tb.TextEditable then return end

        if proxyActiveTb and proxyActiveTb ~= tb then
            local oldLeave = proxyLeaveCb
            proxyActiveTb = nil
            proxyLeaveCb = nil
            if oldLeave then pcall(oldLeave, false) end
        end

        if shouldAutoClear and tb.Text ~= "" then
            proxySyncing = true
            tb.Text = ""
            if proxyBox and proxyActiveTb == tb then proxyBox.Text = "" end
            proxySyncing = false
        end

        if not nativeFocusUnsupported then
            local okNative = false
            pcall(function()
                tb:CaptureFocus()
                okNative = (tb:IsFocused() == true) and (Svc.UIS:GetFocusedTextBox() == tb)
            end)
            if okNative then
                pcall(function() tb.CursorPosition = #tb.Text + 1 end)
                enterVisualFocus(false)
                if not shouldAutoClear then clickBtn.Visible = false end
                return
            end
            nativeFocusUnsupported = true
            pcall(function() tb:ReleaseFocus() end)
        end

        clickBtn.Visible = true
        local pBox = ensureProxyTextBox(proxyForcePlayerGui)
        if not pBox then return end

        proxySyncing = true
        pBox.Text = tb.Text or ""
        proxySyncing = false

        proxyActiveTb = tb
        proxyLeaveCb = leaveVisualFocus
        enterVisualFocus(true)

        local okProxy = false
        pcall(function()
            pBox:CaptureFocus()
            pBox.CursorPosition = #pBox.Text + 1
            okProxy = (pBox:IsFocused() == true) and (Svc.UIS:GetFocusedTextBox() == pBox)
        end)

        if not okProxy and not proxyForcePlayerGui then
            proxyForcePlayerGui = true
            pBox = ensureProxyTextBox(true)
            if pBox then
                proxySyncing = true
                pBox.Text = tb.Text or ""
                proxySyncing = false
                proxyActiveTb = tb
                proxyLeaveCb = leaveVisualFocus
                pcall(function()
                    pBox:CaptureFocus()
                    pBox.CursorPosition = #pBox.Text + 1
                end)
            end
        end
    end

    clickBtn.MouseButton1Click:Connect(activateBox)

    local pressOrigin = nil
    clickBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            pressOrigin = input.Position
            local stConn
            stConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    if stConn then stConn:Disconnect() end
                    if pressOrigin and (input.Position - pressOrigin).Magnitude <= 12 then
                        task.defer(activateBox)
                    end
                    pressOrigin = nil
                elseif input.UserInputState == Enum.UserInputState.Cancel then
                    if stConn then stConn:Disconnect() end
                    pressOrigin = nil
                end
            end)
        end
    end)
end

F.enhanceTextBoxFocus = enhanceTextBoxFocus

if gui then
    F.TrackConn(gui.DescendantAdded:Connect(function(desc)
        if desc:IsA("TextBox") and not enhancedTextBoxes[desc] then
            task.defer(function()
                if Hub.Alive and desc and desc.Parent and not enhancedTextBoxes[desc] then
                    local ph = tostring(desc.PlaceholderText or ""):lower()
                    local autoClr = (desc.ClearTextOnFocus == true)
                        or (ph:find("cari", 1, true) ~= nil)
                        or (ph:find("search", 1, true) ~= nil)
                        or (ph:find("filter", 1, true) ~= nil)
                    enhanceTextBoxFocus(desc, autoClr, nil)
                end
            end)
        end
    end))
end

F.createCleanTextBox = function(parent, size, pos, placeholder, textSize, clearOnFocus)
    local tb = Instance.new("TextBox", parent)
    tb.Size = size; tb.Position = pos; tb.Text = ""
    tb.PlaceholderText = placeholder; tb.PlaceholderColor3 = THEME.PLACEHOLDER
    tb.TextColor3 = THEME.TEXT; tb.BackgroundColor3 = THEME.CARD
    tb.Font = Enum.Font.GothamMedium; tb.TextSize = textSize or 10; tb.ClearTextOnFocus = false
    Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", tb)
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Color = THEME.DARK_LIGHT; stroke.Thickness = 1

    local phLow = tostring(placeholder or ""):lower()
    local shouldAutoClear = (clearOnFocus == true)
        or (phLow:find("cari", 1, true) ~= nil)
        or (phLow:find("search", 1, true) ~= nil)
        or (phLow:find("filter", 1, true) ~= nil)

    enhanceTextBoxFocus(tb, shouldAutoClear, stroke)
    return tb
end

F.createSlider = function(parent, labelText, yLabel, ySlider, minVal, maxVal, defaultVal, callback)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(0.9, 0, 0, 14); lbl.Position = UDim2.new(0.05, 0, 0, yLabel)
    lbl.Text = labelText .. ": " .. defaultVal; lbl.BackgroundTransparency = 1; lbl.TextColor3 = THEME.SUBTEXT
    lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 9

    local sliderBg = Instance.new("Frame", parent)
    sliderBg.Size = UDim2.new(0.84, 0, 0, 8); sliderBg.Position = UDim2.new(0.08, 0, 0, ySlider)
    sliderBg.BackgroundColor3 = THEME.CARD; Instance.new("UICorner", sliderBg)
    local slStroke = Instance.new("UIStroke", sliderBg); slStroke.Color = THEME.DARK_LIGHT; slStroke.Thickness = 1

    local initPos = math.clamp((defaultVal - minVal) / (maxVal - minVal), 0, 1)
    local knob = Instance.new("Frame", sliderBg)
    knob.Size = UDim2.new(0, 14, 0, 14); knob.Position = UDim2.new(initPos, 0, 0.5, 0); knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.BackgroundColor3 = THEME.PRIMARY; Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local activeSlideInput = nil
    local function update(input)
        local width = math.max(sliderBg.AbsoluteSize.X, 1)
        local pos = math.clamp((input.Position.X - sliderBg.AbsolutePosition.X) / width, 0, 1)
        knob.Position = UDim2.new(pos, 0, 0.5, 0)
        local val = math.floor(minVal + (pos * (maxVal - minVal)))
        lbl.Text = labelText .. ": " .. val
        callback(val)
    end

    sliderBg.InputBegan:Connect(function(i)
        if activeSlideInput then return end
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            activeSlideInput = i
            update(i)
        end
    end)
    F.TrackConn(Svc.UIS.InputEnded:Connect(function(i)
        if i == activeSlideInput then activeSlideInput = nil end
    end))
    F.TrackConn(Svc.UIS.InputChanged:Connect(function(i)
        if not activeSlideInput then return end
        local isSame = (i == activeSlideInput) or (activeSlideInput.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)
        if isSame then update(i) end
    end))
end

return true
