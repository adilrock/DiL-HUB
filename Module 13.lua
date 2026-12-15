local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

if not UI.gui or not UI.gui.Parent then return end

S.inspectSourceMode = nil
if S.inspectMinimized == nil then S.inspectMinimized = false end

if UI.inspectWindow then
    pcall(function() UI.inspectWindow:Destroy() end)
    UI.inspectWindow = nil
    UI.inspectScale = nil
end

local initFloatingScale = (F.getFloatingScale and F.getFloatingScale())
    or math.min((UI.uiScale and UI.uiScale.Scale) or 1.0, 1.0)

local MIN_INSPECT_W, MIN_INSPECT_H = 340, 275
local MAX_INSPECT_W, MAX_INSPECT_H = 650, 520
local currentInspectW, currentInspectH = MIN_INSPECT_W, MIN_INSPECT_H

local inspectWindow = Instance.new("Frame", UI.gui)
inspectWindow.Name = F.randomString(10)
inspectWindow.AnchorPoint = Vector2.new(0, 0)
inspectWindow.Size = S.inspectMinimized and UDim2.new(0, 185, 0, 30) or UDim2.new(0, MIN_INSPECT_W, 0, MIN_INSPECT_H)
inspectWindow.Position = UDim2.new(0.5, 150, 0.5, -130)
inspectWindow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
inspectWindow.BackgroundTransparency = 0.22
inspectWindow.BorderSizePixel = 0
inspectWindow.Visible = false
inspectWindow.Active = true
Instance.new("UICorner", inspectWindow).CornerRadius = UDim.new(0, 8)
UI.inspectWindow = inspectWindow

local inspectScaleObj = Instance.new("UIScale", inspectWindow)
inspectScaleObj.Scale = initFloatingScale
UI.inspectScale = inspectScaleObj

local inspectStroke = Instance.new("UIStroke", inspectWindow)
inspectStroke.Color = Color3.fromRGB(65, 75, 95)
inspectStroke.Thickness = 1
inspectStroke.Transparency = 0.4

local inspectTopBar = Instance.new("Frame", inspectWindow)
inspectTopBar.Name = F.randomString(8)
inspectTopBar.Size = UDim2.new(1, 0, 0, 30)
inspectTopBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
inspectTopBar.BackgroundTransparency = 0.15
inspectTopBar.BorderSizePixel = 0
inspectTopBar.Active = true
Instance.new("UICorner", inspectTopBar).CornerRadius = UDim.new(0, 8)
F.makeDraggable(inspectTopBar, inspectWindow)

local inspectAvatarIcon = Instance.new("ImageLabel", inspectTopBar)
inspectAvatarIcon.Size = UDim2.new(0, 22, 0, 22)
inspectAvatarIcon.Position = UDim2.new(0, 6, 0.5, -11)
inspectAvatarIcon.BackgroundColor3 = THEME.CARD
inspectAvatarIcon.BackgroundTransparency = 0.2
Instance.new("UICorner", inspectAvatarIcon).CornerRadius = UDim.new(1, 0)

local inspectTitleLbl = Instance.new("TextLabel", inspectTopBar)
inspectTitleLbl.Size = UDim2.new(1, -172, 1, 0)
inspectTitleLbl.Position = UDim2.new(0, 32, 0, 0)
inspectTitleLbl.Text = "👕 INSPECT"
inspectTitleLbl.TextColor3 = THEME.TEXT
inspectTitleLbl.Font = Enum.Font.GothamBold
inspectTitleLbl.TextSize = 10
inspectTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
inspectTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
inspectTitleLbl.BackgroundTransparency = 1

local nativeEscInspectBtn = Instance.new("TextButton", inspectTopBar)
nativeEscInspectBtn.Size = UDim2.new(0, 64, 0, 22)
nativeEscInspectBtn.Position = UDim2.new(1, -134, 0.5, -11)
nativeEscInspectBtn.Text = "🔍 ESC UI"
nativeEscInspectBtn.BackgroundColor3 = Color3.fromRGB(115, 75, 225)
nativeEscInspectBtn.TextColor3 = Color3.new(1, 1, 1)
nativeEscInspectBtn.Font = Enum.Font.GothamBold
nativeEscInspectBtn.TextSize = 8
Instance.new("UICorner", nativeEscInspectBtn).CornerRadius = UDim.new(0, 5)

local minInspectBtn = Instance.new("TextButton", inspectTopBar)
minInspectBtn.Size = UDim2.new(0, 26, 0, 22)
minInspectBtn.Position = UDim2.new(1, -64, 0.5, -11)
minInspectBtn.Text = S.inspectMinimized and "+" or "-"
minInspectBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 68)
minInspectBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
minInspectBtn.Font = Enum.Font.GothamBold
minInspectBtn.TextSize = 13
Instance.new("UICorner", minInspectBtn).CornerRadius = UDim.new(0, 5)

local closeInspectBtn = Instance.new("TextButton", inspectTopBar)
closeInspectBtn.Size = UDim2.new(0, 26, 0, 22)
closeInspectBtn.Position = UDim2.new(1, -30, 0.5, -11)
closeInspectBtn.Text = "X"
closeInspectBtn.BackgroundColor3 = Color3.fromRGB(185, 42, 48)
closeInspectBtn.TextColor3 = Color3.new(1, 1, 1)
closeInspectBtn.Font = Enum.Font.GothamBold
closeInspectBtn.TextSize = 11
Instance.new("UICorner", closeInspectBtn).CornerRadius = UDim.new(0, 5)

local inspectSubBar = Instance.new("Frame", inspectWindow)
inspectSubBar.Name = F.randomString(8)
inspectSubBar.Size = UDim2.new(1, -12, 0, 24)
inspectSubBar.Position = UDim2.new(0, 6, 0, 32)
inspectSubBar.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
inspectSubBar.BackgroundTransparency = 0.3
inspectSubBar.BorderSizePixel = 0
inspectSubBar.Visible = not S.inspectMinimized
Instance.new("UICorner", inspectSubBar).CornerRadius = UDim.new(0, 6)

local totalOutfitPriceLbl = Instance.new("TextLabel", inspectSubBar)
totalOutfitPriceLbl.Size = UDim2.new(1, -88, 1, 0)
totalOutfitPriceLbl.Position = UDim2.new(0, 8, 0, 0)
totalOutfitPriceLbl.Text = "💰 Total : R$ 0 Robux"
totalOutfitPriceLbl.TextColor3 = THEME.SECONDARY
totalOutfitPriceLbl.Font = Enum.Font.GothamBold
totalOutfitPriceLbl.TextSize = 9
totalOutfitPriceLbl.TextXAlignment = Enum.TextXAlignment.Left
totalOutfitPriceLbl.TextTruncate = Enum.TextTruncate.AtEnd
totalOutfitPriceLbl.BackgroundTransparency = 1

local itemCountLbl = Instance.new("TextLabel", inspectSubBar)
itemCountLbl.Size = UDim2.new(0, 68, 1, 0)
itemCountLbl.Position = UDim2.new(1, -76, 0, 0)
itemCountLbl.Text = ""
itemCountLbl.TextColor3 = THEME.CYAN_TEXT
itemCountLbl.Font = Enum.Font.GothamBold
itemCountLbl.TextSize = 8
itemCountLbl.TextXAlignment = Enum.TextXAlignment.Right
itemCountLbl.TextTruncate = Enum.TextTruncate.AtEnd
itemCountLbl.BackgroundTransparency = 1

local inspectScroll = Instance.new("ScrollingFrame", inspectWindow)
inspectScroll.Name = F.randomString(8)
inspectScroll.Size = UDim2.new(1, -12, 1, -64)
inspectScroll.Position = UDim2.new(0, 6, 0, 59)
inspectScroll.BackgroundTransparency = 1
inspectScroll.BorderSizePixel = 0
inspectScroll.ScrollBarThickness = 4
inspectScroll.ScrollBarImageColor3 = Color3.fromRGB(200, 200, 205)
inspectScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
inspectScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
inspectScroll.Visible = not S.inspectMinimized

local inspectListLayout = Instance.new("UIListLayout", inspectScroll)
inspectListLayout.SortOrder = Enum.SortOrder.LayoutOrder
inspectListLayout.Padding = UDim.new(0, 5)
Instance.new("UIPadding", inspectScroll).PaddingBottom = UDim.new(0, 6)

track(inspectListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    if inspectScroll and inspectScroll.Parent then
        inspectScroll.CanvasSize = UDim2.new(0, 0, 0, inspectListLayout.AbsoluteContentSize.Y + 10)
    end
end))

local inspectResizeHandle = Instance.new("TextButton", inspectWindow)
inspectResizeHandle.Name = F.randomString(8)
inspectResizeHandle.Size = UDim2.new(0, 22, 0, 22)
inspectResizeHandle.AnchorPoint = Vector2.new(1, 1)
inspectResizeHandle.Position = UDim2.new(1, -2, 1, -2)
inspectResizeHandle.BackgroundTransparency = 1
inspectResizeHandle.Text = "◢"
inspectResizeHandle.TextColor3 = Color3.fromRGB(220, 220, 225)
inspectResizeHandle.Font = Enum.Font.GothamBold
inspectResizeHandle.TextSize = 14
inspectResizeHandle.Visible = not S.inspectMinimized
inspectResizeHandle.ZIndex = 15

local activeInspectSizeTw = nil
local function cancelInspectSizeTween()
    if activeInspectSizeTw then
        pcall(function() activeInspectSizeTw:Cancel() end)
        activeInspectSizeTw = nil
    end
end

local function animateInspectWindowSize(targetSize, onDone)
    cancelInspectSizeTween()
    local ok, tw = pcall(function()
        return Svc.TweenService:Create(
            inspectWindow,
            TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            { Size = targetSize }
        )
    end)
    if ok and tw then
        activeInspectSizeTw = tw
        tw.Completed:Connect(function()
            if activeInspectSizeTw == tw then activeInspectSizeTw = nil end
            if onDone then pcall(onDone) end
        end)
        tw:Play()
    else
        inspectWindow.Size = targetSize
        if onDone then pcall(onDone) end
    end
end

local activeInspectResizeInput, inspectResizeStartPos, startInspectSize = nil, nil, nil

inspectResizeHandle.InputBegan:Connect(function(input)
    if S.inspectMinimized or activeInspectResizeInput then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        cancelInspectSizeTween()
        activeInspectResizeInput = input
        inspectResizeStartPos = input.Position
        startInspectSize = Vector2.new(currentInspectW, currentInspectH)

        local stateConn
        stateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                if activeInspectResizeInput == input then activeInspectResizeInput = nil end
                if stateConn then stateConn:Disconnect() end
            end
        end)
    end
end)

track(Svc.UIS.InputChanged:Connect(function(input)
    if not activeInspectResizeInput then return end
    local isSame = (input == activeInspectResizeInput)
        or (activeInspectResizeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
    if not isSame then return end

    local delta = input.Position - inspectResizeStartPos
    local sf = math.max(UI.inspectScale.Scale, 0.5)
    currentInspectW = math.clamp(math.floor(startInspectSize.X + (delta.X / sf)), MIN_INSPECT_W, MAX_INSPECT_W)
    currentInspectH = math.clamp(math.floor(startInspectSize.Y + (delta.Y / sf)), MIN_INSPECT_H, MAX_INSPECT_H)
    inspectWindow.Size = UDim2.new(0, currentInspectW, 0, currentInspectH)
    if F.clampGuiToViewport then F.clampGuiToViewport(inspectWindow) end
end))

track(Svc.UIS.InputEnded:Connect(function(input)
    if input == activeInspectResizeInput then activeInspectResizeInput = nil end
end))

local function setInspectMinimizedState(minimized, instant)
    S.inspectMinimized = (minimized == true)
    if S.inspectMinimized then
        inspectSubBar.Visible = false
        inspectScroll.Visible = false
        inspectResizeHandle.Visible = false
        nativeEscInspectBtn.Visible = false
        closeInspectBtn.Visible = true
        minInspectBtn.Position = UDim2.new(1, -64, 0.5, -11)
        closeInspectBtn.Position = UDim2.new(1, -30, 0.5, -11)
        minInspectBtn.Text = "+"
        inspectTitleLbl.Size = UDim2.new(1, -98, 1, 0)
        inspectTitleLbl.Text = S.inspectedPlayer and S.inspectedPlayer.DisplayName or "Inspect"
        local minTarget = UDim2.new(0, 185, 0, 30)
        if instant then
            cancelInspectSizeTween()
            inspectWindow.Size = minTarget
            if F.clampGuiToViewport then F.clampGuiToViewport(inspectWindow) end
        else
            animateInspectWindowSize(minTarget, function()
                if F.clampGuiToViewport then F.clampGuiToViewport(inspectWindow) end
            end)
        end
    else
        minInspectBtn.Position = UDim2.new(1, -64, 0.5, -11)
        closeInspectBtn.Position = UDim2.new(1, -30, 0.5, -11)
        minInspectBtn.Text = "-"
        inspectTitleLbl.Size = UDim2.new(1, -172, 1, 0)
        inspectTitleLbl.Text = S.inspectedPlayer
            and string.format("%s (@%s)", S.inspectedPlayer.DisplayName, S.inspectedPlayer.Name)
            or "👕 INSPECT"
        nativeEscInspectBtn.Visible = true
        closeInspectBtn.Visible = true
        local fullTarget = UDim2.new(0, currentInspectW, 0, currentInspectH)
        if instant then
            cancelInspectSizeTween()
            inspectWindow.Size = fullTarget
            inspectSubBar.Visible = true
            inspectScroll.Visible = true
            inspectResizeHandle.Visible = true
            if F.clampGuiToViewport then F.clampGuiToViewport(inspectWindow) end
        else
            animateInspectWindowSize(fullTarget, function()
                if not S.inspectMinimized then
                    inspectSubBar.Visible = true
                    inspectScroll.Visible = true
                    inspectResizeHandle.Visible = true
                    if F.clampGuiToViewport then F.clampGuiToViewport(inspectWindow) end
                end
            end)
        end
    end
end

minInspectBtn.MouseButton1Click:Connect(function()
    setInspectMinimizedState(not S.inspectMinimized, false)
end)

local currentInspectSession, currentTotalRobux = 0, 0

closeInspectBtn.MouseButton1Click:Connect(function()
    currentInspectSession = currentInspectSession + 1
    if F.clearOutfitMetaQueue then F.clearOutfitMetaQueue() end
    S.inspectedPlayer = nil
    inspectWindow.Visible = false
    if F.refreshP then pcall(F.refreshP) end
end)

nativeEscInspectBtn.MouseButton1Click:Connect(function()
    if S.inspectedPlayer and F.openNativeRobloxInspect then
        F.openNativeRobloxInspect(S.inspectedPlayer)
    elseif F.Notify then
        F.Notify("ESC UI", "Pilih pemain yang masih berada di server!", 2)
    end
end)

local formatRobuxNumber = F.formatRobuxNumber or function(n)
    local s = tostring(math.floor(n or 0))
    return s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
end

local LIMITED_GOLD = Color3.fromRGB(250, 204, 21)
local ESC_PURPLE = Color3.fromRGB(115, 75, 225)

local function createInspectCard(session, entry, layoutOrder)
    local isBundle = (entry.kind == "Bundle")
    local numId = tonumber(entry.id)
    if not numId or numId <= 0 or not inspectScroll or not inspectScroll.Parent then return end
    numId = math.floor(numId)

    local card = Instance.new("Frame", inspectScroll)
    card.Name = F.randomString(7)
    card.LayoutOrder = layoutOrder or 1
    card.Size = UDim2.new(1, -6, 0, 82)
    card.BackgroundColor3 = isBundle and Color3.fromRGB(28, 31, 46) or Color3.fromRGB(24, 28, 38)
    card.BackgroundTransparency = 0.18
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
    local cStroke = Instance.new("UIStroke", card)
    cStroke.Color = isBundle and Color3.fromRGB(105, 85, 215) or Color3.fromRGB(55, 65, 82)
    cStroke.Thickness = 1
    cStroke.Transparency = 0.3

    local thumb = Instance.new("ImageLabel", card)
    thumb.Size = UDim2.new(0, 64, 0, 64)
    thumb.Position = UDim2.new(0, 8, 0.5, -32)
    thumb.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
    thumb.BackgroundTransparency = 0.15
    thumb.Image = isBundle
        and string.format("rbxthumb://type=BundleThumbnail&id=%d&w=150&h=150", numId)
        or string.format("rbxthumb://type=Asset&id=%d&w=150&h=150", numId)
    Instance.new("UICorner", thumb).CornerRadius = UDim.new(0, 6)

    local nameLbl = Instance.new("TextLabel", card)
    nameLbl.Size = UDim2.new(1, -82, 0, 15)
    nameLbl.Position = UDim2.new(0, 78, 0, 4)
    nameLbl.Text = entry.initialName or "Loading item info..."
    nameLbl.TextColor3 = THEME.TEXT
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 10
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.BackgroundTransparency = 1

    local creatorLbl = Instance.new("TextLabel", card)
    creatorLbl.Size = UDim2.new(1, -82, 0, 13)
    creatorLbl.Position = UDim2.new(0, 78, 0, 19)
    creatorLbl.Text = "By ..."
    creatorLbl.TextColor3 = THEME.CYAN_TEXT
    creatorLbl.Font = Enum.Font.GothamMedium
    creatorLbl.TextSize = 8
    creatorLbl.TextXAlignment = Enum.TextXAlignment.Left
    creatorLbl.TextTruncate = Enum.TextTruncate.AtEnd
    creatorLbl.BackgroundTransparency = 1

    local idLbl = Instance.new("TextLabel", card)
    idLbl.Size = UDim2.new(1, -82, 0, 12)
    idLbl.Position = UDim2.new(0, 78, 0, 32)
    idLbl.Text = string.format("%s  |  %s: %d", entry.category, isBundle and "Bundle ID" or "ID", numId)
    idLbl.TextColor3 = THEME.SUBTEXT
    idLbl.Font = Enum.Font.Gotham
    idLbl.TextSize = 8
    idLbl.TextXAlignment = Enum.TextXAlignment.Left
    idLbl.BackgroundTransparency = 1

    local priceLbl = Instance.new("TextLabel", card)
    priceLbl.Size = UDim2.new(1, -82, 0, 13)
    priceLbl.Position = UDim2.new(0, 78, 0, 44)
    priceLbl.Text = "🏷️ Price: Checking..."
    priceLbl.TextColor3 = THEME.SECONDARY
    priceLbl.Font = Enum.Font.GothamBold
    priceLbl.TextSize = 9
    priceLbl.TextXAlignment = Enum.TextXAlignment.Left
    priceLbl.BackgroundTransparency = 1

    local copyBtn = Instance.new("TextButton", card)
    copyBtn.Size = UDim2.new(0, 78, 0, 18)
    copyBtn.Position = UDim2.new(0, 78, 0, 59)
    copyBtn.Text = "📋 Copy ID"
    copyBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 72)
    copyBtn.TextColor3 = Color3.new(1, 1, 1)
    copyBtn.Font = Enum.Font.GothamBold
    copyBtn.TextSize = 8
    Instance.new("UICorner", copyBtn).CornerRadius = UDim.new(0, 5)

    local buyBtn = Instance.new("TextButton", card)
    buyBtn.Size = UDim2.new(0, 108, 0, 18)
    buyBtn.Position = UDim2.new(0, 162, 0, 59)
    buyBtn.Text = "🛒 Buy / View"
    buyBtn.BackgroundColor3 = THEME.SECONDARY
    buyBtn.TextColor3 = Color3.new(1, 1, 1)
    buyBtn.Font = Enum.Font.GothamBold
    buyBtn.TextSize = 8
    Instance.new("UICorner", buyBtn).CornerRadius = UDim.new(0, 5)

    local openEscFallback = false
    copyBtn.MouseButton1Click:Connect(function()
        if setclipboard then
            pcall(function() setclipboard(tostring(numId)) end)
            F.Notify("ID Disalin!", (isBundle and "Bundle ID: " or "Asset ID: ") .. tostring(numId), 2)
        end
    end)

    buyBtn.MouseButton1Click:Connect(function()
        task.spawn(function()
            if openEscFallback then
                if S.inspectedPlayer and F.openNativeRobloxInspect then
                    F.openNativeRobloxInspect(S.inspectedPlayer)
                end
            elseif isBundle then
                pcall(function() Svc.MarketplaceService:PromptBundlePurchase(S.player, numId) end)
            else
                pcall(function() Svc.MarketplaceService:PromptPurchase(S.player, numId) end)
            end
        end)
    end)

    local function isSessionValid()
        return Hub.Alive ~= false and session == currentInspectSession and card.Parent ~= nil
    end

    if F.enqueueOutfitMetaTask then
        F.enqueueOutfitMetaTask(function()
            if not isSessionValid() then return end

            local meta
            if isBundle and F.enrichBundleMetadata then
                meta = F.enrichBundleMetadata(entry.bundleInfo, isSessionValid)
            elseif F.fetchAssetMetadata then
                meta = F.fetchAssetMetadata(numId, entry.initialName, isSessionValid)
            end

            if not meta or not isSessionValid() then return end

            nameLbl.Text = (isBundle and "📦 " or "") .. (meta.name or entry.initialName or (entry.category .. " Item"))
            creatorLbl.Text = "By @" .. (meta.creatorName or "Roblox") .. (meta.hasVerified and " ☑️" or "")

            if meta.noResellers then
                openEscFallback = true
                priceLbl.Text = "🏷️ Limited : No Resellers"
                priceLbl.TextColor3 = THEME.WARNING
                buyBtn.Text = "🔍 View in ESC"
                buyBtn.BackgroundColor3 = ESC_PURPLE
            elseif meta.isForSale and type(meta.robuxPrice) == "number" and meta.robuxPrice > 0 then
                local fmtPrice = formatRobuxNumber(meta.robuxPrice)
                openEscFallback = (meta.isCollectible == true)
                if meta.isLimited then
                    priceLbl.Text = "🏷️ Limited : R$ " .. fmtPrice .. " Robux"
                    priceLbl.TextColor3 = LIMITED_GOLD
                    buyBtn.Text = openEscFallback and ("🛒 ESC (R$ " .. fmtPrice .. ")") or ("🛒 Buy (R$ " .. fmtPrice .. ")")
                else
                    priceLbl.Text = "🏷️ Price : R$ " .. fmtPrice .. " Robux"
                    priceLbl.TextColor3 = THEME.SECONDARY
                    buyBtn.Text = "🛒 Buy (R$ " .. fmtPrice .. ")"
                end
                buyBtn.BackgroundColor3 = THEME.SECONDARY
                currentTotalRobux = currentTotalRobux + meta.robuxPrice
                totalOutfitPriceLbl.Text = "💰 Total : R$ " .. formatRobuxNumber(currentTotalRobux) .. " Robux"
            elseif meta.isForSale and meta.robuxPrice == 0 then
                openEscFallback = (meta.isCollectible == true)
                priceLbl.Text = "🏷️ Price : FREE"
                priceLbl.TextColor3 = THEME.CYAN_TEXT
                buyBtn.Text = openEscFallback and "🛒 Free in ESC" or "🛒 Get Free"
                buyBtn.BackgroundColor3 = THEME.PRIMARY
            else
                openEscFallback = true
                priceLbl.Text = "🏷️ Status : Offsale"
                priceLbl.TextColor3 = THEME.WARNING
                buyBtn.Text = "🔍 View in ESC"
                buyBtn.BackgroundColor3 = ESC_PURPLE
            end
        end)
    end
end

F.inspectPlayerOutfit = function(targetPlr)
    if not targetPlr then return end
    S.inspectedPlayer = targetPlr
    currentInspectSession = currentInspectSession + 1
    local mySession = currentInspectSession
    currentTotalRobux = 0
    if F.clearOutfitMetaQueue then F.clearOutfitMetaQueue() end

    for _, child in ipairs(inspectScroll:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
    end
    inspectScroll.CanvasPosition = Vector2.zero
    inspectScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    if F.getFloatingScale and inspectScaleObj then
        inspectScaleObj.Scale = F.getFloatingScale()
    end

    inspectWindow.Visible = true
    if S.inspectMinimized then
        setInspectMinimizedState(false, true)
    elseif F.clampGuiToViewport then
        F.clampGuiToViewport(inspectWindow)
    end

    inspectAvatarIcon.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", targetPlr.UserId)
    inspectTitleLbl.Text = string.format("%s (@%s)", targetPlr.DisplayName, targetPlr.Name)
    totalOutfitPriceLbl.Text = "⏳ Menyinkronkan outfit..."
    itemCountLbl.Text = ""

    if F.refreshP then pcall(F.refreshP) end

    local function isMySessionActive()
        return Hub.Alive ~= false and mySession == currentInspectSession
    end

    task.spawn(function()
        if not F.collectPlayerOutfitEntries then
            totalOutfitPriceLbl.Text = "⚠️ Backend Outfit belum dimuat!"
            return
        end

        local finalEntries = F.collectPlayerOutfitEntries(targetPlr, isMySessionActive)
        if not isMySessionActive() or not finalEntries then return end

        totalOutfitPriceLbl.Text = "💰 Total : R$ 0 Robux"
        itemCountLbl.Text = string.format("📦 %d Item", #finalEntries)

        if #finalEntries == 0 then
            local emptyLbl = Instance.new("TextLabel", inspectScroll)
            emptyLbl.Size = UDim2.new(1, -12, 0, 40)
            emptyLbl.Text = "Tidak ada item katalog yang sedang digunakan."
            emptyLbl.TextColor3 = THEME.SUBTEXT
            emptyLbl.Font = Enum.Font.GothamMedium
            emptyLbl.TextSize = 10
            emptyLbl.BackgroundTransparency = 1
            inspectScroll.CanvasSize = UDim2.new(0, 0, 0, 50)
            return
        end

        for idx, entry in ipairs(finalEntries) do
            createInspectCard(mySession, entry, idx)
        end
        inspectScroll.CanvasSize = UDim2.new(0, 0, 0, (#finalEntries * 87) + 10)
    end)
end

track({
    Disconnect = function()
        currentInspectSession = currentInspectSession + 1
        activeInspectResizeInput = nil
        cancelInspectSizeTween()
        if inspectWindow then
            pcall(function() inspectWindow:Destroy() end)
        end
    end
})

return true
