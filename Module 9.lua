local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end
local tpPage = UI.tpPage or UI.teleportPage or F.registerTab("TELEPORT", 504)

UI.tpPage = tpPage
UI.teleportPage = tpPage
if tpPage.CanvasSize.Y.Offset < 504 then
    tpPage.CanvasSize = UDim2.new(0, 0, 0, 504)
end

S.friendCache = S.friendCache or {}
S.chatTargetUsers = S.chatTargetUsers or {}

local function isPlayerInServer(p)
    if not p then return false end
    local ok, valid = pcall(function()
        return p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and valid == true
end

local function isLocalPlayer(p)
    return p ~= nil and S.player ~= nil and p.UserId == S.player.UserId
end

local function isSamePlayer(a, b)
    return a ~= nil and b ~= nil and a.UserId == b.UserId
end

local function getActiveSpectateTarget()
    return S.activeSpectateTarget or S.spectatingPlayer
end

for _, oldKey in ipairs({ "tpRefreshBtn", "tpQuickStopBtn", "searchBox", "tpClearSearchBtn", "pList" }) do
    if UI[oldKey] then
        pcall(function() UI[oldKey]:Destroy() end)
        UI[oldKey] = nil
    end
end

local baseZ = math.max(tpPage.ZIndex, 2)

local refreshBtn = F.createButton(tpPage, "🔄 Refresh Player List", 138, THEME.PRIMARY)
UI.tpRefreshBtn = refreshBtn

local quickStopBtn = Instance.new("TextButton", tpPage)
quickStopBtn.Size = UDim2.new(0.44, 0, 0, 28)
quickStopBtn.Position = UDim2.new(0.51, 0, 0, 138)
quickStopBtn.BackgroundColor3 = THEME.DANGER
quickStopBtn.TextColor3 = Color3.new(1, 1, 1)
quickStopBtn.Font = Enum.Font.GothamBold
quickStopBtn.TextSize = 9
quickStopBtn.TextTruncate = Enum.TextTruncate.AtEnd
quickStopBtn.ZIndex = baseZ + 2
quickStopBtn.Visible = false
Instance.new("UICorner", quickStopBtn).CornerRadius = UDim.new(0, 8)
local qsStroke = Instance.new("UIStroke", quickStopBtn)
qsStroke.Color = Color3.fromRGB(255, 180, 185)
qsStroke.Thickness = 1
qsStroke.Transparency = 0.45
UI.tpQuickStopBtn = quickStopBtn

local searchBox = F.createCleanTextBox(tpPage, UDim2.new(0.9, 0, 0, 26), UDim2.new(0.05, 0, 0, 172), "🔍 Cari nama / @username...", 10, false)
UI.searchBox = searchBox

local clearSearchBtn = Instance.new("TextButton", tpPage)
clearSearchBtn.Size = UDim2.new(0, 20, 0, 20)
clearSearchBtn.Position = UDim2.new(0.95, -23, 0, 175)
clearSearchBtn.BackgroundColor3 = Color3.fromRGB(55, 63, 78)
clearSearchBtn.TextColor3 = THEME.TEXT or Color3.fromRGB(245, 247, 250)
clearSearchBtn.Font = Enum.Font.GothamBold
clearSearchBtn.TextSize = 10
clearSearchBtn.Text = "X"
clearSearchBtn.AutoButtonColor = true
clearSearchBtn.Visible = false
clearSearchBtn.ZIndex = math.max(searchBox.ZIndex + 4, baseZ + 4)
Instance.new("UICorner", clearSearchBtn).CornerRadius = UDim.new(1, 0)
local clearBtnStroke = Instance.new("UIStroke", clearSearchBtn)
clearBtnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
clearBtnStroke.Color = Color3.fromRGB(82, 94, 116)
clearBtnStroke.Thickness = 1
UI.tpClearSearchBtn = clearSearchBtn

local pList = Instance.new("ScrollingFrame", tpPage)
pList.Size = UDim2.new(0.9, 0, 0, 135)
pList.Position = UDim2.new(0.05, 0, 0, 204)
pList.BackgroundColor3 = THEME.LIGHT or THEME.CARD
pList.BorderSizePixel = 0
pList.ScrollBarThickness = 3
pList.CanvasSize = UDim2.new(0, 0, 0, 0)
pList.ZIndex = baseZ + 1
Instance.new("UICorner", pList).CornerRadius = UDim.new(0, 8)
local pListStroke = Instance.new("UIStroke", pList)
pListStroke.Color = THEME.DARK_LIGHT or THEME.CARD_ROW or Color3.fromRGB(48, 55, 70)
pListStroke.Thickness = 1
UI.pList = pList

local pLayout = Instance.new("UIListLayout", pList)
pLayout.SortOrder = Enum.SortOrder.LayoutOrder
pLayout.Padding = UDim.new(0, 4)
pLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local pPad = Instance.new("UIPadding", pList)
pPad.PaddingTop = UDim.new(0, 4)
pPad.PaddingBottom = UDim.new(0, 4)

local STYLE_VIEW = {
    bg = Color3.fromRGB(66, 24, 32),
    stroke = Color3.fromRGB(255, 92, 102),
    strokeTrans = 0.1,
    thickness = 1.45,
    accent = Color3.fromRGB(255, 92, 102),
    nameColor = Color3.fromRGB(255, 226, 152),
    subColor = Color3.fromRGB(255, 156, 164)
}

local STYLE_CHAT = {
    bg = Color3.fromRGB(18, 52, 38),
    stroke = Color3.fromRGB(20, 218, 122),
    strokeTrans = 0.14,
    thickness = 1.25,
    accent = Color3.fromRGB(20, 218, 122),
    nameColor = Color3.fromRGB(165, 255, 205),
    subColor = Color3.fromRGB(98, 235, 165)
}

local STYLE_INSP = {
    bg = Color3.fromRGB(44, 26, 68),
    stroke = Color3.fromRGB(172, 102, 255),
    strokeTrans = 0.14,
    thickness = 1.25,
    accent = Color3.fromRGB(172, 102, 255),
    nameColor = Color3.fromRGB(228, 202, 255),
    subColor = Color3.fromRGB(194, 148, 255)
}

local STYLE_FRIEND = {
    bg = Color3.fromRGB(42, 36, 22),
    stroke = Color3.fromRGB(245, 194, 66),
    strokeTrans = 0.36,
    thickness = 1.1,
    accent = Color3.fromRGB(255, 204, 68),
    nameColor = Color3.fromRGB(255, 220, 96),
    subColor = Color3.fromRGB(232, 196, 118)
}

local refreshP
local friendQueue = {}
local friendQueuedMap = {}
local friendRetryCount = {}
local friendWorkerBusy = false
local bulkFriendLoading = false
local inspectWatcherBound = false

local function bindInspectWindowWatcher()
    if inspectWatcherBound or not UI.inspectWindow then return end
    inspectWatcherBound = true
    track(UI.inspectWindow:GetPropertyChangedSignal("Visible"):Connect(function()
        if not UI.inspectWindow.Visible and S.inspectedPlayer ~= nil then
            S.inspectedPlayer = nil
        end
        if refreshP then refreshP() end
    end))
end

local function enqueueFriendCheck(p, forceRecheck)
    if not isPlayerInServer(p) or isLocalPlayer(p) then return end
    local uid = tonumber(p.UserId)
    if not uid or uid <= 0 then return end
    if S.friendCache[uid] == true then return end
    if not forceRecheck and S.friendCache[uid] == false then return end
    if friendQueuedMap[uid] then return end

    if forceRecheck and S.friendCache[uid] == false then
        S.friendCache[uid] = nil
        friendRetryCount[uid] = 0
    end

    friendQueuedMap[uid] = true
    table.insert(friendQueue, p)

    if friendWorkerBusy then return end
    friendWorkerBusy = true
    task.spawn(function()
        while #friendQueue > 0 and Hub.Alive ~= false do
            local target = table.remove(friendQueue, 1)
            if target then
                local tUid = tonumber(target.UserId)
                if tUid then
                    friendQueuedMap[tUid] = nil
                end
                if tUid and isPlayerInServer(target) and S.friendCache[tUid] ~= true then
                    local ok, isFr = pcall(function()
                        return S.player:IsFriendsWith(tUid)
                    end)
                    if ok then
                        local boolRes = (isFr == true)
                        local changed = (S.friendCache[tUid] ~= boolRes)
                        S.friendCache[tUid] = boolRes
                        friendRetryCount[tUid] = nil
                        if boolRes and changed and refreshP then
                            task.defer(refreshP)
                        end
                        task.wait(0.1)
                    else
                        local tries = (friendRetryCount[tUid] or 0) + 1
                        friendRetryCount[tUid] = tries
                        task.wait(0.8)
                        if tries <= 4 and Hub.Alive ~= false and isPlayerInServer(target) and S.friendCache[tUid] == nil then
                            friendQueuedMap[tUid] = true
                            table.insert(friendQueue, target)
                        end
                    end
                end
            end
        end
        friendWorkerBusy = false
    end)
end
F.checkPlayerFriendStatus = enqueueFriendCheck

local function preloadAllFriendsBulk(forceRecheckServer)
    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if not isLocalPlayer(p) and S.friendCache[p.UserId] ~= true then
            enqueueFriendCheck(p, forceRecheckServer == true)
        end
    end

    if bulkFriendLoading or Hub.Alive == false then return end
    bulkFriendLoading = true
    task.spawn(function()
        local foundNew = false
        local okPages, pages = pcall(function()
            return Svc.Players:GetFriendsAsync(S.player.UserId)
        end)
        if okPages and pages then
            local pageCount = 0
            while Hub.Alive ~= false and pageCount < 8 do
                pageCount = pageCount + 1
                local okCur, current = pcall(function() return pages:GetCurrentPage() end)
                if okCur and type(current) == "table" then
                    for _, item in ipairs(current) do
                        local fid = type(item) == "table" and tonumber(item.Id) or nil
                        if fid and S.friendCache[fid] ~= true then
                            S.friendCache[fid] = true
                            foundNew = true
                        end
                    end
                end
                if pages.IsFinished then
                    break
                end
                local okNext = pcall(function() pages:AdvanceToNextPageAsync() end)
                if not okNext then
                    break
                end
            end
        end
        bulkFriendLoading = false
        if foundNew and Hub.Alive ~= false and refreshP then
            task.defer(refreshP)
        end
    end)
end

local function isInspectActiveFor(p)
    if not p or not isSamePlayer(S.inspectedPlayer, p) then return false end
    if UI.inspectWindow and UI.inspectWindow.Visible == false then
        return false
    end
    return true
end

local function syncQuickActionHeader()
    bindInspectWindowWatcher()
    local specTarget = getActiveSpectateTarget()
    local curSpec = isPlayerInServer(specTarget) and specTarget or nil
    local curInsp = (not curSpec and isPlayerInServer(S.inspectedPlayer) and isInspectActiveFor(S.inspectedPlayer)) and S.inspectedPlayer or nil

    if curSpec then
        refreshBtn.Size = UDim2.new(0.44, 0, 0, 28)
        refreshBtn.Text = "🔄 Refresh"
        quickStopBtn.BackgroundColor3 = THEME.DANGER
        qsStroke.Color = Color3.fromRGB(255, 180, 185)
        quickStopBtn.Text = "⛔ View: " .. tostring(curSpec.DisplayName)
        quickStopBtn.Visible = true
    elseif curInsp then
        refreshBtn.Size = UDim2.new(0.44, 0, 0, 28)
        refreshBtn.Text = "🔄 Refresh"
        quickStopBtn.BackgroundColor3 = THEME.PURPLE
        qsStroke.Color = Color3.fromRGB(215, 180, 255)
        quickStopBtn.Text = "⛔ Insp: " .. tostring(curInsp.DisplayName)
        quickStopBtn.Visible = true
    else
        quickStopBtn.Visible = false
        refreshBtn.Size = UDim2.new(0.9, 0, 0, 28)
        refreshBtn.Text = "🔄 Refresh Player List"
    end
end

local function closeActiveInspect()
    S.inspectedPlayer = nil
    if UI.inspectWindow then
        pcall(function() UI.inspectWindow.Visible = false end)
    end
    syncQuickActionHeader()
    if refreshP then refreshP() end
end

quickStopBtn.MouseButton1Click:Connect(function()
    if getActiveSpectateTarget() then
        if F.stopSpectating then
            F.stopSpectating(false)
        end
    elseif S.inspectedPlayer then
        closeActiveInspect()
        if F.Notify then
            F.Notify("Outfit Inspector", "Inspeksi pemain ditutup.", 1.8)
        end
    else
        syncQuickActionHeader()
    end
end)

local function getDistanceFromMe(targetPlayer, myPos)
    if not myPos or isLocalPlayer(targetPlayer) then return 0 end
    local tHrp = F.getHRP(targetPlayer)
    if not tHrp then return math.huge end
    return (tHrp.Position - myPos).Magnitude
end

local function formatSubStatusLine(item)
    local p = item.player
    local tags = {}
    if item.isSpec then table.insert(tags, "VIEWING") end
    if item.isChat then table.insert(tags, "CHAT") end
    if item.isInsp then table.insert(tags, "INSPECT") end
    if item.isFriend then table.insert(tags, "FRIEND") end

    local distStr = ""
    if item.isSelf then
        distStr = "YOU"
    elseif item.dist < math.huge then
        distStr = tostring(math.floor(item.dist + 0.5)) .. "m"
    end

    local prefix = (#tags > 0) and (table.concat(tags, "+") .. " • ") or ""
    local suffix = (distStr ~= "") and (" • " .. distStr) or ""
    return prefix .. "@" .. p.Name .. suffix
end

local playerRows = {}

local function destroyPlayerRowByUid(uid)
    local ref = playerRows[uid]
    if ref then
        if ref.row then
            pcall(function() ref.row:Destroy() end)
        end
        playerRows[uid] = nil
    end
end

local function getOrCreatePlayerRow(p)
    local uid = p.UserId
    local existing = playerRows[uid]
    if existing and existing.row and existing.row.Parent ~= nil then
        existing.player = p
        return existing
    end

    local rowZ = pList.ZIndex + 1

    local row = Instance.new("Frame", pList)
    row.Size = UDim2.new(1, -8, 0, 32)
    row.BackgroundColor3 = THEME.CARD_ROW or THEME.CARD
    row.BorderSizePixel = 0
    row.ZIndex = rowZ
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

    local rowStroke = Instance.new("UIStroke", row)
    rowStroke.Thickness = 0
    rowStroke.Transparency = 1

    local accentBar = Instance.new("Frame", row)
    accentBar.Size = UDim2.new(0, 3, 0, 20)
    accentBar.Position = UDim2.new(0, 3, 0.5, 0)
    accentBar.AnchorPoint = Vector2.new(0, 0.5)
    accentBar.BorderSizePixel = 0
    accentBar.ZIndex = rowZ + 1
    accentBar.Visible = false
    Instance.new("UICorner", accentBar).CornerRadius = UDim.new(1, 0)

    local nameLbl = Instance.new("TextLabel", row)
    nameLbl.Position = UDim2.new(0, 7, 0, 2)
    nameLbl.Size = UDim2.new(1, -135, 0, 15)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 10
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.ZIndex = rowZ + 1

    local subLbl = Instance.new("TextLabel", row)
    subLbl.Position = UDim2.new(0, 7, 0, 16)
    subLbl.Size = UDim2.new(1, -135, 0, 13)
    subLbl.BackgroundTransparency = 1
    subLbl.Font = Enum.Font.GothamMedium
    subLbl.TextSize = 8
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.TextTruncate = Enum.TextTruncate.AtEnd
    subLbl.ZIndex = rowZ + 1

    local inspBtn = Instance.new("TextButton", row)
    inspBtn.Size = UDim2.new(0, 24, 0, 22)
    inspBtn.Position = UDim2.new(1, -120, 0.5, 0)
    inspBtn.AnchorPoint = Vector2.new(0, 0.5)
    inspBtn.BackgroundColor3 = THEME.PURPLE
    inspBtn.TextColor3 = Color3.new(1, 1, 1)
    inspBtn.Font = Enum.Font.GothamBold
    inspBtn.TextSize = 10
    inspBtn.Text = "👕"
    inspBtn.ZIndex = rowZ + 2
    Instance.new("UICorner", inspBtn).CornerRadius = UDim.new(0, 5)
    local inspStroke = Instance.new("UIStroke", inspBtn)
    inspStroke.Color = Color3.new(1, 1, 1)
    inspStroke.Thickness = 0
    inspStroke.Transparency = 1

    local chatBtn = Instance.new("TextButton", row)
    chatBtn.Size = UDim2.new(0, 24, 0, 22)
    chatBtn.Position = UDim2.new(1, -93, 0.5, 0)
    chatBtn.AnchorPoint = Vector2.new(0, 0.5)
    chatBtn.BackgroundColor3 = THEME.CARD
    chatBtn.TextColor3 = Color3.new(1, 1, 1)
    chatBtn.Font = Enum.Font.GothamBold
    chatBtn.TextSize = 10
    chatBtn.Text = "💬"
    chatBtn.ZIndex = rowZ + 2
    Instance.new("UICorner", chatBtn).CornerRadius = UDim.new(0, 5)
    local chatStroke = Instance.new("UIStroke", chatBtn)
    chatStroke.Color = Color3.fromRGB(190, 255, 220)
    chatStroke.Thickness = 0
    chatStroke.Transparency = 1

    local viewBtn = Instance.new("TextButton", row)
    viewBtn.Size = UDim2.new(0, 31, 0, 22)
    viewBtn.Position = UDim2.new(1, -66, 0.5, 0)
    viewBtn.AnchorPoint = Vector2.new(0, 0.5)
    viewBtn.Font = Enum.Font.GothamBold
    viewBtn.TextSize = 10
    viewBtn.Text = "👁️"
    viewBtn.ZIndex = rowZ + 2
    Instance.new("UICorner", viewBtn).CornerRadius = UDim.new(0, 5)

    local goTpBtn = Instance.new("TextButton", row)
    goTpBtn.Size = UDim2.new(0, 28, 0, 22)
    goTpBtn.Position = UDim2.new(1, -32, 0.5, 0)
    goTpBtn.AnchorPoint = Vector2.new(0, 0.5)
    goTpBtn.Font = Enum.Font.GothamBold
    goTpBtn.TextSize = 9
    goTpBtn.Text = "TP"
    goTpBtn.ZIndex = rowZ + 2
    Instance.new("UICorner", goTpBtn).CornerRadius = UDim.new(0, 5)

    local ref = {
        player = p,
        row = row,
        stroke = rowStroke,
        accentBar = accentBar,
        nameLbl = nameLbl,
        subLbl = subLbl,
        inspBtn = inspBtn,
        inspStroke = inspStroke,
        chatBtn = chatBtn,
        chatStroke = chatStroke,
        viewBtn = viewBtn,
        goTpBtn = goTpBtn,
        item = nil
    }
    playerRows[uid] = ref

    inspBtn.MouseButton1Click:Connect(function()
        local curPlr = ref.player
        if not isPlayerInServer(curPlr) then return end
        if isInspectActiveFor(curPlr) then
            closeActiveInspect()
            return
        end
        local inspectFn = F.inspectPlayerOutfit or F.openOutfitInspector or F.inspectOutfit or F.inspectPlayer
        if type(inspectFn) == "function" then
            task.spawn(function()
                local ok, err = pcall(inspectFn, curPlr)
                if not ok then
                    if F.Notify then
                        F.Notify("Inspect Error", tostring(err):sub(1, 68), 3)
                    end
                    return
                end
                if S.inspectedPlayer == nil then
                    S.inspectedPlayer = curPlr
                end
                bindInspectWindowWatcher()
                if UI.inspectWindow then
                    if not UI.inspectWindow.Visible then
                        UI.inspectWindow.Visible = true
                    end
                    if F.clampGuiToViewport then
                        pcall(F.clampGuiToViewport, UI.inspectWindow)
                    end
                end
                if refreshP then
                    refreshP()
                end
            end)
        elseif F.Notify then
            F.Notify("Outfit Inspector", "Modul Outfit Inspector belum siap!", 2.2)
        end
    end)

    chatBtn.MouseButton1Click:Connect(function()
        local curPlr = ref.player
        if not isPlayerInServer(curPlr) then return end
        local tUid = curPlr.UserId
        if S.chatTargetUsers[tUid] == true then
            S.chatTargetUsers[tUid] = nil
        else
            S.chatTargetUsers[tUid] = true
            S.chatSpyVisible = true
            if UI.chatWindow then
                UI.chatWindow.Visible = true
                if F.clampGuiToViewport then
                    pcall(F.clampGuiToViewport, UI.chatWindow)
                end
            end
            if UI.chatSpyToggleBtn then
                UI.chatSpyToggleBtn.Text = F.formatToggleText("💬 Chat Filter Box", true)
            end
            if F.showChatBackground then
                pcall(F.showChatBackground)
            end
        end

        if F.updateChatHeaderStatus then
            pcall(F.updateChatHeaderStatus)
        end
        if F.rebuildChatDisplay then
            pcall(F.rebuildChatDisplay)
        end
        refreshP()
    end)

    viewBtn.MouseButton1Click:Connect(function()
        local curPlr = ref.player
        if not isPlayerInServer(curPlr) then return end
        if isLocalPlayer(curPlr) then
            if getActiveSpectateTarget() and F.stopSpectating then
                F.stopSpectating(false)
            end
            return
        end
        if F.startSpectate then
            F.startSpectate(curPlr)
        elseif F.Notify then
            F.Notify("Spectate", "Modul Spectate belum dimuat!", 2)
        end
    end)

    goTpBtn.MouseButton1Click:Connect(function()
        local curPlr = ref.player
        if not isPlayerInServer(curPlr) or isLocalPlayer(curPlr) then return end
        if S.tpEnabled == false then
            if F.Notify then F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON terlebih dahulu!", 2) end
            return
        end
        task.spawn(function()
            local tHrp = F.getHRP(curPlr)
            if not tHrp and F.resolveTargetSubjectAndPos then
                local _, _, pos = F.resolveTargetSubjectAndPos(curPlr)
                if pos and F.safeStreamAround then
                    F.safeStreamAround(pos, 2.2)
                    tHrp = F.getHRP(curPlr)
                end
            end
            if not tHrp then
                if F.Notify then
                    F.Notify("TP Gagal", curPlr.DisplayName .. " berada di luar jangkauan stream map!", 2.5)
                end
                return
            end
            if F.safeStreamAround then
                F.safeStreamAround(tHrp.Position, 1.5)
            end
            local offsetCF = tHrp.CFrame * CFrame.new(0, 0.5, 2.8)
            if F.smartTeleport(offsetCF) and F.Notify then
                F.Notify("TP Player", "Berhasil ke " .. curPlr.DisplayName, 1.8)
            end
        end)
    end)

    return ref
end

local function getSortedPlayersState(customQuery)
    local rawText = (type(customQuery) == "string") and customQuery or (searchBox and searchBox.Text or "")
    local rawQuery = rawText:lower():gsub("^%s*(.-)%s*$", "%1")
    if clearSearchBtn then
        clearSearchBtn.Visible = (rawQuery ~= "")
    end

    local myHrp = F.getHRP(S.player)
    local myPos = myHrp and myHrp.Position or nil
    local specTarget = getActiveSpectateTarget()
    local visibleEntries = {}
    local activeUids = {}

    for _, p in ipairs(Svc.Players:GetPlayers()) do
        local uid = p.UserId
        activeUids[uid] = true
        local isSelf = isLocalPlayer(p)
        if not isSelf and S.friendCache[uid] == nil then
            enqueueFriendCheck(p, false)
        end

        local isFriend = (not isSelf) and (S.friendCache[uid] == true)
        local isSpec = isSamePlayer(specTarget, p)
        local isInsp = isInspectActiveFor(p)
        local isChat = (S.chatTargetUsers and S.chatTargetUsers[uid] == true) or false
        local isPinnedActive = isSpec or isInsp or isChat

        local matchesQuery = true
        if rawQuery ~= "" then
            local dn = p.DisplayName:lower()
            local un = p.Name:lower()
            matchesQuery = (dn:find(rawQuery, 1, true) ~= nil)
                or (un:find(rawQuery, 1, true) ~= nil)
                or (isFriend and (rawQuery == "friend" or rawQuery == "teman"))
        end

        if matchesQuery or isPinnedActive then
            local rank = 6
            if isSpec then
                rank = 1
            elseif isInsp then
                rank = 2
            elseif isChat then
                rank = 3
            elseif isFriend then
                rank = 4
            elseif isSelf then
                rank = 5
            end

            table.insert(visibleEntries, {
                player = p,
                rank = rank,
                dist = getDistanceFromMe(p, myPos),
                isSelf = isSelf,
                isFriend = isFriend,
                isSpec = isSpec,
                isInsp = isInsp,
                isChat = isChat
            })
        else
            local hiddenRef = playerRows[uid]
            if hiddenRef and hiddenRef.row then
                hiddenRef.row.Visible = false
            end
        end
    end

    for cachedUid in pairs(playerRows) do
        if not activeUids[cachedUid] then
            destroyPlayerRowByUid(cachedUid)
        end
    end

    table.sort(visibleEntries, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        end
        if a.dist ~= b.dist then
            return a.dist < b.dist
        end
        return a.player.DisplayName:lower() < b.player.DisplayName:lower()
    end)

    return visibleEntries
end

refreshP = function(customQuery)
    if not pList or not pList.Parent then return end
    syncQuickActionHeader()

    local list = getSortedPlayersState(customQuery)

    for idx, item in ipairs(list) do
        local p = item.player
        local ref = getOrCreatePlayerRow(p)
        ref.item = item

        local activeStyle = nil
        if item.isSpec then
            activeStyle = STYLE_VIEW
        elseif item.isChat then
            activeStyle = STYLE_CHAT
        elseif item.isInsp then
            activeStyle = STYLE_INSP
        elseif item.isFriend then
            activeStyle = STYLE_FRIEND
        end

        ref.row.LayoutOrder = idx
        ref.row.Visible = true
        ref.row.BackgroundColor3 = activeStyle and activeStyle.bg or (THEME.CARD_ROW or THEME.CARD)

        if activeStyle then
            ref.stroke.Color = activeStyle.stroke
            ref.stroke.Thickness = activeStyle.thickness
            ref.stroke.Transparency = activeStyle.strokeTrans
            ref.accentBar.BackgroundColor3 = activeStyle.accent
            ref.accentBar.Visible = true
        else
            ref.stroke.Thickness = 0
            ref.stroke.Transparency = 1
            ref.accentBar.Visible = false
        end

        local icons = ""
        if item.isSpec then icons = icons .. "👁️" end
        if item.isChat then icons = icons .. "💬" end
        if item.isInsp then icons = icons .. "👕" end
        if item.isFriend then icons = icons .. "⭐" end
        if icons ~= "" then
            icons = icons .. " "
        elseif item.isSelf then
            icons = "👤 "
        end

        local leftOffset = activeStyle and 10 or 7
        ref.nameLbl.Position = UDim2.new(0, leftOffset, 0, 2)
        ref.nameLbl.Size = UDim2.new(1, -(128 + leftOffset), 0, 15)
        ref.nameLbl.Text = icons .. p.DisplayName

        if activeStyle then
            ref.nameLbl.TextColor3 = activeStyle.nameColor
        elseif item.isSelf then
            ref.nameLbl.TextColor3 = THEME.CYAN_TEXT or Color3.fromRGB(56, 189, 248)
        else
            ref.nameLbl.TextColor3 = THEME.TEXT
        end

        ref.subLbl.Position = UDim2.new(0, leftOffset, 0, 16)
        ref.subLbl.Size = UDim2.new(1, -(128 + leftOffset), 0, 13)
        ref.subLbl.Font = activeStyle and Enum.Font.GothamBold or Enum.Font.GothamMedium
        ref.subLbl.TextColor3 = activeStyle and activeStyle.subColor or THEME.SUBTEXT
        ref.subLbl.Text = formatSubStatusLine(item)

        ref.inspBtn.BackgroundColor3 = item.isInsp and Color3.fromRGB(172, 102, 255) or THEME.PURPLE
        ref.inspStroke.Thickness = item.isInsp and 1.1 or 0
        ref.inspStroke.Transparency = item.isInsp and 0 or 1

        ref.chatBtn.BackgroundColor3 = item.isChat and THEME.SECONDARY or THEME.CARD
        ref.chatStroke.Thickness = item.isChat and 1 or 0
        ref.chatStroke.Transparency = item.isChat and 0 or 1

        ref.viewBtn.BackgroundColor3 = item.isSpec and THEME.DANGER or (item.isSelf and THEME.CARD or Color3.fromRGB(210, 140, 24))
        ref.viewBtn.TextColor3 = item.isSelf and THEME.SUBTEXT or Color3.new(1, 1, 1)
        ref.viewBtn.TextSize = item.isSpec and 8 or 10
        ref.viewBtn.Text = item.isSpec and "STOP" or "👁️"

        ref.goTpBtn.BackgroundColor3 = item.isSelf and THEME.CARD or THEME.PRIMARY
        ref.goTpBtn.TextColor3 = item.isSelf and THEME.SUBTEXT or Color3.new(1, 1, 1)
    end

    pList.CanvasSize = UDim2.new(0, 0, 0, (#list * 36) + 8)
end

F.refreshP = refreshP
F.updatePlayerList = refreshP

local function updateDistanceLabelsOnly()
    if not pList or not pList.Parent or not tpPage.Visible then return end
    local myHrp = F.getHRP(S.player)
    local myPos = myHrp and myHrp.Position or nil
    for _, ref in pairs(playerRows) do
        local p = ref.player
        if isPlayerInServer(p) and ref.row and ref.row.Visible and ref.item and ref.subLbl then
            ref.item.dist = getDistanceFromMe(p, myPos)
            ref.subLbl.Text = formatSubStatusLine(ref.item)
        end
    end
end
F.updateLiveProximityOrder = updateDistanceLabelsOnly

refreshBtn.MouseButton1Click:Connect(function()
    preloadAllFriendsBulk(true)
    refreshP()
    if F.Notify then
        F.Notify("Player List", "Daftar pemain & teman diperbarui!", 1.5)
    end
end)

clearSearchBtn.MouseButton1Click:Connect(function()
    searchBox.Text = ""
    pcall(function() searchBox:ReleaseFocus() end)
    refreshP()
end)

track(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    refreshP()
end))

task.defer(bindInspectWindowWatcher)

track(Svc.Players.PlayerAdded:Connect(function(p)
    enqueueFriendCheck(p, false)
    if S.espEnabled and F.updateESP then
        task.delay(0.5, function()
            if Hub.Alive ~= false and S.espEnabled and isPlayerInServer(p) then
                pcall(F.updateESP)
            end
        end)
    end
    task.defer(refreshP)
end))

track(Svc.Players.PlayerRemoving:Connect(function(p)
    local uid = p.UserId
    destroyPlayerRowByUid(uid)
    friendQueuedMap[uid] = nil
    friendRetryCount[uid] = nil
    if isSamePlayer(S.inspectedPlayer, p) then
        S.inspectedPlayer = nil
    end
    task.defer(refreshP)
end))

task.spawn(function()
    while Hub.Alive ~= false and task.wait(2.5) do
        if tpPage.Visible then
            updateDistanceLabelsOnly()
        end
    end
end)

refreshP()
preloadAllFriendsBulk(false)

track({
    Disconnect = function()
        for uid in pairs(playerRows) do
            destroyPlayerRowByUid(uid)
        end
        table.clear(friendQueue)
        table.clear(friendQueuedMap)
        table.clear(friendRetryCount)
    end
})

return true
