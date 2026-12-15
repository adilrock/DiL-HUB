local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, F = Hub.Services, Hub.State, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.cpPositions = S.cpPositions or {}
S.cpPaths = S.cpPaths or {}
S.cpScores = S.cpScores or {}
S.cpLabels = S.cpLabels or {}
S.cpTouchParts = S.cpTouchParts or setmetatable({}, { __mode = "v" })

local HAZARD_KEYWORDS = {
    "kill", "lava", "laser", "trap", "damage", "dmg", "hurt", "dead", "death",
    "spike", "poison", "acid", "ban", "kick", "detect", "honeypot", "anti",
    "cheat", "exploit", "hack", "void"
}

local function isHazardOrTrapPart(obj)
    local curr = obj
    while curr and curr ~= Svc.Workspace do
        local n = curr.Name:lower()
        for _, kw in ipairs(HAZARD_KEYWORDS) do
            if n:find(kw, 1, true) then
                return true
            end
        end
        curr = curr.Parent
    end
    return false
end

local function isMultiCPContainer(obj)
    if not obj or obj:IsA("BasePart") then return false end
    local n = obj.Name:lower()
    if n == "checkpoints" or n == "stages" or n == "cps" or n == "spawns" or n == "pos" then
        return true
    end
    local numbered = 0
    for _, child in ipairs(obj:GetChildren()) do
        if child.Name:match("%d+") then
            numbered = numbered + 1
            if numbered >= 2 then return true end
        end
    end
    return false
end

local function isSignboardOrGuiPart(obj)
    local curr = obj
    while curr and curr ~= Svc.Workspace do
        local n = curr.Name:lower()
        if n:find("board") or n:find("sign") or n:find("papan") or n:find("plang")
            or n:find("leaderboard") or n:find("list") or n:find("display") or n:find("menu")
            or n:find("petunjuk") or n:find("arah") or n:find("kode") or n:find("clue") then
            return true
        end
        curr = curr.Parent
    end
    return false
end
F.isSignboardOrGuiPart = isSignboardOrGuiPart

local function isInsidePlayerCharacter(obj)
    local curr = obj
    while curr and curr ~= Svc.Workspace do
        if curr:IsA("Model") and curr:FindFirstChildOfClass("Humanoid") then return true end
        if Svc.Players:GetPlayerFromCharacter(curr) then return true end
        curr = curr.Parent
    end
    return false
end
F.isInsidePlayerCharacter = isInsidePlayerCharacter

local function isInsideCheckpointContainer(obj)
    local parent = obj and obj.Parent
    while parent and parent ~= Svc.Workspace do
        local pn = parent.Name:lower()
        if pn == "checkpoints" or pn == "checkpoint" or pn == "stages" or pn == "stage"
            or pn == "cps" or pn == "cp" or pn == "pos" or pn == "puncak" or pn == "summit"
            or pn == "spawns" or pn == "spawnlocations" or pn:find("checkpoint") or pn:find("stage") then
            return true
        end
        parent = parent.Parent
    end
    return false
end
F.isInsideCheckpointContainer = isInsideCheckpointContainer

local function getBestPartFromObject(obj)
    if not obj or isHazardOrTrapPart(obj) then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") or obj:IsA("Folder") then
        if isMultiCPContainer(obj) then return nil end
        local touchPart, promptPart, spawnPart, namedPad, largestFlatPart = nil, nil, nil, nil, nil
        local bestArea = -1
        for _, desc in ipairs(obj:GetDescendants()) do
            if desc:IsA("BasePart") and not isSignboardOrGuiPart(desc) and not isHazardOrTrapPart(desc) then
                if desc:IsA("SpawnLocation") then spawnPart = spawnPart or desc end
                if desc:FindFirstChildOfClass("ProximityPrompt") then promptPart = promptPart or desc end
                if desc:FindFirstChildOfClass("TouchTransmitter") then touchPart = touchPart or desc end
                local n = desc.Name:lower()
                if n:find("pad") or n:find("spawn") or n:find("base") or n:find("floor") or n:find("cp") or n:find("pos") or n:find("touch") then
                    namedPad = namedPad or desc
                end
                local area = desc.Size.X * desc.Size.Z
                if desc.CanCollide and area > bestArea then
                    bestArea = area
                    largestFlatPart = desc
                end
            end
        end
        if obj:IsA("Model") and obj.PrimaryPart and not isHazardOrTrapPart(obj.PrimaryPart) then
            return spawnPart or touchPart or promptPart or namedPad or obj.PrimaryPart
        end
        local fallback = obj:FindFirstChildWhichIsA("BasePart", true)
        if fallback and isHazardOrTrapPart(fallback) then fallback = nil end
        return spawnPart or touchPart or promptPart or namedPad or largestFlatPart or fallback
    end
    return nil
end

local function extractCFrameAndPart(obj)
    local part = getBestPartFromObject(obj)
    if part then
        local offsetY = math.clamp(part.Size.Y * 0.5, 0.5, 4.5) + 3.0
        return CFrame.new(part.Position + Vector3.new(0, offsetY, 0)), part
    elseif obj and obj:IsA("Model") and not isMultiCPContainer(obj) and not isHazardOrTrapPart(obj) then
        local ok, pivotCF = pcall(function() return obj:GetPivot() end)
        if ok and pivotCF and pivotCF.Position.Magnitude > 1 and pivotCF.Position.Magnitude < 50000 then
            return CFrame.new(pivotCF.Position + Vector3.new(0, 3.5, 0)), nil
        end
    end
    return nil, nil
end

local function parseCPNumberFromText(rawText, allowPureNumber)
    if type(rawText) ~= "string" then return nil, 0 end
    local clean = rawText:lower():gsub("^%s*(.-)%s*$", "%1")
    if clean == "" or #clean > 60 then return nil, 0 end

    if allowPureNumber then
        local pureNum = clean:match("^0*(%d+)$")
        if pureNum then
            local n = tonumber(pureNum)
            if n and n >= 1 and n <= 250 then return n, 100 end
        end
    end

    local patterns = {
        { pat = "^cp[%s_%-:%.#]*0*(%d+)%f[%D]", score = 98 },
        { pat = "^checkpoint[%s_%-:%.#]*0*(%d+)%f[%D]", score = 98 },
        { pat = "^check%s+point[%s_%-:%.#]*0*(%d+)%f[%D]", score = 98 },
        { pat = "^pos[%s_%-:%.#]*0*(%d+)%f[%D]", score = 96 },
        { pat = "^stage[%s_%-:%.#]*0*(%d+)%f[%D]", score = 94 },
        { pat = "^camp[%s_%-:%.#]*0*(%d+)%f[%D]", score = 92 },
        { pat = "^shelter[%s_%-:%.#]*0*(%d+)%f[%D]", score = 90 },
        { pat = "%f[%w]cp[%s_%-:%.#]*0*(%d+)%f[%D]", score = 84 },
        { pat = "%f[%w]checkpoint[%s_%-:%.#]*0*(%d+)%f[%D]", score = 84 },
        { pat = "%f[%w]pos[%s_%-:%.#]*0*(%d+)%f[%D]", score = 82 }
    }

    for _, item in ipairs(patterns) do
        local numStr = clean:match(item.pat)
        if numStr then
            local n = tonumber(numStr)
            if n and n >= 1 and n <= 250 then return n, item.score end
        end
    end
    return nil, 0
end

local function isSummitText(rawText)
    if type(rawText) ~= "string" then return false end
    local clean = rawText:lower():gsub("^%s*(.-)%s*$", "%1")
    if clean == "" or #clean > 50 then return false end
    return clean == "summit" or clean == "puncak" or clean == "top" or clean == "finish"
        or clean:find("^puncak%f[%W]") ~= nil or clean:find("^summit%f[%W]") ~= nil
end

local function calculateAuthenticityBonus(obj, inCPFolder)
    local bonus = 0
    if inCPFolder then bonus = bonus + 80 end
    if obj:IsA("SpawnLocation") then bonus = bonus + 70 end
    if obj:FindFirstChildOfClass("ProximityPrompt") or obj:FindFirstChildWhichIsA("ProximityPrompt", true) then bonus = bonus + 65 end
    if obj:FindFirstChildOfClass("TouchTransmitter") or obj:FindFirstChild("TouchInterest", true) then bonus = bonus + 60 end
    return bonus
end

local function resolveCPNumberFromHierarchy(obj, inCPFolder)
    local cpNum, score = parseCPNumberFromText(obj.Name, inCPFolder)
    if cpNum then return cpNum, score end
    local parent = obj.Parent
    if parent and parent ~= Svc.Workspace and not isMultiCPContainer(parent) then
        local pInFolder = isInsideCheckpointContainer(parent)
        local pNum, pScore = parseCPNumberFromText(parent.Name, pInFolder)
        if pNum then return pNum, pScore end
    end
    return nil, 0
end

local function resolveSafeCPTouchPart(cpNum, cpPos)
    local cached = S.cpTouchParts and S.cpTouchParts[cpNum]
    if cached and cached.Parent and not isHazardOrTrapPart(cached) and not isSignboardOrGuiPart(cached) then
        if cached:FindFirstChildOfClass("TouchTransmitter") and (cached.Position - cpPos).Magnitude <= 14 then
            return cached
        end
        local mdl = cached.Parent
        if mdl and mdl ~= Svc.Workspace and not isMultiCPContainer(mdl) and not isHazardOrTrapPart(mdl) then
            for _, sib in ipairs(mdl:GetDescendants()) do
                if sib:IsA("BasePart") and sib:FindFirstChildOfClass("TouchTransmitter")
                    and not isHazardOrTrapPart(sib) and not isSignboardOrGuiPart(sib)
                    and (sib.Position - cpPos).Magnitude <= 12 then
                    S.cpTouchParts[cpNum] = sib
                    return sib
                end
            end
        end
    end

    local footCenter = cpPos - Vector3.new(0, 2.5, 0)
    local okSpatial, nearby = pcall(function()
        return Svc.Workspace:GetPartBoundsInRadius(footCenter, 6.5)
    end)
    if not okSpatial or type(nearby) ~= "table" then return nil end

    local isSummitSlot = (S.cpLabels and S.cpLabels[cpNum] == "SUMMIT")
    local bestPart, bestScore = nil, -1

    for _, part in ipairs(nearby) do
        if part and part:IsA("BasePart") and part.Parent
            and part:FindFirstChildOfClass("TouchTransmitter")
            and not isInsidePlayerCharacter(part)
            and not isSignboardOrGuiPart(part)
            and not isHazardOrTrapPart(part) then

            local inFolder = isInsideCheckpointContainer(part)
            local authScore = 0

            if part:IsA("SpawnLocation") then authScore = authScore + 80 end
            if inFolder then authScore = authScore + 70 end

            local matchedNum = resolveCPNumberFromHierarchy(part, inFolder)
            if matchedNum == cpNum then
                authScore = authScore + 95
            elseif isSummitSlot and (isSummitText(part.Name) or (part.Parent and isSummitText(part.Parent.Name))) then
                authScore = authScore + 95
            end

            if part.CanCollide and part.Transparency < 0.95 then
                authScore = authScore + 40
            end

            if authScore >= 40 then
                local distPenalty = (part.Position - footCenter).Magnitude * 4
                local finalScore = authScore - distPenalty
                if finalScore > bestScore then
                    bestScore = finalScore
                    bestPart = part
                end
            end
        end
    end

    if bestPart then
        S.cpTouchParts[cpNum] = bestPart
    end
    return bestPart
end
F.resolveSafeCPTouchPart = resolveSafeCPTouchPart

local function processObjectBatch(objectList, yieldStep)
    local rawCandidates = {}
    local step = yieldStep or 1200

    for idx, obj in ipairs(objectList) do
        if step > 0 and (idx % step == 0) then
            task.wait()
            if Hub.Alive == false then return 0, 0, false end
        end
        if obj and obj.Parent and not isInsidePlayerCharacter(obj) and not isSignboardOrGuiPart(obj) and not isHazardOrTrapPart(obj) then
            if obj:IsA("ProximityPrompt") then
                local parentObj = obj.Parent
                local partTarget = (parentObj and parentObj:IsA("Attachment")) and parentObj.Parent or parentObj
                if partTarget and (partTarget:IsA("BasePart") or partTarget:IsA("Model")) and not isMultiCPContainer(partTarget) and not isHazardOrTrapPart(partTarget) then
                    local cf, bestPart = extractCFrameAndPart(partTarget)
                    if cf then
                        if isSummitText(obj.ObjectText) or isSummitText(obj.ActionText) or isSummitText(partTarget.Name) then
                            table.insert(rawCandidates, { cpNum = 999, cf = cf, part = bestPart, score = 220, path = partTarget:GetFullName(), isSummit = true })
                        else
                            local cpNum, sc = parseCPNumberFromText(obj.ObjectText, false)
                            if not cpNum then cpNum, sc = parseCPNumberFromText(obj.ActionText, false) end
                            if not cpNum then cpNum, sc = resolveCPNumberFromHierarchy(partTarget, isInsideCheckpointContainer(partTarget)) end
                            if cpNum then
                                table.insert(rawCandidates, { cpNum = cpNum, cf = cf, part = bestPart, score = sc + 100, path = partTarget:GetFullName(), isSummit = false })
                            end
                        end
                    end
                end
            elseif (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Folder")) and not isMultiCPContainer(obj) then
                local inCPFolder = isInsideCheckpointContainer(obj)
                local bonus = calculateAuthenticityBonus(obj, inCPFolder)
                local cpNum, baseScore = resolveCPNumberFromHierarchy(obj, inCPFolder)
                if cpNum then
                    if inCPFolder or bonus >= 55 or baseScore >= 92 then
                        local cf, bestPart = extractCFrameAndPart(obj)
                        if cf then
                            local directPartBonus = obj:IsA("BasePart") and 20 or 0
                            table.insert(rawCandidates, { cpNum = cpNum, cf = cf, part = bestPart, score = baseScore + bonus + directPartBonus, path = obj:GetFullName(), isSummit = false })
                        end
                    end
                elseif isSummitText(obj.Name) and (inCPFolder or bonus >= 50) then
                    local cf, bestPart = extractCFrameAndPart(obj)
                    if cf then
                        table.insert(rawCandidates, { cpNum = 999, cf = cf, part = bestPart, score = 190 + bonus, path = obj:GetFullName(), isSummit = true })
                    end
                end
            end
        end
    end

    local validCandidates = {}
    for _, cand in ipairs(rawCandidates) do
        local nearbyDifferentCPs = {}
        for _, other in ipairs(rawCandidates) do
            if other.cpNum ~= cand.cpNum and (cand.cf.Position - other.cf.Position).Magnitude < 16 then
                nearbyDifferentCPs[other.cpNum] = true
            end
        end
        for kExist, cfExist in pairs(S.cpPositions) do
            if kExist ~= cand.cpNum and (cand.cf.Position - cfExist.Position).Magnitude < 16 then
                nearbyDifferentCPs[kExist] = true
            end
        end
        local diffCount = 0
        for _ in pairs(nearbyDifferentCPs) do diffCount = diffCount + 1 end
        if diffCount < 2 then
            table.insert(validCandidates, cand)
        end
    end

    local bestByCP, bestSummit = {}, nil
    for _, cand in ipairs(validCandidates) do
        if cand.isSummit then
            if not bestSummit or cand.score > bestSummit.score then
                bestSummit = cand
            end
        else
            local existing = bestByCP[cand.cpNum]
            if not existing or cand.score > existing.score then
                bestByCP[cand.cpNum] = cand
            end
        end
    end

    local updatedAny = false
    for cpNum, cand in pairs(bestByCP) do
        local prevScore = S.cpScores[cpNum] or -1
        if not S.cpPositions[cpNum] or cand.score >= prevScore then
            S.cpPositions[cpNum] = cand.cf
            S.cpScores[cpNum] = cand.score
            S.cpPaths[cpNum] = cand.path
            S.cpLabels[cpNum] = "CP " .. cpNum
            if cand.part then S.cpTouchParts[cpNum] = cand.part end
            updatedAny = true
        end
    end

    local maxIndex = 0
    for k in pairs(S.cpPositions) do
        if k < 900 and k > maxIndex then
            maxIndex = k
        end
    end

    if bestSummit then
        local summitIdx = math.max(maxIndex + 1, 10)
        for k, v in pairs(S.cpLabels) do
            if v == "SUMMIT" then
                summitIdx = k
                break
            end
        end
        S.cpPositions[summitIdx] = bestSummit.cf
        S.cpScores[summitIdx] = bestSummit.score
        S.cpPaths[summitIdx] = bestSummit.path
        S.cpLabels[summitIdx] = "SUMMIT"
        if bestSummit.part then S.cpTouchParts[summitIdx] = bestSummit.part end
        if summitIdx > maxIndex then
            maxIndex = summitIdx
        end
        updatedAny = true
    end

    local totalCached = 0
    for _ in pairs(S.cpPositions) do
        totalCached = totalCached + 1
    end
    return maxIndex, totalCached, updatedAny
end
F.processCPObjectBatch = processObjectBatch

F.pruneClusteredCPs = function()
    local toRemove = {}
    for k1, cf1 in pairs(S.cpPositions) do
        local closeCount = 0
        for k2, cf2 in pairs(S.cpPositions) do
            if k1 ~= k2 and (cf1.Position - cf2.Position).Magnitude < 16 then
                closeCount = closeCount + 1
            end
        end
        if closeCount >= 2 then
            toRemove[#toRemove + 1] = k1
        end
    end
    for i = 1, #toRemove do
        local k = toRemove[i]
        S.cpPositions[k] = nil
        S.cpScores[k] = nil
        S.cpPaths[k] = nil
        S.cpLabels[k] = nil
        S.cpTouchParts[k] = nil
    end
end

F.scanAndCacheMapCPs = function()
    return processObjectBatch(Svc.Workspace:GetDescendants(), 1200)
end

F.tpToCheckpoint = function(cpNum)
    if S.tpEnabled == false then
        F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON di Tab Teleport!", 2)
        return false
    end
    local myHrp = F.getHRP(S.player)
    if not myHrp then
        F.Notify("TP Gagal", "Karakter belum siap!", 2)
        return false
    end
    local targetCF = S.cpPositions[cpNum]
    if targetCF then
        if F.safeStreamAround then
            F.safeStreamAround(targetCF.Position, 2)
        end
        local _, curYaw, _ = myHrp.CFrame:ToEulerAnglesYXZ()
        local jx = (math.random() - 0.5) * 0.65
        local jz = (math.random() - 0.5) * 0.65
        local destCF = CFrame.new(targetCF.Position + Vector3.new(jx, 0, jz)) * CFrame.fromEulerAnglesYXZ(0, curYaw, 0)
        if not F.smartTeleport(destCF) then
            return false
        end

        if S.invisibleEnabled and F.fireSafeTouch then
            local safePart = resolveSafeCPTouchPart(cpNum, targetCF.Position)
            if safePart then
                pcall(F.fireSafeTouch, safePart)
            end
        end

        local p = targetCF.Position
        local lbl = (S.cpLabels and S.cpLabels[cpNum]) or ("CP " .. cpNum)
        F.Notify("TP -> " .. lbl, string.format("Pos: (%d, %d, %d)", math.floor(p.X), math.floor(p.Y), math.floor(p.Z)), 2)
        return true
    end
    F.Notify("CP Belum Ter-Stream", "CP " .. cpNum .. " di luar render map. Respawn ke bawah atau rekam manual!", 3)
    return false
end

local streamQueue, streamFlushPending = {}, false
local MAX_STREAM_QUEUE = 400

local function quickMatchesCPKeyword(str)
    if type(str) ~= "string" or str == "" or #str > 50 then return false end
    local s = str:lower()
    return s:find("cp") ~= nil or s:find("pos") ~= nil or s:find("stage") ~= nil
        or s:find("camp") ~= nil or s:find("summit") ~= nil or s:find("puncak") ~= nil
        or s:match("^0*%d+$") ~= nil
end

track(Svc.Workspace.DescendantAdded:Connect(function(obj)
    if not Hub.Alive or #streamQueue >= MAX_STREAM_QUEUE then return end
    if not (obj:IsA("BasePart") or obj:IsA("ProximityPrompt") or obj:IsA("Model")) then return end

    local matched = obj:IsA("SpawnLocation") or quickMatchesCPKeyword(obj.Name)
    if not matched and obj:IsA("ProximityPrompt") then
        matched = quickMatchesCPKeyword(obj.ObjectText) or quickMatchesCPKeyword(obj.ActionText)
    end
    if not matched and obj.Parent and obj.Parent ~= Svc.Workspace then
        matched = quickMatchesCPKeyword(obj.Parent.Name)
    end
    if not matched then return end

    table.insert(streamQueue, obj)
    if not streamFlushPending then
        streamFlushPending = true
        task.delay(1.5, function()
            streamFlushPending = false
            if Hub.Alive == false or #streamQueue == 0 then return end
            local batch = table.clone(streamQueue)
            table.clear(streamQueue)
            local ok, maxCP, _, updatedAny = pcall(processObjectBatch, batch, 250)
            if ok and updatedAny and F.renderCPGrid then
                pcall(F.renderCPGrid, maxCP > 0 and maxCP or 10)
            end
        end)
    end
end))

track({
    Disconnect = function()
        table.clear(streamQueue)
    end
})

return true
