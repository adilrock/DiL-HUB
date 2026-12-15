local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end
local miscPage = UI.miscPage or F.registerTab("MISC", 524)

miscPage.CanvasSize = UDim2.new(0, 0, 0, 524)

S.adminGuardMode = S.adminGuardMode or "Notify"
if S.antiAFK == nil then S.antiAFK = true end

local stealthZoomDist = math.random(1380, 1840) + (math.random(11, 89) / 100)
local stealthFogDist = math.random(28500, 36500)
local applyingZoomGuard = false

local chatSpyToggleBtn = F.createButton(miscPage, F.formatToggleText("💬 Chat Filter Box", S.chatSpyVisible == true), 8)
UI.chatSpyToggleBtn = chatSpyToggleBtn

local espToggleBtn = F.createButton(miscPage, F.formatToggleText("ESP Player", S.espEnabled == true), 42)
UI.espToggleBtn = espToggleBtn

local freecamToggleBtn = F.createButton(miscPage, F.formatToggleText("🎥 Freecam Mode", S.freecamEnabled == true), 76)
UI.freecamToggleBtn = freecamToggleBtn

F.createSlider(miscPage, "Freecam Speed", 108, 124, 15, 200, S.freecamSpeed or 48, function(val)
    S.freecamSpeed = val
end)

local adminGuardBtn = F.createButton(miscPage, "🛡️ Admin Guard: " .. tostring(S.adminGuardMode), 142)
UI.adminGuardBtn = adminGuardBtn

local fbBtn = F.createButton(miscPage, F.formatToggleText("Fullbright & No Fog", S.fullbrightEnabled == true), 176)
local zoomBtn = F.createButton(miscPage, F.formatToggleText("Infinite Zoom", S.infZoomEnabled == true), 210)
local antiVoidBtn = F.createButton(miscPage, F.formatToggleText("Anti-Void Protection", S.antiVoidEnabled == true), 244)
local insBtn = F.createButton(miscPage, F.formatToggleText("Instant Interact", S.instantEnabled == true), 278)

local afkBtn = F.createButton(miscPage, F.formatToggleText("Anti-AFK", S.antiAFK ~= false), 312)
UI.afkBtn = afkBtn

local fpsBtn = F.createButton(miscPage, F.formatToggleText("🥔 Boost FPS (Potato)", S.fpsBoosted == true), 346)
UI.fpsBtn = fpsBtn

local respawnBtn = F.createButton(miscPage, "💀 Respawn", 380, THEME.DANGER)
respawnBtn.Size = UDim2.new(0.43, 0, 0, 28)
respawnBtn.Position = UDim2.new(0.05, 0, 0, 380)

local rejoinBtn = F.createButton(miscPage, "🔄 Rejoin", 380, THEME.PRIMARY)
rejoinBtn.Size = UDim2.new(0.43, 0, 0, 28)
rejoinBtn.Position = UDim2.new(0.52, 0, 0, 380)

local hopBtn = F.createButton(miscPage, "🌐 Hop Normal", 414, THEME.PRIMARY)
hopBtn.Size = UDim2.new(0.43, 0, 0, 28)
hopBtn.Position = UDim2.new(0.05, 0, 0, 414)

local lowHopBtn = F.createButton(miscPage, "🔉 Low Server", 414, THEME.PURPLE)
lowHopBtn.Size = UDim2.new(0.43, 0, 0, 28)
lowHopBtn.Position = UDim2.new(0.52, 0, 0, 414)

local copyIdBtn = F.createButton(miscPage, "📋 Copy JobId / Server ID", 448, THEME.CARD_ROW)
local panicBtn = F.createButton(miscPage, "🚨 Panic Unload [End]", 482, THEME.DANGER)

chatSpyToggleBtn.MouseButton1Click:Connect(function()
    S.chatSpyVisible = not S.chatSpyVisible
    if UI.chatWindow then
        UI.chatWindow.Visible = S.chatSpyVisible
        if S.chatSpyVisible and F.clampGuiToViewport then
            F.clampGuiToViewport(UI.chatWindow)
        end
    end
    if S.chatSpyVisible and F.showChatBackground then
        F.showChatBackground()
    end
    chatSpyToggleBtn.Text = F.formatToggleText("💬 Chat Filter Box", S.chatSpyVisible)
end)

espToggleBtn.MouseButton1Click:Connect(function()
    if F.setESPState then
        F.setESPState(not S.espEnabled)
    else
        S.espEnabled = not S.espEnabled
        espToggleBtn.Text = F.formatToggleText("ESP Player", S.espEnabled)
        if F.updateESP then F.updateESP() end
    end
end)

freecamToggleBtn.MouseButton1Click:Connect(function()
    if F.setFreecamState then
        F.setFreecamState(not S.freecamEnabled)
    else
        F.Notify("Freecam Mode", "Modul Freecam belum dimuat!", 2.5)
    end
end)

adminGuardBtn.MouseButton1Click:Connect(function()
    if F.cycleAdminGuardMode then
        F.cycleAdminGuardMode()
    end
end)

fbBtn.MouseButton1Click:Connect(function()
    if not S.fullbrightEnabled then
        S.origLighting = {
            Brightness = Svc.Lighting.Brightness,
            ClockTime = Svc.Lighting.ClockTime,
            FogEnd = Svc.Lighting.FogEnd,
            FogStart = Svc.Lighting.FogStart,
            GlobalShadows = S.fpsBoosted and (S.origLighting and S.origLighting.GlobalShadows) or Svc.Lighting.GlobalShadows,
            OutdoorAmbient = Svc.Lighting.OutdoorAmbient
        }
    end
    S.fullbrightEnabled = not S.fullbrightEnabled
    fbBtn.Text = F.formatToggleText("Fullbright & No Fog", S.fullbrightEnabled)
    if S.fullbrightEnabled then
        pcall(function()
            Svc.Lighting.Brightness = 2
            Svc.Lighting.ClockTime = 14
            Svc.Lighting.FogEnd = stealthFogDist
            Svc.Lighting.GlobalShadows = false
            Svc.Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
        end)
    else
        pcall(function()
            Svc.Lighting.Brightness = S.origLighting.Brightness
            Svc.Lighting.ClockTime = S.origLighting.ClockTime
            Svc.Lighting.FogEnd = S.origLighting.FogEnd
            if S.origLighting.FogStart ~= nil then
                Svc.Lighting.FogStart = S.origLighting.FogStart
            end
            Svc.Lighting.GlobalShadows = S.fpsBoosted and false or S.origLighting.GlobalShadows
            Svc.Lighting.OutdoorAmbient = S.origLighting.OutdoorAmbient
        end)
    end
    if F.syncAtmospheres then
        pcall(F.syncAtmospheres)
    end
end)

zoomBtn.MouseButton1Click:Connect(function()
    if not S.infZoomEnabled and S.player.CameraMaxZoomDistance < 1000 then
        S.defaultMaxZoom = S.player.CameraMaxZoomDistance
    end
    S.infZoomEnabled = not S.infZoomEnabled
    zoomBtn.Text = F.formatToggleText("Infinite Zoom", S.infZoomEnabled)
    local targetZoom = S.infZoomEnabled and stealthZoomDist or S.defaultMaxZoom
    if math.abs(S.player.CameraMaxZoomDistance - targetZoom) > 0.01 then
        applyingZoomGuard = true
        S.player.CameraMaxZoomDistance = targetZoom
        applyingZoomGuard = false
    end
end)

track(S.player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
    if applyingZoomGuard or not S.infZoomEnabled then return end
    if math.abs(S.player.CameraMaxZoomDistance - stealthZoomDist) > 1 then
        S.defaultMaxZoom = S.player.CameraMaxZoomDistance
        task.defer(function()
            if Hub.Alive and S.infZoomEnabled and math.abs(S.player.CameraMaxZoomDistance - stealthZoomDist) > 0.01 then
                applyingZoomGuard = true
                S.player.CameraMaxZoomDistance = stealthZoomDist
                applyingZoomGuard = false
            end
        end)
    end
end))

antiVoidBtn.MouseButton1Click:Connect(function()
    S.antiVoidEnabled = not S.antiVoidEnabled
    antiVoidBtn.Text = F.formatToggleText("Anti-Void Protection", S.antiVoidEnabled)
    if S.antiVoidEnabled then
        local myHrp = F.getHRP(S.player)
        if myHrp and S.hum and S.hum.FloorMaterial ~= Enum.Material.Air then
            S.lastSafePosition = myHrp.CFrame
        end
    end
end)

local hasFirePrompt = (type(fireproximityprompt) == "function")
local origPromptHold = setmetatable({}, { __mode = "k" })

local function restoreModifiedPrompts()
    for prompt, origDur in pairs(origPromptHold) do
        if prompt and prompt.Parent then
            pcall(function() prompt.HoldDuration = origDur end)
        end
    end
    table.clear(origPromptHold)
end

insBtn.MouseButton1Click:Connect(function()
    S.instantEnabled = not S.instantEnabled
    insBtn.Text = F.formatToggleText("Instant Interact", S.instantEnabled)
    if not S.instantEnabled then
        restoreModifiedPrompts()
    end
end)

track(Svc.ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
    if not S.instantEnabled or not prompt or not prompt.Parent then return end
    if hasFirePrompt then
        task.spawn(function()
            pcall(fireproximityprompt, prompt)
        end)
    else
        local prev = origPromptHold[prompt]
        if prev == nil then
            prev = prompt.HoldDuration
            origPromptHold[prompt] = prev
        end
        if prev and prev > 0 then
            pcall(function() prompt.HoldDuration = 0 end)
            task.delay(0.12, function()
                local saved = origPromptHold[prompt]
                origPromptHold[prompt] = nil
                if prompt and prompt.Parent and saved and saved > 0 then
                    pcall(function() prompt.HoldDuration = saved end)
                end
            end)
        end
    end
end))

afkBtn.MouseButton1Click:Connect(function()
    if F.setAntiAfkState then
        F.setAntiAfkState(not S.antiAFK, false)
    end
end)

fpsBtn.MouseButton1Click:Connect(function()
    if F.togglePotatoFps then
        F.togglePotatoFps()
    else
        F.Notify("Boost FPS", "Modul Potato FPS belum dimuat!", 2)
    end
end)

respawnBtn.MouseButton1Click:Connect(function()
    task.spawn(function()
        if S.freecamEnabled and F.setFreecamState then
            pcall(F.setFreecamState, false)
        end
        local myChar = S.player.Character
        if myChar then
            local myHrp = myChar:FindFirstChild("HumanoidRootPart")
            if myHrp and myHrp.Anchored then myHrp.Anchored = false end
            local myHum = myChar:FindFirstChildOfClass("Humanoid")
            if myHum then
                pcall(function() myHum.Health = 0 end)
            end
            F.Notify("Respawn", "Karakter berhasil di-reset!", 2)
        end
    end)
end)

rejoinBtn.MouseButton1Click:Connect(function()
    F.Notify("Rejoin", "Masuk kembali ke server...", 2)
    task.spawn(function()
        pcall(function()
            Svc.TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, S.player)
        end)
    end)
end)

hopBtn.MouseButton1Click:Connect(function()
    if F.serverHop then
        F.serverHop(false)
    end
end)

lowHopBtn.MouseButton1Click:Connect(function()
    if F.serverHop then
        F.serverHop(true)
    end
end)

copyIdBtn.MouseButton1Click:Connect(function()
    if setclipboard then
        pcall(function() setclipboard(tostring(game.JobId)) end)
        F.Notify("Copied!", "Server ID disalin ke clipboard!", 2)
    end
end)

local function triggerPanicUnload()
    if not Hub.Alive then return end
    S.isAutoSequencing = false
    S.antiAFK = false
    if F.disableAfkGuards then pcall(F.disableAfkGuards) end
    restoreModifiedPrompts()
    if S.fpsBoosted and F.restoreFpsBoost then
        pcall(F.restoreFpsBoost)
    elseif F.syncAtmospheres then
        pcall(F.syncAtmospheres)
    end
    if F.stopSpectating then pcall(F.stopSpectating, true) end
    if Hub.Cleanup then
        pcall(Hub.Cleanup)
    end
end
F.triggerPanicUnload = triggerPanicUnload

panicBtn.MouseButton1Click:Connect(triggerPanicUnload)

track(Svc.UIS.InputBegan:Connect(function(input, gpe)
    local isSim = (F.isAfkSimulating and F.isAfkSimulating()) or false
    if not gpe and not isSim and not Svc.UIS:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode.End then
        triggerPanicUnload()
    end
end))

track({
    Disconnect = function()
        restoreModifiedPrompts()
    end
})

task.delay(0.5, function()
    if env and not env.__ldr_busy then
        env.__ui_bridge = nil
        env.DiLHub = nil
    end
end)

F.Notify("DiL HUB v1.0", "18-Module Super Stealth v4.3 Ready!", 3)

return true
