local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

local miscPage = UI.miscPage or F.registerTab("MISC", 486)
UI.miscPage = miscPage
miscPage.CanvasSize = UDim2.new(0, 0, 0, 486)

S.fpsBoosted = false
S.instantEnabled = true
S.farClickEnabled = true
S.infZoomEnabled = true
S.antiVoidEnabled = true
if S.antiAFK == nil then S.antiAFK = true end
if not S.adminGuardMode then S.adminGuardMode = "Notify" end

local fireProxPrompt = (type(fireproximityprompt) == "function" and fireproximityprompt) or nil
local copyClip = (type(setclipboard) == "function" and setclipboard)
    or (type(toclipboard) == "function" and toclipboard) or nil

local function createHalfButton(label, xScale, yPos, bgColor)
    local b = Instance.new("TextButton", miscPage)
    b.Size = UDim2.new(0.43, 0, 0, 28)
    b.Position = UDim2.new(xScale, 0, 0, yPos)
    b.BackgroundColor3 = bgColor or THEME.CARD
    b.Text = label
    b.TextColor3 = THEME.TEXT or Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.AutoButtonColor = true
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke", b)
    st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Color = Color3.new(1, 1, 1)
    st.Thickness = 1
    st.Transparency = 0.86
    return b
end

-- 1. Chat Filter Box (Default: OFF)
local chatSpyBtn = F.createButton(miscPage, F.formatToggleText("💬 Chat Filter Box", S.chatSpyVisible == true), 8)
UI.chatSpyBtn = chatSpyBtn

local function syncChatSpyBtn()
    if chatSpyBtn and chatSpyBtn.Parent then
        chatSpyBtn.Text = F.formatToggleText("💬 Chat Filter Box", S.chatSpyVisible == true)
    end
end
F.syncChatSpyBtn = syncChatSpyBtn

if UI.chatWindow then
    track(UI.chatWindow:GetPropertyChangedSignal("Visible"):Connect(function()
        S.chatSpyVisible = (UI.chatWindow.Visible == true)
        syncChatSpyBtn()
    end))
end

chatSpyBtn.MouseButton1Click:Connect(function()
    local nextVis = not (S.chatSpyVisible == true)
    if F.setChatSpyVisible then
        F.setChatSpyVisible(nextVis)
    elseif F.toggleChatSpy then
        F.toggleChatSpy()
    else
        S.chatSpyVisible = nextVis
        if UI.chatWindow then
            UI.chatWindow.Visible = nextVis
            if nextVis and F.clampGuiToViewport then F.clampGuiToViewport(UI.chatWindow) end
        end
        if nextVis and F.refreshChatDisplay then pcall(F.refreshChatDisplay) end
    end
    syncChatSpyBtn()
end)

-- 2. ESP Player (Default: OFF)
local espBtn = F.createButton(miscPage, F.formatToggleText("👁️ ESP Player", S.espEnabled == true), 42)
UI.espBtn = espBtn

espBtn.MouseButton1Click:Connect(function()
    local nextEsp = not (S.espEnabled == true)
    if F.setEspState then
        F.setEspState(nextEsp)
    elseif F.toggleEsp then
        F.toggleEsp()
    else
        S.espEnabled = nextEsp
        if F.refreshEsp then pcall(F.refreshEsp)
        elseif F.updateAllEsp then pcall(F.updateAllEsp) end
    end
    espBtn.Text = F.formatToggleText("👁️ ESP Player", S.espEnabled == true)
end)

-- 3. Fullbright & No Fog (Default: OFF)
local fullbrightBtn = F.createButton(miscPage, F.formatToggleText("☀️ Fullbright & No Fog", S.fullbrightEnabled == true), 76)
UI.fullbrightBtn = fullbrightBtn

local applyingFb = false
local FB_AMBIENT = Color3.fromRGB(178, 178, 178)

local function enforceFullbrightProps()
    if applyingFb or not S.fullbrightEnabled or Hub.Alive == false then return end
    applyingFb = true
    pcall(function()
        if Svc.Lighting.Brightness ~= 2 then Svc.Lighting.Brightness = 2 end
        if Svc.Lighting.ClockTime ~= 14 then Svc.Lighting.ClockTime = 14 end
        if Svc.Lighting.FogStart ~= 0 then Svc.Lighting.FogStart = 0 end
        if Svc.Lighting.FogEnd < 100000 then Svc.Lighting.FogEnd = 100000 end
        if Svc.Lighting.GlobalShadows ~= false then Svc.Lighting.GlobalShadows = false end
        if Svc.Lighting.OutdoorAmbient ~= FB_AMBIENT then Svc.Lighting.OutdoorAmbient = FB_AMBIENT end
    end)
    applyingFb = false
end

track(Svc.Lighting.LightingChanged:Connect(function()
    if S.fullbrightEnabled then enforceFullbrightProps() end
end))

local function setFullbrightState(state, silent)
    local want = (state == true)
    if want and not S.fullbrightEnabled then
        S.origLighting = S.origLighting or {}
        S.origLighting.Brightness = Svc.Lighting.Brightness
        S.origLighting.ClockTime = Svc.Lighting.ClockTime
        S.origLighting.FogStart = Svc.Lighting.FogStart
        S.origLighting.FogEnd = Svc.Lighting.FogEnd
        S.origLighting.OutdoorAmbient = Svc.Lighting.OutdoorAmbient
        if not S.fpsBoosted then
            S.origLighting.GlobalShadows = Svc.Lighting.GlobalShadows
        end
    end
    S.fullbrightEnabled = want
    if fullbrightBtn and fullbrightBtn.Parent then
        fullbrightBtn.Text = F.formatToggleText("☀️ Fullbright & No Fog", want)
    end
    if want then
        enforceFullbrightProps()
    elseif S.origLighting then
        applyingFb = true
        pcall(function()
            Svc.Lighting.Brightness = S.origLighting.Brightness
            Svc.Lighting.ClockTime = S.origLighting.ClockTime
            if S.origLighting.FogStart ~= nil then Svc.Lighting.FogStart = S.origLighting.FogStart end
            Svc.Lighting.FogEnd = S.origLighting.FogEnd
            Svc.Lighting.OutdoorAmbient = S.origLighting.OutdoorAmbient
            if not S.fpsBoosted and S.origLighting.GlobalShadows ~= nil then
                Svc.Lighting.GlobalShadows = S.origLighting.GlobalShadows
            end
        end)
        applyingFb = false
    end
    if F.syncAtmospheres then pcall(F.syncAtmospheres) end
    if not silent and F.Notify then
        F.Notify("Fullbright", want and "Pencahayaan terang & bebas kabut aktif!" or "Pencahayaan kembali normal.", 2)
    end
end
F.setFullbrightState = setFullbrightState

fullbrightBtn.MouseButton1Click:Connect(function()
    setFullbrightState(not S.fullbrightEnabled, false)
end)

-- 4. Boost FPS (Potato) (Default: OFF)
local fpsBtn = F.createButton(miscPage, F.formatToggleText("🥔 Boost FPS (Potato)", false), 110)
UI.fpsBtn = fpsBtn

fpsBtn.MouseButton1Click:Connect(function()
    if F.togglePotatoFps then
        F.togglePotatoFps()
    end
end)

-- 5. Instant Interact (Default: ON)
local origPromptHold = setmetatable({}, { __mode = "k" })
local promptScanToken = 0
local instantBtn = F.createButton(miscPage, F.formatToggleText("⚡ Instant Interact", true), 144)
UI.instantBtn = instantBtn

local function applyInstantToPrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") then return end
    if origPromptHold[prompt] == nil then
        origPromptHold[prompt] = prompt.HoldDuration
    end
    if prompt.HoldDuration ~= 0 then
        pcall(function() prompt.HoldDuration = 0 end)
    end
end

local function restorePromptDurations()
    for prompt, origDur in pairs(origPromptHold) do
        if prompt and prompt.Parent ~= nil then
            pcall(function() prompt.HoldDuration = origDur end)
        end
    end
    table.clear(origPromptHold)
end

local function setInstantState(state)
    local want = (state == true)
    S.instantEnabled = want
    promptScanToken = promptScanToken + 1
    local myToken = promptScanToken
    if instantBtn and instantBtn.Parent then
        instantBtn.Text = F.formatToggleText("⚡ Instant Interact", want)
    end
    if want then
        task.spawn(function()
            local list = Svc.Workspace:GetDescendants()
            for idx = 1, #list do
                if Hub.Alive == false or not S.instantEnabled or myToken ~= promptScanToken then return end
                local inst = list[idx]
                if inst and inst.ClassName == "ProximityPrompt" then
                    applyInstantToPrompt(inst)
                end
                if idx % 1200 == 0 then
                    task.wait()
                end
            end
        end)
    else
        restorePromptDurations()
    end
end
F.setInstantState = setInstantState

track(Svc.ProximityPromptService.PromptShown:Connect(function(prompt)
    if S.instantEnabled then applyInstantToPrompt(prompt) end
end))

track(Svc.ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
    if not S.instantEnabled or not prompt then return end
    applyInstantToPrompt(prompt)
    if fireProxPrompt then
        pcall(fireProxPrompt, prompt)
    else
        pcall(function()
            prompt:InputHoldBegin()
            task.defer(function()
                if prompt and prompt.Parent then pcall(function() prompt:InputHoldEnd() end) end
            end)
        end)
    end
end))

instantBtn.MouseButton1Click:Connect(function()
    setInstantState(not S.instantEnabled)
end)

setInstantState(true)

-- 6. Far Click (Default: ON)
local FAR_CLICK_LABEL = "🖱️ Far Click"
local farClickBtn = F.createButton(miscPage, F.formatToggleText(FAR_CLICK_LABEL, true), 178)
UI.farClickBtn = farClickBtn

farClickBtn.MouseButton1Click:Connect(function()
    if F.toggleFarClick then
        F.toggleFarClick()
    else
        S.farClickEnabled = not S.farClickEnabled
        farClickBtn.Text = F.formatToggleText(FAR_CLICK_LABEL, S.farClickEnabled)
    end
end)

if F.setFarClickState then
    F.setFarClickState(true, true)
end

-- 7. Infinite Zoom (Default: ON)
local infZoomBtn = F.createButton(miscPage, F.formatToggleText("🔭 Infinite Zoom", true), 212)
UI.infZoomBtn = infZoomBtn

if not S.defaultMaxZoom or S.defaultMaxZoom <= 0 or S.defaultMaxZoom >= 99999 then
    local curMax = S.player.CameraMaxZoomDistance
    S.defaultMaxZoom = (curMax > 0 and curMax < 99999) and curMax or 128
end

local lockingZoom = false

local function setInfZoomState(state)
    local want = (state == true)
    S.infZoomEnabled = want
    if infZoomBtn and infZoomBtn.Parent then
        infZoomBtn.Text = F.formatToggleText("🔭 Infinite Zoom", want)
    end
    lockingZoom = true
    pcall(function()
        if want then
            local curMax = S.player.CameraMaxZoomDistance
            if curMax > 0 and curMax < 99999 then
                S.defaultMaxZoom = curMax
            end
            S.player.CameraMaxZoomDistance = 100000
        else
            S.player.CameraMaxZoomDistance = S.defaultMaxZoom or 128
        end
    end)
    lockingZoom = false
end
F.setInfZoomState = setInfZoomState

track(S.player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
    if lockingZoom or Hub.Alive == false then return end
    local curMax = S.player.CameraMaxZoomDistance
    if S.infZoomEnabled then
        if curMax > 0 and curMax < 99999 then
            S.defaultMaxZoom = curMax
        end
        if curMax < 100000 then
            lockingZoom = true
            pcall(function() S.player.CameraMaxZoomDistance = 100000 end)
            lockingZoom = false
        end
    elseif curMax > 0 and curMax < 99999 then
        S.defaultMaxZoom = curMax
    end
end))

infZoomBtn.MouseButton1Click:Connect(function()
    setInfZoomState(not S.infZoomEnabled)
end)

setInfZoomState(true)

-- 8. Anti-Void (Default: ON)
local antiVoidBtn = F.createButton(miscPage, F.formatToggleText("🛡️ Anti-Void", true), 246)
UI.antiVoidBtn = antiVoidBtn

local function setAntiVoidState(state)
    local want = (state == true)
    S.antiVoidEnabled = want
    if antiVoidBtn and antiVoidBtn.Parent then
        antiVoidBtn.Text = F.formatToggleText("🛡️ Anti-Void", want)
    end
    if want then
        local myHrp = F.getHRP(S.player)
        local curHum = (S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")) or S.hum
        if myHrp then
            local voidFloor = (tonumber(Svc.Workspace.FallenPartsDestroyHeight) or -500) + 80
            if (curHum and curHum.FloorMaterial ~= Enum.Material.Air) or (not S.lastSafePosition and myHrp.Position.Y > voidFloor) then
                S.lastSafePosition = myHrp.CFrame
            end
        end
    end
end
F.setAntiVoidState = setAntiVoidState

antiVoidBtn.MouseButton1Click:Connect(function()
    setAntiVoidState(not S.antiVoidEnabled)
end)

setAntiVoidState(true)

-- 9. Anti-AFK (Default: ON)
local antiAfkBtn = F.createButton(miscPage, F.formatToggleText("💤 Anti-AFK", S.antiAFK ~= false), 280)
UI.antiAfkBtn = antiAfkBtn

antiAfkBtn.MouseButton1Click:Connect(function()
    local nextAfk = not (S.antiAFK ~= false)
    if F.setAntiAfkState then
        F.setAntiAfkState(nextAfk)
    else
        S.antiAFK = nextAfk
    end
    antiAfkBtn.Text = F.formatToggleText("💤 Anti-AFK", S.antiAFK ~= false)
    if F.Notify then
        F.Notify("Anti-AFK", (S.antiAFK ~= false) and "Proteksi idle 20 menit aktif (ON)" or "Anti-AFK dimatikan (OFF)", 2)
    end
end)

-- 10. Admin Guard (Default: Notify)
local GUARD_MODES = { "Notify", "Auto-Hop", "OFF" }
local adminGuardBtn = F.createButton(miscPage, "🚨 Admin Guard: " .. tostring(S.adminGuardMode), 314)
UI.adminGuardBtn = adminGuardBtn

adminGuardBtn.MouseButton1Click:Connect(function()
    if F.cycleAdminGuardMode then
        F.cycleAdminGuardMode()
    else
        local curIdx = table.find(GUARD_MODES, S.adminGuardMode) or 1
        S.adminGuardMode = GUARD_MODES[(curIdx % #GUARD_MODES) + 1]
        if F.setAdminGuardMode then pcall(F.setAdminGuardMode, S.adminGuardMode) end
        if S.adminGuardMode ~= "OFF" and F.scanServerAdmins then pcall(F.scanServerAdmins) end
    end
    adminGuardBtn.Text = "🚨 Admin Guard: " .. tostring(S.adminGuardMode)
    if F.Notify then
        F.Notify("Admin Guard", "Mode diubah ke: " .. tostring(S.adminGuardMode), 2)
    end
end)

-- 11. Respawn & Rejoin
local respawnBtn = createHalfButton("🔄 Respawn", 0.05, 348, THEME.CARD)
local rejoinBtn = createHalfButton("🔁 Rejoin", 0.52, 348, THEME.PRIMARY)

respawnBtn.MouseButton1Click:Connect(function()
    if S.freezeEnabled and F.setFreezeState then pcall(F.setFreezeState, false, true) end
    local chr = S.player.Character
    local hum = chr and chr:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function() hum.Health = 0 end)
    elseif chr then
        pcall(function() chr:BreakJoints() end)
    end
end)

rejoinBtn.MouseButton1Click:Connect(function()
    if F.rejoinServer then
        F.rejoinServer()
        return
    end
    if F.Notify then F.Notify("Rejoin", "Memuat ulang ke server ini...", 2) end
    task.spawn(function()
        local ok = false
        if #tostring(game.JobId) > 0 then
            ok = pcall(function()
                Svc.TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, S.player)
            end)
        end
        if not ok then
            pcall(function() Svc.TeleportService:Teleport(game.PlaceId, S.player) end)
        end
    end)
end)

-- 12. Hop Normal & Low Server
local hopNormalBtn = createHalfButton("🌐 Hop Normal", 0.05, 380, THEME.CARD)
local hopLowBtn = createHalfButton("🔉 Low Server", 0.52, 380, THEME.SECONDARY)

local hoppingBusy = false
local function fallbackServerHop(preferLow)
    if hoppingBusy then return end
    hoppingBusy = true
    if F.Notify then
        F.Notify("Server Hop", preferLow and "Mencari server sepi..." or "Mencari server publik lain...", 2.4)
    end
    task.spawn(function()
        local order = preferLow and "Asc" or "Desc"
        local path = string.format("/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100", game.PlaceId, order)
        local targetId = nil
        for _, host in ipairs({ "https://games.roblox.com", "https://games.roproxy.com" }) do
            local raw = F.httpGet and F.httpGet(host .. path) or nil
            if type(raw) == "string" and #raw > 0 then
                local okDec, decoded = pcall(function() return Svc.HttpService:JSONDecode(raw) end)
                if okDec and type(decoded) == "table" and type(decoded.data) == "table" then
                    local candidates = {}
                    for _, srv in ipairs(decoded.data) do
                        local sid = type(srv) == "table" and tostring(srv.id or "") or ""
                        local playing = tonumber(srv and srv.playing) or 0
                        local maxP = tonumber(srv and srv.maxPlayers) or 0
                        if sid ~= "" and sid ~= game.JobId and playing > 0 and playing < maxP then
                            candidates[#candidates + 1] = sid
                            if preferLow and #candidates >= 3 then break end
                        end
                    end
                    if #candidates > 0 then
                        targetId = preferLow and candidates[1] or candidates[math.random(1, math.min(#candidates, 12))]
                        break
                    end
                end
            end
        end
        hoppingBusy = false
        if targetId then
            pcall(function()
                Svc.TeleportService:TeleportToPlaceInstance(game.PlaceId, targetId, S.player)
            end)
        elseif F.Notify then
            F.Notify("Server Hop", "Tidak menemukan server alternatif yang tersedia.", 2.5)
        end
    end)
end

hopNormalBtn.MouseButton1Click:Connect(function()
    if F.serverHop then F.serverHop(false) else fallbackServerHop(false) end
end)

hopLowBtn.MouseButton1Click:Connect(function()
    if F.serverHop then F.serverHop(true) else fallbackServerHop(true) end
end)

-- 13. Copy JobId
local copyJobBtn = F.createButton(miscPage, "📋 Copy JobId (" .. tostring(S.serverId or "Server") .. ")", 412)

copyJobBtn.MouseButton1Click:Connect(function()
    local jid = tostring(game.JobId or "")
    if copyClip and jid ~= "" then
        pcall(copyClip, jid)
        if F.Notify then F.Notify("JobId Disalin", "Server ID: " .. tostring(S.serverId), 2) end
    elseif F.Notify then
        F.Notify("Copy JobId", jid ~= "" and jid or "Studio / Local Server", 2.5)
    end
end)

-- 14. Panic Unload [End]
local panicBtn = F.createButton(miscPage, "⚠️ Panic Unload [End]", 446, THEME.DANGER)
local unloadingNow = false

local function triggerPanicUnload()
    if unloadingNow or not Hub.Alive then return end
    unloadingNow = true
    promptScanToken = promptScanToken + 1
    if S.farClickEnabled and F.setFarClickState then
        pcall(F.setFarClickState, false, true)
    end
    restorePromptDurations()
    if Hub.Cleanup then
        pcall(Hub.Cleanup)
    end
end
F.triggerPanicUnload = triggerPanicUnload

panicBtn.MouseButton1Click:Connect(triggerPanicUnload)

track(Svc.UIS.InputBegan:Connect(function(input, gpe)
    if gpe or Svc.UIS:GetFocusedTextBox() then return end
    if input.KeyCode == Enum.KeyCode.End then
        triggerPanicUnload()
    end
end))

track({
    Disconnect = function()
        promptScanToken = promptScanToken + 1
        restorePromptDurations()
    end
})

if F.Notify then
    F.Notify("DiL HUB", "Fully Loaded!", 2.5)
end

return true
