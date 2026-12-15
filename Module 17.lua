local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.adminGuardMode = S.adminGuardMode or "Notify"
if S.antiAFK == nil then S.antiAFK = true end

local function isOtherServerPlayer(p)
    if not p or not S.player then return false end
    local ok, res = pcall(function()
        return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and res == true
end

local afkState = {
    getConns = getconnections or get_signal_cons,
    fireSig = (type(firesignal) == "function" and firesignal) or nil,
    mouseMove = (type(mousemoverel) == "function" and mousemoverel) or nil,
    disabledIdle = {},
    disabledFocus = {},
    ownIdleConn = nil,
    vu = nil,
    vim = nil,
    simulating = false,
    lastRealTick = os.clock(),
    lastPulseTick = 0,
    anchorPos = nil,
    lastMoveInput = nil
}

F.isAfkSimulating = function()
    return afkState.simulating == true
end

local AFK_HAZARD_WORDS = {
    "kill", "lava", "laser", "trap", "damage", "dmg", "hurt", "dead", "death",
    "spike", "poison", "acid", "void"
}

local function isAfkHazardPart(inst)
    local curr = inst
    while curr and curr ~= Svc.Workspace do
        local n = curr.Name:lower()
        for _, kw in ipairs(AFK_HAZARD_WORDS) do
            if n:find(kw, 1, true) then
                return true
            end
        end
        curr = curr.Parent
    end
    return false
end

local function isSafeStepPath(originPos, flatDir, dist, charModel)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = charModel and { charModel } or {}

    if flatDir.Magnitude > 0.05 and dist > 0.1 then
        local wallHit = Svc.Workspace:Raycast(originPos + Vector3.new(0, 0.5, 0), flatDir.Unit * (dist + 0.7), params)
        if wallHit and wallHit.Instance and (wallHit.Instance.CanCollide or isAfkHazardPart(wallHit.Instance)) then
            return false
        end
    end

    local probes = (dist > 1.2) and { dist * 0.5, dist } or { dist }
    for _, d in ipairs(probes) do
        local probe = originPos + (flatDir.Magnitude > 0.05 and (flatDir.Unit * d) or Vector3.zero) + Vector3.new(0, 1.2, 0)
        local floorHit = Svc.Workspace:Raycast(probe, Vector3.new(0, -5.0, 0), params)
        if not floorHit or not floorHit.Instance or not floorHit.Instance.CanCollide or isAfkHazardPart(floorHit.Instance) then
            return false
        end
    end
    return true
end

local function fireVirtualUserReset()
    local okVU, vu = pcall(function()
        if not afkState.vu then
            local raw = game:GetService("VirtualUser")
            afkState.vu = (cloneref and cloneref(raw)) or raw
        end
        return afkState.vu
    end)
    if okVU and vu then
        pcall(function()
            local cam = Svc.Workspace.CurrentCamera or S.camera
            local cf = (cam and cam.CFrame) or CFrame.new()
            vu:CaptureController()
            pcall(function() vu:ClickButton2(Vector2.zero, cf) end)
            vu:Button2Down(Vector2.zero, cf)
            task.delay(0.05, function()
                if Hub.Alive then
                    pcall(function() vu:Button2Up(Vector2.zero, cf) end)
                end
            end)
        end)
    end
end

local function fireBenignInputEvent()
    local okVIM, vim = pcall(function()
        if not afkState.vim then
            local raw = game:GetService("VirtualInputManager")
            afkState.vim = (cloneref and cloneref(raw)) or raw
        end
        return afkState.vim
    end)
    if okVIM and vim and type(vim.SendKeyEvent) == "function" then
        pcall(function()
            local okKey, benignKey = pcall(function() return Enum.KeyCode.F13 end)
            local key = (okKey and benignKey) or Enum.KeyCode.ScrollLock
            vim:SendKeyEvent(true, key, false, game)
            task.delay(0.04, function()
                if Hub.Alive then
                    pcall(function() vim:SendKeyEvent(false, key, false, game) end)
                end
            end)
        end)
    end
end

local performAfkPulse
local syncAfkSignalGuards

local function onLocalPlayerIdled()
    if Hub.Alive == false or not S.antiAFK then return end
    if syncAfkSignalGuards then
        syncAfkSignalGuards(true)
    end
    fireVirtualUserReset()
    if performAfkPulse then
        performAfkPulse(true)
    end
end

syncAfkSignalGuards = function(enable)
    if afkState.ownIdleConn then
        pcall(function() afkState.ownIdleConn:Disconnect() end)
        afkState.ownIdleConn = nil
    end

    if type(afkState.getConns) == "function" then
        if enable then
            local okI, listI = pcall(afkState.getConns, S.player.Idled)
            if okI and type(listI) == "table" then
                for _, conn in ipairs(listI) do
                    if conn and conn.Disable and not afkState.disabledIdle[conn] then
                        pcall(function() conn:Disable() end)
                        afkState.disabledIdle[conn] = true
                    end
                end
            end

            local okF, listF = pcall(afkState.getConns, Svc.UIS.WindowFocusReleased)
            if okF and type(listF) == "table" then
                for _, conn in ipairs(listF) do
                    if conn and conn.Disable and not afkState.disabledFocus[conn] then
                        pcall(function() conn:Disable() end)
                        afkState.disabledFocus[conn] = true
                    end
                end
            end
        else
            for conn in pairs(afkState.disabledIdle) do
                pcall(function()
                    if conn.Enable then conn:Enable() end
                end)
            end
            table.clear(afkState.disabledIdle)

            for conn in pairs(afkState.disabledFocus) do
                pcall(function()
                    if conn.Enable then conn:Enable() end
                end)
            end
            table.clear(afkState.disabledFocus)
        end
    end

    if enable and Hub.Alive ~= false then
        if afkState.fireSig then
            pcall(afkState.fireSig, Svc.UIS.WindowFocused)
        end
        afkState.ownIdleConn = S.player.Idled:Connect(onLocalPlayerIdled)
    end
end

F.disableAfkGuards = function()
    syncAfkSignalGuards(false)
end

performAfkPulse = function(forceImmediate)
    if Hub.Alive == false or not S.antiAFK then return end
    if Svc.UIS:GetFocusedTextBox() then return end

    local now = os.clock()
    if not forceImmediate and (now - afkState.lastPulseTick) < 8 then return end
    afkState.lastPulseTick = now

    afkState.simulating = true
    task.delay(0.3, function()
        afkState.simulating = false
    end)

    fireVirtualUserReset()
    fireBenignInputEvent()

    if afkState.mouseMove and Svc.UIS.MouseEnabled then
        pcall(afkState.mouseMove, 1, 0)
        task.delay(0.04, function()
            if Hub.Alive then pcall(afkState.mouseMove, -1, 0) end
        end)
    end

    if afkState.fireSig then
        pcall(afkState.fireSig, Svc.UIS.WindowFocused)
        local simInputType = Svc.UIS.TouchEnabled and Enum.UserInputType.Touch or Enum.UserInputType.MouseMovement
        pcall(afkState.fireSig, Svc.UIS.LastInputTypeChanged, simInputType)
        if afkState.lastMoveInput and typeof(afkState.lastMoveInput) == "Instance" then
            pcall(afkState.fireSig, Svc.UIS.InputChanged, afkState.lastMoveInput, false)
        end
    end

    local cam = Svc.Workspace.CurrentCamera or S.camera
    if cam and not S.freecamEnabled and cam.CameraType == Enum.CameraType.Custom then
        local baseCF = cam.CFrame
        cam.CFrame = baseCF * CFrame.Angles(0, 0.0004, 0)
        task.delay(0.04, function()
            if Hub.Alive and cam and cam.Parent and not S.freecamEnabled and cam.CameraType == Enum.CameraType.Custom then
                cam.CFrame = cam.CFrame * CFrame.Angles(0, -0.0004, 0)
            end
        end)
    end

    if not S.freezeEnabled and not S.freecamEnabled and not S.flyEnabled and not S.isTeleportingBypass and not S.isAutoSequencing then
        local myChar = S.player.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local myHrp = F.getHRP(S.player)
        if myHum and myHrp and myHum.Health > 0 and myHum.MoveDirection.Magnitude == 0 then
            if myHum.Sit then
                if not (myHum.SeatPart and myHum.SeatPart.ClassName == "VehicleSeat") then
                    pcall(function() myHum:Move(Vector3.new(1, 0, 0), false) end)
                    task.delay(0.1, function()
                        if Hub.Alive and myHum and myHum.Parent then
                            pcall(function() myHum:Move(Vector3.zero, false) end)
                        end
                    end)
                end
            elseif myHum.FloorMaterial ~= Enum.Material.Air then
                local flatPos = Vector3.new(myHrp.Position.X, 0, myHrp.Position.Z)
                if not afkState.anchorPos or (flatPos - afkState.anchorPos).Magnitude > 7 then
                    afkState.anchorPos = flatPos
                end

                local toAnchor = afkState.anchorPos - flatPos
                local chosenDir = nil
                local moveHold = 0.18

                if toAnchor.Magnitude >= 0.8 then
                    if isSafeStepPath(myHrp.Position, toAnchor.Unit, math.min(toAnchor.Magnitude, 2.8), myChar) then
                        chosenDir = toAnchor.Unit
                    end
                else
                    local rVec = Vector3.new(myHrp.CFrame.RightVector.X, 0, myHrp.CFrame.RightVector.Z)
                    local fVec = Vector3.new(myHrp.CFrame.LookVector.X, 0, myHrp.CFrame.LookVector.Z)
                    local rightUnit = (rVec.Magnitude > 0.05) and rVec.Unit or Vector3.new(1, 0, 0)
                    local lookUnit = (fVec.Magnitude > 0.05) and fVec.Unit or Vector3.new(0, 0, 1)
                    local dirs = { rightUnit, -rightUnit, lookUnit, -lookUnit }
                    for _, cand in ipairs(dirs) do
                        if isSafeStepPath(myHrp.Position, cand, 2.8, myChar) then
                            chosenDir = cand
                            break
                        end
                    end
                    if not chosenDir then
                        moveHold = 0.08
                        for _, cand in ipairs(dirs) do
                            if isSafeStepPath(myHrp.Position, cand, 1.1, myChar) then
                                chosenDir = cand
                                break
                            end
                        end
                    end
                end

                if chosenDir then
                    pcall(function() myHum:Move(chosenDir, false) end)
                    task.delay(moveHold, function()
                        if Hub.Alive and myHum and myHum.Parent and not S.freezeEnabled and not S.freecamEnabled then
                            pcall(function() myHum:Move(Vector3.zero, false) end)
                        end
                    end)
                elseif isSafeStepPath(myHrp.Position, Vector3.zero, 0, myChar) then
                    pcall(function() myHum:ChangeState(Enum.HumanoidStateType.Jumping) end)
                end
            end
        end
    end
end

track(Svc.UIS.InputBegan:Connect(function(_, gpe)
    if not gpe and not afkState.simulating then
        afkState.lastRealTick = os.clock()
        afkState.anchorPos = nil
    end
end))

track(Svc.UIS.InputChanged:Connect(function(input)
    if afkState.simulating then return end
    if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Gamepad1 then
        afkState.lastRealTick = os.clock()
        afkState.anchorPos = nil
        afkState.lastMoveInput = input
    end
end))

track(S.player.CharacterAdded:Connect(function()
    afkState.anchorPos = nil
    task.delay(1.2, function()
        if Hub.Alive ~= false and S.antiAFK then
            syncAfkSignalGuards(true)
        end
    end)
end))

if S.antiAFK then
    syncAfkSignalGuards(true)
end

task.spawn(function()
    local nextPulseInterval = math.random(45, 68) + math.random()
    local guardSyncCounter = 0
    while Hub.Alive ~= false do
        task.wait(1)
        if Hub.Alive == false then break end

        if S.antiAFK then
            guardSyncCounter = guardSyncCounter + 1
            if guardSyncCounter >= 15 then
                guardSyncCounter = 0
                syncAfkSignalGuards(true)
            end

            local idleElapsed = os.clock() - afkState.lastRealTick
            if idleElapsed >= nextPulseInterval and (os.clock() - afkState.lastPulseTick) >= nextPulseInterval then
                performAfkPulse(false)
                nextPulseInterval = math.random(45, 68) + math.random()
            end
        end
    end
end)

F.setAntiAfkState = function(state, silent)
    S.antiAFK = (state == true)
    afkState.anchorPos = nil
    if UI.afkBtn and UI.afkBtn.Parent and F.formatToggleText then
        UI.afkBtn.Text = F.formatToggleText("Anti-AFK", S.antiAFK)
    end
    syncAfkSignalGuards(S.antiAFK)
    if S.antiAFK then
        fireVirtualUserReset()
    end
    if not silent and F.Notify then
        F.Notify("Anti-AFK", S.antiAFK and "Proteksi Anti-AFK Semua Game aktif (ON)" or "Anti-AFK dinonaktifkan (OFF)", 2.2)
    end
end

local isHopping = false

local function performServerHop(preferLowPop)
    if isHopping or Hub.Alive == false then return end
    isHopping = true
    S.isAutoSequencing = false
    if S.activeTween then
        pcall(function() S.activeTween:Cancel() end)
        S.activeTween = nil
    end

    if F.Notify then
        F.Notify("Server Hop", preferLowPop and "Mencari server paling sepi (1-3 pemain)..." or "Mencari server publik lain...", 2.5)
    end

    task.spawn(function()
        local sortParam = preferLowPop and "Asc" or "Desc"
        local targetJobId = nil
        local ok, res = pcall(function()
            local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100", game.PlaceId, sortParam)
            local raw = F.httpGet and F.httpGet(url) or game:HttpGet(url)
            if type(raw) == "string" and #raw > 0 then
                return Svc.HttpService:JSONDecode(raw)
            end
            return nil
        end)

        if ok and type(res) == "table" and type(res.data) == "table" then
            local validServers = {}
            for _, srv in ipairs(res.data) do
                local playing = tonumber(srv.playing)
                local maxP = tonumber(srv.maxPlayers)
                if type(srv) == "table" and srv.id ~= game.JobId and playing and maxP and playing >= 1 and playing < maxP then
                    table.insert(validServers, { id = srv.id, playing = playing, maxP = maxP })
                end
            end

            if #validServers > 0 then
                if preferLowPop then
                    table.sort(validServers, function(a, b) return a.playing < b.playing end)
                    local topPool = math.min(#validServers, 3)
                    targetJobId = validServers[math.random(1, topPool)].id
                else
                    local midPool = {}
                    for _, s in ipairs(validServers) do
                        if s.playing <= math.max(1, s.maxP - 2) then
                            table.insert(midPool, s.id)
                        end
                    end
                    if #midPool > 0 then
                        targetJobId = midPool[math.random(1, #midPool)]
                    else
                        targetJobId = validServers[math.random(1, #validServers)].id
                    end
                end
            end
        end

        pcall(function()
            if targetJobId then
                Svc.TeleportService:TeleportToPlaceInstance(game.PlaceId, targetJobId, S.player)
            else
                Svc.TeleportService:Teleport(game.PlaceId, S.player)
            end
        end)
        task.wait(3.5)
        isHopping = false
    end)
end
F.serverHop = performServerHop

local detectedStaffRoles = {}
local staffScanQueue = {}
local staffWorkerBusy = false

local BENIGN_ROLE_WORDS = {
    member = true, fan = true, guest = true, visitor = true, player = true,
    climber = true, pendaki = true, supporter = true, vip = true, premium = true,
    booster = true, customer = true, citizen = true, user = true, none = true,
    ["false"] = true, regular = true, newbie = true, beginner = true
}

local STAFF_EXACT_TOKENS = {
    "owner", "creator", "founder", "holder", "developer", "dev", "scripter",
    "builder", "admin", "administrator", "moderator", "mod", "staff", "manager",
    "security", "head", "lead"
}

local STAFF_BOOL_ATTR_KEYS = {
    isadmin = true, admin = true, isstaff = true, staff = true,
    ismod = true, moderator = true, isdev = true, developer = true, isowner = true
}

local STAFF_TEXT_KEYS = {
    rank = true, role = true, staff = true, admin = true, moderator = true, title = true
}

local function matchesStaffKeyword(rawRole)
    if type(rawRole) ~= "string" then return false end
    local clean = rawRole:lower():gsub("^%s*(.-)%s*$", "%1")
    if clean == "" or #clean > 45 or BENIGN_ROLE_WORDS[clean] then
        return false
    end
    if clean:find("co%-owner") then return true end
    for _, tok in ipairs(STAFF_EXACT_TOKENS) do
        if clean:find("%f[%a]" .. tok .. "%f[%A]") then
            return true
        end
    end
    return false
end

local function evaluatePlayerStaffRole(p)
    if not isOtherServerPlayer(p) then return nil end
    if S.friendCache and S.friendCache[p.UserId] == true then return nil end

    if game.CreatorType == Enum.CreatorType.User and p.UserId == game.CreatorId then
        return "Game Owner"
    end

    if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
        local okR, rank = pcall(function() return p:GetRankInGroup(game.CreatorId) end)
        if okR and type(rank) == "number" and rank > 0 then
            if rank >= 250 then
                return "Group Owner/Lead (Rank " .. rank .. ")"
            end
            local okRole, roleName = pcall(function() return p:GetRoleInGroup(game.CreatorId) end)
            local cleanRole = (okRole and type(roleName) == "string") and roleName:lower():gsub("^%s*(.-)%s*$", "%1") or ""
            if not BENIGN_ROLE_WORDS[cleanRole] then
                if matchesStaffKeyword(roleName) then
                    return roleName .. " (Rank " .. rank .. ")"
                elseif rank >= 215 then
                    return (roleName ~= "" and roleName or "High Rank") .. " (" .. rank .. ")"
                end
            end
        end
    end

    local foundAttrRole = nil
    pcall(function()
        local attrs = p:GetAttributes()
        if type(attrs) == "table" then
            for k, v in pairs(attrs) do
                local normKey = tostring(k):lower():gsub("[_%s%-]", "")
                if v == true and STAFF_BOOL_ATTR_KEYS[normKey] then
                    foundAttrRole = "Staff Attr (" .. tostring(k) .. ")"
                    return
                elseif type(v) == "string" and STAFF_TEXT_KEYS[normKey] and matchesStaffKeyword(v) then
                    foundAttrRole = v
                    return
                end
            end
        end
    end)
    if foundAttrRole then return foundAttrRole end

    local foundValRole = nil
    pcall(function()
        local containers = { p, p:FindFirstChild("leaderstats") }
        for _, cont in ipairs(containers) do
            if cont then
                for _, ch in ipairs(cont:GetChildren()) do
                    local normName = ch.Name:lower():gsub("[_%s%-]", "")
                    if ch.ClassName == "BoolValue" and ch.Value == true and STAFF_BOOL_ATTR_KEYS[normName] then
                        foundValRole = "Staff Flag (" .. ch.Name .. ")"
                        return
                    elseif ch.ClassName == "StringValue" and STAFF_TEXT_KEYS[normName] and matchesStaffKeyword(ch.Value) then
                        foundValRole = ch.Value
                        return
                    end
                end
            end
        end
    end)
    if foundValRole then return foundValRole end

    return nil
end

local function handleDetectedStaff(p, roleLabel)
    if not isOtherServerPlayer(p) or S.adminGuardMode == "OFF" then return end
    if S.adminGuardMode == "Auto-Hop" then
        if F.Notify then
            F.Notify("🛡️ Admin Auto-Hop!", p.DisplayName .. " [" .. roleLabel .. "] terdeteksi! Pindah server...", 5)
        end
        performServerHop(true)
    elseif S.adminGuardMode == "Notify" and F.Notify then
        F.Notify("⚠️ STAFF DI SERVER!", p.DisplayName .. " (@" .. p.Name .. ") | " .. roleLabel, 6)
    end
end

local function runStaffQueue()
    if staffWorkerBusy then return end
    staffWorkerBusy = true
    task.spawn(function()
        while #staffScanQueue > 0 and Hub.Alive ~= false do
            local p = table.remove(staffScanQueue, 1)
            if isOtherServerPlayer(p) and detectedStaffRoles[p.UserId] == nil then
                local role = evaluatePlayerStaffRole(p)
                detectedStaffRoles[p.UserId] = role or false
                if role and Hub.Alive ~= false then
                    handleDetectedStaff(p, role)
                end
                task.wait(0.08)
            end
        end
        staffWorkerBusy = false
    end)
end

local function enqueueStaffCheck(p)
    if not isOtherServerPlayer(p) or detectedStaffRoles[p.UserId] ~= nil then return end
    table.insert(staffScanQueue, p)
    runStaffQueue()
end

for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherServerPlayer(p) then
        enqueueStaffCheck(p)
    end
end

track(Svc.Players.PlayerAdded:Connect(function(p)
    task.wait(0.6)
    if Hub.Alive ~= false then
        enqueueStaffCheck(p)
    end
end))

track(Svc.Players.PlayerRemoving:Connect(function(p)
    detectedStaffRoles[p.UserId] = nil
end))

F.cycleAdminGuardMode = function()
    if S.adminGuardMode == "Notify" then
        S.adminGuardMode = "Auto-Hop"
    elseif S.adminGuardMode == "Auto-Hop" then
        S.adminGuardMode = "OFF"
    else
        S.adminGuardMode = "Notify"
    end

    if UI.adminGuardBtn and UI.adminGuardBtn.Parent then
        UI.adminGuardBtn.Text = "🛡️ Admin Guard: " .. S.adminGuardMode
    end

    if S.adminGuardMode ~= "OFF" then
        for _, p in ipairs(Svc.Players:GetPlayers()) do
            local cachedRole = detectedStaffRoles[p.UserId]
            if type(cachedRole) == "string" then
                handleDetectedStaff(p, cachedRole)
            elseif cachedRole == nil and isOtherServerPlayer(p) then
                enqueueStaffCheck(p)
            end
        end
    end
end

track({
    Disconnect = function()
        syncAfkSignalGuards(false)
        table.clear(staffScanQueue)
    end
})

return true
