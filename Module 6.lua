local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.freecamEnabled = false
S.freecamSpeed = S.freecamSpeed or 48
S.freecamBodyCF = nil

local fcBindName = F.randomString(math.random(11, 15))
local camPos, currentVel = Vector3.zero, Vector3.zero
local camPitch, camYaw, targetPitch, targetYaw = 0, 0, 0, 0
local origFOV = S.origFOV or 70
local targetFOV = origFOV
local pcMouseLocked, mobileBoost = false, false
local mobileMoveVec = Vector2.zero
local mobileUpHeld, mobileDownHeld = false, false
local joyTouchObj, lookTouchObj, lastLookPos = nil, nil, nil

local function applyFreecamHumanoidFreeze(active)
    local myHum = S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")
    if not myHum then return end
    if active then
        if myHum.WalkSpeed > 0 and (not S.speedEnabled or S.cframeSpeedBypass) then
            S.defaultWalkSpeed = myHum.WalkSpeed
        end
        if myHum.JumpPower > 0 then S.defaultJumpPower = myHum.JumpPower end
        if myHum.JumpHeight > 0 then S.defaultJumpHeight = myHum.JumpHeight end
        if myHum.WalkSpeed ~= 0 then myHum.WalkSpeed = 0 end
        pcall(function()
            if myHum.UseJumpPower then
                if myHum.JumpPower ~= 0 then myHum.JumpPower = 0 end
            else
                if myHum.JumpHeight ~= 0 then myHum.JumpHeight = 0 end
            end
        end)
    else
        pcall(function()
            local defJP = S.defaultJumpPower or 50
            local defJH = S.defaultJumpHeight or 7.2
            if myHum.JumpPower ~= defJP then myHum.JumpPower = defJP end
            if myHum.JumpHeight ~= defJH then myHum.JumpHeight = defJH end
        end)
        if F.syncHumanoidWalkSpeed then
            F.syncHumanoidWalkSpeed()
        else
            local defWS = S.defaultWalkSpeed or 16
            if math.abs(myHum.WalkSpeed - defWS) > 0.01 then
                myHum.WalkSpeed = defWS
            end
        end
    end
end

local fcBar = Instance.new("Frame", UI.gui)
fcBar.Name = F.randomString(9)
fcBar.Size = UDim2.new(0, 284, 0, 30)
fcBar.AnchorPoint = Vector2.new(0, 0)
fcBar.Position = UDim2.new(0.5, -142, 0, 10)
fcBar.BackgroundColor3 = THEME.BG
fcBar.BackgroundTransparency = 0.15
fcBar.Visible = false
fcBar.Active = true
Instance.new("UICorner", fcBar).CornerRadius = UDim.new(0, 8)
local fcBarStroke = Instance.new("UIStroke", fcBar)
fcBarStroke.Color = THEME.PRIMARY
fcBarStroke.Thickness = 1.2
F.makeDraggable(fcBar, fcBar)
UI.fcBar = fcBar

local fcTitle = Instance.new("TextLabel", fcBar)
fcTitle.Size = UDim2.new(0, 44, 1, 0)
fcTitle.Position = UDim2.new(0, 7, 0, 0)
fcTitle.Text = "🎥 FC"
fcTitle.TextColor3 = THEME.CYAN_TEXT
fcTitle.Font = Enum.Font.GothamBold
fcTitle.TextSize = 10
fcTitle.BackgroundTransparency = 1
fcTitle.TextXAlignment = Enum.TextXAlignment.Left

local fcModeBtn = Instance.new("TextButton", fcBar)
fcModeBtn.Size = UDim2.new(0, 62, 0, 22)
fcModeBtn.Position = UDim2.new(0, 50, 0.5, -11)
fcModeBtn.Text = Svc.UIS.TouchEnabled and "⚡ 1x" or "🖱️ RMB"
fcModeBtn.BackgroundColor3 = THEME.CARD_ROW
fcModeBtn.TextColor3 = Color3.new(1, 1, 1)
fcModeBtn.Font = Enum.Font.GothamBold
fcModeBtn.TextSize = 8
Instance.new("UICorner", fcModeBtn).CornerRadius = UDim.new(0, 5)

local fovMinusBtn = Instance.new("TextButton", fcBar)
fovMinusBtn.Size = UDim2.new(0, 20, 0, 22)
fovMinusBtn.Position = UDim2.new(0, 116, 0.5, -11)
fovMinusBtn.Text = "-"
fovMinusBtn.BackgroundColor3 = THEME.CARD
fovMinusBtn.TextColor3 = Color3.new(1, 1, 1)
fovMinusBtn.Font = Enum.Font.GothamBold
fovMinusBtn.TextSize = 12
Instance.new("UICorner", fovMinusBtn).CornerRadius = UDim.new(0, 5)

local fovResetBtn = Instance.new("TextButton", fcBar)
fovResetBtn.Size = UDim2.new(0, 36, 0, 22)
fovResetBtn.Position = UDim2.new(0, 138, 0.5, -11)
fovResetBtn.Text = "70°"
fovResetBtn.BackgroundColor3 = THEME.CARD
fovResetBtn.TextColor3 = THEME.CYAN_TEXT
fovResetBtn.Font = Enum.Font.GothamBold
fovResetBtn.TextSize = 8
Instance.new("UICorner", fovResetBtn).CornerRadius = UDim.new(0, 5)

local fovPlusBtn = Instance.new("TextButton", fcBar)
fovPlusBtn.Size = UDim2.new(0, 20, 0, 22)
fovPlusBtn.Position = UDim2.new(0, 176, 0.5, -11)
fovPlusBtn.Text = "+"
fovPlusBtn.BackgroundColor3 = THEME.CARD
fovPlusBtn.TextColor3 = Color3.new(1, 1, 1)
fovPlusBtn.Font = Enum.Font.GothamBold
fovPlusBtn.TextSize = 11
Instance.new("UICorner", fovPlusBtn).CornerRadius = UDim.new(0, 5)

local fcTpHereBtn = Instance.new("TextButton", fcBar)
fcTpHereBtn.Size = UDim2.new(0, 48, 0, 22)
fcTpHereBtn.Position = UDim2.new(0, 200, 0.5, -11)
fcTpHereBtn.Text = "⚡ TP"
fcTpHereBtn.BackgroundColor3 = THEME.PRIMARY
fcTpHereBtn.TextColor3 = Color3.new(1, 1, 1)
fcTpHereBtn.Font = Enum.Font.GothamBold
fcTpHereBtn.TextSize = 8
Instance.new("UICorner", fcTpHereBtn).CornerRadius = UDim.new(0, 5)

local fcExitBtn = Instance.new("TextButton", fcBar)
fcExitBtn.Size = UDim2.new(0, 26, 0, 22)
fcExitBtn.Position = UDim2.new(1, -30, 0.5, -11)
fcExitBtn.Text = "X"
fcExitBtn.BackgroundColor3 = THEME.DANGER
fcExitBtn.TextColor3 = Color3.new(1, 1, 1)
fcExitBtn.Font = Enum.Font.GothamBold
fcExitBtn.TextSize = 10
Instance.new("UICorner", fcExitBtn).CornerRadius = UDim.new(0, 5)

local mobileFcGui = Instance.new("Frame", UI.gui)
mobileFcGui.Name = F.randomString(9)
mobileFcGui.Size = UDim2.new(1, 0, 1, 0)
mobileFcGui.BackgroundTransparency = 1
mobileFcGui.Visible = false

local joyBase = Instance.new("Frame", mobileFcGui)
joyBase.Size = UDim2.new(0, 112, 0, 112)
joyBase.Position = UDim2.new(0, 26, 1, -142)
joyBase.BackgroundColor3 = Color3.fromRGB(15, 18, 25)
joyBase.BackgroundTransparency = 0.45
joyBase.Active = true
Instance.new("UICorner", joyBase).CornerRadius = UDim.new(1, 0)
local joyStroke = Instance.new("UIStroke", joyBase)
joyStroke.Color = THEME.CYAN_TEXT
joyStroke.Thickness = 1.4
joyStroke.Transparency = 0.35

local joyKnob = Instance.new("Frame", joyBase)
joyKnob.Size = UDim2.new(0, 44, 0, 44)
joyKnob.AnchorPoint = Vector2.new(0.5, 0.5)
joyKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
joyKnob.BackgroundColor3 = THEME.PRIMARY
joyKnob.BackgroundTransparency = 0.15
Instance.new("UICorner", joyKnob).CornerRadius = UDim.new(1, 0)

local mobUpBtn = Instance.new("TextButton", mobileFcGui)
mobUpBtn.Size = UDim2.new(0, 48, 0, 48)
mobUpBtn.Position = UDim2.new(1, -76, 1, -148)
mobUpBtn.Text = "▲"
mobUpBtn.BackgroundColor3 = THEME.BG
mobUpBtn.BackgroundTransparency = 0.25
mobUpBtn.TextColor3 = THEME.CYAN_TEXT
mobUpBtn.Font = Enum.Font.GothamBold
mobUpBtn.TextSize = 16
Instance.new("UICorner", mobUpBtn).CornerRadius = UDim.new(1, 0)
local upStroke = Instance.new("UIStroke", mobUpBtn)
upStroke.Color = THEME.PRIMARY
upStroke.Thickness = 1.2

local mobDownBtn = Instance.new("TextButton", mobileFcGui)
mobDownBtn.Size = UDim2.new(0, 48, 0, 48)
mobDownBtn.Position = UDim2.new(1, -76, 1, -90)
mobDownBtn.Text = "▼"
mobDownBtn.BackgroundColor3 = THEME.BG
mobDownBtn.BackgroundTransparency = 0.25
mobDownBtn.TextColor3 = THEME.CYAN_TEXT
mobDownBtn.Font = Enum.Font.GothamBold
mobDownBtn.TextSize = 16
Instance.new("UICorner", mobDownBtn).CornerRadius = UDim.new(1, 0)
local downStroke = Instance.new("UIStroke", mobDownBtn)
downStroke.Color = THEME.PRIMARY
downStroke.Thickness = 1.2

local function updateJoystickFromInput(input)
    local center = joyBase.AbsolutePosition + (joyBase.AbsoluteSize * 0.5)
    local radius = math.max(joyBase.AbsoluteSize.X * 0.5, 1)
    local delta = Vector2.new(input.Position.X - center.X, input.Position.Y - center.Y)
    local clamped = (delta.Magnitude > radius) and (delta.Unit * radius) or delta
    joyKnob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
    mobileMoveVec = clamped / radius
end

joyBase.InputBegan:Connect(function(input)
    if joyTouchObj then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        joyTouchObj = input
        updateJoystickFromInput(input)
        local stConn
        stConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                if joyTouchObj == input then
                    joyTouchObj = nil
                    mobileMoveVec = Vector2.zero
                    joyKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
                end
                if stConn then stConn:Disconnect() end
            end
        end)
    end
end)

mobUpBtn.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        mobileUpHeld = true
        mobUpBtn.BackgroundColor3 = THEME.PRIMARY
        local stConn
        stConn = i:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
                mobileUpHeld = false
                mobUpBtn.BackgroundColor3 = THEME.BG
                if stConn then stConn:Disconnect() end
            end
        end)
    end
end)

mobDownBtn.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        mobileDownHeld = true
        mobDownBtn.BackgroundColor3 = THEME.PRIMARY
        local stConn
        stConn = i:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
                mobileDownHeld = false
                mobDownBtn.BackgroundColor3 = THEME.BG
                if stConn then stConn:Disconnect() end
            end
        end)
    end
end)

local function updateFovLabel()
    fovResetBtn.Text = tostring(math.floor(targetFOV + 0.5)) .. "°"
end

fovMinusBtn.MouseButton1Click:Connect(function() targetFOV = math.clamp(targetFOV - 10, 15, 115); updateFovLabel() end)
fovPlusBtn.MouseButton1Click:Connect(function() targetFOV = math.clamp(targetFOV + 10, 15, 115); updateFovLabel() end)
fovResetBtn.MouseButton1Click:Connect(function() targetFOV = origFOV or 70; updateFovLabel() end)

fcModeBtn.MouseButton1Click:Connect(function()
    if Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled then
        mobileBoost = not mobileBoost
        fcModeBtn.Text = mobileBoost and "⚡ 2.5x" or "⚡ 1x"
        fcModeBtn.BackgroundColor3 = mobileBoost and THEME.SECONDARY or THEME.CARD_ROW
    else
        pcMouseLocked = not pcMouseLocked
        fcModeBtn.Text = pcMouseLocked and "🔒 Lock" or "🖱️ RMB"
        fcModeBtn.BackgroundColor3 = pcMouseLocked and THEME.SECONDARY or THEME.CARD_ROW
    end
end)

local function stepFreecam(rawDt)
    local dt = math.clamp(tonumber(rawDt) or 0.016, 0.0005, 0.2)
    local cam = Svc.Workspace.CurrentCamera
    if not cam then return end
    S.camera = cam
    if cam.CameraType ~= Enum.CameraType.Scriptable then
        cam.CameraType = Enum.CameraType.Scriptable
    end

    local typing = (Svc.UIS:GetFocusedTextBox() ~= nil)

    if Svc.UIS.MouseEnabled then
        local desiredMouse = Enum.MouseBehavior.Default
        if pcMouseLocked and not typing then
            desiredMouse = Enum.MouseBehavior.LockCenter
            local md = Svc.UIS:GetMouseDelta()
            targetYaw = targetYaw - (md.X * 0.0032)
            targetPitch = math.clamp(targetPitch - (md.Y * 0.0032), -math.rad(89), math.rad(89))
        elseif Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            desiredMouse = Enum.MouseBehavior.LockCurrentPosition
            local md = Svc.UIS:GetMouseDelta()
            targetYaw = targetYaw - (md.X * 0.0035)
            targetPitch = math.clamp(targetPitch - (md.Y * 0.0035), -math.rad(89), math.rad(89))
        end
        if Svc.UIS.MouseBehavior ~= desiredMouse then
            Svc.UIS.MouseBehavior = desiredMouse
        end
    end

    if not typing and Svc.UIS.KeyboardEnabled then
        local panSpeed = 1.6 * dt
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Left) then targetYaw = targetYaw + panSpeed end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Right) then targetYaw = targetYaw - panSpeed end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Up) then targetPitch = math.clamp(targetPitch + panSpeed, -math.rad(89), math.rad(89)) end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Down) then targetPitch = math.clamp(targetPitch - panSpeed, -math.rad(89), math.rad(89)) end
    end

    local rotAlpha = 1 - math.exp(-20 * dt)
    camPitch = camPitch + (targetPitch - camPitch) * rotAlpha
    camYaw = camYaw + (targetYaw - camYaw) * rotAlpha
    local rotCF = CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0)

    local fwdInput, rightInput, upInput = -mobileMoveVec.Y, mobileMoveVec.X, 0
    if mobileUpHeld then upInput = upInput + 1 end
    if mobileDownHeld then upInput = upInput - 1 end

    local speedMult = mobileBoost and 2.5 or 1.0
    if not typing and Svc.UIS.KeyboardEnabled then
        if Svc.UIS:IsKeyDown(Enum.KeyCode.W) then fwdInput = fwdInput + 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.S) then fwdInput = fwdInput - 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.D) then rightInput = rightInput + 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.A) then rightInput = rightInput - 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.E) or Svc.UIS:IsKeyDown(Enum.KeyCode.Space) then upInput = upInput + 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Q) or Svc.UIS:IsKeyDown(Enum.KeyCode.LeftControl) then upInput = upInput - 1 end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.LeftShift) or Svc.UIS:IsKeyDown(Enum.KeyCode.RightShift) then
            speedMult = 2.5
        elseif Svc.UIS:IsKeyDown(Enum.KeyCode.LeftAlt) then
            speedMult = 0.3
        end
    end

    local wishDir = (rotCF.LookVector * fwdInput) + (rotCF.RightVector * rightInput) + (Vector3.new(0, 1, 0) * upInput)
    if wishDir.Magnitude > 1 then wishDir = wishDir.Unit end

    local fovScale = math.clamp(cam.FieldOfView / 70, 0.25, 1.25)
    currentVel = currentVel:Lerp(wishDir * (S.freecamSpeed * speedMult * fovScale), 1 - math.exp(-12 * dt))
    camPos = camPos + (currentVel * dt)

    local nextFov = cam.FieldOfView + (targetFOV - cam.FieldOfView) * (1 - math.exp(-12 * dt))
    if math.abs(cam.FieldOfView - nextFov) > 0.01 then
        cam.FieldOfView = nextFov
    end
    cam.CFrame = CFrame.new(camPos) * rotCF
    cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
end

local function setFreecamState(state)
    state = (state == true)
    if S.freecamEnabled == state then return end

    if state and (S.activeSpectateTarget or S.spectatingPlayer) and F.stopSpectating then
        pcall(F.stopSpectating, true)
    end

    S.freecamEnabled = state
    if UI.freecamToggleBtn then
        UI.freecamToggleBtn.Text = F.formatToggleText("🎥 Freecam Mode", state)
    end

    local cam = Svc.Workspace.CurrentCamera
    S.camera = cam

    if state then
        local myHrp = F.getHRP(S.player)
        if myHrp then
            if myHrp.Anchored then myHrp.Anchored = false end
            S.freecamBodyCF = myHrp.CFrame
        end
        if cam then
            origFOV = cam.FieldOfView
            S.origFOV = origFOV
            targetFOV = origFOV
            updateFovLabel()
            camPos = cam.CFrame.Position
            local rx, ry, _ = cam.CFrame:ToEulerAnglesYXZ()
            camPitch = math.clamp(rx, -math.rad(89), math.rad(89))
            camYaw = ry
            targetPitch, targetYaw = camPitch, camYaw
            currentVel = Vector3.zero
            if cam.CameraType ~= Enum.CameraType.Scriptable then
                cam.CameraType = Enum.CameraType.Scriptable
            end
        end

        pcMouseLocked = false
        mobileMoveVec = Vector2.zero
        mobileUpHeld, mobileDownHeld = false, false
        joyKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
        fcModeBtn.Text = (Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled) and (mobileBoost and "⚡ 2.5x" or "⚡ 1x") or "🖱️ RMB"
        fcModeBtn.BackgroundColor3 = (mobileBoost and Svc.UIS.TouchEnabled and not Svc.UIS.KeyboardEnabled) and THEME.SECONDARY or THEME.CARD_ROW
        fcBar.Visible = true
        mobileFcGui.Visible = Svc.UIS.TouchEnabled
        if F.clampGuiToViewport then F.clampGuiToViewport(fcBar) end

        applyFreecamHumanoidFreeze(true)
        if F.syncCharacterLockState then F.syncCharacterLockState() end

        Svc.RunService:BindToRenderStep(fcBindName, Enum.RenderPriority.Camera.Value + 10, function(dt)
            pcall(stepFreecam, dt)
        end)
        F.Notify("Freecam Mode", Svc.UIS.TouchEnabled and "Gunakan Analog & Geser Layar untuk menggerakkan kamera!" or "WASD + E/Q | Tahan Klik-Kanan / [V] untuk menoleh", 2.8)
    else
        pcall(function() Svc.RunService:UnbindFromRenderStep(fcBindName) end)
        if Svc.UIS.MouseBehavior ~= Enum.MouseBehavior.Default then
            Svc.UIS.MouseBehavior = Enum.MouseBehavior.Default
        end
        fcBar.Visible = false
        mobileFcGui.Visible = false
        joyTouchObj, lookTouchObj = nil, nil
        mobileMoveVec = Vector2.zero
        mobileUpHeld, mobileDownHeld = false, false
        mobUpBtn.BackgroundColor3 = THEME.BG
        mobDownBtn.BackgroundColor3 = THEME.BG
        S.freecamBodyCF = nil

        if cam then
            if math.abs(cam.FieldOfView - origFOV) > 0.01 then
                cam.FieldOfView = origFOV
            end
            if cam.CameraType ~= Enum.CameraType.Custom then
                cam.CameraType = Enum.CameraType.Custom
            end
            local specTarget = S.activeSpectateTarget or S.spectatingPlayer
            local subj = (specTarget and specTarget.Character and specTarget.Character:FindFirstChildOfClass("Humanoid"))
                or (S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid"))
            if subj and cam.CameraSubject ~= subj then
                cam.CameraSubject = subj
            end
        end

        applyFreecamHumanoidFreeze(false)
        if F.syncCharacterLockState then F.syncCharacterLockState() end
    end
end
F.setFreecamState = setFreecamState

track(S.player.CharacterAdded:Connect(function(newChar)
    local hum = newChar:WaitForChild("Humanoid", 8)
    task.wait(0.15)
    if Hub.Alive ~= false and S.freecamEnabled and hum then
        applyFreecamHumanoidFreeze(true)
    end
end))

fcExitBtn.MouseButton1Click:Connect(function()
    setFreecamState(false)
end)

fcTpHereBtn.MouseButton1Click:Connect(function()
    if S.tpEnabled == false then
        F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON di Tab Teleport!", 2)
        return
    end
    local targetCF = CFrame.new(camPos) * CFrame.fromEulerAnglesYXZ(0, camYaw, 0)
    setFreecamState(false)
    task.spawn(function()
        if F.smartTeleport(targetCF) then
            F.Notify("Freecam Mode", "Karakter dipindahkan ke posisi kamera!", 2)
        end
    end)
end)

track(Svc.UIS.InputBegan:Connect(function(input, gpe)
    if not gpe and input.KeyCode == Enum.KeyCode.F and Svc.UIS:IsKeyDown(Enum.KeyCode.LeftAlt) then
        setFreecamState(not S.freecamEnabled)
        return
    end
    if not S.freecamEnabled then return end
    if not gpe and input.KeyCode == Enum.KeyCode.V and not Svc.UIS:GetFocusedTextBox() then
        pcMouseLocked = not pcMouseLocked
        fcModeBtn.Text = pcMouseLocked and "🔒 Lock" or "🖱️ RMB"
        fcModeBtn.BackgroundColor3 = pcMouseLocked and THEME.SECONDARY or THEME.CARD_ROW
    elseif not gpe and input.UserInputType == Enum.UserInputType.Touch and input ~= joyTouchObj and not lookTouchObj then
        lookTouchObj = input
        lastLookPos = input.Position
        local stConn
        stConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                if lookTouchObj == input then lookTouchObj = nil end
                if stConn then stConn:Disconnect() end
            end
        end)
    end
end))

track(Svc.UIS.InputChanged:Connect(function(input, gpe)
    if not S.freecamEnabled then return end
    if input == joyTouchObj then
        updateJoystickFromInput(input)
    elseif input == lookTouchObj then
        local d = input.Position - lastLookPos
        lastLookPos = input.Position
        targetYaw = targetYaw - (d.X * 0.0052)
        targetPitch = math.clamp(targetPitch - (d.Y * 0.0052), -math.rad(89), math.rad(89))
    elseif not gpe and input.UserInputType == Enum.UserInputType.MouseWheel then
        targetFOV = math.clamp(targetFOV - (input.Position.Z * 5), 15, 115)
        updateFovLabel()
    end
end))

track(Svc.UIS.InputEnded:Connect(function(input)
    if input == joyTouchObj then
        joyTouchObj = nil
        mobileMoveVec = Vector2.zero
        joyKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
    elseif input == lookTouchObj then
        lookTouchObj = nil
    end
end))

track({
    Disconnect = function()
        if S.freecamEnabled then
            pcall(setFreecamState, false)
        end
    end
})

return true
