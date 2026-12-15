local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, F = Hub.Services, Hub.State, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.chatTargetUsers = S.chatTargetUsers or {}
S.allChatHistory = S.allChatHistory or {}

local MAX_HISTORY_ENTRIES = 1500

local FILTER_PALETTE = {
    "#4DFF88",
    "#38BDF8",
    "#FBBF24",
    "#C084FC",
    "#FB7185",
    "#2DD4BF",
    "#A3E635",
    "#F472B6"
}

local filterColorMap = {}
local knownPlayers = {}
local seenMessageIds = {}
local seenMessageOrder = {}
local recentSpeakerHashes = {}

local function isValidServerPlayer(p)
    if not p then return false end
    local ok, res = pcall(function()
        return p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and res == true
end

local function cachePlayerIdentity(p)
    if not p then return end
    local uid = tonumber(p.UserId)
    if not uid then return end
    knownPlayers[uid] = {
        display = tostring(p.DisplayName or p.Name or ("User_" .. uid)),
        name = tostring(p.Name or ("User_" .. uid)),
        inServer = isValidServerPlayer(p)
    }
end

for _, p in ipairs(Svc.Players:GetPlayers()) do
    cachePlayerIdentity(p)
end

local function findServerPlayerByUid(uid)
    local numUid = tonumber(uid)
    if not numUid then return nil end
    local okGet, found = pcall(function()
        return Svc.Players:GetPlayerByUserId(numUid)
    end)
    if okGet and isValidServerPlayer(found) then
        cachePlayerIdentity(found)
        return found
    end
    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if tonumber(p.UserId) == numUid and isValidServerPlayer(p) then
            cachePlayerIdentity(p)
            return p
        end
    end
    return nil
end

local function stripServerRichTags(raw)
    local s = tostring(raw or "")
    s = s:gsub("</?font[^>]*>", "")
    s = s:gsub("</?stroke[^>]*>", "")
    s = s:gsub("</?[bius]>", "")
    s = s:gsub("</?uppercase>", "")
    s = s:gsub("</?smallcaps>", "")
    return s
end
F.stripServerRichTags = stripServerRichTags

local function escapeRichText(str)
    local s = tostring(str or "")
    s = s:gsub("&", "&amp;")
    s = s:gsub("<", "&lt;")
    s = s:gsub(">", "&gt;")
    s = s:gsub('"', "&quot;")
    s = s:gsub("'", "&apos;")
    return s
end
F.escapeChatRichText = escapeRichText

local function getNormalizedFilterUids()
    local uids = {}
    local seen = {}
    if type(S.chatTargetUsers) ~= "table" then
        S.chatTargetUsers = {}
        return uids
    end
    for rawKey, val in pairs(S.chatTargetUsers) do
        if val == true then
            local numUid = tonumber(rawKey)
            if numUid and not seen[numUid] then
                seen[numUid] = true
                if rawKey ~= numUid then
                    S.chatTargetUsers[rawKey] = nil
                    S.chatTargetUsers[numUid] = true
                end
                table.insert(uids, numUid)
            end
        end
    end
    table.sort(uids)
    return uids
end
F.getNormalizedFilterUids = getNormalizedFilterUids

local function isUidFiltered(uid)
    local numUid = tonumber(uid)
    if not numUid or type(S.chatTargetUsers) ~= "table" then return false end
    return (S.chatTargetUsers[numUid] == true) or (S.chatTargetUsers[tostring(numUid)] == true)
end
F.isUidFiltered = isUidFiltered

local function syncFilterColorSlots()
    local activeUids = getNormalizedFilterUids()
    local activeSet = {}
    local usedColors = {}

    for _, uid in ipairs(activeUids) do
        activeSet[uid] = true
        local existingHex = filterColorMap[uid]
        if existingHex then
            usedColors[existingHex] = true
        end
    end

    for uid in pairs(filterColorMap) do
        if not activeSet[uid] then
            filterColorMap[uid] = nil
        end
    end

    for idx, uid in ipairs(activeUids) do
        if not filterColorMap[uid] then
            local assigned = nil
            for _, hex in ipairs(FILTER_PALETTE) do
                if not usedColors[hex] then
                    assigned = hex
                    usedColors[hex] = true
                    break
                end
            end
            if not assigned then
                assigned = FILTER_PALETTE[((idx - 1) % #FILTER_PALETTE) + 1]
            end
            filterColorMap[uid] = assigned
        end
    end

    return activeUids, filterColorMap
end
F.syncFilterColorSlots = syncFilterColorSlots

F.getFilterColorForUid = function(uid)
    local numUid = tonumber(uid)
    return numUid and filterColorMap[numUid] or nil
end

F.getKnownPlayerInfo = function(uid)
    local numUid = tonumber(uid)
    return numUid and knownPlayers[numUid] or nil
end

F.resolveChatDisplayTag = function(uid)
    local numUid = tonumber(uid)
    local livePlr = numUid and findServerPlayerByUid(numUid) or nil
    local info = numUid and knownPlayers[numUid] or nil
    local disp = (livePlr and livePlr.DisplayName) or (info and info.display) or ("ID:" .. tostring(uid))
    local suffix = ""
    if S.player and tonumber(S.player.UserId) == numUid then
        suffix = " (Me)"
    elseif not livePlr then
        suffix = " (Left)"
    end
    return escapeRichText(disp .. suffix)
end

F.clearAllChatFilters = function()
    if type(S.chatTargetUsers) == "table" then
        table.clear(S.chatTargetUsers)
    else
        S.chatTargetUsers = {}
    end
    table.clear(filterColorMap)
end

local function pushHistoryWithSmartEviction(entry)
    if #S.allChatHistory >= MAX_HISTORY_ENTRIES then
        local removeIdx = nil
        for i = 1, #S.allChatHistory do
            local item = S.allChatHistory[i]
            if not item or not isUidFiltered(item.userId) then
                removeIdx = i
                break
            end
        end
        table.remove(S.allChatHistory, removeIdx or 1)
    end
    table.insert(S.allChatHistory, entry)
end

local function isDuplicateMessage(uid, cleanMsg, msgId)
    local now = os.clock()

    if type(msgId) == "string" and msgId ~= "" then
        if seenMessageIds[msgId] then
            return true
        end
        seenMessageIds[msgId] = true
        table.insert(seenMessageOrder, msgId)
        if #seenMessageOrder > 400 then
            local oldId = table.remove(seenMessageOrder, 1)
            if oldId then
                seenMessageIds[oldId] = nil
            end
        end
    end

    local norm = cleanMsg:lower():gsub("%s+", " ")
    local prev = recentSpeakerHashes[uid]
    if prev and prev.norm == norm and (now - prev.tick) <= 1.15 then
        return true
    end
    recentSpeakerHashes[uid] = { norm = norm, tick = now }
    return false
end

local function recordIncomingChat(uid, rawText, msgId, fallbackName, fallbackDisplay)
    if Hub.Alive == false then return end
    local numUid = tonumber(uid)
    if not numUid then return end

    local stripped = stripServerRichTags(rawText)
    local cleanText = stripped:gsub("^%s*(.-)%s*$", "%1")
    if cleanText == "" then return end

    if isDuplicateMessage(numUid, cleanText, msgId) then
        return
    end

    local plr = findServerPlayerByUid(numUid)
    local cached = knownPlayers[numUid]
    local userName = (plr and plr.Name) or (cached and cached.name) or tostring(fallbackName or ("User_" .. numUid))
    local dispName = (plr and plr.DisplayName) or (cached and cached.display) or tostring(fallbackDisplay or userName)

    knownPlayers[numUid] = {
        display = dispName,
        name = userName,
        inServer = (plr ~= nil)
    }

    local entry = {
        userId = numUid,
        userName = userName,
        displayName = dispName,
        text = cleanText,
        timeStr = os.date("%H:%M:%S"),
        tick = os.clock()
    }

    pushHistoryWithSmartEviction(entry)

    local activeUids = syncFilterColorSlots()
    local filterOn = (#activeUids > 0)
    if filterOn and not isUidFiltered(numUid) then
        return
    end

    if F.appendChatRowFromBackend then
        pcall(F.appendChatRowFromBackend, entry, filterOn)
    end
end

local chattedConns = {}
local hookedChannels = setmetatable({}, { __mode = "k" })

local function handleTextChatMessageObj(msgObj)
    if not msgObj then return end
    local okSt, st = pcall(function() return msgObj.Status end)
    if okSt and st ~= nil and st ~= Enum.TextChatMessageStatus.Success and st ~= Enum.TextChatMessageStatus.Unknown then
        return
    end
    local src = msgObj.TextSource
    local uid = src and tonumber(src.UserId)
    if not uid then return end
    local msgId = nil
    pcall(function() msgId = tostring(msgObj.MessageId or "") end)
    recordIncomingChat(uid, msgObj.Text, msgId, src.Name, nil)
end

local function bindTextChannel(ch)
    if not ch or not ch:IsA("TextChannel") or hookedChannels[ch] then return end
    hookedChannels[ch] = true
    pcall(function()
        if ch.MessageReceived then
            track(ch.MessageReceived:Connect(handleTextChatMessageObj))
        end
    end)
end

local function bindPlayerChatted(p)
    if not p then return end
    cachePlayerIdentity(p)
    local uid = tonumber(p.UserId)
    if not uid or chattedConns[uid] then return end
    chattedConns[uid] = track(p.Chatted:Connect(function(msg)
        recordIncomingChat(uid, msg, nil, p.Name, p.DisplayName)
    end))
end

for _, p in ipairs(Svc.Players:GetPlayers()) do
    bindPlayerChatted(p)
end

track(Svc.Players.PlayerAdded:Connect(function(p)
    bindPlayerChatted(p)
    if isUidFiltered(p.UserId) and F.updateChatHeaderStatus then
        task.defer(F.updateChatHeaderStatus)
    end
end))

track(Svc.Players.PlayerRemoving:Connect(function(p)
    local uid = p and tonumber(p.UserId)
    if not uid then return end
    if chattedConns[uid] then
        pcall(function() chattedConns[uid]:Disconnect() end)
        chattedConns[uid] = nil
    end
    if knownPlayers[uid] then
        knownPlayers[uid].inServer = false
    end
    recentSpeakerHashes[uid] = nil
    if isUidFiltered(uid) and F.updateChatHeaderStatus then
        task.defer(F.updateChatHeaderStatus)
    end
end))

pcall(function()
    if Svc.TextChatService then
        if Svc.TextChatService.MessageReceived then
            track(Svc.TextChatService.MessageReceived:Connect(handleTextChatMessageObj))
        end
        for _, desc in ipairs(Svc.TextChatService:GetDescendants()) do
            if desc:IsA("TextChannel") then
                bindTextChannel(desc)
            end
        end
        track(Svc.TextChatService.DescendantAdded:Connect(function(desc)
            if desc:IsA("TextChannel") then
                bindTextChannel(desc)
            end
        end))
    end
end)

task.spawn(function()
    pcall(function()
        local rep = game:GetService("ReplicatedStorage")
        local chatEvs = rep:FindFirstChild("DefaultChatSystemChatEvents")
        local doneEv = chatEvs and chatEvs:FindFirstChild("OnMessageDoneFiltering")
        if doneEv and doneEv:IsA("RemoteEvent") then
            track(doneEv.OnClientEvent:Connect(function(data)
                if type(data) ~= "table" then return end
                local uid = tonumber(data.SpeakerUserId)
                local msg = data.Message
                if not uid and type(data.FromSpeaker) == "string" then
                    for _, p in ipairs(Svc.Players:GetPlayers()) do
                        if p.Name:lower() == data.FromSpeaker:lower() then
                            uid = tonumber(p.UserId)
                            break
                        end
                    end
                end
                if uid and type(msg) == "string" then
                    recordIncomingChat(uid, msg, nil, data.FromSpeaker, data.OriginalChannel)
                end
            end))
        end
    end)
end)

track({
    Disconnect = function()
        for uid, conn in pairs(chattedConns) do
            pcall(function() conn:Disconnect() end)
            chattedConns[uid] = nil
        end
    end
})

return true
