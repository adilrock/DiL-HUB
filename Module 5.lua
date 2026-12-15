local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end
local playerPage = UI.playerPage or F.registerTab("PLAYER", 424)

playerPage.CanvasSize = UDim2.new(0, 0, 0, 424)

local activeTouches = setmetatable({}, { __mode = "k" })
local heldJumpTouch = nil
local heldJumpOrigin = nil
local lastJumpTick = 0
local lastJumpReqTime = 0
local nextBounceDelay = 0.28

F.resetJumpTouchState = function()
    heldJumpTouch = nil
    heldJumpOrigin = nil
end

local initSpdVal = math.clamp(math.floor(S.defaultWalkSpeed or 16), 16, 150)
local speedBtn = F.createButton(playerPage, F.formatToggleText("WalkSpeed", S.speedEnabled == true), 8)
local cfSpeedBtn = F.createButton(playerPage, S.cframeSpeedBypass and "Speed Mode: CFrame Bypass" or "Speed Mode: Humanoid", 40)

F.createSlider(playerPage, "WalkSpeed Value", 72, 88, 16, 150, initSpdVal, function(val)
    S.realWalkSpeed = val
    if S.speedEnabled and not S.cframeSpeedBypass and not S.bodyLockActive and F.syncHumanoidWalkSpeed then
        F.syncHumanoidWalkSpeed()
    end
end)

speedBtn.MouseButton1Click:Connect(function()
    S.speedEnabled = not S.speedEnabled
    speedBtn.Text = F.formatToggleText("WalkSpeed", S.speedEnabled)
    if not S.bodyLockActive and F.syncHumanoidWalkSpeed then
        F.syncHumanoidWalkSpeed()
    end
end)

cfSpeedBtn.MouseButton1Click:Connect(function()
    if not S.cframeSpeedBypass and S.hum and S.hum.WalkSpeed > 0 and not S.speedEnabled and not S.freezeEnabled and not S.freecamEnabled then
        S.defaultWalkSpeed = S.hum.WalkSpeed
    end
    S.cframeSpeedBypass = not S.cframeSpeedBypass
    cfSpeedBtn.Text = S.cframeSpeedBypass and "Speed Mode: CFrame Bypass" or "Speed Mode: Humanoid"
    if not S.bodyLockActive and F.syncHumanoidWalkSpeed then
        F.syncHumanoidWalkSpeed()
    end
end)

local flyBtn = F.createButton(playerPage, F.formatToggleText("Fly", S.flyEnabled == true), 104)
UI.flyBtn = flyBtn
F.createSlider(playerPage, "Fly Speed", 134, 150, 20, 180, S.flySpeed or 50, function(val) S.flySpeed = val end)

flyBtn.MouseButton1Click:Connect(function()
    if F.setFlyState then
        F.setFlyState(not S.flyEnabled)
    end
end)

local invisBtn = F.createButton(playerPage, F.formatToggleText("Invisible (Anti-Hit)", S.invisibleEnabled == true), 166)
UI.invisBtn = invisBtn
invisBtn.MouseButton1Click:Connect(function()
    if F.setInvisibleState then
        F.setInvisibleState(not S.invisibleEnabled, false)
    end
end)

local noclipBtn = F.createButton(playerPage, F.formatToggleText("NoClip", S.noclipEnabled == true), 200)
UI.noclipBtn = noclipBtn
noclipBtn.MouseButton1Click:Connect(function()
    if F.setNoclipState then
        F.setNoclipState(not S.noclipEnabled)
    end
end)

local freezeBtn = F.createButton(playerPage, F.formatToggleText("Freeze Player", S.freezeEnabled == true), 234)
UI.freezeBtn = freezeBtn
freezeBtn.MouseButton1Click:Connect(function()
    if F.setFreezeState then
        F.setFreezeState(not S.freezeEnabled, false)
    end
end)

local jumpBtn = F.createButton(playerPage, F.formatToggleText("Inf Jump", S.infJumpEnabled == true), 268)
jumpBtn.MouseButton1Click:Connect(function()
    S.infJumpEnabled = not S.infJumpEnabled
    jumpBtn.Text = F.formatToggleText("Inf Jump", S.infJumpEnabled)
    if not S.infJumpEnabled then
        heldJumpTouch = nil
        heldJumpOrigin = nil
        table.clear(activeTouches)
    else
        F.Notify("Inf Jump (Auto-Bounce)", "Tap atau tahan tombol Jump untuk lompat berirama!", 2.2)
    end
end)

local airBtn = F.createButton(playerPage, F.formatToggleText("Air Walk", S.airwalkEnabled == true), 302)

local function createHeightStepButton(isIncrease, labelText, xScale, yPos)
    local b = Instance.new("TextButton", playerPage)
    b.Size = UDim2.new(0.43, 0, 0, 26)
    b.Position = UDim2.new(xScale, 0, 0, yPos)
    b.BackgroundColor3 = THEME.PRIMARY
    b.Text = ""
    b.AutoButtonColor = true
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

    local stroke = Instance.new("UIStroke", b)
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = Color3.new(1, 1, 1)
    stroke.Thickness = 1.2
    stroke.Transparency = 0.82

    local contentHolder = Instance.new("Frame", b)
    contentHolder.Size = UDim2.new(1, 0, 1, 0)
    contentHolder.BackgroundTransparency = 1

    local list = Instance.new("UIListLayout", contentHolder)
    list.FillDirection = Enum.FillDirection.Horizontal
    list.HorizontalAlignment = Enum.HorizontalAlignment.Center
    list.VerticalAlignment = Enum.VerticalAlignment.Center
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 6)

    local symBadge = Instance.new("Frame", contentHolder)
    symBadge.LayoutOrder = 1
    symBadge.Size = UDim2.new(0, 18, 0, 18)
    symBadge.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    symBadge.BackgroundTransparency = 0.62
    Instance.new("UICorner", symBadge).CornerRadius = UDim.new(0, 5)

    local hBar = Instance.new("Frame", symBadge)
    hBar.Size = UDim2.new(0, 10, 0, 2)
    hBar.AnchorPoint = Vector2.new(0.5, 0.5)
    hBar.Position = UDim2.new(0.5, 0, 0.5, 0)
    hBar.BackgroundColor3 = Color3.new(1, 1, 1)
    hBar.BorderSizePixel = 0
    Instance.new("UICorner", hBar).CornerRadius = UDim.new(1, 0)

    if isIncrease then
        local vBar = Instance.new("Frame", symBadge)
        vBar.Size = UDim2.new(0, 2, 0, 10)
        vBar.AnchorPoint = Vector2.new(0.5, 0.5)
        vBar.Position = UDim2.new(0.5, 0, 0.5, 0)
        vBar.BackgroundColor3 = Color3.new(1, 1, 1)
        vBar.BorderSizePixel = 0
        Instance.new("UICorner", vBar).CornerRadius = UDim.new(1, 0)
    end

    local txt = Instance.new("TextLabel", contentHolder)
    txt.LayoutOrder = 2
    txt.Size = UDim2.new(0, 0, 1, 0)
    txt.AutomaticSize = Enum.AutomaticSize.X
    txt.BackgroundTransparency = 1
    txt.Text = labelText
    txt.TextColor3 = Color3.new(1, 1, 1)
    txt.Font = Enum.Font.GothamBold
    txt.TextSize = 10

    return b
end

local airDecBtn = createHeightStepButton(false, "Decrease", 0.05, 336)
local airIncBtn = createHeightStepButton(true, "Increase", 0.52, 336)

airBtn.MouseButton1Click:Connect(function()
    S.airwalkEnabled = not S.airwalkEnabled
    airBtn.Text = F.formatToggleText("Air Walk", S.airwalkEnabled)
    local myHrp = F.getHRP(S.player)
    if S.airwalkEnabled and myHrp then
        S.targetY = myHrp.Position.Y
        S.offset = 0
    else
        S.targetY = nil
        S.offset = 0
    end
end)

local function shiftAirWalkOffset(delta)
    S.offset = (S.offset or 0) + delta
    local myHrp = F.getHRP(S.player)
    if S.airwalkEnabled and S.targetY and myHrp then
        local newY = S.targetY + S.offset
        local newCF = CFrame.new(myHrp.Position.X, newY, myHrp.Position.Z) * myHrp.CFrame.Rotation
        local v = myHrp.AssemblyLinearVelocity
        myHrp.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
        myHrp.CFrame = newCF
        if S.freezeEnabled then
            S.freezeCFrame = newCF
            S.freezeWakeTick = os.clock()
        end
    end
end

airDecBtn.MouseButton1Click:Connect(function() shiftAirWalkOffset(-3) end)
airIncBtn.MouseButton1Click:Connect(function() shiftAirWalkOffset(3) end)

F.applyAirWalkFloorClamp = function(myHrp)
    if not S.airwalkEnabled or not S.targetY or not myHrp then return end
    if S.bodyLockActive or S.isTeleportingBypass or S.flyEnabled then return end
    local planeY = S.targetY + S.offset
    if myHrp.Position.Y <= (planeY + 0.08) and myHrp.AssemblyLinearVelocity.Y <= 1.5 then
        local v = myHrp.AssemblyLinearVelocity
        myHrp.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
        myHrp.CFrame = CFrame.new(myHrp.Position.X, planeY, myHrp.Position.Z) * myHrp.CFrame.Rotation
    end
end

local emoteLabel = Instance.new("TextLabel", playerPage)
emoteLabel.Size = UDim2.new(0.9, 0, 0, 16); emoteLabel.Position = UDim2.new(0.05, 0, 0, 370)
emoteLabel.Text = "EMOTE SPEED: 1x"; emoteLabel.TextColor3 = THEME.SUBTEXT
emoteLabel.Font = Enum.Font.GothamBold; emoteLabel.TextSize = 10; emoteLabel.BackgroundTransparency = 1

local emoteSlider = Instance.new("Frame", playerPage)
emoteSlider.Size = UDim2.new(0.9, 0, 0, 26); emoteSlider.Position = UDim2.new(0.05, 0, 0, 388)
emoteSlider.BackgroundColor3 = THEME.CARD; Instance.new("UICorner", emoteSlider)

local speedBtns = {}
for i, spd in ipairs({1, 2, 3, 4, 5}) do
    local b = Instance.new("TextButton", emoteSlider)
    b.Size = UDim2.new(0.2, 0, 1, 0); b.Position = UDim2.new((i - 1) * 0.2, 0, 0, 0)
    b.Text = spd .. "x"; b.Font = Enum.Font.GothamBold; b.TextSize = 10
    b.BackgroundColor3 = (spd == 1) and THEME.PRIMARY or THEME.CARD
    b.TextColor3 = (spd == 1) and Color3.new(1, 1, 1) or THEME.SUBTEXT
    Instance.new("UICorner", b)
    b.MouseButton1Click:Connect(function()
        S.emoteSpeed = spd
        emoteLabel.Text = "EMOTE SPEED: " .. spd .. "x"
        for _, btn in pairs(speedBtns) do btn.BackgroundColor3 = THEME.CARD; btn.TextColor3 = THEME.SUBTEXT end
        b.BackgroundColor3 = THEME.PRIMARY; b.TextColor3 = Color3.new(1, 1, 1)
        if spd == 1 then
            local myHum = S.player.Character and S.player.Character:FindFirstChild("Humanoid")
            if myHum and myHum:FindFirstChild("Animator") then
                for _, trk in ipairs(myHum.Animator:GetPlayingAnimationTracks()) do
                    if trk.Speed ~= 1 then trk:AdjustSpeed(1) end
                end
            end
        end
    end)
    speedBtns[spd] = b
end

local function computeJumpVelocity(myHum)
    local jumpVel = 50
    pcall(function()
        if myHum.UseJumpPower then
            jumpVel = (myHum.JumpPower > 0) and myHum.JumpPower or 50
        else
            local jh = (myHum.JumpHeight > 0) and myHum.JumpHeight or 7.2
            jumpVel = math.sqrt(2 * Svc.Workspace.Gravity * jh)
        end
    end)
    return jumpVel
end

local function rollBounceInterval(jumpVel)
    local grav = math.max(Svc.Workspace.Gravity, 1)
    local apexTime = jumpVel / grav
    local baseDelay = math.clamp(apexTime * 1.08, 0.22, 0.36)
    return baseDelay + (math.random() * 0.055)
end

local function applyAirBounceImpulse(myHrp, jumpVel, nowTick)
    lastJumpTick = nowTick
    nextBounceDelay = rollBounceInterval(jumpVel)
    local jitter = 0.975 + (math.random() * 0.05)
    local v = myHrp.AssemblyLinearVelocity
    myHrp.AssemblyLinearVelocity = Vector3.new(v.X, jumpVel * jitter, v.Z)
end

local function bindHeldJumpTouch(touchObj, originVec)
    heldJumpTouch = touchObj
    heldJumpOrigin = originVec
    local stConn
    stConn = touchObj:GetPropertyChangedSignal("UserInputState"):Connect(function()
        local st = touchObj.UserInputState
        if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
            activeTouches[touchObj] = nil
            if heldJumpTouch == touchObj then
                heldJumpTouch = nil
                heldJumpOrigin = nil
            end
            if stConn then stConn:Disconnect() end
        end
    end)
end

local function isJumpInputHeld()
    if Svc.UIS:GetFocusedTextBox() then return false end
    if Svc.UIS.KeyboardEnabled and Svc.UIS:IsKeyDown(Enum.KeyCode.Space) then return true end
    if Svc.UIS.GamepadEnabled then
        local okGp, gpHeld = pcall(function()
            return Svc.UIS:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA)
        end)
        if okGp and gpHeld then return true end
    end
    if heldJumpTouch then
        local st = heldJumpTouch.UserInputState
        if st == Enum.UserInputState.Begin or st == Enum.UserInputState.Change then
            if heldJumpOrigin then
                local curPos = Vector2.new(heldJumpTouch.Position.X, heldJumpTouch.Position.Y)
                if (curPos - heldJumpOrigin).Magnitude <= 68 then
                    return true
                else
                    heldJumpTouch = nil
                    heldJumpOrigin = nil
                end
            else
                return true
            end
        else
            heldJumpTouch = nil
            heldJumpOrigin = nil
        end
    end
    return false
end

F.stepInfJumpHeartbeat = function(myHrp)
    if S.infJumpEnabled and isJumpInputHeld() then
        local now = os.clock()
        if (now - lastJumpTick) >= nextBounceDelay then
            local myHum = S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")
            if myHum and myHum.FloorMaterial == Enum.Material.Air then
                local jumpVel = computeJumpVelocity(myHum)
                if myHrp.AssemblyLinearVelocity.Y <= (jumpVel * 0.35) then
                    applyAirBounceImpulse(myHrp, jumpVel, now)
                end
            end
        end
    end
end

task.spawn(function()
    while (Hub.Alive ~= false) and task.wait(0.4) do
        if S.emoteSpeed ~= 1 then
            local myHum = S.player.Character and S.player.Character:FindFirstChild("Humanoid")
            if myHum and myHum:FindFirstChild("Animator") then
                for _, trk in ipairs(myHum.Animator:GetPlayingAnimationTracks()) do
                    if trk.Speed ~= S.emoteSpeed then trk:AdjustSpeed(S.emoteSpeed) end
                end
            end
        end
    end
end)

track(Svc.UIS.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        local now = os.clock()
        local pos = Vector2.new(input.Position.X, input.Position.Y)
        activeTouches[input] = { pos = pos, tick = now }
        if S.infJumpEnabled and not heldJumpTouch and (now - lastJumpReqTime) <= 0.08 then
            bindHeldJumpTouch(input, pos)
        end
    end
end))

track(Svc.UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        activeTouches[input] = nil
        if input == heldJumpTouch then
            heldJumpTouch = nil
            heldJumpOrigin = nil
        end
    end
end))

track(Svc.UIS.JumpRequest:Connect(function()
    if S.bodyLockActive or S.flyEnabled then return end
    local now = os.clock()
    lastJumpReqTime = now

    if Svc.UIS.TouchEnabled then
        local newestTouch, newestOrigin, newestAge = nil, nil, 0.20
        for tObj, info in pairs(activeTouches) do
            local st = tObj.UserInputState
            if st == Enum.UserInputState.Begin or st == Enum.UserInputState.Change then
                local age = now - info.tick
                if age >= 0 and age <= newestAge then
                    newestAge = age
                    newestTouch = tObj
                    newestOrigin = info.pos
                end
            else
                activeTouches[tObj] = nil
            end
        end
        if newestTouch then
            bindHeldJumpTouch(newestTouch, newestOrigin)
        end
    end

    if (now - lastJumpTick) < 0.14 then return end

    local myHum = S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")
    local myHrp = F.getHRP(S.player)
    if not myHum or not myHrp then return end

    local jumpVel = computeJumpVelocity(myHum)
    if myHum.FloorMaterial ~= Enum.Material.Air then
        lastJumpTick = now
        nextBounceDelay = rollBounceInterval(jumpVel)
        return
    end

    local onAirWalkPlane = S.airwalkEnabled and S.targetY and (math.abs(myHrp.Position.Y - (S.targetY + S.offset)) <= 0.85)
    if S.infJumpEnabled or onAirWalkPlane then
        applyAirBounceImpulse(myHrp, jumpVel, now)
    end
end))

track({
    Disconnect = function()
        if S.emoteSpeed ~= 1 then
            S.emoteSpeed = 1
            local myHum = S.player.Character and S.player.Character:FindFirstChild("Humanoid")
            if myHum and myHum:FindFirstChild("Animator") then
                for _, trk in ipairs(myHum.Animator:GetPlayingAnimationTracks()) do
                    pcall(function() trk:AdjustSpeed(1) end)
                end
            end
        end
        S.infJumpEnabled = false
        S.airwalkEnabled = false
        heldJumpTouch = nil
        heldJumpOrigin = nil
        table.clear(activeTouches)
    end
})

return true
