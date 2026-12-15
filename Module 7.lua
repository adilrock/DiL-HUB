local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.espEnabled = (S.espEnabled == true)
S.spectatingPlayer = nil

local setHiddenProp = (type(sethiddenproperty) == "function" and sethiddenproperty)
    or (type(set_hidden_prop) == "function" and set_hidden_prop)
    or nil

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

local espObjects, MAX_HIGHLIGHTS = {}, 25

F.clearESPForPlayer = function(p)
    local data = espObjects[p]
    if data then
        if data.highlight then pcall(function() data.highlight:Destroy() end) end
        if data.billboard then pcall(function() data.billboard:Destroy() end) end
        espObjects[p] = nil
    end
end

F.updateESP = function()
    if not S.espEnabled then
        for p in pairs(espObjects) do
            F.clearESPForPlayer(p)
        end
        return
    end

    local myHrp = F.getHRP(S.player)
    local myPos = myHrp and myHrp.Position or nil
    local candidates = {}
    local validSet = {}

    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if not isLocalPlayer(p) and p.Character then
            local tHrp = p.Character:FindFirstChild("HumanoidRootPart")
            local tHead = p.Character:FindFirstChild("Head") or tHrp
            if tHrp and tHead then
                local dist = myPos and (myPos - tHrp.Position).Magnitude or 0
                table.insert(candidates, { plr = p, hrp = tHrp, head = tHead, dist = dist })
                validSet[p] = true
            else
                F.clearESPForPlayer(p)
            end
        else
            F.clearESPForPlayer(p)
        end
    end

    for p in pairs(espObjects) do
        if not validSet[p] then
            F.clearESPForPlayer(p)
        end
    end

    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local activeHighlights = 0
    for _, item in ipairs(candidates) do
        local p = item.plr
        local data = espObjects[p]
        if not data then
            data = { lastText = "" }
            local bg = Instance.new("BillboardGui", UI.espContainer)
            bg.Name = F.randomString(8)
            bg.Size = UDim2.new(0, 180, 0, 32)
            bg.StudsOffset = Vector3.new(0, 3.2, 0)
            bg.AlwaysOnTop = true
            bg.MaxDistance = 2500
            local txt = Instance.new("TextLabel", bg)
            txt.Size = UDim2.new(1, 0, 1, 0)
            txt.BackgroundTransparency = 1
            txt.TextColor3 = Color3.new(1, 1, 1)
            txt.TextStrokeTransparency = 0.15
            txt.TextStrokeColor3 = Color3.new(0, 0, 0)
            txt.Font = Enum.Font.GothamBold
            txt.TextSize = 11
            data.label = txt
            data.billboard = bg
            espObjects[p] = data
        end

        local isFriend = S.friendCache and S.friendCache[p.UserId] == true
        local shouldHighlight = (not isSamePlayer(S.activeSpectateTarget, p)) and (activeHighlights < MAX_HIGHLIGHTS)

        if shouldHighlight then
            activeHighlights = activeHighlights + 1
            if not data.highlight or not data.highlight.Parent then
                local h = Instance.new("Highlight", UI.espContainer)
                h.Name = F.randomString(8)
                h.OutlineColor = Color3.new(1, 1, 1)
                h.FillTransparency = 0.55
                h.OutlineTransparency = 0.1
                data.highlight = h
            end
            if data.highlight.Adornee ~= p.Character then
                data.highlight.Adornee = p.Character
            end
            local desiredCol = isFriend and Color3.fromRGB(255, 215, 75) or THEME.PRIMARY
            if data.highlight.FillColor ~= desiredCol then
                data.highlight.FillColor = desiredCol
            end
        elseif data.highlight then
            pcall(function() data.highlight:Destroy() end)
            data.highlight = nil
        end

        if data.billboard.Adornee ~= item.head then
            data.billboard.Adornee = item.head
        end
        local newText = string.format("%s%s (@%s)\n[%dm]", isFriend and "⭐ " or "", p.DisplayName, p.Name, math.floor(item.dist))
        if data.lastText ~= newText then
            data.label.Text = newText
            data.label.TextColor3 = isFriend and Color3.fromRGB(255, 215, 75) or Color3.new(1, 1, 1)
            data.lastText = newText
        end
    end
end

F.setESPState = function(state)
    S.espEnabled = (state == true)
    if UI.espToggleBtn then
        UI.espToggleBtn.Text = F.formatToggleText("ESP Player", S.espEnabled)
    end
    F.updateESP()
end

task.spawn(function()
    while (Hub.Alive ~= false) and task.wait(0.35) do
        if S.espEnabled then
            F.updateESP()
        end
    end
end)

local activeSpecTarget = S.activeSpectateTarget
local spectateCharConn = nil
local spectateToken = 0
local lastBgStreamTick = 0
local holdingStreamMode = false

local function setSpectateStreamingHold(holdActive)
    if not Svc.Workspace.StreamingEnabled then return end
    if holdActive then
        holdingStreamMode = true
        pcall(function()
            if setHiddenProp then
                setHiddenProp(Svc.Workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Default)
            else
                Svc.Workspace.StreamOutBehavior = Enum.StreamOutBehavior.Default
            end
        end)
    elseif holdingStreamMode then
        holdingStreamMode = false
        pcall(function() S.player.ReplicationFocus = nil end)
        if S.fpsBoosted then
            pcall(function()
                if setHiddenProp then
                    setHiddenProp(Svc.Workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic)
                else
                    Svc.Workspace.StreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
                end
            end)
        end
    end
end

local function clearSpectateHighlight()
    if S.spectateHighlight then
        pcall(function() S.spectateHighlight:Destroy() end)
        S.spectateHighlight = nil
    end
end

local function updateSpectateOutline(targetPlayer)
    if not isPlayerInServer(targetPlayer) then
        clearSpectateHighlight()
        return
    end
    local tChar = targetPlayer.Character
    if not tChar then
        clearSpectateHighlight()
        return
    end
    if S.spectateHighlight and S.spectateHighlight.Parent ~= nil and S.spectateHighlight.Adornee == tChar then
        S.spectateHighlight.Enabled = true
        return
    end
    clearSpectateHighlight()
    local hl = Instance.new("Highlight")
    hl.Name = F.randomString(10)
    hl.Adornee = tChar
    hl.FillColor = Color3.fromRGB(255, 195, 65)
    hl.FillTransparency = 0.78
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.OutlineTransparency = 0.05
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    S.spectateHighlight = hl
    hl.Parent = UI.espContainer or UI.gui or Svc.CoreGui
end
F.updateSpectateOutline = updateSpectateOutline

local function resolveTargetSubjectAndPos(targetPlayer)
    if not isPlayerInServer(targetPlayer) then
        return nil, nil, nil
    end

    local tChar = targetPlayer.Character
    if tChar then
        local tHum = tChar:FindFirstChildOfClass("Humanoid")
        local tPart = (tHum and tHum.RootPart)
            or tChar:FindFirstChild("HumanoidRootPart")
            or tChar:FindFirstChild("Head")
            or tChar:FindFirstChild("UpperTorso")
            or tChar:FindFirstChild("Torso")
            or tChar:FindFirstChildWhichIsA("BasePart", true)

        if tPart then
            local subj = (tHum and tHum.Parent ~= nil) and tHum or tPart
            return subj, tPart, tPart.Position
        end

        local okPiv, piv = pcall(function() return tChar:GetPivot() end)
        if okPiv and typeof(piv) == "CFrame" and piv.Position.Magnitude > 0.05 then
            return tHum, nil, piv.Position
        end

        if tHum then
            return tHum, nil, nil
        end
    end

    if type(S.cpPositions) == "table" then
        local ls = targetPlayer:FindFirstChild("leaderstats")
        if ls then
            for _, v in ipairs(ls:GetChildren()) do
                local n = v.Name:lower()
                if n:find("stage") or n:find("cp") or n:find("pos") or n:find("check") or n:find("summit") then
                    local idx = tonumber(v.Value)
                    local cpEntry = idx and S.cpPositions[idx] or nil
                    if typeof(cpEntry) == "CFrame" then
                        return nil, nil, cpEntry.Position
                    elseif typeof(cpEntry) == "Vector3" then
                        return nil, nil, cpEntry
                    end
                end
            end
        end
    end

    return nil, nil, nil
end
F.resolveTargetSubjectAndPos = resolveTargetSubjectAndPos

local stoppingSpec = false
local function stopSpectating(silent)
    if stoppingSpec then return end
    stoppingSpec = true

    spectateToken = spectateToken + 1
    if spectateCharConn then
        pcall(function() spectateCharConn:Disconnect() end)
        spectateCharConn = nil
    end

    local wasActive = (activeSpecTarget ~= nil)
    activeSpecTarget = nil
    S.activeSpectateTarget = nil
    S.spectatingPlayer = nil
    clearSpectateHighlight()
    setSpectateStreamingHold(false)

    if not S.freecamEnabled then
        local cam = Svc.Workspace.CurrentCamera or S.camera
        local myChar = S.player.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local myHrp = F.getHRP(S.player)
        if cam then
            S.camera = cam
            pcall(function()
                cam.CameraType = Enum.CameraType.Custom
                if myHum then
                    cam.CameraSubject = myHum
                elseif myHrp then
                    cam.CameraSubject = myHrp
                end
                if myHrp then
                    cam.Focus = myHrp.CFrame
                end
            end)
        end
    end

    stoppingSpec = false
    if F.refreshP then pcall(F.refreshP) end
    if wasActive and not silent and F.Notify then
        F.Notify("Spectate OFF", "Kamera kembali ke karakter sendiri.", 1.8)
    end
end
F.stopSpectating = stopSpectating

local function applySpectateCamera(sp, forceSubjectRefresh)
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if not cam then return false end
    S.camera = cam

    local subj, rootPart, streamPos = resolveTargetSubjectAndPos(sp)
    if subj then
        pcall(function()
            if cam.CameraType ~= Enum.CameraType.Custom then
                cam.CameraType = Enum.CameraType.Custom
            end
            if rootPart then
                cam.Focus = rootPart.CFrame
                pcall(function() S.player.ReplicationFocus = rootPart end)
            end
            if forceSubjectRefresh and rootPart and subj ~= rootPart then
                cam.CameraSubject = rootPart
            end
            if cam.CameraSubject ~= subj then
                cam.CameraSubject = subj
            end
        end)
        if rootPart then
            updateSpectateOutline(sp)
            return true
        end
    end

    if streamPos then
        pcall(function() cam.Focus = CFrame.new(streamPos) end)
    end
    return false
end

local function startSpectating(targetPlayer)
    if not isPlayerInServer(targetPlayer) or isLocalPlayer(targetPlayer) or isSamePlayer(activeSpecTarget, targetPlayer) then
        stopSpectating(false)
        return
    end

    if S.freecamEnabled and F.setFreecamState then
        pcall(F.setFreecamState, false)
    end

    spectateToken = spectateToken + 1
    local myToken = spectateToken

    if spectateCharConn then
        pcall(function() spectateCharConn:Disconnect() end)
        spectateCharConn = nil
    end

    activeSpecTarget = targetPlayer
    S.activeSpectateTarget = targetPlayer
    S.spectatingPlayer = nil
    setSpectateStreamingHold(true)

    spectateCharConn = targetPlayer.CharacterAdded:Connect(function()
        task.wait(0.2)
        if Hub.Alive ~= false and isSamePlayer(activeSpecTarget, targetPlayer) then
            local _, _, pos = resolveTargetSubjectAndPos(targetPlayer)
            if pos and F.safeStreamAround then
                F.safeStreamAround(pos, 2)
            end
            applySpectateCamera(targetPlayer, true)
        end
    end)

    local attachedNow = applySpectateCamera(targetPlayer, true)
    if F.refreshP then pcall(F.refreshP) end

    if attachedNow then
        if F.Notify then
            F.Notify("Spectate ON", "Memantau " .. targetPlayer.DisplayName .. " (@" .. targetPlayer.Name .. ")", 2)
        end
        return
    end

    task.spawn(function()
        if F.Notify then
            F.Notify("Spectate", "Memuat area karakter " .. targetPlayer.DisplayName .. "...", 1.8)
        end

        for _ = 1, 20 do
            if Hub.Alive == false or myToken ~= spectateToken or not isSamePlayer(activeSpecTarget, targetPlayer) then
                return
            end
            if not isPlayerInServer(targetPlayer) then
                stopSpectating(true)
                return
            end

            if applySpectateCamera(targetPlayer, true) then
                if F.Notify then
                    F.Notify("Spectate ON", "Memantau " .. targetPlayer.DisplayName .. " (@" .. targetPlayer.Name .. ")", 2)
                end
                return
            end

            local _, _, sPos = resolveTargetSubjectAndPos(targetPlayer)
            if sPos and F.safeStreamAround then
                lastBgStreamTick = os.clock()
                F.safeStreamAround(sPos, 2.2)
            end
            task.wait(0.2)
        end

        if Hub.Alive ~= false and myToken == spectateToken and isSamePlayer(activeSpecTarget, targetPlayer) and F.Notify then
            F.Notify("Spectate Info", targetPlayer.DisplayName .. " berada jauh di luar stream server.", 2.5)
        end
    end)
end
F.startSpectate = startSpectating

track(Svc.RunService.RenderStepped:Connect(function()
    local sp = activeSpecTarget
    if not sp then return end
    if S.freecamEnabled then
        task.defer(stopSpectating, true)
        return
    end
    if not isPlayerInServer(sp) then
        task.defer(stopSpectating, true)
        return
    end

    local okBound = applySpectateCamera(sp, false)
    if not okBound then
        local now = os.clock()
        if (now - lastBgStreamTick) >= 1.1 then
            lastBgStreamTick = now
            task.spawn(function()
                if Hub.Alive ~= false and isSamePlayer(activeSpecTarget, sp) then
                    local _, _, sPos = resolveTargetSubjectAndPos(sp)
                    if sPos and F.safeStreamAround then
                        F.safeStreamAround(sPos, 2)
                    end
                end
            end)
        end
    end
end))

track(Svc.Players.PlayerRemoving:Connect(function(p)
    F.clearESPForPlayer(p)
    if isSamePlayer(activeSpecTarget, p) then
        stopSpectating(true)
        if F.Notify then
            F.Notify("Spectate OFF", p.DisplayName .. " keluar dari server.", 2)
        end
    end
end))

track({
    Disconnect = function()
        stopSpectating(true)
        if S.espEnabled then pcall(F.setESPState, false) end
        for p in pairs(espObjects) do
            F.clearESPForPlayer(p)
        end
    end
})

return true
