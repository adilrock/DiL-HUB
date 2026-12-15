local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.invisibleEnabled = false
S.freezeCFrame = nil
S.freezeWakeTick = S.freezeWakeTick or 0
S.bodyLockActive = false
if S.cframeSpeedBypass == nil then S.cframeSpeedBypass = true end

local UserGameSettings = nil
pcall(function()
    local rawUgs = UserSettings():GetService("UserGameSettings")
    local okClone, clonedUgs = pcall(cloneref or function(o) return o end, rawUgs)
    UserGameSettings = (okClone and clonedUgs) or rawUgs
end)

local rotLockBindName = F.randomString(math.random(11, 15))
local rotLockBound = false
local savedRotationType = nil

local cachedCharParts, cachedCharDecals = {}, {}
local origInvisFlags = {}
local origPartCollide = setmetatable({}, { __mode = "k" })
local charCacheConns = {}
local inputFreezeApplied = false

local function enforceMovementRelativeRotation()
    if UserGameSettings and UserGameSettings.RotationType ~= Enum.RotationType.MovementRelative then
        pcall(function()
            UserGameSettings.RotationType = Enum.RotationType.MovementRelative
        end)
    end
end

local function setRotationLockBound(enable)
    if enable then
        if not rotLockBound then
            if UserGameSettings and savedRotationType == nil then
                pcall(function() savedRotationType = UserGameSettings.RotationType end)
            end
            enforceMovementRelativeRotation()
            Svc.RunService:BindToRenderStep(rotLockBindName, Enum.RenderPriority.Last.Value + 5, function()
                if not S.bodyLockActive or S.isTeleportingBypass then return end
                enforceMovementRelativeRotation()
                local myHrp = F.getHRP(S.player)
                local lockCF = S.freezeEnabled and S.freezeCFrame or S.freecamBodyCF
                if myHrp and lockCF then
                    myHrp.AssemblyAngularVelocity = Vector3.zero
                    myHrp.CFrame = lockCF
                end
            end)
            rotLockBound = true
        end
    elseif rotLockBound then
        pcall(function() Svc.RunService:UnbindFromRenderStep(rotLockBindName) end)
        rotLockBound = false
        if UserGameSettings and savedRotationType ~= nil then
            local restoreVal = savedRotationType
            savedRotationType = nil
            pcall(function() UserGameSettings.RotationType = restoreVal end)
        end
    end
end

local function applyInvisToPart(part)
    if not part or not part:IsA("BasePart") then return end
    if F.recordOrigPartProps then F.recordOrigPartProps(part) end
    if not origInvisFlags[part] then
        origInvisFlags[part] = {
            canTouch = part.CanTouch,
            canQuery = part.CanQuery
        }
    end
    if part.CanTouch then part.CanTouch = false end
    if part.CanQuery then part.CanQuery = false end
    if part.Name ~= "HumanoidRootPart" and part.LocalTransparencyModifier < 0.5 then
        part.LocalTransparencyModifier = 0.55
    end
end

local function restorePartFromInvis(part)
    if not part or not part.Parent then return end
    local flags = origInvisFlags[part]
    if flags then
        pcall(function()
            if part.CanTouch ~= flags.canTouch then part.CanTouch = flags.canTouch end
            if part.CanQuery ~= flags.canQuery then part.CanQuery = flags.canQuery end
        end)
    end
    if part.Name ~= "HumanoidRootPart" and part.LocalTransparencyModifier ~= 0 then
        pcall(function() part.LocalTransparencyModifier = 0 end)
    end
end

local function refreshInvisibleVisualsAndHitbox()
    if S.invisibleEnabled then
        for part in pairs(cachedCharParts) do
            if part.Parent then applyInvisToPart(part) end
        end
        for decal in pairs(cachedCharDecals) do
            if decal.Parent then pcall(function() decal.LocalTransparencyModifier = 0.55 end) end
        end
    else
        for part in pairs(cachedCharParts) do
            restorePartFromInvis(part)
        end
        for decal in pairs(cachedCharDecals) do
            if decal.Parent then pcall(function() decal.LocalTransparencyModifier = 0 end) end
        end
        table.clear(origInvisFlags)
    end
end
F.refreshInvisible = refreshInvisibleVisualsAndHitbox

local function disableCharCollision(part)
    if not part or not part:IsA("BasePart") then return end
    if F.recordOrigPartProps then F.recordOrigPartProps(part) end
    if origPartCollide[part] == nil then
        origPartCollide[part] = part.CanCollide
    end
    if part.CanCollide then
        part.CanCollide = false
    end
end

local function restoreCharCollisionIfFree()
    if S.noclipEnabled or S.bodyLockActive or S.isTeleportingBypass then return end
    for part in pairs(cachedCharParts) do
        if part and part.Parent then
            local wasCol = origPartCollide[part]
            if wasCol and not part.CanCollide then
                pcall(function() part.CanCollide = true end)
            end
        end
    end
end

local function attachHumanoidStateGuard(hum)
    if not hum then return end
    table.insert(charCacheConns, track(hum.StateChanged:Connect(function(_, newState)
        if S.invisibleEnabled and (newState == Enum.HumanoidStateType.Ragdoll or newState == Enum.HumanoidStateType.FallingDown) then
            pcall(function()
                hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end)
        end
    end)))
end

local function bindCharacterParts(chr)
    for _, c in ipairs(charCacheConns) do pcall(function() c:Disconnect() end) end
    table.clear(charCacheConns)
    table.clear(cachedCharParts)
    table.clear(cachedCharDecals)
    table.clear(origInvisFlags)

    if not chr then return end

    for _, v in ipairs(chr:GetDescendants()) do
        if v:IsA("BasePart") then
            cachedCharParts[v] = true
            if F.recordOrigPartProps then F.recordOrigPartProps(v) end
            if origPartCollide[v] == nil then origPartCollide[v] = v.CanCollide end
            if S.invisibleEnabled then applyInvisToPart(v) end
            if S.noclipEnabled or S.bodyLockActive then disableCharCollision(v) end
        elseif v:IsA("Decal") then
            cachedCharDecals[v] = true
            if S.invisibleEnabled then pcall(function() v.LocalTransparencyModifier = 0.55 end) end
        end
    end

    local hum = chr:FindFirstChildOfClass("Humanoid")
    if hum then attachHumanoidStateGuard(hum) end

    table.insert(charCacheConns, track(chr.DescendantAdded:Connect(function(v)
        if v:IsA("BasePart") then
            cachedCharParts[v] = true
            if F.recordOrigPartProps then F.recordOrigPartProps(v) end
            if origPartCollide[v] == nil then origPartCollide[v] = v.CanCollide end
            if S.invisibleEnabled then applyInvisToPart(v) end
            if S.noclipEnabled or S.bodyLockActive then disableCharCollision(v) end
        elseif v:IsA("Decal") then
            cachedCharDecals[v] = true
            if S.invisibleEnabled then pcall(function() v.LocalTransparencyModifier = 0.55 end) end
        elseif v:IsA("Humanoid") then
            attachHumanoidStateGuard(v)
        end
    end)))

    table.insert(charCacheConns, track(chr.DescendantRemoving:Connect(function(v)
        cachedCharParts[v] = nil
        cachedCharDecals[v] = nil
        origInvisFlags[v] = nil
        origPartCollide[v] = nil
    end)))
end

bindCharacterParts(S.player.Character)

local function syncHumanoidWalkSpeed()
    local myHum = S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")
    if not myHum then return end
    if S.freezeEnabled or S.freecamEnabled then
        if myHum.WalkSpeed ~= 0 then myHum.WalkSpeed = 0 end
        return
    end
    local targetSpd = (S.speedEnabled and not S.cframeSpeedBypass) and S.realWalkSpeed or (S.defaultWalkSpeed or 16)
    if math.abs(myHum.WalkSpeed - targetSpd) > 0.01 then
        myHum.WalkSpeed = targetSpd
    end
end
F.syncHumanoidWalkSpeed = syncHumanoidWalkSpeed

local function syncHumanoidInputLock(lockActive)
    local myHum = S.player.Character and S.player.Character:FindFirstChildOfClass("Humanoid")
    if not myHum then return end

    if lockActive then
        if myHum.WalkSpeed > 0 and (not S.speedEnabled or S.cframeSpeedBypass) then
            S.defaultWalkSpeed = myHum.WalkSpeed
        end
        if myHum.JumpPower > 0 then S.defaultJumpPower = myHum.JumpPower end
        if myHum.JumpHeight > 0 then S.defaultJumpHeight = myHum.JumpHeight end

        inputFreezeApplied = true
        if myHum.Sit then myHum.Sit = false end
        if myHum.AutoRotate ~= false then myHum.AutoRotate = false end
        if myHum.WalkSpeed ~= 0 then myHum.WalkSpeed = 0 end
        pcall(function()
            if myHum.UseJumpPower then
                if myHum.JumpPower ~= 0 then myHum.JumpPower = 0 end
            else
                if myHum.JumpHeight ~= 0 then myHum.JumpHeight = 0 end
            end
            myHum:Move(Vector3.zero, false)
        end)
    elseif inputFreezeApplied then
        inputFreezeApplied = false
        if myHum.AutoRotate ~= true then myHum.AutoRotate = true end
        pcall(function()
            local defJP = S.defaultJumpPower or 50
            local defJH = S.defaultJumpHeight or 7.2
            if myHum.JumpPower ~= defJP then myHum.JumpPower = defJP end
            if myHum.JumpHeight ~= defJH then myHum.JumpHeight = defJH end
        end)
        syncHumanoidWalkSpeed()
    end
end

local function syncCharacterLockState()
    local wantInputLock = (S.freezeEnabled == true) or (S.freecamEnabled == true)
    local shouldLockBody = wantInputLock and not S.isTeleportingBypass
    local myHrp = F.getHRP(S.player)

    syncHumanoidInputLock(wantInputLock)

    if shouldLockBody then
        local lockCF = S.freezeEnabled and S.freezeCFrame or S.freecamBodyCF
        if not lockCF and myHrp then
            lockCF = myHrp.CFrame
            if S.freezeEnabled then S.freezeCFrame = lockCF else S.freecamBodyCF = lockCF end
        end
        S.bodyLockActive = true
        setRotationLockBound(true)
        for part in pairs(cachedCharParts) do
            if part.Parent then disableCharCollision(part) end
        end
        if myHrp and lockCF then
            if myHrp.Anchored then myHrp.Anchored = false end
            myHrp.AssemblyLinearVelocity = Vector3.zero
            myHrp.AssemblyAngularVelocity = Vector3.zero
            myHrp.CFrame = lockCF
        end
    elseif S.bodyLockActive or rotLockBound then
        S.bodyLockActive = false
        setRotationLockBound(false)
        if myHrp then
            if myHrp.Anchored then myHrp.Anchored = false end
            myHrp.AssemblyLinearVelocity = Vector3.zero
            myHrp.AssemblyAngularVelocity = Vector3.zero
        end
        restoreCharCollisionIfFree()
    end
end
F.syncCharacterLockState = syncCharacterLockState

F.setInvisibleState = function(state, silent)
    state = (state == true)
    if S.invisibleEnabled == state then return end
    S.invisibleEnabled = state
    if UI.invisBtn then
        UI.invisBtn.Text = F.formatToggleText("Invisible (Anti-Hit)", state)
    end
    refreshInvisibleVisualsAndHitbox()
    if not silent and F.Notify then
        if state then
            F.Notify("Invisible Aktif", "Hitbox & sensor serangan monster dinonaktifkan!", 2.5)
        else
            F.Notify("Invisible Nonaktif", "Hitbox & wujud karakter kembali normal.", 2)
        end
    end
end

F.setNoclipState = function(state)
    state = (state == true)
    if S.noclipEnabled == state then return end
    S.noclipEnabled = state
    if UI.noclipBtn then
        UI.noclipBtn.Text = F.formatToggleText("NoClip", state)
    end
    if state then
        for part in pairs(cachedCharParts) do
            if part.Parent then disableCharCollision(part) end
        end
    else
        restoreCharCollisionIfFree()
    end
end

F.setFreezeState = function(state, silent)
    S.freezeEnabled = (state == true)
    if UI.freezeBtn then
        UI.freezeBtn.Text = F.formatToggleText("Freeze Player", S.freezeEnabled)
    end
    local myHrp = F.getHRP(S.player)
    if S.freezeEnabled and myHrp then
        if myHrp.Anchored then myHrp.Anchored = false end
        myHrp.AssemblyLinearVelocity = Vector3.zero
        myHrp.AssemblyAngularVelocity = Vector3.zero
        S.freezeCFrame = myHrp.CFrame
        S.freezeWakeTick = os.clock()
    else
        S.freezeCFrame = nil
    end
    syncCharacterLockState()
    if not silent and F.Notify then
        F.Notify("Freeze Player", S.freezeEnabled and "Posisi & arah hadap dikunci penuh (ON)" or "Karakter bebas bergerak (OFF)", 2)
    end
end

F.setFlyState = function(state)
    S.flyEnabled = (state == true)
    if UI.flyBtn then
        UI.flyBtn.Text = F.formatToggleText("Fly", S.flyEnabled)
    end
    local myHrp = F.getHRP(S.player)
    if S.flyEnabled and myHrp then
        S.flyAnchorPos = myHrp.Position
    else
        S.flyAnchorPos = nil
        if myHrp then
            myHrp.AssemblyLinearVelocity = Vector3.zero
            myHrp.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

track(S.player.CharacterAdded:Connect(function(newChar)
    inputFreezeApplied = false
    bindCharacterParts(newChar)
    S.flyAnchorPos = nil
    if F.resetJumpTouchState then pcall(F.resetJumpTouchState) end
    local hrp = newChar:WaitForChild("HumanoidRootPart", 8)
    task.wait(0.12)
    if Hub.Alive == false or not hrp then return end
    if hrp.Anchored then hrp.Anchored = false end
    if S.freezeEnabled then
        S.freezeCFrame = hrp.CFrame
        S.freezeWakeTick = os.clock()
    end
    if S.freecamEnabled then
        S.freecamBodyCF = hrp.CFrame
        S.freezeWakeTick = os.clock()
    end
    if S.airwalkEnabled then S.targetY = hrp.Position.Y; S.offset = 0 end
    if S.invisibleEnabled then refreshInvisibleVisualsAndHitbox() end
    syncCharacterLockState()
end))

local function computeFlyDirection()
    local moveDir = Vector3.zero
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if not cam then return moveDir end

    if not Svc.UIS:GetFocusedTextBox() and Svc.UIS.KeyboardEnabled then
        if Svc.UIS:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + cam.CFrame.LookVector end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - cam.CFrame.LookVector end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - cam.CFrame.RightVector end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + cam.CFrame.RightVector end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.new(0, 1, 0) end
        if Svc.UIS:IsKeyDown(Enum.KeyCode.LeftControl) then moveDir = moveDir - Vector3.new(0, 1, 0) end
    end

    if moveDir.Magnitude == 0 and S.hum and S.hum.MoveDirection.Magnitude > 0 then
        local camCF = cam.CFrame
        local flatLook = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
        if flatLook.Magnitude > 0 then
            flatLook = flatLook.Unit
            moveDir = (camCF.LookVector * S.hum.MoveDirection:Dot(flatLook)) + (camCF.RightVector * S.hum.MoveDirection:Dot(camCF.RightVector))
        else
            moveDir = S.hum.MoveDirection
        end
    end
    return moveDir
end

track(Svc.RunService.RenderStepped:Connect(function(dt)
    if not (S.invisibleEnabled or (S.speedEnabled and S.cframeSpeedBypass) or S.antiVoidEnabled) then
        return
    end

    local safeDt = math.clamp(dt, 0.0005, 0.2)
    local myHrp = F.getHRP(S.player)

    if S.invisibleEnabled then
        for part in pairs(cachedCharParts) do
            if part.Parent and part.Name ~= "HumanoidRootPart" and part.LocalTransparencyModifier < 0.5 then
                part.LocalTransparencyModifier = 0.55
            end
        end
    end

    if not S.bodyLockActive and not S.isTeleportingBypass then
        if S.speedEnabled and S.cframeSpeedBypass and myHrp and S.hum and S.hum.MoveDirection.Magnitude > 0 and not S.flyEnabled then
            local baseSpd = (S.hum.WalkSpeed > 0) and S.hum.WalkSpeed or (S.defaultWalkSpeed or 16)
            local extraSpd = math.max(0, S.realWalkSpeed - baseSpd)
            if extraSpd > 0 then
                myHrp.CFrame = myHrp.CFrame + (S.hum.MoveDirection * extraSpd * safeDt)
            end
        end

        if S.antiVoidEnabled and myHrp and S.hum then
            if S.hum.FloorMaterial ~= Enum.Material.Air then
                S.lastSafePosition = myHrp.CFrame
            end
            if myHrp.Position.Y < (Svc.Workspace.FallenPartsDestroyHeight + 55) then
                myHrp.AssemblyLinearVelocity = Vector3.zero
                local safeCF = S.lastSafePosition and (S.lastSafePosition + Vector3.new(0, 4, 0)) or (myHrp.CFrame + Vector3.new(0, 100, 0))
                myHrp.CFrame = safeCF
                if S.freezeEnabled then
                    S.freezeCFrame = safeCF
                    S.freezeWakeTick = os.clock()
                end
                F.Notify("Anti-Void", "Kamu diselamatkan dari Void!", 2)
            end
        end
    end
end))

track(Svc.RunService.Stepped:Connect(function(_, stepDt)
    if not (S.invisibleEnabled or S.noclipEnabled or S.bodyLockActive or S.airwalkEnabled) then
        return
    end

    if S.invisibleEnabled then
        for part in pairs(cachedCharParts) do
            if part.Parent then
                if F.recordOrigPartProps then F.recordOrigPartProps(part) end
                if part.CanTouch then part.CanTouch = false end
                if part.CanQuery then part.CanQuery = false end
            end
        end
    end

    if S.noclipEnabled or S.bodyLockActive then
        for part in pairs(cachedCharParts) do
            if part.Parent then disableCharCollision(part) end
        end
    end

    local myHrp = F.getHRP(S.player)
    if not myHrp or S.isTeleportingBypass then return end

    if S.bodyLockActive then
        enforceMovementRelativeRotation()
        if S.hum then
            if S.hum.Jump then S.hum.Jump = false end
            if S.hum.AutoRotate ~= false then S.hum.AutoRotate = false end
            if S.hum.WalkSpeed ~= 0 then S.hum.WalkSpeed = 0 end
        end
        local lockCF = S.freezeEnabled and S.freezeCFrame or S.freecamBodyCF
        if lockCF then
            local safeStep = math.clamp(tonumber(stepDt) or 0.0167, 0.001, 0.05)
            local now = os.clock()
            local gravCompY = 0
            if not S.hum or S.hum.FloorMaterial == Enum.Material.Air then
                gravCompY = Svc.Workspace.Gravity * safeStep
            end
            local wakeY = math.sin(now * 22) * 0.03
            myHrp.CFrame = lockCF
            myHrp.AssemblyAngularVelocity = Vector3.zero
            myHrp.AssemblyLinearVelocity = Vector3.new(0, gravCompY + wakeY, 0)
        end
    elseif F.applyAirWalkFloorClamp then
        F.applyAirWalkFloorClamp(myHrp)
    end
end))

track(Svc.RunService.Heartbeat:Connect(function(dt)
    if not (S.bodyLockActive or S.flyEnabled or S.airwalkEnabled or S.infJumpEnabled) or S.isTeleportingBypass then
        return
    end

    local safeDt = math.clamp(dt, 0.0005, 0.2)
    local myHrp = F.getHRP(S.player)
    if not myHrp then return end

    if S.bodyLockActive then
        enforceMovementRelativeRotation()
        local lockCF = S.freezeEnabled and S.freezeCFrame or S.freecamBodyCF
        if lockCF then
            if myHrp.Anchored then myHrp.Anchored = false end
            myHrp.AssemblyAngularVelocity = Vector3.zero
            local inWakeBurst = (os.clock() - (S.freezeWakeTick or 0)) < 0.35
            if inWakeBurst or (myHrp.Position - lockCF.Position).Magnitude > 0.015 or myHrp.CFrame.LookVector:Dot(lockCF.LookVector) < 0.9998 then
                myHrp.CFrame = lockCF
                myHrp.AssemblyLinearVelocity = Vector3.zero
            else
                local v = myHrp.AssemblyLinearVelocity
                if v.Magnitude > 0.12 then
                    myHrp.AssemblyLinearVelocity = Vector3.zero
                end
            end
        end
        if S.hum then
            if S.hum.Sit then S.hum.Sit = false end
            if S.hum.AutoRotate ~= false then S.hum.AutoRotate = false end
            if S.hum.WalkSpeed ~= 0 then S.hum.WalkSpeed = 0 end
            if S.hum.MoveDirection.Magnitude > 0 then
                pcall(function() S.hum:Move(Vector3.zero, false) end)
            end
        end
        return
    end

    if S.flyEnabled and S.hum then
        local moveDir = computeFlyDirection()
        if moveDir.Magnitude > 0 then
            S.flyAnchorPos = nil
            local gravComp = Vector3.new(0, Svc.Workspace.Gravity * safeDt, 0)
            myHrp.AssemblyLinearVelocity = (moveDir.Unit * S.flySpeed) + gravComp
            myHrp.AssemblyAngularVelocity = Vector3.zero
        else
            S.flyAnchorPos = S.flyAnchorPos or myHrp.Position
            myHrp.AssemblyLinearVelocity = Vector3.zero
            myHrp.AssemblyAngularVelocity = Vector3.zero
            myHrp.CFrame = CFrame.new(S.flyAnchorPos) * myHrp.CFrame.Rotation
        end
    else
        S.flyAnchorPos = nil
        if F.applyAirWalkFloorClamp then F.applyAirWalkFloorClamp(myHrp) end
        if F.stepInfJumpHeartbeat then F.stepInfJumpHeartbeat(myHrp) end
    end
end))

local function cleanupPlayerPhysics()
    setRotationLockBound(false)
    if S.invisibleEnabled then pcall(F.setInvisibleState, false, true) end
    if S.noclipEnabled then pcall(F.setNoclipState, false) end
    if S.freezeEnabled or S.bodyLockActive or inputFreezeApplied then
        S.freezeEnabled = false
        S.freezeCFrame = nil
        pcall(syncCharacterLockState)
    end
    S.flyEnabled = false
    S.flyAnchorPos = nil
end
track({ Disconnect = cleanupPlayerPhysics })

return true
