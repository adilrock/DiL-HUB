local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

local miscPage = UI.miscPage or F.registerTab("MISC", 520)
UI.miscPage = miscPage
miscPage.CanvasSize = UDim2.new(0, 0, 0, 520)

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
    if nextVis and F.refreshChatDisplay then pcall(F.refreshChatDisplay)
    elseif nextVis and F.rebuildChatDisplay then pcall(F.rebuildChatDisplay) end
  end
  syncChatSpyBtn()
end)

-- 2. Freecam Mode [Alt+F] (Default: OFF)
local freecamBtn = F.createButton(miscPage, F.formatToggleText("🎥 Freecam Mode", S.freecamEnabled == true), 42)
UI.freecamToggleBtn = freecamBtn
UI.freecamBtn = freecamBtn

local function syncFreecamBtn()
  if freecamBtn and freecamBtn.Parent then
    freecamBtn.Text = F.formatToggleText("🎥 Freecam Mode", S.freecamEnabled == true)
  end
end
F.syncFreecamBtn = syncFreecamBtn

freecamBtn.MouseButton1Click:Connect(function()
  local nextFc = not (S.freecamEnabled == true)
  if F.setFreecamState then
    F.setFreecamState(nextFc)
  elseif F.toggleFreecam then
    F.toggleFreecam()
  else
    S.freecamEnabled = nextFc
  end
  syncFreecamBtn()
end)

track(Svc.UIS.InputEnded:Connect(function(inp)
  if inp.KeyCode == Enum.KeyCode.F then
    task.defer(syncFreecamBtn)
  end
end))

local camTypeConn = nil
local function bindCamTypeSync()
  if camTypeConn then pcall(function() camTypeConn:Disconnect() end); camTypeConn = nil end
  local cam = Svc.Workspace.CurrentCamera
  if cam then
    camTypeConn = cam:GetPropertyChangedSignal("CameraType"):Connect(function()
      task.defer(syncFreecamBtn)
    end)
  end
end
bindCamTypeSync()
track(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamTypeSync))

-- 3. ESP Player (Default: OFF)
local espBtn = F.createButton(miscPage, F.formatToggleText("👁️ ESP Player", S.espEnabled == true), 76)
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

-- 4. Fullbright & No Fog (Default: OFF)
local fullbrightBtn = F.createButton(miscPage, F.formatToggleText("☀️ Fullbright & No Fog", S.fullbrightEnabled == true), 110)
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

-- 5. Boost FPS (Potato) (Default: OFF)
local fpsBtn = F.createButton(miscPage, F.formatToggleText("🥔 Boost FPS (Potato)", false), 144)
UI.fpsBtn = fpsBtn

fpsBtn.MouseButton1Click:Connect(function()
  if F.togglePotatoFps then
    F.togglePotatoFps()
  end
end)

-- 6. Instant Interact (Default: ON - Zero Lag Event-Driven)
local origPromptHold = setmetatable({}, { __mode = "k" })
local instantBtn = F.createButton(miscPage, F.formatToggleText("⚡ Instant Interact", true), 178)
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

local function applyNearPromptsRadius()
  local myHrp = F.getHRP(S.player)
  if not myHrp or not Svc.Workspace.GetPartBoundsInRadius then return end
  local ok, parts = pcall(function()
    return Svc.Workspace:GetPartBoundsInRadius(myHrp.Position, 30)
  end)
  if not ok or type(parts) ~= "table" then return end
  for i = 1, #parts do
    local p = parts[i]
    if p then
      local pp = p:FindFirstChildWhichIsA("ProximityPrompt", true)
      if pp then applyInstantToPrompt(pp) end
      if p.Parent and p.Parent ~= Svc.Workspace then
        local pp2 = p.Parent:FindFirstChildOfClass("ProximityPrompt")
        if pp2 then applyInstantToPrompt(pp2) end
      end
    end
  end
end

local function setInstantState(state)
  local want = (state == true)
  S.instantEnabled = want
  if instantBtn and instantBtn.Parent then
    instantBtn.Text = F.formatToggleText("⚡ Instant Interact", want)
  end
  if want then
    task.defer(function()
      if Hub.Alive ~= false and S.instantEnabled then
        applyNearPromptsRadius()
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

-- 7. Far Click (Default: ON)
local FAR_CLICK_LABEL = "🖱️ Far Click"
local farClickBtn = F.createButton(miscPage, F.formatToggleText(FAR_CLICK_LABEL, true), 212)
UI.farClickBtn = farClickBtn

farClickBtn.MouseButton1Click:Connect(function()
  if F.toggleFarClick then
    F.toggleFarClick()
  else
    S.farClickEnabled = not S.farClickEnabled
    farClickBtn.Text = F.formatToggleText(FAR_CLICK_LABEL, S.farClickEnabled)
  end
end)

if F.setFarClickState and not S.farClickEnabled then
  F.setFarClickState(true, true)
end

-- 8. Infinite Zoom (Default: ON)
local infZoomBtn = F.createButton(miscPage, F.formatToggleText("🔭 Infinite Zoom", true), 246)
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

-- 9. Anti-Void (Default: ON)
local antiVoidBtn = F.createButton(miscPage, F.formatToggleText("🛡️ Anti-Void", true), 280)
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

-- 10. Anti-AFK (Default: ON)
local antiAfkBtn = F.createButton(miscPage, F.formatToggleText("💤 Anti-AFK", S.antiAFK ~= false), 314)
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

-- 11. Admin Guard (Default: Notify)
local GUARD_MODES = { "Notify", "Auto-Hop", "OFF" }
local adminGuardBtn = F.createButton(miscPage, "🚨 Admin Guard: " .. tostring(S.adminGuardMode), 348)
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

-- 12. Respawn (In-Place Void-Safe) & Rejoin
local respawnBtn = createHalfButton("🔄 Respawn", 0.05, 382, THEME.CARD)
local rejoinBtn = createHalfButton("🔁 Rejoin", 0.52, 382, THEME.PRIMARY)

local pendingRespawnCF = nil
local pendingRespawnCamCF = nil
local pendingRespawnUntil = 0
local respawnToken = 0
local respawnHoldConn = nil
local lastKnownAliveCF = nil
local lastKnownGroundedCF = nil
local lastAliveTrackT = 0

local function getSafeVoidFloor()
  return (tonumber(Svc.Workspace.FallenPartsDestroyHeight) or -500) + 40
end

local function isAboveVoid(cf)
  return typeof(cf) == "CFrame" and cf.Position.Y > getSafeVoidFloor()
end

local function isCustomCameraActive()
  return (S.freecamEnabled == true)
    or (S.spectatingPlayer ~= nil)
    or (S.activeSpectateTarget ~= nil)
end

local function makeUprightCFrame(cf)
  local pos = cf.Position
  local look = cf.LookVector
  local flat = Vector3.new(look.X, 0, look.Z)
  if flat.Magnitude > 0.001 then
    return CFrame.lookAt(pos, pos + flat.Unit, Vector3.yAxis)
  end
  return CFrame.new(pos)
end

local function clearRespawnHold()
  if respawnHoldConn then
    pcall(function() respawnHoldConn:Disconnect() end)
    respawnHoldConn = nil
  end
end

track(Svc.RunService.Heartbeat:Connect(function()
  local now = os.clock()
  if (now - lastAliveTrackT) < 0.35 then return end
  lastAliveTrackT = now
  local chr = S.player and S.player.Character
  local hum = chr and chr:FindFirstChildOfClass("Humanoid")
  local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
  if not hrp or not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
    return
  end
  local voidY = getSafeVoidFloor()
  if hrp.Position.Y > voidY then
    local upright = makeUprightCFrame(hrp.CFrame)
    if hum.FloorMaterial ~= Enum.Material.Air then
      lastKnownGroundedCF = upright
      lastKnownAliveCF = upright
    elseif hrp.AssemblyLinearVelocity.Y > -110 or S.airWalkEnabled or S.freecamEnabled or S.freezeEnabled then
      lastKnownAliveCF = upright
    end
  end
end))

local function captureCurrentCharacterCF()
  local chr = S.player and S.player.Character
  local hum = chr and chr:FindFirstChildOfClass("Humanoid")
  local hrp = F.getHRP(S.player) or (chr and (chr:FindFirstChild("HumanoidRootPart") or chr.PrimaryPart))
  local voidY = getSafeVoidFloor()
  local isAlive = (hum ~= nil) and (hum.Health > 0) and (hum:GetState() ~= Enum.HumanoidStateType.Dead)

  if hrp and isAlive and hrp.Position.Y > voidY then
    local fallingToVoid = (hrp.Position.Y <= (voidY + 45)) and (hrp.AssemblyLinearVelocity.Y < -90)
    if not fallingToVoid then
      return makeUprightCFrame(hrp.CFrame)
    end
  end

  if isAboveVoid(lastKnownGroundedCF) and (not hrp or hrp.Position.Y <= (voidY + 45)) then
    return makeUprightCFrame(lastKnownGroundedCF)
  end
  if isAboveVoid(lastKnownAliveCF) then
    return makeUprightCFrame(lastKnownAliveCF)
  end
  if isAboveVoid(S.lastSafePosition) then
    return makeUprightCFrame(S.lastSafePosition)
  end
  if hrp and isAboveVoid(hrp.CFrame) then
    return makeUprightCFrame(hrp.CFrame)
  end
  return nil
end

track(S.player.CharacterAdded:Connect(function(newChr)
  if not pendingRespawnCF or Hub.Alive == false then return end
  if os.clock() > pendingRespawnUntil then
    pendingRespawnCF = nil
    pendingRespawnCamCF = nil
    return
  end

  local targetCF = pendingRespawnCF
  local targetCamCF = pendingRespawnCamCF
  local myTok = respawnToken
  pendingRespawnCF = nil
  pendingRespawnCamCF = nil
  clearRespawnHold()

  if Svc.Workspace.StreamingEnabled and S.player and S.player.RequestStreamAroundAsync then
    task.spawn(function()
      pcall(function() S.player:RequestStreamAroundAsync(targetCF.Position, 3) end)
    end)
  end

  task.spawn(function()
    if Hub.Alive == false or myTok ~= respawnToken or not newChr then return end
    local newHrp = newChr:WaitForChild("HumanoidRootPart", 8)
    local newHum = newChr:WaitForChild("Humanoid", 5)
    if not newHrp or Hub.Alive == false or myTok ~= respawnToken then return end

    local tWait = os.clock()
    while newChr.Parent == nil and (os.clock() - tWait) < 3 do
      task.wait()
      if Hub.Alive == false or myTok ~= respawnToken then return end
    end

    local function placeAtTarget()
      pcall(function()
        newHrp.AssemblyLinearVelocity = Vector3.zero
        newHrp.AssemblyAngularVelocity = Vector3.zero
        newChr:PivotTo(targetCF)
        newHrp.CFrame = targetCF
      end)
      if isAboveVoid(targetCF) then
        S.lastSafePosition = targetCF
      end
    end

    placeAtTarget()
    task.defer(function()
      if Hub.Alive ~= false and myTok == respawnToken and newHrp.Parent then
        placeAtTarget()
        if targetCamCF and not isCustomCameraActive() then
          local cam = Svc.Workspace.CurrentCamera or S.camera
          if cam and (not newHum or cam.CameraSubject == newHum) then
            pcall(function() cam.CFrame = targetCamCF end)
          end
        end
      end
    end)

    local holdStart = os.clock()
    local camRestored = false
    respawnHoldConn = Svc.RunService.Heartbeat:Connect(function()
      if Hub.Alive == false or myTok ~= respawnToken or not newHrp or not newHrp.Parent or (newHum and newHum.Health <= 0) then
        clearRespawnHold()
        return
      end

      local elapsed = os.clock() - holdStart
      if not camRestored and targetCamCF and not isCustomCameraActive() then
        local cam = Svc.Workspace.CurrentCamera or S.camera
        if cam and (not newHum or cam.CameraSubject == newHum) then
          camRestored = true
          pcall(function() cam.CFrame = targetCamCF end)
        end
      end

      if elapsed <= 0.15 then
        placeAtTarget()
      elseif elapsed <= 0.65 then
        if (newHrp.Position - targetCF.Position).Magnitude > 12 then
          placeAtTarget()
        end
      else
        if isAboveVoid(newHrp.CFrame) then
          S.lastSafePosition = makeUprightCFrame(newHrp.CFrame)
        end
        clearRespawnHold()
      end
    end)
  end)
end))

local function respawnInPlace()
  local targetCF = captureCurrentCharacterCF()
  if not targetCF then
    if F.Notify then F.Notify("Respawn", "Posisi aman belum tersedia untuk Respawn di tempat.", 2) end
    return
  end

  respawnToken = respawnToken + 1
  local myTok = respawnToken
  clearRespawnHold()

  local cam = Svc.Workspace.CurrentCamera or S.camera
  pendingRespawnCF = targetCF
  pendingRespawnCamCF = (not isCustomCameraActive() and cam) and cam.CFrame or nil
  local waitBudget = (tonumber(Svc.Players.RespawnTime) or 5) + 10
  pendingRespawnUntil = os.clock() + math.max(waitBudget, 12)
  if isAboveVoid(targetCF) then
    S.lastSafePosition = targetCF
  end

  if Svc.Workspace.StreamingEnabled and S.player and S.player.RequestStreamAroundAsync then
    task.spawn(function()
      pcall(function() S.player:RequestStreamAroundAsync(targetCF.Position, 3) end)
    end)
  end

  if S.freezeEnabled and F.setFreezeState then
    pcall(F.setFreezeState, false, true)
  end

  if F.Notify then
    F.Notify("Respawn di Tempat", "Mereset karakter di titik posisi aman terakhir...", 2)
  end

  local chr = S.player and S.player.Character
  local hum = chr and chr:FindFirstChildOfClass("Humanoid")
  if hum then
    pcall(function() hum.Sit = false end)
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Dead) end)
    pcall(function() hum.Health = 0 end)
  elseif chr then
    pcall(function() chr:BreakJoints() end)
  end

  if chr then
    task.delay(0.08, function()
      if Hub.Alive == false or myTok ~= respawnToken then return end
      if S.player.Character == chr then
        local h2 = chr:FindFirstChildOfClass("Humanoid")
        if not h2 or h2.Health > 0 then
          pcall(function() chr:BreakJoints() end)
        end
      end
    end)
  end
end
F.respawnInPlace = respawnInPlace

respawnBtn.MouseButton1Click:Connect(respawnInPlace)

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

-- 13. Hop Normal & Low Server
local hopNormalBtn = createHalfButton("🌐 Hop Normal", 0.05, 414, THEME.CARD)
local hopLowBtn = createHalfButton("🔉 Low Server", 0.52, 414, THEME.SECONDARY)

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

-- 14. Copy JobId
local copyJobBtn = F.createButton(miscPage, "📋 Copy JobId (" .. tostring(S.serverId or "Server") .. ")", 446)

copyJobBtn.MouseButton1Click:Connect(function()
  local jid = tostring(game.JobId or "")
  if copyClip and jid ~= "" then
    pcall(copyClip, jid)
    if F.Notify then F.Notify("JobId Disalin", "Server ID: " .. tostring(S.serverId), 2) end
  elseif F.Notify then
    F.Notify("Copy JobId", jid ~= "" and jid or "Studio / Local Server", 2.5)
  end
end)

-- ============================================================================
-- AUTO-CONFIG UI LAYOUT PER PLACE ID (Zero-Freeze Deferred Binding)
-- ============================================================================
local LAYOUT_FOLDER = tostring(S.SAVE_FOLDER or "DiLHub_CP")
local LAYOUT_FILE = LAYOUT_FOLDER .. "/UILayouts.json"
local PLACE_KEY = tostring(game.PlaceId or 0)

local layoutReady = false
local layoutDirty = false
local saveToken = 0
local activeResizeLocks = 0
local managedGripSet = setmetatable({}, { __mode = "k" })

local allLayoutsCache = {}
local placeLayout = {}

local function loadLayoutsOnce()
  if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
  local ok, raw = pcall(function()
    if isfile(LAYOUT_FILE) then return readfile(LAYOUT_FILE) end
    return nil
  end)
  if not ok or type(raw) ~= "string" or raw == "" then return end
  local okDec, data = pcall(function() return Svc.HttpService:JSONDecode(raw) end)
  if okDec and type(data) == "table" then
    allLayoutsCache = data
    if type(data[PLACE_KEY]) == "table" then
      placeLayout = data[PLACE_KEY]
    end
  end
end

local function flushPlaceLayoutNow()
  if not layoutDirty or type(writefile) ~= "function" then return end
  layoutDirty = false
  pcall(function()
    if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(LAYOUT_FOLDER) then
      makefolder(LAYOUT_FOLDER)
    end
    allLayoutsCache[PLACE_KEY] = placeLayout
    writefile(LAYOUT_FILE, Svc.HttpService:JSONEncode(allLayoutsCache))
  end)
end

local function scheduleLayoutSave()
  if not layoutReady or Hub.Alive == false then return end
  layoutDirty = true
  saveToken = saveToken + 1
  local myToken = saveToken
  task.delay(0.55, function()
    if Hub.Alive == false or myToken ~= saveToken then return end
    while Hub.Alive ~= false and myToken == saveToken
      and (activeResizeLocks > 0 or Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) do
      task.wait(0.18)
    end
    if Hub.Alive == false or myToken ~= saveToken then return end
    flushPlaceLayoutNow()
  end)
end

local function encodePosition(ud)
  return {
    xs = math.floor((ud.X.Scale * 10000) + 0.5) / 10000,
    xo = math.floor(ud.X.Offset + 0.5),
    ys = math.floor((ud.Y.Scale * 10000) + 0.5) / 10000,
    yo = math.floor(ud.Y.Offset + 0.5)
  }
end

local function decodePosition(tbl)
  if type(tbl) ~= "table" then return nil end
  local xs, xo = tonumber(tbl.xs), tonumber(tbl.xo)
  local ys, yo = tonumber(tbl.ys), tonumber(tbl.yo)
  if xs == nil or xo == nil or ys == nil or yo == nil then return nil end
  return UDim2.new(xs, xo, ys, yo)
end

local function getWindowScaleFactor(win)
  local sc = win and win:FindFirstChildOfClass("UIScale")
  return math.max((sc and tonumber(sc.Scale)) or 1, 0.5)
end

local function clampSizeToViewport(w, h, sf, minW, maxW, minH, maxH)
  local cam = Svc.Workspace.CurrentCamera or S.camera
  local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
  local limW, limH = maxW, maxH
  if vp.X > 120 and vp.Y > 120 then
    limW = math.max(minW, math.min(maxW, math.floor((vp.X - 12) / sf)))
    limH = math.max(minH, math.min(maxH, math.floor((vp.Y - 12) / sf)))
  end
  return math.clamp(math.floor(w + 0.5), minW, limW), math.clamp(math.floor(h + 0.5), minH, limH)
end

local function promoteToDirectGuiChild(inst)
  local cur = inst
  while cur and cur.Parent and cur.Parent ~= UI.gui and cur.Parent:IsA("GuiObject") do
    cur = cur.Parent
  end
  return (cur and cur:IsA("GuiObject")) and cur or nil
end

local function resolveMainWindow()
  if typeof(UI.main) == "Instance" and UI.main:IsA("GuiObject") then
    return promoteToDirectGuiChild(UI.main)
  end
  if typeof(UI.mainFrame) == "Instance" and UI.mainFrame:IsA("GuiObject") then
    return promoteToDirectGuiChild(UI.mainFrame)
  end
  return promoteToDirectGuiChild(miscPage)
end

local function resolveMinimizeIcon(mainWin)
  for _, k in ipairs({ "icon", "minIcon", "floatingIcon", "logoBtn", "openBtn" }) do
    local cand = UI[k]
    if typeof(cand) == "Instance" and cand:IsA("GuiObject") then
      local root = promoteToDirectGuiChild(cand)
      if root and root ~= mainWin then return root end
    end
  end
  if not UI.gui then return nil end
  for _, ch in ipairs(UI.gui:GetChildren()) do
    if ch:IsA("GuiObject")
      and ch ~= mainWin
      and ch ~= UI.chatWindow
      and ch ~= UI.inspectWindow
      and not ch:FindFirstChildOfClass("UIListLayout") then
      local ox, oy = ch.Size.X.Offset, ch.Size.Y.Offset
      if ch:IsA("GuiButton") or (ch.Size.X.Scale == 0 and ch.Size.Y.Scale == 0 and ox >= 22 and ox <= 100 and oy >= 22 and oy <= 100) then
        return ch
      end
    end
  end
  return nil
end

local function bindPositionOnlyElement(slotKey, frame)
  if not frame or not frame.Parent then return end
  placeLayout[slotKey] = type(placeLayout[slotKey]) == "table" and placeLayout[slotKey] or {}
  local entry = placeLayout[slotKey]
  local applying = false

  local savedPos = decodePosition(entry)
  if savedPos then
    applying = true
    frame.Position = savedPos
    if frame.Visible and F.clampGuiToViewport then
      pcall(F.clampGuiToViewport, frame)
    end
    local enc = encodePosition(frame.Position)
    entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
    applying = false
  else
    local enc = encodePosition(frame.Position)
    entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
  end

  track(frame:GetPropertyChangedSignal("Visible"):Connect(function()
    if frame.Visible and F.clampGuiToViewport then
      task.defer(function()
        if Hub.Alive ~= false and frame.Parent and frame.Visible then
          applying = true
          pcall(F.clampGuiToViewport, frame)
          local enc = encodePosition(frame.Position)
          entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
          applying = false
        end
      end)
    end
  end))

  track(frame:GetPropertyChangedSignal("Position"):Connect(function()
    if applying or not layoutReady or Hub.Alive == false then return end
    local enc = encodePosition(frame.Position)
    if entry.xs ~= enc.xs or entry.xo ~= enc.xo or entry.ys ~= enc.ys or entry.yo ~= enc.yo then
      entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
      scheduleLayoutSave()
    end
  end))
end

local function bindResizableWindow(slotKey, win, cfg)
  if not win or not win.Parent then return end
  placeLayout[slotKey] = type(placeLayout[slotKey]) == "table" and placeLayout[slotKey] or {}
  local entry = placeLayout[slotKey]

  local initW = (win.Size.X.Offset > 60) and win.Size.X.Offset or cfg.defaultW
  local initH = (win.Size.Y.Offset > 60) and win.Size.Y.Offset or cfg.defaultH
  local minW = math.min(cfg.minW, initW)
  local minH = math.min(cfg.minH, initH)
  local maxW, maxH = cfg.maxW, cfg.maxH
  local isMinimized = cfg.isMinimized or function() return false end

  local sfInit = getWindowScaleFactor(win)
  local targetW, targetH = initW, initH
  if tonumber(entry.w) and tonumber(entry.h) then
    targetW, targetH = clampSizeToViewport(tonumber(entry.w), tonumber(entry.h), sfInit, minW, maxW, minH, maxH)
  end
  entry.w, entry.h = targetW, targetH

  local st = {
    w = targetW,
    h = targetH,
    applying = true,
    resizing = false,
    expanding = false,
    transitionLock = false,
    expandTw = nil
  }

  local savedPos = decodePosition(entry)
  if savedPos then
    win.Position = savedPos
  end
  if not isMinimized() then
    win.Size = UDim2.new(0, st.w, 0, st.h)
  end
  if win.Visible and F.clampGuiToViewport then
    pcall(F.clampGuiToViewport, win)
  end
  local initEnc = encodePosition(win.Position)
  entry.xs, entry.xo, entry.ys, entry.yo = initEnc.xs, initEnc.xo, initEnc.ys, initEnc.yo
  st.applying = false

  task.defer(function()
    if Hub.Alive == false or not win.Parent then return end
    local oldGrip = nil
    for _, desc in ipairs(win:GetDescendants()) do
      if desc:IsA("TextButton") and not managedGripSet[desc] and tostring(desc.Text):find("◢", 1, true) then
        oldGrip = desc
        break
      end
    end

    if oldGrip then
      local gripParent = oldGrip.Parent
      local gFont, gTextSize, gColor, gZ = oldGrip.Font, oldGrip.TextSize, oldGrip.TextColor3, oldGrip.ZIndex
      local gAnchor, gPos, gTrans = oldGrip.AnchorPoint, oldGrip.Position, oldGrip.TextTransparency
      local gSize = (oldGrip.Size.X.Offset >= 14) and oldGrip.Size or UDim2.new(0, 22, 0, 22)

      oldGrip.Text = ""
      oldGrip.Size = UDim2.new(0, 0, 0, 0)
      oldGrip.Active = false
      oldGrip.Selectable = false

      local managedGrip = Instance.new("TextButton", gripParent)
      managedGripSet[managedGrip] = true
      managedGrip.Name = F.randomString(8)
      managedGrip.AnchorPoint = gAnchor
      managedGrip.Position = gPos
      managedGrip.Size = gSize
      managedGrip.BackgroundTransparency = 1
      managedGrip.Text = "◢"
      managedGrip.Font = gFont
      managedGrip.TextSize = gTextSize
      managedGrip.TextColor3 = gColor
      managedGrip.TextTransparency = gTrans
      managedGrip.ZIndex = gZ + 1
      managedGrip.Visible = oldGrip.Visible and not isMinimized()

      track(oldGrip:GetPropertyChangedSignal("Visible"):Connect(function()
        managedGrip.Visible = oldGrip.Visible and not isMinimized()
      end))
      track(oldGrip:GetPropertyChangedSignal("TextTransparency"):Connect(function()
        managedGrip.TextTransparency = oldGrip.TextTransparency
      end))

      local activeInput, startPointer, startSize, startWinPos = nil, nil, nil, nil

      local function finishResizeDrag()
        if not activeInput then return end
        activeInput = nil
        if st.resizing then
          st.resizing = false
          activeResizeLocks = math.max(0, activeResizeLocks - 1)
        end
        entry.w, entry.h = st.w, st.h
        local enc = encodePosition(win.Position)
        entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
        if slotKey == "chat" and F.rebuildChatDisplay then
          pcall(F.rebuildChatDisplay)
        end
        scheduleLayoutSave()
      end

      managedGrip.InputBegan:Connect(function(input)
        if isMinimized() or activeInput then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
          if st.expandTw then
            pcall(function() st.expandTw:Cancel() end)
            st.expandTw = nil
          end
          st.expanding = false
          st.transitionLock = false
          activeInput = input
          st.resizing = true
          activeResizeLocks = activeResizeLocks + 1
          startPointer = input.Position
          startSize = Vector2.new(st.w, st.h)
          startWinPos = win.Position

          local stateConn
          stateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
              if stateConn then stateConn:Disconnect() end
              if activeInput == input then finishResizeDrag() end
            end
          end)
        end
      end)

      track(Svc.UIS.InputChanged:Connect(function(input)
        if not activeInput then return end
        local isSame = (input == activeInput)
          or (activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
        if not isSame then return end

        local sf = getWindowScaleFactor(win)
        local delta = input.Position - startPointer
        local nextW, nextH = clampSizeToViewport(
          startSize.X + (delta.X / sf),
          startSize.Y + (delta.Y / sf),
          sf, minW, maxW, minH, maxH
        )
        st.w, st.h = nextW, nextH
        st.applying = true
        local ap = win.AnchorPoint
        if (ap.X ~= 0 or ap.Y ~= 0) and startWinPos then
          local dx = (nextW - startSize.X) * ap.X * sf
          local dy = (nextH - startSize.Y) * ap.Y * sf
          win.Position = UDim2.new(
            startWinPos.X.Scale,
            math.floor(startWinPos.X.Offset + dx + 0.5),
            startWinPos.Y.Scale,
            math.floor(startWinPos.Y.Offset + dy + 0.5)
          )
        end
        win.Size = UDim2.new(0, nextW, 0, nextH)
        if F.clampGuiToViewport then pcall(F.clampGuiToViewport, win) end
        st.applying = false
      end))

      track(Svc.UIS.InputEnded:Connect(function(input)
        if input == activeInput then finishResizeDrag() end
      end))
    end

    if cfg.hasBarMinimize then
      local origClips = win.ClipsDescendants
      for _, desc in ipairs(win:GetDescendants()) do
        if desc:IsA("TextButton") and (desc.Text == "-" or desc.Text == "+") then
          desc.MouseButton1Click:Connect(function()
            st.transitionLock = true
            if st.expandTw then
              pcall(function() st.expandTw:Cancel() end)
              st.expandTw = nil
            end
            task.defer(function()
              st.transitionLock = false
              if Hub.Alive == false or not win.Parent then return end
              if isMinimized() then
                st.expanding = false
                win.ClipsDescendants = origClips
                return
              end
              st.expanding = true
              win.ClipsDescendants = true
              local okTw, tw = pcall(function()
                return Svc.TweenService:Create(
                  win,
                  TweenInfo.new(cfg.expandDur or 0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                  { Size = UDim2.new(0, st.w, 0, st.h) }
                )
              end)
              if okTw and tw then
                st.expandTw = tw
                tw.Completed:Connect(function()
                  if st.expandTw == tw then
                    st.expandTw = nil
                    st.expanding = false
                    win.ClipsDescendants = origClips
                    if not isMinimized() and win.Parent then
                      st.applying = true
                      win.Size = UDim2.new(0, st.w, 0, st.h)
                      if F.clampGuiToViewport then pcall(F.clampGuiToViewport, win) end
                      st.applying = false
                    end
                  end
                end)
                tw:Play()
              else
                st.expanding = false
                win.ClipsDescendants = origClips
                st.applying = true
                win.Size = UDim2.new(0, st.w, 0, st.h)
                if F.clampGuiToViewport then pcall(F.clampGuiToViewport, win) end
                st.applying = false
              end
            end)
          end)
          break
        end
      end
    end
  end)

  track(win:GetPropertyChangedSignal("Visible"):Connect(function()
    if win.Visible and Hub.Alive ~= false then
      task.defer(function()
        if Hub.Alive == false or not win.Parent or not win.Visible then return end
        st.applying = true
        if not isMinimized() and not st.resizing and not st.expanding and not st.transitionLock then
          win.Size = UDim2.new(0, st.w, 0, st.h)
        end
        if F.clampGuiToViewport then pcall(F.clampGuiToViewport, win) end
        local enc = encodePosition(win.Position)
        entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
        st.applying = false
      end)
    end
  end))

  track(win:GetPropertyChangedSignal("Size"):Connect(function()
    if st.applying or st.resizing or st.expanding or st.transitionLock or isMinimized() or Hub.Alive == false then
      return
    end
    local curW, curH = win.Size.X.Offset, win.Size.Y.Offset
    if curH <= 42 then return end
    if curW ~= st.w or curH ~= st.h then
      st.applying = true
      win.Size = UDim2.new(0, st.w, 0, st.h)
      if win.Visible and F.clampGuiToViewport then pcall(F.clampGuiToViewport, win) end
      st.applying = false
    end
  end))

  track(win:GetPropertyChangedSignal("Position"):Connect(function()
    if st.applying or not layoutReady or Hub.Alive == false then return end
    local enc = encodePosition(win.Position)
    if entry.xs ~= enc.xs or entry.xo ~= enc.xo or entry.ys ~= enc.ys or entry.yo ~= enc.yo then
      entry.xs, entry.xo, entry.ys, entry.yo = enc.xs, enc.xo, enc.ys, enc.yo
      scheduleLayoutSave()
    end
  end))
end

do
  loadLayoutsOnce()
  local mainWin = resolveMainWindow()
  local minIcon = resolveMinimizeIcon(mainWin)
  if mainWin then UI.mainFrame = UI.mainFrame or mainWin end
  if minIcon then UI.minIcon = UI.minIcon or minIcon end

  if mainWin then
    bindResizableWindow("main", mainWin, {
      defaultW = 320, defaultH = 395,
      minW = 265, maxW = 720,
      minH = 220, maxH = 680,
      hasBarMinimize = false,
      isMinimized = function() return false end
    })
  end
  if minIcon then
    bindPositionOnlyElement("icon", minIcon)
  end

  task.defer(function()
    if Hub.Alive == false then return end
    if UI.chatWindow then
      bindResizableWindow("chat", UI.chatWindow, {
        defaultW = 300, defaultH = 230,
        minW = 235, maxW = 650,
        minH = 170, maxH = 520,
        hasBarMinimize = true,
        expandDur = 0.22,
        isMinimized = function() return S.chatMinimized == true end
      })
    end
    if UI.inspectWindow then
      bindResizableWindow("inspect", UI.inspectWindow, {
        defaultW = 340, defaultH = 275,
        minW = 340, maxW = 650,
        minH = 275, maxH = 520,
        hasBarMinimize = true,
        expandDur = 0.24,
        isMinimized = function() return S.inspectMinimized == true end
      })
    end
  end)

  task.delay(0.2, function()
    if Hub.Alive ~= false then
      layoutReady = true
    end
  end)
end

-- 15. Panic Unload [End] & Full Environment Teardown
local panicBtn = F.createButton(miscPage, "⚠️ Panic Unload [End]", 480, THEME.DANGER)
local unloadingNow = false
local envRestored = false

local function restoreMiscEnvironment()
  if envRestored then return end
  envRestored = true
  pendingRespawnCF = nil
  pendingRespawnCamCF = nil
  respawnToken = respawnToken + 1
  clearRespawnHold()
  if camTypeConn then
    pcall(function() camTypeConn:Disconnect() end)
    camTypeConn = nil
  end
  if layoutReady and layoutDirty then
    saveToken = saveToken + 1
    flushPlaceLayoutNow()
  end
  layoutReady = false
  saveToken = saveToken + 1
  activeResizeLocks = 0
  if S.freecamEnabled and F.setFreecamState then
    pcall(F.setFreecamState, false)
  end
  if S.farClickEnabled and F.setFarClickState then
    pcall(F.setFarClickState, false, true)
  end
  if S.fpsBoosted and F.restoreFpsBoost then
    pcall(F.restoreFpsBoost)
  end
  if S.fullbrightEnabled then
    pcall(setFullbrightState, false, true)
  end
  if S.infZoomEnabled then
    pcall(setInfZoomState, false)
  end
  S.instantEnabled = false
  S.antiVoidEnabled = false
  if F.setAntiAfkState then
    pcall(F.setAntiAfkState, false)
  else
    S.antiAFK = false
  end
  restorePromptDurations()
end

local function triggerPanicUnload()
  if unloadingNow or not Hub.Alive then return end
  unloadingNow = true
  restoreMiscEnvironment()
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
    restoreMiscEnvironment()
  end
})

if F.Notify then
  F.Notify("DiL HUB", "Fully Loaded!", 2.5)
end

return true
