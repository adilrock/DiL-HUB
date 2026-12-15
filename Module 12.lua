local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, F = Hub.Services, Hub.State, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.inspectSourceMode = S.inspectSourceMode or "ESC"

local AssetService = Svc.AssetService
if not AssetService then
    pcall(function()
        local cr = cloneref or function(o) return o end
        AssetService = cr(game:GetService("AssetService"))
    end)
end

local inspectTempUnlocked = false
local assetMetaCache = {}
local bundleMetaCache = {}
local assetToBundleCache = {}

local function isValidServerPlayer(p)
    if not p then return false end
    local ok, res = pcall(function()
        return p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and res == true
end

local apiBusy = false
local function acquireApiSlot(sessionCheck)
    while apiBusy and Hub.Alive ~= false do
        if sessionCheck and not sessionCheck() then return false end
        task.wait(0.03)
    end
    if Hub.Alive == false or (sessionCheck and not sessionCheck()) then return false end
    apiBusy = true
    return true
end

local function releaseApiSlot()
    apiBusy = false
end

local metaWorkerRunning = false
local metaTaskQueue = {}

F.clearOutfitMetaQueue = function()
    table.clear(metaTaskQueue)
end

F.enqueueOutfitMetaTask = function(fn)
    table.insert(metaTaskQueue, fn)
    if not metaWorkerRunning then
        metaWorkerRunning = true
        task.spawn(function()
            while #metaTaskQueue > 0 and Hub.Alive ~= false do
                local job = table.remove(metaTaskQueue, 1)
                if job then pcall(job) end
                task.wait(0.06 + (math.random() * 0.055))
            end
            metaWorkerRunning = false
        end)
    end
end

F.formatRobuxNumber = function(n)
    local s = tostring(math.floor(n or 0))
    return s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
end

F.openNativeRobloxInspect = function(targetPlr)
    if not isValidServerPlayer(targetPlr) then return end
    task.spawn(function()
        local menuAllowed = true
        local wasDisabledByGame = false
        pcall(function()
            if Svc.GuiService.GetInspectMenuEnabled and not Svc.GuiService:GetInspectMenuEnabled() then
                wasDisabledByGame = true
                inspectTempUnlocked = true
                pcall(function() Svc.GuiService:SetInspectMenuEnabled(true) end)
                menuAllowed = Svc.GuiService:GetInspectMenuEnabled()
                if not menuAllowed then inspectTempUnlocked = false end
            end
        end)

        if not menuAllowed then
            if F.Notify then
                F.Notify("ESC Inspect", "Menu Inspect bawaan dikunci oleh map ini. Gunakan kartu di bawah!", 2.5)
            end
            return
        end

        pcall(function()
            if S.inspectSourceMode == "CHAR" then
                local tHum = targetPlr.Character and targetPlr.Character:FindFirstChildOfClass("Humanoid")
                if tHum and Svc.GuiService.InspectPlayerFromHumanoidDescription then
                    Svc.GuiService:InspectPlayerFromHumanoidDescription(tHum:GetAppliedDescription(), targetPlr.DisplayName)
                    return
                end
            end
            Svc.GuiService:InspectPlayerFromUserId(targetPlr.UserId)
        end)

        if wasDisabledByGame then
            task.delay(4, function()
                if Hub.Alive and inspectTempUnlocked then
                    inspectTempUnlocked = false
                    pcall(function() Svc.GuiService:SetInspectMenuEnabled(false) end)
                end
            end)
        end
    end)
end

local function fetchUrlStealth(url)
    if F.httpGet then
        return F.httpGet(url)
    end
    local okGet, body = pcall(function() return game:HttpGet(url) end)
    if okGet and type(body) == "string" then
        return body
    end
    return nil
end

local function safeHttpGetJson(url, sessionCheck)
    if not acquireApiSlot(sessionCheck) then return nil end
    local okFetch, raw = pcall(fetchUrlStealth, url)
    releaseApiSlot()
    if not okFetch or type(raw) ~= "string" or raw == "" or raw:sub(1, 1) == "<" then return nil end
    local okDec, data = pcall(function() return Svc.HttpService:JSONDecode(raw) end)
    if okDec and type(data) == "table" and not data.errors then
        return data
    end
    return nil
end

local function resolveBundleForComponentAsset(assetId, preferredBundleType, sessionCheck)
    local numId = tonumber(assetId)
    if not numId or numId <= 0 then return nil end
    numId = math.floor(numId)

    if assetToBundleCache[numId] ~= nil then
        local cachedBid = assetToBundleCache[numId]
        return cachedBid and bundleMetaCache[cachedBid] or nil
    end

    local res = safeHttpGetJson(string.format("https://catalog.roblox.com/v1/assets/%d/bundles?limit=10&sortOrder=Asc", numId), sessionCheck)
    if not res then return nil end

    if type(res.data) == "table" and #res.data > 0 then
        local chosen = res.data[1]
        if preferredBundleType then
            for _, b in ipairs(res.data) do
                if b.bundleType == preferredBundleType then
                    chosen = b
                    break
                end
            end
        end

        local bId = tonumber(chosen.id)
        if bId and bId > 0 then
            bId = math.floor(bId)
            local price, isForSale, isLimited = nil, false, false
            if type(chosen.collectibleItemDetail) == "table" then
                local cd = chosen.collectibleItemDetail
                if cd.saleStatus == "OnSale" or cd.price or cd.lowestPrice or cd.lowestResalePrice then
                    isForSale = true
                end
                local cp = cd.lowestPrice or cd.price or cd.lowestResalePrice
                if type(cp) == "number" and cp >= 0 then price = cp; isForSale = true end
            end
            if type(chosen.product) == "table" then
                local pr = chosen.product
                if pr.isPublicDomain == true then
                    price = 0
                    isForSale = true
                elseif pr.isForSale == true and type(pr.priceInRobux) == "number" then
                    price = price or pr.priceInRobux
                    isForSale = true
                end
            end

            local creatorName, hasVerified = "Roblox", false
            if type(chosen.creator) == "table" then
                creatorName = chosen.creator.name or creatorName
                hasVerified = (chosen.creator.hasVerifiedBadge == true)
            end

            bundleMetaCache[bId] = {
                bundleId = bId,
                name = chosen.name or ("Bundle #" .. bId),
                bundleType = chosen.bundleType or "Bundle",
                creatorName = creatorName,
                hasVerified = hasVerified,
                robuxPrice = price,
                isForSale = isForSale,
                isLimited = isLimited
            }

            assetToBundleCache[numId] = bId

            if AssetService and AssetService.GetBundleDetailsAsync and acquireApiSlot(sessionCheck) then
                local okDet, det = pcall(function() return AssetService:GetBundleDetailsAsync(bId) end)
                releaseApiSlot()
                if okDet and type(det) == "table" and type(det.Items) == "table" then
                    for _, sub in ipairs(det.Items) do
                        if sub.Type == "Asset" and tonumber(sub.Id) then
                            assetToBundleCache[math.floor(tonumber(sub.Id))] = bId
                        end
                    end
                end
            end

            return bundleMetaCache[bId]
        end
    elseif type(res.data) == "table" and #res.data == 0 then
        assetToBundleCache[numId] = false
    end

    return nil
end
F.resolveBundleForComponentAsset = resolveBundleForComponentAsset

local function fetchAssetMetadata(numId, fallbackName, sessionCheck)
    numId = math.floor(tonumber(numId) or 0)
    if numId <= 0 then return nil end
    if assetMetaCache[numId] then return assetMetaCache[numId] end
    if not acquireApiSlot(sessionCheck) then return nil end

    local itemName, creatorName, hasVerified, isForSale, robuxPrice, isLimited, isCollectible = fallbackName, nil, false, false, nil, false, false
    local AES = Svc.AvatarEditorService
    if AES and AES.GetItemDetails then
        local okAes, aesInfo = pcall(function() return AES:GetItemDetails(numId, Enum.AvatarItemType.Asset) end)
        if okAes and type(aesInfo) == "table" then
            itemName = aesInfo.Name or itemName
            creatorName = aesInfo.CreatorName
            if aesInfo.CreatorHasVerifiedBadge then hasVerified = true end
            if aesInfo.IsPurchasable or aesInfo.IsForSale then isForSale = true end
            local p = aesInfo.Price or aesInfo.LowestPrice or aesInfo.LowestResalePrice
            if type(p) == "number" and p >= 0 then robuxPrice = p; isForSale = true end
            if aesInfo.CollectibleItemId and aesInfo.CollectibleItemId ~= "" then isCollectible = true end
        end
    end

    local okMps, info = pcall(function() return Svc.MarketplaceService:GetProductInfo(numId, Enum.InfoType.Asset) end)
    releaseApiSlot()

    if okMps and type(info) == "table" then
        itemName = info.Name or itemName
        if type(info.Creator) == "table" then
            creatorName = creatorName or info.Creator.Name
            if info.Creator.HasVerifiedBadge then hasVerified = true end
        end
        local colDetails = info.CollectiblesItemDetails
        if type(colDetails) == "table" then
            isCollectible = true
            if colDetails.IsForSale then isForSale = true end
            if colDetails.IsLimited then isLimited = true end
            local cPrice = colDetails.CollectibleLowestResalePrice or colDetails.CollectibleLowestAvailableResalePrice or colDetails.Price or colDetails.LowestPrice
            if type(cPrice) == "number" and cPrice >= 0 then robuxPrice = robuxPrice or cPrice; isForSale = true end
        end
        if info.IsLimited or info.IsLimitedUnique then isLimited = true; isCollectible = true end
        if info.IsForSale then isForSale = true end
        if type(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
            robuxPrice = robuxPrice or info.PriceInRobux
            isForSale = true
        elseif (info.IsForSale or info.IsPublicDomain) and (info.PriceInRobux == 0 or info.PriceInRobux == nil) and robuxPrice == nil then
            if info.IsPublicDomain then robuxPrice = 0; isForSale = true end
        end
    end

    local meta = {
        name = itemName,
        creatorName = creatorName or "Roblox",
        hasVerified = hasVerified,
        isForSale = isForSale,
        robuxPrice = robuxPrice,
        isLimited = isLimited,
        isCollectible = isCollectible
    }
    if itemName then assetMetaCache[numId] = meta end
    return meta
end
F.fetchAssetMetadata = fetchAssetMetadata

F.enrichBundleMetadata = function(bInfo, sessionCheck)
    if not bInfo or bInfo.enriched then return bInfo end
    local AES = Svc.AvatarEditorService
    if AES and AES.GetItemDetails and acquireApiSlot(sessionCheck) then
        local okAes, aesInfo = pcall(function() return AES:GetItemDetails(bInfo.bundleId, Enum.AvatarItemType.Bundle) end)
        releaseApiSlot()
        if okAes and type(aesInfo) == "table" then
            bInfo.name = aesInfo.Name or bInfo.name
            bInfo.creatorName = aesInfo.CreatorName or bInfo.creatorName
            if aesInfo.CreatorHasVerifiedBadge then bInfo.hasVerified = true end
            if aesInfo.IsPurchasable or aesInfo.IsForSale then bInfo.isForSale = true end
            local p = aesInfo.Price or aesInfo.LowestPrice or aesInfo.LowestResalePrice
            if type(p) == "number" and p >= 0 then
                bInfo.robuxPrice = p
                bInfo.isForSale = true
            end
            if aesInfo.CollectibleItemId and aesInfo.CollectibleItemId ~= "" then
                bInfo.isCollectible = true
            end
        end
    end
    bInfo.enriched = true
    return bInfo
end

local STANDALONE_ACCESSORY_TYPES = {
    Hat = "Hat",
    HatAccessory = "Hat",
    HairAccessory = "Hair",
    FaceAccessory = "Face Acc",
    NeckAccessory = "Neck Acc",
    ShoulderAccessory = "Shoulder",
    ShouldersAccessory = "Shoulder",
    FrontAccessory = "Front Acc",
    BackAccessory = "Back Acc",
    WaistAccessory = "Waist Acc",
    TShirtAccessory = "3D T-Shirt",
    ShirtAccessory = "3D Shirt",
    PantsAccessory = "3D Pants",
    JacketAccessory = "3D Jacket",
    SweaterAccessory = "3D Sweater",
    ShortsAccessory = "3D Shorts",
    DressSkirtAccessory = "3D Dress/Skirt"
}

local CLASSIC_CLOTHING_TYPES = {
    Shirt = "Classic Shirt",
    Pants = "Classic Pants",
    TShirt = "Classic T-Shirt",
    GraphicTShirt = "Classic T-Shirt"
}

local BUNDLE_COMPONENT_TYPES = {
    DynamicHead = "DynamicHead",
    Head = "BodyParts",
    EyebrowAccessory = "DynamicHead",
    EyelashAccessory = "DynamicHead",
    LeftShoeAccessory = "Shoes",
    RightShoeAccessory = "Shoes",
    Torso = "BodyParts",
    LeftArm = "BodyParts",
    RightArm = "BodyParts",
    LeftLeg = "BodyParts",
    RightLeg = "BodyParts",
    IdleAnimation = "AvatarAnimations",
    WalkAnimation = "AvatarAnimations",
    RunAnimation = "AvatarAnimations",
    JumpAnimation = "AvatarAnimations",
    FallAnimation = "AvatarAnimations",
    ClimbAnimation = "AvatarAnimations",
    SwimAnimation = "AvatarAnimations",
    MoodAnimation = "DynamicHead"
}

local BUNDLE_CATEGORY_LABELS = {
    BodyParts = "Body Bundle",
    DynamicHead = "Dynamic Head Bundle",
    AvatarAnimations = "Animation Pack",
    Shoes = "3D Shoes Bundle"
}

F.collectPlayerOutfitEntries = function(targetPlr, isMySessionActive)
    if not targetPlr then return nil end
    local mode = S.inspectSourceMode or "ESC"

    local standaloneList = {}
    local bundleCompQueue = {}
    local faceCandidates = {}
    local emoteList = {}
    local seenAssets = {}
    local seenBundles = {}

    local function pushStandalone(idVal, catLabel, initName, prio)
        local n = tonumber(idVal)
        if n and n > 0 then
            n = math.floor(n)
            if not seenAssets[n] then
                seenAssets[n] = true
                table.insert(standaloneList, { kind = "Asset", id = n, category = catLabel, initialName = initName, priority = prio or 1 })
            end
        end
    end

    local function pushBundleComponent(idVal, prefType, initName)
        local n = tonumber(idVal)
        if n and n > 0 then
            n = math.floor(n)
            if not seenAssets[n] then
                seenAssets[n] = true
                table.insert(bundleCompQueue, { id = n, prefType = prefType, initialName = initName })
            end
        end
    end

    local loadedViaLiveApi = false

    if mode == "ESC" then
        local liveUrl = string.format("https://avatar.roblox.com/v1/users/%d/avatar?t=%d", targetPlr.UserId, os.time())
        local liveData = safeHttpGetJson(liveUrl, isMySessionActive)
        if isMySessionActive and not isMySessionActive() then return nil end

        if liveData and type(liveData.assets) == "table" then
            loadedViaLiveApi = true
            for _, assetObj in ipairs(liveData.assets) do
                local aId = tonumber(assetObj.id)
                local aName = assetObj.name
                local aType = (type(assetObj.assetType) == "table" and tostring(assetObj.assetType.name)) or ""

                if STANDALONE_ACCESSORY_TYPES[aType] then
                    pushStandalone(aId, STANDALONE_ACCESSORY_TYPES[aType], aName, 1)
                elseif CLASSIC_CLOTHING_TYPES[aType] then
                    pushStandalone(aId, CLASSIC_CLOTHING_TYPES[aType], aName, 2)
                elseif aType == "Face" and aId and aId > 0 then
                    table.insert(faceCandidates, { id = math.floor(aId), name = aName })
                elseif BUNDLE_COMPONENT_TYPES[aType] then
                    pushBundleComponent(aId, BUNDLE_COMPONENT_TYPES[aType], aName)
                elseif aType ~= "EmoteAnimation" then
                    pushStandalone(aId, aType ~= "" and aType or "Accessory", aName, 1)
                end
            end

            if type(liveData.emotes) == "table" then
                table.sort(liveData.emotes, function(a, b) return (tonumber(a.position) or 99) < (tonumber(b.position) or 99) end)
                for _, em in ipairs(liveData.emotes) do
                    local eId = tonumber(em.assetId)
                    if eId and eId > 0 then
                        eId = math.floor(eId)
                        if not seenAssets[eId] then
                            seenAssets[eId] = true
                            table.insert(emoteList, { kind = "Asset", id = eId, category = "Emote (Slot " .. tostring(em.position or "?") .. ")", initialName = em.assetName })
                        end
                    end
                end
            end
        end
    end

    if not loadedViaLiveApi then
        local desc = nil
        if mode == "CHAR" then
            local tHum = targetPlr.Character and targetPlr.Character:FindFirstChildOfClass("Humanoid")
            if tHum then pcall(function() desc = tHum:GetAppliedDescription() end) end
        end
        if not desc and acquireApiSlot(isMySessionActive) then
            pcall(function() desc = Svc.Players:GetHumanoidDescriptionFromUserId(targetPlr.UserId) end)
            releaseApiSlot()
        end
        if not desc then
            local tHum = targetPlr.Character and targetPlr.Character:FindFirstChildOfClass("Humanoid")
            if tHum then pcall(function() desc = tHum:GetAppliedDescription() end) end
        end
        if isMySessionActive and not isMySessionActive() then return nil end

        if desc then
            pcall(function()
                for _, accItem in ipairs(desc:GetAccessories(true) or {}) do
                    local accId = tonumber(accItem.AssetId)
                    local accTypeName = tostring(accItem.AccessoryType and accItem.AccessoryType.Name or "Accessory")
                    local fullKey = accTypeName .. "Accessory"
                    if BUNDLE_COMPONENT_TYPES[fullKey] or BUNDLE_COMPONENT_TYPES[accTypeName] then
                        pushBundleComponent(accId, BUNDLE_COMPONENT_TYPES[fullKey] or BUNDLE_COMPONENT_TYPES[accTypeName], nil)
                    else
                        local cleanLabel = STANDALONE_ACCESSORY_TYPES[fullKey] or STANDALONE_ACCESSORY_TYPES[accTypeName] or accTypeName
                        pushStandalone(accId, cleanLabel, nil, 1)
                    end
                end
            end)

            local function parseCsv(csv, label)
                if type(csv) ~= "string" then return end
                for tok in csv:gmatch("(%d+)") do
                    pushStandalone(tonumber(tok), label, nil, 1)
                end
            end
            parseCsv(desc.HairAccessory, "Hair")
            parseCsv(desc.HatAccessory, "Hat")
            parseCsv(desc.FaceAccessory, "Face Acc")
            parseCsv(desc.NeckAccessory, "Neck Acc")
            parseCsv(desc.ShouldersAccessory, "Shoulder")
            parseCsv(desc.FrontAccessory, "Front Acc")
            parseCsv(desc.BackAccessory, "Back Acc")
            parseCsv(desc.WaistAccessory, "Waist Acc")

            pushStandalone(desc.Shirt, "Classic Shirt", nil, 2)
            pushStandalone(desc.Pants, "Classic Pants", nil, 2)
            pushStandalone(desc.GraphicTShirt, "Classic T-Shirt", nil, 2)

            if tonumber(desc.Face) and tonumber(desc.Face) > 0 then
                table.insert(faceCandidates, { id = math.floor(tonumber(desc.Face)), name = nil })
            end

            pushBundleComponent(desc.Head, "DynamicHead", nil)
            pushBundleComponent(desc.Torso, "BodyParts", nil)
            pushBundleComponent(desc.RightArm, "BodyParts", nil)
            pushBundleComponent(desc.LeftArm, "BodyParts", nil)
            pushBundleComponent(desc.RightLeg, "BodyParts", nil)
            pushBundleComponent(desc.LeftLeg, "BodyParts", nil)
            pushBundleComponent(desc.MoodAnimation, "DynamicHead", nil)
            pushBundleComponent(desc.IdleAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.WalkAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.RunAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.JumpAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.FallAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.ClimbAnimation, "AvatarAnimations", nil)
            pushBundleComponent(desc.SwimAnimation, "AvatarAnimations", nil)

            pcall(function()
                local allEmotes = desc:GetEmotes() or {}
                local equipped = desc:GetEquippedEmotes() or {}
                if #equipped > 0 then
                    for _, eq in ipairs(equipped) do
                        local idTbl = eq.Name and allEmotes[eq.Name]
                        local eid = (type(idTbl) == "table" and idTbl[1]) or (type(idTbl) == "number" and idTbl) or nil
                        if eid and tonumber(eid) then
                            local cleanEid = math.floor(tonumber(eid))
                            if cleanEid > 0 and not seenAssets[cleanEid] then
                                seenAssets[cleanEid] = true
                                table.insert(emoteList, { kind = "Asset", id = cleanEid, category = "Emote (Slot " .. tostring(eq.Slot or "?") .. ")", initialName = eq.Name })
                            end
                        end
                    end
                end
            end)
        end

        if mode == "CHAR" and targetPlr.Character then
            for _, ch in ipairs(targetPlr.Character:GetChildren()) do
                if ch:IsA("Accessory") then
                    local attrId = ch:GetAttribute("AssetId") or ch:GetAttribute("OriginalAssetId") or ch:GetAttribute("ID")
                    if tonumber(attrId) then
                        pushStandalone(tonumber(attrId), "In-Game Hat", ch.Name, 1)
                    end
                end
            end
        end
    end

    if isMySessionActive and not isMySessionActive() then return nil end

    local resolvedBundles = {}
    for _, comp in ipairs(bundleCompQueue) do
        if isMySessionActive and not isMySessionActive() then return nil end
        local bInfo = resolveBundleForComponentAsset(comp.id, comp.prefType, isMySessionActive)
        if bInfo and not seenBundles[bInfo.bundleId] then
            seenBundles[bInfo.bundleId] = true
            table.insert(resolvedBundles, {
                kind = "Bundle",
                id = bInfo.bundleId,
                category = BUNDLE_CATEGORY_LABELS[bInfo.bundleType] or "Bundle",
                initialName = bInfo.name,
                bundleInfo = bInfo
            })
        end
    end

    local resolvedFaces = {}
    for _, fc in ipairs(faceCandidates) do
        if isMySessionActive and not isMySessionActive() then return nil end
        if not seenAssets[fc.id] then
            seenAssets[fc.id] = true
            local fMeta = fetchAssetMetadata(fc.id, fc.name, isMySessionActive)
            if isMySessionActive and not isMySessionActive() then return nil end
            if fMeta and (fMeta.isForSale or fMeta.isLimited) then
                table.insert(resolvedFaces, { kind = "Asset", id = fc.id, category = "Classic Face", initialName = fMeta.name or fc.name })
            else
                local fBundle = resolveBundleForComponentAsset(fc.id, "BodyParts", isMySessionActive)
                if fBundle and not seenBundles[fBundle.bundleId] then
                    seenBundles[fBundle.bundleId] = true
                    table.insert(resolvedBundles, {
                        kind = "Bundle",
                        id = fBundle.bundleId,
                        category = BUNDLE_CATEGORY_LABELS[fBundle.bundleType] or "Bundle",
                        initialName = fBundle.name,
                        bundleInfo = fBundle
                    })
                end
            end
        end
    end

    if isMySessionActive and not isMySessionActive() then return nil end

    table.sort(standaloneList, function(a, b) return (a.priority or 1) < (b.priority or 1) end)

    local finalEntries = {}
    for _, v in ipairs(standaloneList) do table.insert(finalEntries, v) end
    for _, v in ipairs(resolvedFaces) do table.insert(finalEntries, v) end
    for _, v in ipairs(resolvedBundles) do table.insert(finalEntries, v) end
    for _, v in ipairs(emoteList) do table.insert(finalEntries, v) end

    return finalEntries
end

track({
    Disconnect = function()
        table.clear(metaTaskQueue)
        apiBusy = false
        if inspectTempUnlocked then
            inspectTempUnlocked = false
            pcall(function() Svc.GuiService:SetInspectMenuEnabled(false) end)
        end
    end
})

return true
