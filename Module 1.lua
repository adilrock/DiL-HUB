local cloneref = cloneref or function(obj) return obj end
local env = (getgenv and getgenv()) or nil
if not env then return end

if env.__ui_cleanup then pcall(env.__ui_cleanup); env.__ui_cleanup = nil end
if env.DiLHubCleanup then pcall(env.DiLHubCleanup); env.DiLHubCleanup = nil end
if env.DiLHubInstance then pcall(function() env.DiLHubInstance:Destroy() end); env.DiLHubInstance = nil end
if env.DiLAirWalkPart then pcall(function() env.DiLAirWalkPart:Destroy() end); env.DiLAirWalkPart = nil end

local Hub = {
    Alive = true,
    Connections = {},
    Services = {},
    State = {},
    UI = {},
    Funcs = {},
    Tabs = {}
}
env.__ui_bridge = Hub

Hub.Services = {
    Players = cloneref(game:GetService("Players")),
    UIS = cloneref(game:GetService("UserInputService")),
    RunService = cloneref(game:GetService("RunService")),
    Workspace = cloneref(game:GetService("Workspace")),
    CoreGui = cloneref(game:GetService("CoreGui")),
    HttpService = cloneref(game:GetService("HttpService")),
    TweenService = cloneref(game:GetService("TweenService")),
    ProximityPromptService = cloneref(game:GetService("ProximityPromptService")),
    Lighting = cloneref(game:GetService("Lighting")),
    TeleportService = cloneref(game:GetService("TeleportService")),
    TextChatService = cloneref(game:GetService("TextChatService")),
    MarketplaceService = cloneref(game:GetService("MarketplaceService")),
    GuiService = cloneref(game:GetService("GuiService"))
}
pcall(function() Hub.Services.AvatarEditorService = cloneref(game:GetService("AvatarEditorService")) end)
pcall(function() Hub.Services.AssetService = cloneref(game:GetService("AssetService")) end)

local Svc = Hub.Services
local player = Svc.Players.LocalPlayer

local rawJobId = game.JobId
local serverId = "Local/Studio"
local p1, p2 = rawJobId:match("^%w+%-([%w]+)%-([%w]+)")
if p1 and p2 then
    serverId = p1:lower() .. "-" .. p2:lower()
elseif #rawJobId > 0 then
    serverId = rawJobId:sub(1, 10)
end

local initChar = player.Character or player.CharacterAdded:Wait()
local initHum = initChar:WaitForChild("Humanoid", 10)
local initHrp = initChar:WaitForChild("HumanoidRootPart", 10)
local initCam = Svc.Workspace.CurrentCamera
local nativeWalkSpeed = (initHum and initHum.WalkSpeed > 0) and initHum.WalkSpeed or 16
local nativeJumpPower = (initHum and initHum.JumpPower > 0) and initHum.JumpPower or 50
local nativeJumpHeight = (initHum and initHum.JumpHeight > 0) and initHum.JumpHeight or 7.2
local nativeFOV = (initCam and initCam.FieldOfView) or 70

Hub.State = {
    player = player,
    char = initChar,
    hum = initHum,
    hrp = initHrp,
    camera = initCam,
    serverId = serverId,
    SAVE_FOLDER = "DiLHub_CP",
    CUSTOM_ICON_ASSET_ID = "rbxthumb://type=Asset&id=138240398882842&w=420&h=420",
    LOCAL_ICON_FILENAME = "DiL icon.png",

    defaultWalkSpeed = nativeWalkSpeed,
    defaultJumpPower = nativeJumpPower,
    defaultJumpHeight = nativeJumpHeight,
    origFOV = nativeFOV,
    realWalkSpeed = nativeWalkSpeed,
    flySpeed = 50,
    freecamSpeed = 48,
    speedEnabled = false,
    cframeSpeedBypass = true,
    noclipEnabled = false,
    freezeEnabled = false,
    freezeCFrame = nil,
    freezeWakeTick = 0,
    freecamBodyCF = nil,
    bodyLockActive = false,
    activeTeleportCount = 0,
    teleportToken = 0,
    isTeleportingBypass = false,
    flyAnchorPos = nil,
    freecamEnabled = false,
    infJumpEnabled = false,
    instantEnabled = false,
    antiAFK = true,
    adminGuardMode = "Notify",

    tpEnabled = true,
    safeTpEnabled = true,
    tweenSpeed = 65,
    clickTpEnabled = false,

    lastSafePosition = nil,
    espEnabled = false,
    airwalkEnabled = false,
    flyEnabled = false,
    fullbrightEnabled = false,
    fpsBoosted = false,
    infZoomEnabled = false,
    antiVoidEnabled = false,
    chatSpyVisible = false,
    chatMinimized = false,
    isHoveringChat = false,
    isChatFadedOut = false,
    targetY = nil,
    offset = 0,
    emoteSpeed = 1,
    isAutoSequencing = false,
    activeTween = nil,
    activeSpectateTarget = nil,
    spectatingPlayer = nil,
    spectateHighlight = nil,
    inspectedPlayer = nil,
    inspectMinimized = false,

    friendCache = {},
    savedBookmarks = {},
    chatTargetUsers = {},
    allChatHistory = {},
    cpPositions = {},
    cpPaths = {},
    cpScores = {},
    cpLabels = {},
    spoofOrigPartProps = setmetatable({}, { __mode = "k" }),
    defaultMaxZoom = player.CameraMaxZoomDistance,
    origLighting = {
        Brightness = Svc.Lighting.Brightness,
        ClockTime = Svc.Lighting.ClockTime,
        FogEnd = Svc.Lighting.FogEnd,
        FogStart = Svc.Lighting.FogStart,
        GlobalShadows = Svc.Lighting.GlobalShadows,
        OutdoorAmbient = Svc.Lighting.OutdoorAmbient
    }
}

local S = Hub.State
local F = Hub.Funcs

pcall(function()
    if makefolder and isfolder and not isfolder(S.SAVE_FOLDER) then
        makefolder(S.SAVE_FOLDER)
    end
end)

F.recordOrigPartProps = function(part)
    if not part or not part:IsA("BasePart") then return nil end
    local entry = S.spoofOrigPartProps[part]
    if not entry then
        entry = {
            CanCollide = part.CanCollide
        }
        S.spoofOrigPartProps[part] = entry
    end
    return entry
end

pcall(function()
    if env.__idx_spoof_ctl then
        env.__idx_spoof_ctl.alive = false
        env.__idx_spoof_ctl.state = nil
    end
    if type(hookmetamethod) ~= "function" or type(checkcaller) ~= "function" then return end

    local SPOOF_KEYS = {
        WalkSpeed = 1,
        AutoRotate = 2,
        JumpPower = 3,
        JumpHeight = 4,
        CameraType = 5,
        FieldOfView = 6,
        Brightness = 7,
        ClockTime = 7,
        FogEnd = 7,
        FogStart = 7,
        GlobalShadows = 8,
        OutdoorAmbient = 7,
        CanCollide = 9
    }

    local ctl = env.__idx_spoof_v4
    if not ctl then
        ctl = { installed = false, alive = false }
        env.__idx_spoof_v4 = ctl
    end

    ctl.state = S
    ctl.player = player
    ctl.lighting = Svc.Lighting
    ctl.handler = function(self, key)
        local kind = SPOOF_KEYS[key]
        if not kind then return false, nil end
        local st = ctl.state
        if not st then return false, nil end

        if kind == 1 then
            if self == st.hum then return true, (st.defaultWalkSpeed or 16) end
        elseif kind == 2 then
            if self == st.hum then return true, true end
        elseif kind == 3 then
            if (st.freecamEnabled or st.freezeEnabled or st.bodyLockActive) and self == st.hum then
                return true, (st.defaultJumpPower or 50)
            end
        elseif kind == 4 then
            if (st.freecamEnabled or st.freezeEnabled or st.bodyLockActive) and self == st.hum then
                return true, (st.defaultJumpHeight or 7.2)
            end
        elseif kind == 5 then
            if st.freecamEnabled and self == st.camera then return true, Enum.CameraType.Custom end
        elseif kind == 6 then
            if st.freecamEnabled and self == st.camera and st.origFOV then
                return true, st.origFOV
            end
        elseif kind == 7 then
            if st.fullbrightEnabled and self == ctl.lighting then
                local val = st.origLighting and st.origLighting[key]
                if val ~= nil then return true, val end
            end
        elseif kind == 8 then
            if (st.fullbrightEnabled or st.fpsBoosted) and self == ctl.lighting then
                local val = st.origLighting and st.origLighting.GlobalShadows
                if val ~= nil then return true, val end
            end
        elseif kind == 9 then
            if st.noclipEnabled or st.isTeleportingBypass or st.freezeEnabled or st.bodyLockActive then
                local saved = st.spoofOrigPartProps and st.spoofOrigPartProps[self]
                if saved and saved.CanCollide ~= nil then
                    return true, saved.CanCollide
                end
            end
        end
        return false, nil
    end
    ctl.alive = true

    if not ctl.installed then
        local wrapClosure = (type(newcclosure) == "function") and newcclosure or function(fn) return fn end
        local oldIndex
        oldIndex = hookmetamethod(game, "__index", wrapClosure(function(self, key)
            if ctl.alive and ctl.handler and not checkcaller() then
                local hit, res = ctl.handler(self, key)
                if hit then return res end
            end
            return oldIndex(self, key)
        end))
        ctl.installed = true
    end
end)

F.TrackConn = function(conn)
    if conn then
        table.insert(Hub.Connections, conn)
    end
    return conn
end

F.randomString = function(len)
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local str = ""
    for i = 1, (len or 12) do
        local rand = math.random(1, #chars)
        str = str .. chars:sub(rand, rand)
    end
    return str
end

F.formatToggleText = function(label, state)
    return label .. ": " .. (state and "ON" or "OFF")
end

F.getHRP = function(p)
    local c = p and p.Character
    return c and c:FindFirstChild("HumanoidRootPart") or nil
end

local httpReq = (syn and type(syn.request) == "function" and syn.request)
    or (http and type(http.request) == "function" and http.request)
    or (type(http_request) == "function" and http_request)
    or (type(request) == "function" and request)
    or nil

F.httpGet = function(url)
    if httpReq then
        local okReq, res = pcall(httpReq, { Url = url, Method = "GET" })
        if okReq and type(res) == "table" and tonumber(res.StatusCode) == 200 and type(res.Body) == "string" and #res.Body > 0 then
            return res.Body
        end
    end
    local okGet, body = pcall(function() return game:HttpGet(url) end)
    if okGet and type(body) == "string" then
        return body
    end
    return nil
end

F.safeStreamAround = function(pos, timeout)
    if typeof(pos) ~= "Vector3" then return end
    if not Svc.Workspace.StreamingEnabled then return end
    if not player.RequestStreamAroundAsync then return end
    pcall(function()
        player:RequestStreamAroundAsync(pos, timeout or 2)
    end)
end

F.smartTeleport = function(targetCFrame)
    if S.tpEnabled == false then
        if F.Notify then F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON di Tab Teleport!", 2) end
        return false
    end

    local myHrp = F.getHRP(player)
    if not myHrp then return false end

    S.teleportToken = (S.teleportToken or 0) + 1
    local myToken = S.teleportToken
    S.activeTeleportCount = (S.activeTeleportCount or 0) + 1
    S.isTeleportingBypass = true

    if S.activeTween then
        pcall(function() S.activeTween:Cancel() end)
        S.activeTween = nil
    end

    if F.syncCharacterLockState then
        pcall(F.syncCharacterLockState)
    end

    myHrp.Anchored = false
    local dist = (myHrp.Position - targetCFrame.Position).Magnitude
    local tempParts = {}
    local reachedTarget = false

    if not S.safeTpEnabled or dist <= 8 then
        myHrp.AssemblyLinearVelocity = Vector3.zero
        myHrp.AssemblyAngularVelocity = Vector3.zero
        myHrp.CFrame = targetCFrame
        reachedTarget = true
    else
        local jitter = 0.94 + (math.random() * 0.12)
        local effectiveSpd = math.clamp((tonumber(S.tweenSpeed) or 65) * jitter, 20, 500)
        local duration = math.clamp(dist / effectiveSpd, 0.14, 12.0)

        local tweenObj = Svc.TweenService:Create(myHrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
        S.activeTween = tweenObj

        local curChar = player.Character
        if curChar then
            for _, part in ipairs(curChar:GetDescendants()) do
                if part:IsA("BasePart") then
                    F.recordOrigPartProps(part)
                    table.insert(tempParts, part)
                end
            end
        end

        local tempConn = Svc.RunService.Stepped:Connect(function()
            if myToken ~= S.teleportToken then return end
            if myHrp and myHrp.Parent then
                myHrp.AssemblyLinearVelocity = Vector3.zero
                myHrp.AssemblyAngularVelocity = Vector3.zero
                for _, part in ipairs(tempParts) do
                    if part.Parent and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end)

        local finalState = nil
        local doneConn = tweenObj.Completed:Connect(function(playbackState)
            finalState = playbackState
        end)

        tweenObj:Play()
        pcall(function()
            if finalState == nil then
                finalState = tweenObj.Completed:Wait()
            end
        end)

        if doneConn then doneConn:Disconnect() end
        if tempConn then tempConn:Disconnect() end

        if S.activeTween == tweenObj then
            S.activeTween = nil
        end

        reachedTarget = (finalState == Enum.PlaybackState.Completed)
            and (myHrp ~= nil and myHrp.Parent ~= nil)
            and (Hub.Alive == true)
    end

    S.activeTeleportCount = math.max(0, (S.activeTeleportCount or 1) - 1)
    S.isTeleportingBypass = (S.activeTeleportCount > 0)

    if not Hub.Alive or myToken ~= S.teleportToken then
        return false
    end

    if not S.noclipEnabled and not S.isTeleportingBypass and not S.freezeEnabled and not S.bodyLockActive then
        for _, part in ipairs(tempParts) do
            if part and part.Parent then
                local orig = S.spoofOrigPartProps[part]
                if orig and orig.CanCollide then
                    pcall(function() part.CanCollide = true end)
                end
            end
        end
    end

    local curHrp = F.getHRP(player)
    if curHrp then
        curHrp.Anchored = false
        curHrp.AssemblyLinearVelocity = Vector3.zero
        curHrp.AssemblyAngularVelocity = Vector3.zero
        S.flyAnchorPos = curHrp.Position
        if S.freezeEnabled then
            S.freezeCFrame = curHrp.CFrame
            S.freezeWakeTick = os.clock()
        end
        if S.freecamEnabled then
            S.freecamBodyCF = curHrp.CFrame
            S.freezeWakeTick = os.clock()
        end
        if S.airwalkEnabled and S.targetY then
            S.targetY = curHrp.Position.Y
            S.offset = 0
        end
    end

    if F.syncCharacterLockState then
        pcall(F.syncCharacterLockState)
    end

    return reachedTarget
end

local function CleanupHub()
    if not Hub.Alive then return end
    Hub.Alive = false

    S.isAutoSequencing = false
    S.antiAFK = false
    S.speedEnabled = false
    S.flyEnabled = false
    S.flyAnchorPos = nil
    S.infJumpEnabled = false
    S.airwalkEnabled = false
    S.antiVoidEnabled = false
    S.instantEnabled = false
    S.clickTpEnabled = false
    S.espEnabled = false

    if env.__idx_spoof_v4 then
        env.__idx_spoof_v4.alive = false
        env.__idx_spoof_v4.state = nil
        env.__idx_spoof_v4.handler = nil
    end
    if env.__idx_spoof_ctl then
        env.__idx_spoof_ctl.alive = false
        env.__idx_spoof_ctl.state = nil
    end

    if S.activeTween then
        pcall(function() S.activeTween:Cancel() end)
        S.activeTween = nil
    end
    S.activeTeleportCount = 0
    S.isTeleportingBypass = false

    if S.freecamEnabled and F.setFreecamState then
        pcall(F.setFreecamState, false)
    end
    S.freecamEnabled = false
    S.freecamBodyCF = nil

    if S.freezeEnabled and F.setFreezeState then
        pcall(F.setFreezeState, false, true)
    end
    S.freezeEnabled = false
    S.freezeCFrame = nil

    if S.noclipEnabled and F.setNoclipState then
        pcall(F.setNoclipState, false)
    end
    S.noclipEnabled = false

    if F.syncCharacterLockState then
        pcall(F.syncCharacterLockState)
    end

    if F.stopSpectating then
        pcall(F.stopSpectating, true)
    end
    if F.disableAfkGuards then
        pcall(F.disableAfkGuards)
    end

    local wasFullbright = S.fullbrightEnabled
    local wasFpsBoosted = S.fpsBoosted
    S.fullbrightEnabled = false

    if wasFpsBoosted and F.restoreFpsBoost then
        pcall(F.restoreFpsBoost)
    end

    pcall(function()
        if wasFullbright then
            Svc.Lighting.Brightness = S.origLighting.Brightness
            Svc.Lighting.ClockTime = S.origLighting.ClockTime
            Svc.Lighting.FogEnd = S.origLighting.FogEnd
            if S.origLighting.FogStart ~= nil then
                Svc.Lighting.FogStart = S.origLighting.FogStart
            end
            Svc.Lighting.GlobalShadows = S.origLighting.GlobalShadows
            Svc.Lighting.OutdoorAmbient = S.origLighting.OutdoorAmbient
        elseif wasFpsBoosted then
            Svc.Lighting.GlobalShadows = S.origLighting.GlobalShadows
        end
        if S.infZoomEnabled then
            S.infZoomEnabled = false
            player.CameraMaxZoomDistance = S.defaultMaxZoom
        end
    end)

    if F.syncAtmospheres then
        pcall(F.syncAtmospheres)
    end

    for _, conn in ipairs(Hub.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Hub.Connections)

    pcall(function()
        local curChar = player.Character
        if curChar then
            for _, part in ipairs(curChar:GetDescendants()) do
                if part:IsA("BasePart") then
                    local orig = S.spoofOrigPartProps[part]
                    if orig and orig.CanCollide ~= nil then
                        part.CanCollide = orig.CanCollide
                    end
                end
            end
        end
        local curHum = (curChar and curChar:FindFirstChildOfClass("Humanoid")) or S.hum
        if curHum and curHum.Parent then
            curHum.WalkSpeed = S.defaultWalkSpeed or 16
            if curHum.UseJumpPower then
                curHum.JumpPower = S.defaultJumpPower or 50
            else
                curHum.JumpHeight = S.defaultJumpHeight or 7.2
            end
            curHum.AutoRotate = true
            curHum.PlatformStand = false
        end
    end)

    if Hub.UI then
        if Hub.UI.espContainer then
            pcall(function() Hub.UI.espContainer:Destroy() end)
        end
        if Hub.UI.gui then
            pcall(function() Hub.UI.gui:Destroy() end)
        end
    end

    env.DiLHub = nil
    env.DiLHubInstance = nil
    env.DiLHubCleanup = nil
    env.__ui_bridge = nil
    env.__ui_cleanup = nil
end

Hub.Cleanup = CleanupHub
env.__ui_cleanup = CleanupHub

F.TrackConn(player.CharacterAdded:Connect(function(newChar)
    S.char = newChar
    S.hum = newChar:WaitForChild("Humanoid", 10)
    S.hrp = newChar:WaitForChild("HumanoidRootPart", 10)
    if S.hum then
        local isLocked = S.freecamEnabled or S.freezeEnabled or S.bodyLockActive
        if S.hum.WalkSpeed > 0 and (not S.speedEnabled or S.cframeSpeedBypass) and not isLocked then
            S.defaultWalkSpeed = S.hum.WalkSpeed
        end
        if S.hum.JumpPower > 0 and not isLocked then
            S.defaultJumpPower = S.hum.JumpPower
        end
        if S.hum.JumpHeight > 0 and not isLocked then
            S.defaultJumpHeight = S.hum.JumpHeight
        end
        if S.speedEnabled and not S.cframeSpeedBypass and not isLocked then
            S.hum.WalkSpeed = S.realWalkSpeed
        end
    end
end))

F.TrackConn(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if Svc.Workspace.CurrentCamera then
        S.camera = Svc.Workspace.CurrentCamera
        if not S.freecamEnabled then
            S.origFOV = Svc.Workspace.CurrentCamera.FieldOfView
        end
    end
end))

return true
