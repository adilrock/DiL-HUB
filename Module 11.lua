local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

if not UI.gui or not UI.gui.Parent then return end

local TextSvc = nil
pcall(function()
    local raw = game:GetService("TextService")
    TextSvc = (cloneref and cloneref(raw)) or raw
end)

if S.chatSpyVisible == nil then S.chatSpyVisible = false end
if S.chatMinimized == nil then S.chatMinimized = false end
S.isHoveringChat = false
S.isChatFadedOut = false

if UI.chatWindow then
    pcall(function() UI.chatWindow:Destroy() end)
    UI.chatWindow = nil
    UI.chatScale = nil
end

local MAX_RENDERED_ROWS = 150
local IDLE_FADE_DELAY = 3.8
local MINIMIZED_W, MINIMIZED_H = 158, 30

local renderedRows = {}

local escapeRichText = F.escapeChatRichText or function(str)
    local s = tostring(str or "")
    s = s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;")
    return s
end

local isTouchDevice = Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled
local MIN_CHAT_W, MIN_CHAT_H = 225, 130
local MAX_CHAT_W, MAX_CHAT_H = 520, 460
local currentChatW = isTouchDevice and 262 or 300
local currentChatH = isTouchDevice and 176 or 210

local chatWindow = Instance.new("Frame", UI.gui)
chatWindow.Name = F.randomString(10)
chatWindow.AnchorPoint = Vector2.new(0, 0)
chatWindow.Size = S.chatMinimized and UDim2.new(0, MINIMIZED_W, 0, MINIMIZED_H) or UDim2.new(0, currentChatW, 0, currentChatH)
chatWindow.Position = UDim2.new(0, 16, 0, 72)
chatWindow.BackgroundColor3 = THEME.BG
chatWindow.BackgroundTransparency = 0.08
chatWindow.BorderSizePixel = 0
chatWindow.Active = true
chatWindow.Visible = (S.chatSpyVisible == true)
chatWindow.ZIndex = 30
Instance.new("UICorner", chatWindow).CornerRadius = UDim.new(0, 10)
UI.chatWindow = chatWindow

local chatStroke = Instance.new("UIStroke", chatWindow)
chatStroke.Color = THEME.PRIMARY
chatStroke.Thickness = 1.3
chatStroke.Transparency = 0.2

local chatScale = Instance.new("UIScale", chatWindow)
chatScale.Scale = (F.getFloatingScale and F.getFloatingScale()) or 1
UI.chatScale = chatScale

local chatTopBar = Instance.new("Frame", chatWindow)
chatTopBar.Name = F.randomString(8)
chatTopBar.Size = UDim2.new(1, 0, 0, 30)
chatTopBar.Position = UDim2.new(0, 0, 0, 0)
chatTopBar.BackgroundColor3 = THEME.LIGHT or THEME.CARD
chatTopBar.BackgroundTransparency = 0.05
chatTopBar.BorderSizePixel = 0
chatTopBar.Active = true
chatTopBar.ZIndex = 31
Instance.new("UICorner", chatTopBar).CornerRadius = UDim.new(0, 10)

local chatStatusLbl = Instance.new("TextLabel", chatTopBar)
chatStatusLbl.Size = S.chatMinimized and UDim2.new(1, -58, 1, 0) or UDim2.new(1, -100, 1, 0)
chatStatusLbl.Position = UDim2.new(0, 8, 0, 0)
chatStatusLbl.BackgroundTransparency = 1
chatStatusLbl.Font = Enum.Font.GothamBold
chatStatusLbl.TextSize = 9
chatStatusLbl.TextColor3 = THEME.TEXT
chatStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
chatStatusLbl.TextYAlignment = Enum.TextYAlignment.Center
chatStatusLbl.RichText = true
chatStatusLbl.ClipsDescendants = true
chatStatusLbl.TextTruncate = Enum.TextTruncate.AtEnd
chatStatusLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
chatStatusLbl.TextStrokeTransparency = 0.3
chatStatusLbl.ZIndex = 32

local clearFilterBtn = Instance.new("TextButton", chatTopBar)
clearFilterBtn.Size = UDim2.new(0, 38, 0, 20)
clearFilterBtn.Position = UDim2.new(1, -92, 0.5, -10)
clearFilterBtn.BackgroundColor3 = THEME.CARD_ROW or THEME.CARD
clearFilterBtn.TextColor3 = THEME.SUBTEXT
clearFilterBtn.Font = Enum.Font.GothamBold
clearFilterBtn.TextSize = 9
clearFilterBtn.Text = "Clear"
clearFilterBtn.AutoButtonColor = true
clearFilterBtn.Visible = not S.chatMinimized
clearFilterBtn.ZIndex = 33
Instance.new("UICorner", clearFilterBtn).CornerRadius = UDim.new(0, 5)
local clearStroke = Instance.new("UIStroke", clearFilterBtn)
clearStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
clearStroke.Color = THEME.DARK_LIGHT
clearStroke.Thickness = 1

local minChatBtn = Instance.new("TextButton", chatTopBar)
minChatBtn.Size = UDim2.new(0, 20, 0, 20)
minChatBtn.Position = UDim2.new(1, -50, 0.5, -10)
minChatBtn.BackgroundColor3 = THEME.PRIMARY
minChatBtn.TextColor3 = Color3.new(1, 1, 1)
minChatBtn.Font = Enum.Font.GothamBold
minChatBtn.TextSize = 12
minChatBtn.Text = S.chatMinimized and "+" or "-"
minChatBtn.AutoButtonColor = true
minChatBtn.ZIndex = 33
Instance.new("UICorner", minChatBtn).CornerRadius = UDim.new(0, 5)

local closeChatBtn = Instance.new("TextButton", chatTopBar)
closeChatBtn.Size = UDim2.new(0, 20, 0, 20)
closeChatBtn.Position = UDim2.new(1, -26, 0.5, -10)
closeChatBtn.BackgroundColor3 = THEME.DANGER
closeChatBtn.TextColor3 = Color3.new(1, 1, 1)
closeChatBtn.Font = Enum.Font.GothamBold
closeChatBtn.TextSize = 10
closeChatBtn.Text = "X"
closeChatBtn.AutoButtonColor = true
closeChatBtn.ZIndex = 33
Instance.new("UICorner", closeChatBtn).CornerRadius = UDim.new(0, 5)

local chatScroll = Instance.new("ScrollingFrame", chatWindow)
chatScroll.Name = F.randomString(8)
chatScroll.Position = UDim2.new(0, 6, 0, 32)
chatScroll.Size = UDim2.new(1, -12, 1, -36)
chatScroll.BackgroundTransparency = 1
chatScroll.BorderSizePixel = 0
chatScroll.ScrollBarThickness = 3
chatScroll.ScrollBarImageColor3 = THEME.CYAN_TEXT
chatScroll.ScrollBarImageTransparency = 0.15
chatScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
chatScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
chatScroll.Visible = not S.chatMinimized
chatScroll.ZIndex = 31

local chatListLayout = Instance.new("UIListLayout", chatScroll)
chatListLayout.SortOrder = Enum.SortOrder.LayoutOrder
chatListLayout.Padding = UDim.new(0, 2)
chatListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left

local chatPad = Instance.new("UIPadding", chatScroll)
chatPad.PaddingTop = UDim.new(0, 2)
chatPad.PaddingBottom = UDim.new(0, 4)
chatPad.PaddingLeft = UDim.new(0, 2)
chatPad.PaddingRight = UDim.new(0, 4)

local emptyHintLbl = Instance.new("TextLabel", chatScroll)
emptyHintLbl.LayoutOrder = 0
emptyHintLbl.Size = UDim2.new(1, -4, 0, 32)
emptyHintLbl.BackgroundTransparency = 1
emptyHintLbl.Font = Enum.Font.GothamMedium
emptyHintLbl.TextSize = 9
emptyHintLbl.TextColor3 = THEME.SUBTEXT
emptyHintLbl.TextTransparency = 0
emptyHintLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
emptyHintLbl.TextStrokeTransparency = 0.25
emptyHintLbl.TextWrapped = true
emptyHintLbl.TextXAlignment = Enum.TextXAlignment.Left
emptyHintLbl.TextYAlignment = Enum.TextYAlignment.Top
emptyHintLbl.Visible = false
emptyHintLbl.ZIndex = 32

local chatResizeHandle = Instance.new("TextButton", chatWindow)
chatResizeHandle.Size = UDim2.new(0, 20, 0, 20)
chatResizeHandle.AnchorPoint = Vector2.new(1, 1)
chatResizeHandle.Position = UDim2.new(1, -1, 1, -1)
chatResizeHandle.BackgroundTransparency = 1
chatResizeHandle.Text = "◢"
chatResizeHandle.TextColor3 = THEME.CYAN_TEXT
chatResizeHandle.Font = Enum.Font.GothamBold
chatResizeHandle.TextSize = 12
chatResizeHandle.Visible = not S.chatMinimized
chatResizeHandle.ZIndex = 35

local lastChatInteractTime = os.clock()
local activeFadeTw = {}
local activeSizeTween = nil

local function cancelFadeTweens()
    for i = #activeFadeTw, 1, -1 do
        local tw = activeFadeTw[i]
        activeFadeTw[i] = nil
        if tw then
            pcall(function() tw:Cancel() end)
        end
    end
end

local function cancelSizeTween()
    if activeSizeTween then
        pcall(function() activeSizeTween:Cancel() end)
        activeSizeTween = nil
    end
end

local function tweenPropSafe(inst, dur, props)
    if not inst or not inst.Parent then return end
    local ok, tw = pcall(function()
        return Svc.TweenService:Create(inst, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    end)
    if ok and tw then
        table.insert(activeFadeTw, tw)
        tw:Play()
    else
        for k, v in pairs(props) do
            pcall(function() inst[k] = v end)
        end
    end
end

local function enforceChatRowsReadable()
    for i = 1, #renderedRows do
        local r = renderedRows[i]
        if r and r.btn and r.btn.Parent then
            r.btn.TextTransparency = 0
            r.btn.TextStrokeTransparency = 0.22
        end
    end
    if emptyHintLbl and emptyHintLbl.Parent then
        emptyHintLbl.TextTransparency = 0
        emptyHintLbl.TextStrokeTransparency = 0.25
    end
end

local function showChatBackground()
    lastChatInteractTime = os.clock()
    if not S.isChatFadedOut then return end
    S.isChatFadedOut = false
    cancelFadeTweens()

    tweenPropSafe(chatWindow, 0.18, { BackgroundTransparency = 0.08 })
    tweenPropSafe(chatTopBar, 0.18, { BackgroundTransparency = 0.05 })
    tweenPropSafe(chatStroke, 0.18, { Transparency = 0.2 })
    tweenPropSafe(chatScroll, 0.18, { ScrollBarImageTransparency = 0.15 })
    tweenPropSafe(chatStatusLbl, 0.18, { TextTransparency = 0, TextStrokeTransparency = 0.3 })
    tweenPropSafe(clearFilterBtn, 0.18, { BackgroundTransparency = 0, TextTransparency = 0 })
    tweenPropSafe(clearStroke, 0.18, { Transparency = 0 })
    tweenPropSafe(minChatBtn, 0.18, { BackgroundTransparency = 0, TextTransparency = 0 })
    tweenPropSafe(closeChatBtn, 0.18, { BackgroundTransparency = 0, TextTransparency = 0 })
    tweenPropSafe(chatResizeHandle, 0.18, { TextTransparency = 0 })
    enforceChatRowsReadable()
end
F.showChatBackground = showChatBackground

local function makeChatBackgroundClear()
    if S.isChatFadedOut or S.chatMinimized or not chatWindow.Visible then return end
    S.isChatFadedOut = true
    cancelFadeTweens()

    tweenPropSafe(chatWindow, 0.35, { BackgroundTransparency = 1 })
    tweenPropSafe(chatTopBar, 0.35, { BackgroundTransparency = 1 })
    tweenPropSafe(chatStroke, 0.35, { Transparency = 1 })
    tweenPropSafe(chatScroll, 0.35, { ScrollBarImageTransparency = 1 })
    tweenPropSafe(chatStatusLbl, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
    tweenPropSafe(clearFilterBtn, 0.35, { BackgroundTransparency = 1, TextTransparency = 1 })
    tweenPropSafe(clearStroke, 0.35, { Transparency = 1 })
    tweenPropSafe(minChatBtn, 0.35, { BackgroundTransparency = 1, TextTransparency = 1 })
    tweenPropSafe(closeChatBtn, 0.35, { BackgroundTransparency = 1, TextTransparency = 1 })
    tweenPropSafe(chatResizeHandle, 0.35, { TextTransparency = 1 })
    enforceChatRowsReadable()
end

F.makeDraggable(chatTopBar, chatWindow, showChatBackground)

local function getChatFontSize()
    return math.clamp(math.floor(currentChatW / 29), 9, 12)
end

local function computePlainMeasureText(entry)
    local disp = tostring(entry.displayName or "Player")
    local user = tostring(entry.userName or "")
    local head = disp
    if user ~= "" and user:lower() ~= disp:lower() then
        head = disp .. " (@" .. user .. ")"
    end
    return string.format("[%s] %s: %s", tostring(entry.timeStr or ""), head, tostring(entry.text or ""))
end

local function computeRowHeightForEntry(entry, fontSize)
    local plain = computePlainMeasureText(entry)
    local availW = math.max(120, currentChatW - 26)
    local minH = fontSize + 6
    if TextSvc then
        local ok, bounds = pcall(function()
            return TextSvc:GetTextSize(plain, fontSize, Enum.Font.GothamMedium, Vector2.new(availW, 4000))
        end)
        if ok and bounds and bounds.Y > 0 then
            return math.max(minH, math.ceil(bounds.Y) + 5)
        end
    end
    local approxLines = math.max(1, math.ceil((#plain * (fontSize * 0.54)) / availW))
    return math.max(minH, (approxLines * (fontSize + 3)) + 5)
end

local function computeTotalRowsCanvasHeight()
    if #renderedRows == 0 then
        if emptyHintLbl and emptyHintLbl.Visible then
            return 42
        end
        return 0
    end
    local sumH = 8
    for i = 1, #renderedRows do
        local r = renderedRows[i]
        sumH = sumH + ((r and r.height) or 18)
        if i > 1 then
            sumH = sumH + 2
        end
    end
    local layoutH = chatListLayout.AbsoluteContentSize.Y + 8
    if not S.chatMinimized and chatWindow.Visible and layoutH > sumH then
        return layoutH
    end
    return sumH
end

local function getLogicalScrollViewportHeight()
    local winH = chatScroll.AbsoluteWindowSize.Y
    local sc = math.max((chatScale and chatScale.Scale) or 1, 0.5)
    if not S.chatMinimized and chatWindow.Visible and winH > 20 then
        return math.floor((winH / sc) + 0.5)
    end
    return math.max(60, currentChatH - 36)
end

local function isPointerInsideChat(pos)
    if not chatWindow or not chatWindow.Visible then return false end
    local absPos = chatWindow.AbsolutePosition
    local absSize = chatWindow.AbsoluteSize
    return pos.X >= absPos.X and pos.X <= (absPos.X + absSize.X)
        and pos.Y >= absPos.Y and pos.Y <= (absPos.Y + absSize.Y)
end

local function isScrollNearBottom()
    local contentH = computeTotalRowsCanvasHeight()
    local viewH = getLogicalScrollViewportHeight()
    local maxScroll = math.max(0, contentH - viewH)
    return (maxScroll - chatScroll.CanvasPosition.Y) <= 54
end

local function syncCanvasSizeAndScroll(snapToBottom)
    if not chatScroll or not chatScroll.Parent then return end
    local contentH = computeTotalRowsCanvasHeight()
    chatScroll.CanvasSize = UDim2.new(0, 0, 0, contentH)

    local viewH = getLogicalScrollViewportHeight()
    local maxScroll = math.max(0, contentH - viewH)
    if snapToBottom then
        chatScroll.CanvasPosition = Vector2.new(0, maxScroll)
    elseif chatScroll.CanvasPosition.Y > maxScroll then
        chatScroll.CanvasPosition = Vector2.new(0, maxScroll)
    end
end

local function queueScrollSync(snapToBottom)
    syncCanvasSizeAndScroll(snapToBottom)
    task.defer(function()
        if Hub.Alive and chatScroll and chatScroll.Parent then
            syncCanvasSizeAndScroll(snapToBottom)
        end
    end)
end

local function recalculateAllRowHeights(snapToBottom)
    local fontSz = getChatFontSize()
    for i = 1, #renderedRows do
        local r = renderedRows[i]
        if r and r.btn and r.btn.Parent and r.entry then
            local h = computeRowHeightForEntry(r.entry, fontSz)
            r.height = h
            r.btn.TextSize = fontSz
            r.btn.Size = UDim2.new(1, -4, 0, h)
        end
    end
    syncCanvasSizeAndScroll(snapToBottom == true)
end

track(chatScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
    if chatWindow.Visible and not S.chatMinimized then
        lastChatInteractTime = os.clock()
    end
end))

local function updateEmptyHintState(activeUids)
    if not emptyHintLbl or not emptyHintLbl.Parent then return end
    if #renderedRows > 0 then
        emptyHintLbl.Visible = false
        return
    end
    if #activeUids > 0 then
        local names = {}
        for _, uid in ipairs(activeUids) do
            local info = F.getKnownPlayerInfo and F.getKnownPlayerInfo(uid) or nil
            table.insert(names, (info and info.display) or tostring(uid))
        end
        emptyHintLbl.Text = "Menunggu chat dari: " .. table.concat(names, ", ") .. "..."
        emptyHintLbl.Visible = true
    else
        emptyHintLbl.Visible = false
    end
end

local function updateChatHeaderStatus()
    if not chatStatusLbl or not chatStatusLbl.Parent then return end
    local activeUids = (F.syncFilterColorSlots and F.syncFilterColorSlots()) or {}

    if #activeUids == 0 then
        if S.chatMinimized then
            chatStatusLbl.Text = '💬 <font color="#38BDF8">Chat</font>'
        else
            chatStatusLbl.Text = '💬 <font color="#38BDF8">Chat:</font> <font color="#F5F7FA">Semua Pemain</font>'
        end
        chatStroke.Color = THEME.PRIMARY
        clearFilterBtn.BackgroundColor3 = THEME.CARD_ROW or THEME.CARD
        clearFilterBtn.TextColor3 = THEME.SUBTEXT
        clearStroke.Color = THEME.DARK_LIGHT
    else
        if S.chatMinimized then
            chatStatusLbl.Text = string.format('🎯 <font color="#10C369">Filter (%d)</font>', #activeUids)
        else
            local parts = {}
            for _, uid in ipairs(activeUids) do
                local hex = (F.getFilterColorForUid and F.getFilterColorForUid(uid)) or "#4DFF88"
                local tag = (F.resolveChatDisplayTag and F.resolveChatDisplayTag(uid)) or tostring(uid)
                table.insert(parts, string.format('<font color="%s">%s</font>', hex, tag))
            end
            chatStatusLbl.Text = string.format(
                '🎯 <font color="#10C369">Filter (%d):</font> %s',
                #activeUids,
                table.concat(parts, '<font color="#94A3B8">, </font>')
            )
        end
        chatStroke.Color = THEME.SECONDARY
        clearFilterBtn.BackgroundColor3 = THEME.WARNING
        clearFilterBtn.TextColor3 = Color3.new(1, 1, 1)
        clearStroke.Color = Color3.fromRGB(255, 210, 120)
    end
    updateEmptyHintState(activeUids)
end
F.updateChatHeaderStatus = updateChatHeaderStatus

local layoutSeq = 0

local function formatEntryRichText(entry, isFilteredMode)
    local uid = entry.userId
    local filterHex = F.getFilterColorForUid and F.getFilterColorForUid(uid) or nil
    local nameHex = "#38BDF8"
    if S.player and tonumber(S.player.UserId) == uid then
        nameHex = "#38BDF8"
    elseif filterHex then
        nameHex = filterHex
    elseif S.friendCache and S.friendCache[uid] == true then
        nameHex = "#FBBF24"
    elseif not isFilteredMode then
        nameHex = "#93C5FD"
    end

    local safeTime = escapeRichText(entry.timeStr or "")
    local safeDisp = escapeRichText(entry.displayName or "Player")
    local safeUser = escapeRichText(entry.userName or "")
    local safeMsg = escapeRichText(entry.text or "")

    local nameHeader = safeDisp
    if safeUser ~= "" and safeUser:lower() ~= safeDisp:lower() then
        nameHeader = string.format('%s <font color="#94A3B8">(@%s)</font>', safeDisp, safeUser)
    end

    return string.format(
        '<font color="#94A3B8">[%s]</font> <font color="%s">%s:</font> <font color="#FFFFFF">%s</font>',
        safeTime,
        nameHex,
        nameHeader,
        safeMsg
    )
end

local function createChatLineButton(entry, isFilteredMode)
    layoutSeq = layoutSeq + 1
    local fontSz = getChatFontSize()
    local rowH = computeRowHeightForEntry(entry, fontSz)

    local btn = Instance.new("TextButton")
    btn.Name = F.randomString(7)
    btn.LayoutOrder = layoutSeq
    btn.Size = UDim2.new(1, -4, 0, rowH)
    btn.AutomaticSize = Enum.AutomaticSize.None
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.ClipsDescendants = false
    btn.RichText = true
    btn.TextWrapped = true
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = fontSz
    btn.TextColor3 = THEME.TEXT
    btn.TextTransparency = 0
    btn.TextStrokeColor3 = Color3.new(0, 0, 0)
    btn.TextStrokeTransparency = 0.22
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.TextYAlignment = Enum.TextYAlignment.Top
    btn.Text = formatEntryRichText(entry, isFilteredMode)
    btn.ZIndex = 32
    btn.Parent = chatScroll

    local rowObj = {
        btn = btn,
        entry = entry,
        height = rowH
    }

    btn:GetPropertyChangedSignal("TextBounds"):Connect(function()
        if not btn.Parent or S.chatMinimized or not chatWindow.Visible then return end
        local tbY = btn.TextBounds.Y
        if tbY and tbY > 0 then
            local needed = math.ceil(tbY) + 5
            if needed > rowObj.height then
                rowObj.height = needed
                btn.Size = UDim2.new(1, -4, 0, needed)
                syncCanvasSizeAndScroll(false)
            end
        end
    end)

    btn.MouseButton1Click:Connect(function()
        showChatBackground()
        if type(setclipboard) == "function" then
            local plainCopy = string.format("[%s] %s (@%s): %s", tostring(entry.timeStr or ""), tostring(entry.displayName or ""), tostring(entry.userName or ""), tostring(entry.text or ""))
            pcall(setclipboard, plainCopy)
            if F.Notify then
                F.Notify("Chat Disalin", tostring(entry.displayName or "Player") .. ": " .. tostring(entry.text or ""):sub(1, 42), 1.8)
            end
        end
    end)

    return rowObj
end

local function clearRenderedChatRows()
    for i = #renderedRows, 1, -1 do
        local r = renderedRows[i]
        renderedRows[i] = nil
        if r and r.btn then
            pcall(function() r.btn:Destroy() end)
        end
    end
    layoutSeq = 0
end

local function rebuildChatDisplay()
    if not chatScroll or not chatScroll.Parent then return end
    local activeUids = (F.syncFilterColorSlots and F.syncFilterColorSlots()) or {}
    local filterOn = (#activeUids > 0)
    local checkUid = F.isUidFiltered or function() return false end

    clearRenderedChatRows()
    chatScroll.CanvasPosition = Vector2.zero

    local history = S.allChatHistory or {}
    local matched = {}
    for i = 1, #history do
        local entry = history[i]
        if type(entry) == "table" and type(entry.text) == "string" and entry.text ~= "" then
            if (not filterOn) or checkUid(entry.userId) then
                matched[#matched + 1] = entry
            end
        end
    end

    local startIdx = math.max(1, (#matched - MAX_RENDERED_ROWS) + 1)
    for i = startIdx, #matched do
        renderedRows[#renderedRows + 1] = createChatLineButton(matched[i], filterOn)
    end

    updateChatHeaderStatus()
    enforceChatRowsReadable()
    queueScrollSync(true)
end
F.rebuildChatDisplay = rebuildChatDisplay

F.appendChatRowFromBackend = function(entry, filterOn)
    if not chatScroll or not chatScroll.Parent then return end
    local shouldAutoScroll = isScrollNearBottom()
    if emptyHintLbl and emptyHintLbl.Visible then
        emptyHintLbl.Visible = false
    end

    renderedRows[#renderedRows + 1] = createChatLineButton(entry, filterOn)
    if #renderedRows > MAX_RENDERED_ROWS then
        local oldest = table.remove(renderedRows, 1)
        if oldest and oldest.btn then
            pcall(function() oldest.btn:Destroy() end)
        end
    end

    enforceChatRowsReadable()
    queueScrollSync(shouldAutoScroll)
end

clearFilterBtn.MouseButton1Click:Connect(function()
    showChatBackground()
    local activeUids = (F.getNormalizedFilterUids and F.getNormalizedFilterUids()) or {}
    if #activeUids == 0 then
        if F.Notify then
            F.Notify("Chat Filter", "Filter sudah menampilkan Semua Pemain.", 1.6)
        end
        return
    end
    if F.clearAllChatFilters then
        F.clearAllChatFilters()
    else
        table.clear(S.chatTargetUsers)
    end
    updateChatHeaderStatus()
    rebuildChatDisplay()
    if F.refreshP then
        pcall(F.refreshP)
    end
    if F.Notify then
        F.Notify("Chat Filter Reset", "Menampilkan kembali chat Semua Pemain.", 1.8)
    end
end)

local function animateChatWindowSize(targetSize, onDone)
    cancelSizeTween()
    local ok, tw = pcall(function()
        return Svc.TweenService:Create(
            chatWindow,
            TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            { Size = targetSize }
        )
    end)
    if ok and tw then
        activeSizeTween = tw
        tw.Completed:Connect(function()
            if activeSizeTween == tw then
                activeSizeTween = nil
            end
            if onDone then
                pcall(onDone)
            end
        end)
        tw:Play()
    else
        chatWindow.Size = targetSize
        if onDone then
            pcall(onDone)
        end
    end
end

minChatBtn.MouseButton1Click:Connect(function()
    showChatBackground()
    S.chatMinimized = not S.chatMinimized
    minChatBtn.Text = S.chatMinimized and "+" or "-"

    if S.chatMinimized then
        chatScroll.Visible = false
        chatResizeHandle.Visible = false
        clearFilterBtn.Visible = false
        chatStatusLbl.Size = UDim2.new(1, -58, 1, 0)
        updateChatHeaderStatus()
        animateChatWindowSize(UDim2.new(0, MINIMIZED_W, 0, MINIMIZED_H), function()
            if F.clampGuiToViewport then
                pcall(F.clampGuiToViewport, chatWindow)
            end
        end)
    else
        clearFilterBtn.Visible = true
        chatStatusLbl.Size = UDim2.new(1, -100, 1, 0)
        updateChatHeaderStatus()
        chatScroll.Visible = true
        chatResizeHandle.Visible = true
        animateChatWindowSize(UDim2.new(0, currentChatW, 0, currentChatH), function()
            if F.clampGuiToViewport then
                pcall(F.clampGuiToViewport, chatWindow)
            end
            recalculateAllRowHeights(true)
        end)
        task.defer(function()
            if Hub.Alive and not S.chatMinimized then
                recalculateAllRowHeights(true)
            end
        end)
    end
end)

closeChatBtn.MouseButton1Click:Connect(function()
    S.chatSpyVisible = false
    chatWindow.Visible = false
    if UI.chatSpyToggleBtn and F.formatToggleText then
        UI.chatSpyToggleBtn.Text = F.formatToggleText("💬 Chat Filter Box", false)
    end
end)

track(chatWindow:GetPropertyChangedSignal("Visible"):Connect(function()
    if chatWindow.Visible then
        if F.getFloatingScale and chatScale then
            chatScale.Scale = F.getFloatingScale()
        end
        showChatBackground()
        updateChatHeaderStatus()
        if not S.chatMinimized then
            chatScroll.Visible = true
            recalculateAllRowHeights(true)
        end
    end
end))

local activeChatResize = nil
local resizeStartPos = nil
local resizeStartSize = nil

chatResizeHandle.InputBegan:Connect(function(input)
    if activeChatResize or S.chatMinimized then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        cancelSizeTween()
        showChatBackground()
        activeChatResize = input
        resizeStartPos = input.Position
        resizeStartSize = Vector2.new(currentChatW, currentChatH)

        local stConn
        stConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                if activeChatResize == input then
                    activeChatResize = nil
                end
                if stConn then stConn:Disconnect() end
            end
        end)
    end
end)

track(Svc.UIS.InputChanged:Connect(function(input)
    if chatWindow.Visible then
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            local inside = isPointerInsideChat(input.Position)
            S.isHoveringChat = inside
            if inside then
                showChatBackground()
            end
        end
    end

    if not activeChatResize then return end
    local isSame = (input == activeChatResize)
        or (activeChatResize.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
    if not isSame then return end

    showChatBackground()
    local sc = math.max((chatScale and chatScale.Scale) or 1, 0.5)
    local delta = input.Position - resizeStartPos
    currentChatW = math.clamp(math.floor(resizeStartSize.X + (delta.X / sc)), MIN_CHAT_W, MAX_CHAT_W)
    currentChatH = math.clamp(math.floor(resizeStartSize.Y + (delta.Y / sc)), MIN_CHAT_H, MAX_CHAT_H)
    chatWindow.Size = UDim2.new(0, currentChatW, 0, currentChatH)

    if F.clampGuiToViewport then
        pcall(F.clampGuiToViewport, chatWindow)
    end
    recalculateAllRowHeights(false)
end))

track(Svc.UIS.InputBegan:Connect(function(input)
    if not chatWindow.Visible then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if isPointerInsideChat(input.Position) then
            S.isHoveringChat = true
            showChatBackground()
        else
            S.isHoveringChat = false
        end
    end
end))

track(Svc.UIS.InputEnded:Connect(function(input)
    if input == activeChatResize then
        activeChatResize = nil
    end
end))

task.spawn(function()
    while Hub.Alive ~= false and task.wait(0.35) do
        if chatWindow and chatWindow.Parent and chatWindow.Visible and not S.chatMinimized then
            if not S.isHoveringChat and not activeChatResize and (os.clock() - lastChatInteractTime) >= IDLE_FADE_DELAY then
                makeChatBackgroundClear()
            end
        end
    end
end)

updateChatHeaderStatus()
rebuildChatDisplay()

track({
    Disconnect = function()
        cancelFadeTweens()
        cancelSizeTween()
        clearRenderedChatRows()
        if chatWindow then
            pcall(function() chatWindow:Destroy() end)
        end
    end
})

return true
