local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end
local tpPage = UI.tpPage or F.registerTab("TELEPORT", 504)

tpPage.CanvasSize = UDim2.new(0, 0, 0, 504)

if S.tpEnabled == nil then S.tpEnabled = true end
if S.safeTpEnabled == nil then S.safeTpEnabled = true end
S.tweenSpeed = tonumber(S.tweenSpeed) or 65
S.clickTpEnabled = false

pcall(function()
    local bp = S.player:FindFirstChildOfClass("Backpack")
    if bp and bp:FindFirstChild("DiL Click-TP") then bp["DiL Click-TP"]:Destroy() end
    if S.player.Character and S.player.Character:FindFirstChild("DiL Click-TP") then
        S.player.Character["DiL Click-TP"]:Destroy()
    end
end)

local tpMasterBtn = F.createButton(tpPage, F.formatToggleText("Teleport", S.tpEnabled), 8)
tpMasterBtn.MouseButton1Click:Connect(function()
    S.tpEnabled = not S.tpEnabled
    tpMasterBtn.Text = F.formatToggleText("Teleport", S.tpEnabled)
    if not S.tpEnabled and S.activeTween then
        pcall(function() S.activeTween:Cancel() end)
        S.activeTween = nil
    end
end)

local tpModeBtn = F.createButton(tpPage, S.safeTpEnabled and "Teleport Mode: Tween (Safer)" or "Teleport Mode: Instant", 40)
tpModeBtn.MouseButton1Click:Connect(function()
    S.safeTpEnabled = not S.safeTpEnabled
    tpModeBtn.Text = S.safeTpEnabled and "Teleport Mode: Tween (Safer)" or "Teleport Mode: Instant"
end)

local initTweenVal = math.clamp(math.floor(S.tweenSpeed), 25, 350)
F.createSlider(tpPage, "Tween Speed", 72, 88, 25, 350, initTweenVal, function(val)
    S.tweenSpeed = val
end)

local clickTpBtn = F.createButton(tpPage, F.formatToggleText("🖱️ Click-TP", false), 104)

local mobileTapPaused = false
local mobClickPill = Instance.new("Frame", UI.gui)
mobClickPill.Name = F.randomString(9)
mobClickPill.AnchorPoint = Vector2.new(0, 0)
mobClickPill.Size = UDim2.new(0, 146, 0, 28)
mobClickPill.Position = UDim2.new(1, -160, 0, 52)
mobClickPill.BackgroundColor3 = THEME.BG
mobClickPill.BackgroundTransparency = 0.15
mobClickPill.BorderSizePixel = 0
mobClickPill.Visible = false
mobClickPill.Active = true
Instance.new("UICorner", mobClickPill).CornerRadius = UDim.new(0, 8)
local mobPillStroke = Instance.new("UIStroke", mobClickPill)
mobPillStroke.Color = THEME.SECONDARY
mobPillStroke.Thickness = 1.2
F.makeDraggable(mobClickPill, mobClickPill)
UI.mobClickPill = mobClickPill

local mobArmBtn = Instance.new("TextButton", mobClickPill)
mobArmBtn.Size = UDim2.new(1, -34, 0, 22)
mobArmBtn.Position = UDim2.new(0, 4, 0.5, -11)
mobArmBtn.Text = "🎯 Tap TP: READY"
mobArmBtn.BackgroundColor3 = THEME.SECONDARY
mobArmBtn.TextColor3 = Color3.new(1, 1, 1)
mobArmBtn.Font = Enum.Font.GothamBold
mobArmBtn.TextSize = 8
Instance.new("UICorner", mobArmBtn).CornerRadius = UDim.new(0, 6)

local mobClosePillBtn = Instance.new("TextButton", mobClickPill)
mobClosePillBtn.Size = UDim2.new(0, 24, 0, 22)
mobClosePillBtn.Position = UDim2.new(1, -27, 0.5, -11)
mobClosePillBtn.Text = "X"
mobClosePillBtn.BackgroundColor3 = THEME.DANGER
mobClosePillBtn.TextColor3 = Color3.new(1, 1, 1)
mobClosePillBtn.Font = Enum.Font.GothamBold
mobClosePillBtn.TextSize = 10
Instance.new("UICorner", mobClosePillBtn).CornerRadius = UDim.new(0, 6)

local function syncMobilePillVisual()
    if mobileTapPaused then
        mobArmBtn.Text = "⏸️ Tap TP: HOLD"
        mobArmBtn.BackgroundColor3 = THEME.WARNING
        mobPillStroke.Color = THEME.WARNING
    else
        mobArmBtn.Text = "🎯 Tap TP: READY"
        mobArmBtn.BackgroundColor3 = THEME.SECONDARY
        mobPillStroke.Color = THEME.SECONDARY
    end
end

local function setClickTpState(state)
    if S.clickTpEnabled == state then return end
    S.clickTpEnabled = state
    clickTpBtn.Text = F.formatToggleText("🖱️ Click-TP", state)

    if state then
        mobileTapPaused = false
        syncMobilePillVisual()
        if Svc.UIS.TouchEnabled then
            mobClickPill.Visible = true
            if F.clampGuiToViewport then F.clampGuiToViewport(mobClickPill) end
        end
        if Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled then
            F.Notify("Click-TP Aktif", "Tap singkat ke tanah untuk TP! (Geser layar tetap aman)", 2.8)
        else
            F.Notify("Click-TP Aktif", "Tahan [Left-Ctrl + Klik Kiri] ke titik tujuan!", 2.8)
        end
    else
        mobClickPill.Visible = false
    end
end
F.setClickTpState = setClickTpState

clickTpBtn.MouseButton1Click:Connect(function()
    setClickTpState(not S.clickTpEnabled)
end)

mobArmBtn.MouseButton1Click:Connect(function()
    mobileTapPaused = not mobileTapPaused
    syncMobilePillVisual()
end)

mobClosePillBtn.MouseButton1Click:Connect(function()
    setClickTpState(false)
end)

local function isPointInsideVisibleFrame(px, py, frame)
    if not frame or not frame.Visible or not frame.Parent then return false end
    local pos = frame.AbsolutePosition
    local sz = frame.AbsoluteSize
    return (px >= pos.X and px <= (pos.X + sz.X) and py >= pos.Y and py <= (pos.Y + sz.Y))
end

local function isPointOverHubUI(px, py)
    return isPointInsideVisibleFrame(px, py, UI.main)
        or isPointInsideVisibleFrame(px, py, UI.icon)
        or isPointInsideVisibleFrame(px, py, UI.chatWindow)
        or isPointInsideVisibleFrame(px, py, UI.inspectWindow)
        or isPointInsideVisibleFrame(px, py, UI.fcBar)
        or isPointInsideVisibleFrame(px, py, mobClickPill)
end

local lastClickTpTime = 0
local function performRaycastClickTP(screenX, screenY)
    if not S.clickTpEnabled or S.freecamEnabled then return end
    local now = os.clock()
    if (now - lastClickTpTime) < 0.22 then return end

    if S.tpEnabled == false then
        lastClickTpTime = now
        F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON terlebih dahulu!", 2)
        return
    end

    local cam = Svc.Workspace.CurrentCamera or S.camera
    local myHrp = F.getHRP(S.player)
    if not cam or not myHrp then return end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local ignoreList = { cam }
    if S.player.Character then
        table.insert(ignoreList, S.player.Character)
    end
    rayParams.FilterDescendantsInstances = ignoreList
    rayParams.IgnoreWater = false
    pcall(function() rayParams.RespectCanCollide = true end)

    local unitRay = cam:ScreenPointToRay(screenX, screenY)
    local hitResult = Svc.Workspace:Raycast(unitRay.Origin, unitRay.Direction * 2500, rayParams)
    if not hitResult then
        pcall(function() rayParams.RespectCanCollide = false end)
        hitResult = Svc.Workspace:Raycast(unitRay.Origin, unitRay.Direction * 2500, rayParams)
    end
    if not hitResult or not hitResult.Position then return end

    lastClickTpTime = now
    local _, curYaw, _ = myHrp.CFrame:ToEulerAnglesYXZ()
    local destCF = CFrame.new(hitResult.Position + Vector3.new(0, 3.2, 0)) * CFrame.fromEulerAnglesYXZ(0, curYaw, 0)

    task.spawn(function()
        F.smartTeleport(destCF)
    end)
end

local trackedTapInput = nil
local trackedTapStartPos = nil
local trackedTapStartTime = 0

track(Svc.UIS.InputBegan:Connect(function(input, gpe)
    if not S.clickTpEnabled or S.freecamEnabled or gpe then return end
    if Svc.UIS:GetFocusedTextBox() then return end

    local px, py = input.Position.X, input.Position.Y
    if isPointOverHubUI(px, py) then return end

    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        if Svc.UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
            performRaycastClickTP(px, py)
        end
    elseif input.UserInputType == Enum.UserInputType.Touch and not mobileTapPaused and not trackedTapInput then
        local cam = Svc.Workspace.CurrentCamera or S.camera
        local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
        local inThumbstickZone = (px < (vp.X * 0.34) and py > (vp.Y * 0.52))
        local inJumpZone = (px > (vp.X * 0.72) and py > (vp.Y * 0.58))
        if not inThumbstickZone and not inJumpZone then
            trackedTapInput = input
            trackedTapStartPos = Vector2.new(px, py)
            trackedTapStartTime = os.clock()
        end
    end
end))

track(Svc.UIS.InputEnded:Connect(function(input, gpe)
    if input ~= trackedTapInput then return end
    local startPos = trackedTapStartPos
    local dt = os.clock() - trackedTapStartTime
    trackedTapInput = nil
    trackedTapStartPos = nil

    if gpe or not S.clickTpEnabled or mobileTapPaused or S.freecamEnabled then return end
    local endPos = Vector2.new(input.Position.X, input.Position.Y)
    if isPointOverHubUI(endPos.X, endPos.Y) then return end

    if dt <= 0.25 and startPos and (endPos - startPos).Magnitude <= 10 then
        performRaycastClickTP(endPos.X, endPos.Y)
    end
end))

local bmFilePath = S.SAVE_FOLDER .. "/Place_" .. tostring(game.PlaceId) .. "_BM.json"

local function loadPlaceBookmarks()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local ok, raw = pcall(function()
        if isfile(bmFilePath) then return readfile(bmFilePath) end
        return nil
    end)
    if not ok or type(raw) ~= "string" or raw == "" then return end

    local okDec, decoded = pcall(function()
        return Svc.HttpService:JSONDecode(raw)
    end)
    if okDec and type(decoded) == "table" then
        local loaded = {}
        for _, item in ipairs(decoded) do
            if type(item) == "table" and type(item.name) == "string" and type(item.pos) == "table" and #item.pos >= 3 then
                local x, y, z = tonumber(item.pos[1]), tonumber(item.pos[2]), tonumber(item.pos[3])
                local yaw = tonumber(item.yaw) or 0
                if x and y and z then
                    table.insert(loaded, {
                        name = item.name,
                        cf = CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(0, yaw, 0)
                    })
                end
            end
        end
        S.savedBookmarks = loaded
    end
end

local function savePlaceBookmarks()
    if type(writefile) ~= "function" then return end
    pcall(function()
        if makefolder and isfolder and not isfolder(S.SAVE_FOLDER) then
            makefolder(S.SAVE_FOLDER)
        end
        local payload = {}
        for _, bm in ipairs(S.savedBookmarks) do
            if bm and bm.cf then
                local _, yaw, _ = bm.cf:ToEulerAnglesYXZ()
                table.insert(payload, {
                    name = tostring(bm.name or "Lokasi"),
                    pos = {
                        math.floor(bm.cf.X * 100) / 100,
                        math.floor(bm.cf.Y * 100) / 100,
                        math.floor(bm.cf.Z * 100) / 100
                    },
                    yaw = math.floor(yaw * 10000) / 10000
                })
            end
        end
        writefile(bmFilePath, Svc.HttpService:JSONEncode(payload))
    end)
end
F.savePlaceBookmarks = savePlaceBookmarks

loadPlaceBookmarks()

local bmHeader = Instance.new("TextLabel", tpPage)
bmHeader.Size = UDim2.new(0.9, 0, 0, 14)
bmHeader.Position = UDim2.new(0.05, 0, 0, 344)
bmHeader.Text = "📍 MULTI-SLOT LOCATION BOOKMARKS (AUTO-SAVE)"
bmHeader.TextColor3 = THEME.CYAN_TEXT
bmHeader.Font = Enum.Font.GothamBold
bmHeader.TextSize = 9
bmHeader.BackgroundTransparency = 1
bmHeader.TextXAlignment = Enum.TextXAlignment.Left

local bmNameBox = F.createCleanTextBox(tpPage, UDim2.new(0.55, 0, 0, 26), UDim2.new(0.05, 0, 0, 361), "Nama Lokasi (Opsional)", 9, true)

local addBmBtn = Instance.new("TextButton", tpPage)
addBmBtn.Size = UDim2.new(0.33, 0, 0, 26)
addBmBtn.Position = UDim2.new(0.62, 0, 0, 361)
addBmBtn.Text = "+ Save Pos"
addBmBtn.BackgroundColor3 = THEME.SECONDARY
addBmBtn.TextColor3 = Color3.new(1, 1, 1)
addBmBtn.Font = Enum.Font.GothamBold
addBmBtn.TextSize = 9
Instance.new("UICorner", addBmBtn).CornerRadius = UDim.new(0, 8)

local bmList = Instance.new("ScrollingFrame", tpPage)
bmList.Size = UDim2.new(0.9, 0, 0, 96)
bmList.Position = UDim2.new(0.05, 0, 0, 392)
bmList.BackgroundColor3 = THEME.LIGHT
bmList.BorderSizePixel = 0
bmList.ScrollBarThickness = 3
Instance.new("UICorner", bmList).CornerRadius = UDim.new(0, 8)
local bmStroke = Instance.new("UIStroke", bmList)
bmStroke.Color = THEME.DARK_LIGHT
bmStroke.Thickness = 1
local bmLayout = Instance.new("UIListLayout", bmList)
bmLayout.Padding = UDim.new(0, 4)
bmLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
Instance.new("UIPadding", bmList).PaddingTop = UDim.new(0, 4)

local function renderBookmarks()
    if not bmList or not bmList.Parent then return end
    for _, v in ipairs(bmList:GetChildren()) do
        if v:IsA("Frame") or v:IsA("TextLabel") then v:Destroy() end
    end
    if #S.savedBookmarks == 0 then
        local empty = Instance.new("TextLabel", bmList)
        empty.Size = UDim2.new(0.9, 0, 0, 26)
        empty.Text = "Belum ada bookmark posisi tersimpan di map ini"
        empty.TextColor3 = THEME.PLACEHOLDER
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 8
        empty.BackgroundTransparency = 1
        bmList.CanvasSize = UDim2.new(0, 0, 0, 32)
        return
    end
    for idx, bm in ipairs(S.savedBookmarks) do
        local row = Instance.new("Frame", bmList)
        row.Size = UDim2.new(0.96, 0, 0, 26)
        row.BackgroundColor3 = THEME.CARD_ROW
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel", row)
        lbl.Size = UDim2.new(0.56, -6, 1, 0)
        lbl.Position = UDim2.new(0, 6, 0, 0)
        lbl.Text = "📌 " .. bm.name
        lbl.TextColor3 = THEME.TEXT
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.BackgroundTransparency = 1

        local tpBmBtn = Instance.new("TextButton", row)
        tpBmBtn.Size = UDim2.new(0.24, 0, 0, 20)
        tpBmBtn.Position = UDim2.new(0.56, 0, 0.5, -10)
        tpBmBtn.Text = "⚡ TP"
        tpBmBtn.BackgroundColor3 = THEME.PRIMARY
        tpBmBtn.TextColor3 = Color3.new(1, 1, 1)
        tpBmBtn.Font = Enum.Font.GothamBold
        tpBmBtn.TextSize = 8
        Instance.new("UICorner", tpBmBtn).CornerRadius = UDim.new(0, 5)

        local delBmBtn = Instance.new("TextButton", row)
        delBmBtn.Size = UDim2.new(0.16, 0, 0, 20)
        delBmBtn.Position = UDim2.new(0.82, 0, 0.5, -10)
        delBmBtn.Text = "🗑️"
        delBmBtn.BackgroundColor3 = THEME.DANGER
        delBmBtn.TextColor3 = Color3.new(1, 1, 1)
        delBmBtn.Font = Enum.Font.GothamBold
        delBmBtn.TextSize = 8
        Instance.new("UICorner", delBmBtn).CornerRadius = UDim.new(0, 5)

        tpBmBtn.MouseButton1Click:Connect(function()
            if S.tpEnabled == false then
                F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON terlebih dahulu!", 2)
                return
            end
            task.spawn(function()
                F.safeStreamAround(bm.cf.Position, 2)
                if F.smartTeleport(bm.cf) then
                    F.Notify("Bookmark TP", "Teleport ke: " .. bm.name, 1.5)
                end
            end)
        end)

        delBmBtn.MouseButton1Click:Connect(function()
            table.remove(S.savedBookmarks, idx)
            savePlaceBookmarks()
            renderBookmarks()
            F.Notify("Bookmark", "Lokasi '" .. bm.name .. "' dihapus", 1.5)
        end)
    end
    bmList.CanvasSize = UDim2.new(0, 0, 0, (#S.savedBookmarks * 30) + 8)
end
F.renderBookmarks = renderBookmarks

addBmBtn.MouseButton1Click:Connect(function()
    local myHrp = F.getHRP(S.player)
    if not myHrp then F.Notify("Error", "Karakter belum siap!", 2); return end
    local cleanName = bmNameBox.Text:gsub("^%s*(.-)%s*$", "%1")
    if cleanName == "" then cleanName = "Lokasi #" .. (#S.savedBookmarks + 1) end
    local _, curYaw, _ = myHrp.CFrame:ToEulerAnglesYXZ()
    local savedCF = CFrame.new(myHrp.Position) * CFrame.fromEulerAnglesYXZ(0, curYaw, 0)
    table.insert(S.savedBookmarks, { name = cleanName, cf = savedCF })
    bmNameBox.Text = ""
    savePlaceBookmarks()
    renderBookmarks()
    F.Notify("Bookmark Saved", "Tersimpan otomatis: " .. cleanName, 2)
end)

renderBookmarks()

track({
    Disconnect = function()
        S.clickTpEnabled = false
        if mobClickPill then
            pcall(function() mobClickPill:Destroy() end)
        end
    end
})

return true
