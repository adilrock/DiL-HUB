local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, F = Hub.Services, Hub.State, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.inspectSourceMode = nil

local function getOptSvc(cached, name)
    if cached then return cached end
    local ok, s = pcall(function()
        local raw = game:GetService(name)
        return (cloneref and cloneref(raw)) or raw
    end)
    return ok and s or nil
end

local AssetService = getOptSvc(Svc.AssetService, "AssetService")
local AES = getOptSvc(Svc.AvatarEditorService, "AvatarEditorService")

local inspectUnlockedByHub = false
local useCatalogProxy = false
local apiBusy = false
local metaWorkerRunning = false
local metaTaskQueue = {}

local assetMetaCache = {}
local bundleMetaCache = {}
local assetToBundleCache = {}
local bundleComponentMap = {}

local function isValidServerPlayer(p)
    if not p then return false end
    local ok, res = pcall(function() return p.Parent ~= nil and p.Parent:IsA("Players") end)
    return ok and res == true
end

local function acquireApiSlot(sessionCheck)
    while apiBusy and Hub.Alive ~= false do
        if sessionCheck and not sessionCheck() then return false end
        task.wait(0.025)
    end
    if Hub.Alive == false or (sessionCheck and not sessionCheck()) then return false end
    apiBusy = true
    return true
end

local function releaseApiSlot()
    apiBusy = false
end

F.clearOutfitMetaQueue = function()
    table.clear(metaTaskQueue)
end

F.enqueueOutfitMetaTask = function(fn)
    metaTaskQueue[#metaTaskQueue + 1] = fn
    if not metaWorkerRunning then
        metaWorkerRunning = true
        task.spawn(function()
            while #metaTaskQueue > 0 and Hub.Alive ~= false do
                local job = table.remove(metaTaskQueue, 1)
                if job then pcall(job) end
                task.wait(0.02)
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
        pcall(function()
            if Svc.GuiService.GetInspectMenuEnabled and not Svc.GuiService:GetInspectMenuEnabled() then
                pcall(function() Svc.GuiService:SetInspectMenuEnabled(true) end)
                menuAllowed = Svc.GuiService:GetInspectMenuEnabled()
                if menuAllowed then inspectUnlockedByHub = true end
            end
        end)
        if not menuAllowed then
            if F.Notify then F.Notify("ESC UI", "Menu ESC Inspect dikunci oleh sistem map ini.", 2.5) end
            return
        end
        local okOpen = pcall(function()
            Svc.GuiService:InspectPlayerFromUserId(targetPlr.UserId)
        end)
        if not okOpen and F.Notify then
            F.Notify("ESC UI", "Gagal membuka menu ESC Roblox untuk pemain ini.", 2.2)
        end
    end)
end

local function fetchUrlStealth(url)
    if F.httpGet then return F.httpGet(url) end
    local okGet, body = pcall(function() return game:HttpGet(url) end)
    return (okGet and type(body) == "string") and body or nil
end

local function decodeHttpJson(url, sessionCheck)
    if not acquireApiSlot(sessionCheck) then return nil end
    local okFetch, raw = pcall(fetchUrlStealth, url)
    releaseApiSlot()
    if not okFetch or type(raw) ~= "string" or raw == "" or raw:sub(1, 1) == "<" then return nil end
    local okDec, data = pcall(function() return Svc.HttpService:JSONDecode(raw) end)
    return (okDec and type(data) == "table" and not data.errors) and data or nil
end

local function fetchCatalogJson(pathAndQuery, sessionCheck)
    local firstHost = useCatalogProxy and "https://catalog.roproxy.com" or "https://catalog.roblox.com"
    local secondHost = useCatalogProxy and "https://catalog.roblox.com" or "https://catalog.roproxy.com"
    local data = decodeHttpJson(firstHost .. pathAndQuery, sessionCheck)
    if data then return data end
    if sessionCheck and not sessionCheck() then return nil end
    data = decodeHttpJson(secondHost .. pathAndQuery, sessionCheck)
    if data then
        useCatalogProxy = (secondHost == "https://catalog.roproxy.com")
        return data
    end
    return nil
end

local function hasLimitedRestriction(list)
    if type(list) ~= "table" then return false end
    for _, r in ipairs(list) do
        local rs = tostring(r)
        if rs == "Limited" or rs == "LimitedUnique" or rs == "Collectible" then return true end
    end
    return false
end

local function parseAesItemDetails(aesInfo, fallbackName)
    if type(aesInfo) ~= "table" then return nil end
    local isLimited = hasLimitedRestriction(aesInfo.ItemRestrictions)
    local hasResellers = (aesInfo.HasResellers == true)
    if aesInfo.CollectibleItemId and aesInfo.CollectibleItemId ~= "" and hasResellers then
        isLimited = true
    end
    local lowestResaleP = tonumber(aesInfo.LowestResalePrice)
    if lowestResaleP and lowestResaleP > 0 then isLimited = true end

    local priceStatus = type(aesInfo.PriceStatus) == "string" and aesInfo.PriceStatus or ""
    local unitsLeft = tonumber(aesInfo.UnitsAvailableForConsumption)
    local purchasable = (aesInfo.IsPurchasable == true)
    local owned = (aesInfo.Owned == true)
    local lowestP, baseP = tonumber(aesInfo.LowestPrice), tonumber(aesInfo.Price)
    local robuxPrice, isForSale, noResellers, isResaleOnly = nil, false, false, false

    if priceStatus == "No Resellers" then
        isLimited, noResellers = true, true
    elseif priceStatus == "Off Sale" then
        if isLimited and lowestResaleP and lowestResaleP > 0 then
            isForSale, isResaleOnly, robuxPrice = true, true, lowestResaleP
        elseif isLimited and hasResellers and lowestP and lowestP > 0 then
            isForSale, isResaleOnly, robuxPrice = true, true, lowestP
        else
            isForSale = false
        end
    elseif isLimited then
        local stockSoldOut = (unitsLeft ~= nil and unitsLeft <= 0)
        if lowestP and lowestP > 0 then
            isForSale, robuxPrice = true, lowestP
            if stockSoldOut or (lowestResaleP and lowestResaleP > 0 and not purchasable) then
                isResaleOnly = true
            end
        elseif lowestResaleP and lowestResaleP > 0 then
            isForSale, isResaleOnly, robuxPrice = true, true, lowestResaleP
        elseif not stockSoldOut and (purchasable or owned or priceStatus == "Free") then
            if priceStatus == "Free" or lowestP == 0 or baseP == 0 then
                isForSale, robuxPrice = true, 0
            elseif baseP and baseP > 0 then
                isForSale, robuxPrice = true, baseP
            else
                noResellers = true
            end
        elseif not stockSoldOut and baseP and baseP > 0 then
            isForSale, robuxPrice = true, baseP
        else
            noResellers = true
        end
    else
        if lowestP and lowestP >= 0 then
            isForSale, robuxPrice = true, lowestP
        elseif priceStatus == "Free" then
            isForSale, robuxPrice = true, 0
        elseif baseP and baseP >= 0 then
            isForSale, robuxPrice = true, baseP
        else
            isForSale = false
        end
    end

    return {
        name = aesInfo.Name or fallbackName,
        creatorName = aesInfo.CreatorName or "Roblox",
        hasVerified = (aesInfo.CreatorHasVerifiedBadge == true),
        isForSale = isForSale,
        robuxPrice = robuxPrice,
        isLimited = isLimited,
        noResellers = noResellers,
        isCollectible = isResaleOnly or isLimited,
        priceResolved = (isForSale or noResellers or priceStatus == "Off Sale")
    }
end

local function parseMpsProductInfo(info, fallbackName)
    if type(info) ~= "table" then return nil end
    local creatorName, hasVerified = "Roblox", false
    if type(info.Creator) == "table" then
        creatorName = info.Creator.Name or creatorName
        hasVerified = (info.Creator.HasVerifiedBadge == true)
    end

    local isLimited = (info.IsLimited == true) or (info.IsLimitedUnique == true)
    local isResaleOnly, noResellers, isForSale, robuxPrice = false, false, false, nil
    local col = info.CollectiblesItemDetails
    if type(col) == "table" then
        if col.IsLimited == true then isLimited = true end
        local resaleP = tonumber(col.CollectibleLowestAvailableResalePrice) or tonumber(col.CollectibleLowestResalePrice)
        local directP = tonumber(col.LowestPrice) or tonumber(col.Price)
        if col.IsForSale == true and directP and directP >= 0 then
            isForSale, robuxPrice = true, directP
        elseif resaleP and resaleP > 0 then
            isForSale, isLimited, isResaleOnly, robuxPrice = true, true, true, resaleP
        elseif isLimited then
            noResellers = true
        end
    end

    if robuxPrice == nil and not noResellers then
        local p = tonumber(info.PriceInRobux)
        if info.IsForSale == true and not isLimited then
            if p and p > 0 then isForSale, robuxPrice = true, p
            elseif p == 0 or info.IsPublicDomain == true then isForSale, robuxPrice = true, 0 end
        elseif info.IsPublicDomain == true and not isLimited then
            isForSale, robuxPrice = true, 0
        elseif isLimited then
            noResellers = true
        end
    end

    return {
        name = info.Name or fallbackName,
        creatorName = creatorName,
        hasVerified = hasVerified,
        isForSale = isForSale,
        robuxPrice = robuxPrice,
        isLimited = isLimited,
        noResellers = noResellers,
        isCollectible = isResaleOnly or isLimited,
        priceResolved = true
    }
end

local function batchPrefetchMetadata(ids, itemTypeEnum, targetCache, sessionCheck)
    if not AES or type(AES.GetBatchItemDetails) ~= "function" or #ids == 0 then return end
    local startIdx = 1
    while startIdx <= #ids do
        if sessionCheck and not sessionCheck() then return end
        local chunk, endIdx = {}, math.min(startIdx + 95, #ids)
        for i = startIdx, endIdx do chunk[#chunk + 1] = ids[i] end
        startIdx = endIdx + 1

        if acquireApiSlot(sessionCheck) then
            local okBatch, list = pcall(function() return AES:GetBatchItemDetails(chunk, itemTypeEnum) end)
            releaseApiSlot()
            if okBatch and type(list) == "table" then
                for _, item in ipairs(list) do
                    local idNum = type(item) == "table" and tonumber(item.Id) or nil
                    if idNum and idNum > 0 then
                        idNum = math.floor(idNum)
                        local parsed = parseAesItemDetails(item, nil)
                        if parsed and parsed.priceResolved then
                            if itemTypeEnum == Enum.AvatarItemType.Bundle then
                                local bEntry = targetCache[idNum] or { bundleId = idNum }
                                bEntry.name = parsed.name or bEntry.name or ("Bundle #" .. idNum)
                                bEntry.creatorName = parsed.creatorName or bEntry.creatorName or "Roblox"
                                bEntry.hasVerified = parsed.hasVerified or (bEntry.hasVerified == true)
                                bEntry.isForSale, bEntry.robuxPrice = parsed.isForSale, parsed.robuxPrice
                                bEntry.isLimited, bEntry.noResellers = parsed.isLimited, parsed.noResellers
                                bEntry.isCollectible, bEntry.enriched = parsed.isCollectible, true
                                targetCache[idNum] = bEntry
                            elseif parsed.name then
                                targetCache[idNum] = parsed
                            end
                        end
                    end
                end
            else
                break
            end
        end
    end
end

local BUNDLE_TYPE_CODES = { [1] = "BodyParts", [2] = "AvatarAnimations", [3] = "Shoes", [4] = "DynamicHead" }

local function cacheBundleDetailsFromEngine(bId, rec, sessionCheck)
    if not AssetService or not AssetService.GetBundleDetailsAsync or not acquireApiSlot(sessionCheck) then return rec end
    local okDet, det = pcall(function() return AssetService:GetBundleDetailsAsync(bId) end)
    releaseApiSlot()
    if okDet and type(det) == "table" then
        rec.name = det.Name or rec.name
        if type(det.BundleType) == "string" and det.BundleType ~= "" then
            rec.bundleType = det.BundleType
        elseif type(det.BundleType) == "number" and BUNDLE_TYPE_CODES[det.BundleType] then
            rec.bundleType = BUNDLE_TYPE_CODES[det.BundleType]
        end
        if type(det.Creator) == "table" then
            rec.creatorName = det.Creator.Name or rec.creatorName
            if det.Creator.HasVerifiedBadge == true then rec.hasVerified = true end
        end
        if type(det.Product) == "table" and rec.robuxPrice == nil and not rec.noResellers then
            if det.Product.IsPublicDomain == true and not rec.isLimited then
                rec.robuxPrice, rec.isForSale = 0, true
            elseif det.Product.IsForSale == true and type(det.Product.PriceInRobux) == "number" then
                rec.robuxPrice, rec.isForSale = det.Product.PriceInRobux, true
            end
        end
        if type(det.Items) == "table" then
            for _, sub in ipairs(det.Items) do
                if sub.Type == "Asset" and tonumber(sub.Id) then
                    local subId = math.floor(tonumber(sub.Id))
                    assetToBundleCache[subId], bundleComponentMap[subId] = bId, bId
                end
            end
        end
    end
    return rec
end

local function resolveBundleForComponentAsset(assetId, preferredBundleType, sessionCheck)
    local numId = tonumber(assetId)
    if not numId or numId <= 0 then return nil end
    numId = math.floor(numId)
    if assetToBundleCache[numId] ~= nil then
        local cachedBid = assetToBundleCache[numId]
        return cachedBid and bundleMetaCache[cachedBid] or nil
    end

    local res = fetchCatalogJson(string.format("/v1/assets/%d/bundles?limit=10&sortOrder=Asc", numId), sessionCheck)
    if not res then return nil end

    if type(res.data) == "table" and #res.data > 0 then
        local chosen, matched = res.data[1], false
        if preferredBundleType then
            for _, b in ipairs(res.data) do
                if b.bundleType == preferredBundleType then chosen, matched = b, true; break end
            end
            if not matched and preferredBundleType == "DynamicHead" then
                for _, b in ipairs(res.data) do
                    if b.bundleType == "BodyParts" then chosen = b; break end
                end
            end
        end

        local bId = tonumber(chosen.id)
        if bId and bId > 0 then
            bId = math.floor(bId)
            if bundleMetaCache[bId] then
                assetToBundleCache[numId], bundleComponentMap[numId] = bId, bId
                return bundleMetaCache[bId]
            end

            local isLimited = hasLimitedRestriction(chosen.itemRestrictions)
            local price, isForSale, noResellers = nil, false, false
            if type(chosen.collectibleItemDetail) == "table" then
                local cd = chosen.collectibleItemDetail
                local cp = tonumber(cd.lowestPrice) or tonumber(cd.lowestResalePrice) or (cd.saleStatus == "OnSale" and tonumber(cd.price)) or nil
                if cp and cp >= 0 then price, isForSale = cp, true
                elseif isLimited and cd.saleStatus ~= "OnSale" then noResellers = true end
            end
            if price == nil and not noResellers and type(chosen.product) == "table" then
                local pr = chosen.product
                if pr.isPublicDomain == true and not isLimited then price, isForSale = 0, true
                elseif pr.isForSale == true and type(pr.priceInRobux) == "number" then price, isForSale = pr.priceInRobux, true end
            end

            local creatorName, hasVerified = "Roblox", false
            if type(chosen.creator) == "table" then
                creatorName = chosen.creator.name or creatorName
                hasVerified = (chosen.creator.hasVerifiedBadge == true)
            end

            local rec = {
                bundleId = bId,
                name = chosen.name or ("Bundle #" .. bId),
                bundleType = chosen.bundleType or preferredBundleType or "BodyParts",
                creatorName = creatorName,
                hasVerified = hasVerified,
                robuxPrice = price,
                isForSale = isForSale,
                isLimited = isLimited,
                noResellers = noResellers,
                isCollectible = isLimited
            }
            assetToBundleCache[numId], bundleComponentMap[numId] = bId, bId
            cacheBundleDetailsFromEngine(bId, rec, sessionCheck)
            bundleMetaCache[bId] = rec
            return rec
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

    local parsed = nil
    if AES and AES.GetItemDetails then
        local okAes, aesInfo = pcall(function() return AES:GetItemDetails(numId, Enum.AvatarItemType.Asset) end)
        if okAes and type(aesInfo) == "table" then parsed = parseAesItemDetails(aesInfo, fallbackName) end
    end
    if not parsed or not parsed.name or not parsed.priceResolved then
        local okMps, mpsInfo = pcall(function() return Svc.MarketplaceService:GetProductInfo(numId, Enum.InfoType.Asset) end)
        if okMps and type(mpsInfo) == "table" then
            local mpsParsed = parseMpsProductInfo(mpsInfo, fallbackName)
            if not parsed or (not parsed.priceResolved and mpsParsed) then
                if parsed and mpsParsed then
                    mpsParsed.name = parsed.name or mpsParsed.name
                end
                parsed = mpsParsed
            elseif mpsParsed then
                parsed.name = parsed.name or mpsParsed.name
                if parsed.creatorName == "Roblox" and mpsParsed.creatorName ~= "Roblox" then
                    parsed.creatorName, parsed.hasVerified = mpsParsed.creatorName, mpsParsed.hasVerified
                end
            end
        end
    end
    releaseApiSlot()

    parsed = parsed or {
        name = fallbackName or ("Asset #" .. numId), creatorName = "Roblox", hasVerified = false,
        isForSale = false, robuxPrice = nil, isLimited = false, noResellers = false, isCollectible = false
    }
    if parsed.name then assetMetaCache[numId] = parsed end
    return parsed
end
F.fetchAssetMetadata = fetchAssetMetadata

F.enrichBundleMetadata = function(bInfo, sessionCheck)
    if not bInfo or bInfo.enriched then return bInfo end
    if bundleMetaCache[bInfo.bundleId] and bundleMetaCache[bInfo.bundleId].enriched then
        return bundleMetaCache[bInfo.bundleId]
    end
    if not acquireApiSlot(sessionCheck) then return bInfo end

    local parsed = nil
    if AES and AES.GetItemDetails then
        local okAes, aesInfo = pcall(function() return AES:GetItemDetails(bInfo.bundleId, Enum.AvatarItemType.Bundle) end)
        if okAes and type(aesInfo) == "table" then parsed = parseAesItemDetails(aesInfo, bInfo.name) end
    end
    if not parsed or not parsed.priceResolved then
        local okMps, mpsInfo = pcall(function() return Svc.MarketplaceService:GetProductInfo(bInfo.bundleId, Enum.InfoType.Bundle) end)
        if okMps and type(mpsInfo) == "table" then
            local mpsParsed = parseMpsProductInfo(mpsInfo, bInfo.name)
            if not parsed or not parsed.priceResolved then parsed = mpsParsed end
        end
    end
    releaseApiSlot()

    if parsed then
        bInfo.name, bInfo.creatorName = parsed.name or bInfo.name, parsed.creatorName or bInfo.creatorName
        if parsed.hasVerified then bInfo.hasVerified = true end
        bInfo.isForSale, bInfo.robuxPrice = parsed.isForSale, parsed.robuxPrice
        bInfo.isLimited, bInfo.noResellers, bInfo.isCollectible = parsed.isLimited, parsed.noResellers, parsed.isCollectible
    end
    bInfo.enriched = true
    bundleMetaCache[bInfo.bundleId] = bInfo
    return bInfo
end

local STANDALONE_ACC_TYPES = {
    Hat = "Hat", HatAccessory = "Hat", Hair = "Hair", HairAccessory = "Hair",
    Face = "Face Acc", FaceAccessory = "Face Acc", Neck = "Neck Acc", NeckAccessory = "Neck Acc",
    Shoulder = "Shoulder", ShoulderAccessory = "Shoulder", ShouldersAccessory = "Shoulder",
    Front = "Front Acc", FrontAccessory = "Front Acc", Back = "Back Acc", BackAccessory = "Back Acc",
    Waist = "Waist Acc", WaistAccessory = "Waist Acc",
    TShirt = "3D T-Shirt", TShirtAccessory = "3D T-Shirt", Shirt = "3D Shirt", ShirtAccessory = "3D Shirt",
    Pants = "3D Pants", PantsAccessory = "3D Pants", Jacket = "3D Jacket", JacketAccessory = "3D Jacket",
    Sweater = "3D Sweater", SweaterAccessory = "3D Sweater", Shorts = "3D Shorts", ShortsAccessory = "3D Shorts",
    DressSkirt = "3D Dress/Skirt", DressSkirtAccessory = "3D Dress/Skirt"
}

local BUNDLE_COMP_TYPES = {
    DynamicHead = "DynamicHead", Head = "DynamicHead",
    Eyebrow = "DynamicHead", EyebrowAccessory = "DynamicHead",
    Eyelash = "DynamicHead", EyelashAccessory = "DynamicHead", MoodAnimation = "DynamicHead",
    LeftShoe = "Shoes", LeftShoeAccessory = "Shoes", RightShoe = "Shoes", RightShoeAccessory = "Shoes",
    Torso = "BodyParts", LeftArm = "BodyParts", RightArm = "BodyParts", LeftLeg = "BodyParts", RightLeg = "BodyParts",
    IdleAnimation = "AvatarAnimations", WalkAnimation = "AvatarAnimations", RunAnimation = "AvatarAnimations",
    JumpAnimation = "AvatarAnimations", FallAnimation = "AvatarAnimations", ClimbAnimation = "AvatarAnimations",
    SwimAnimation = "AvatarAnimations"
}

local BUNDLE_CAT_LABELS = {
    BodyParts = "Body Bundle", DynamicHead = "Dynamic Head Bundle",
    AvatarAnimations = "Animation Pack", Shoes = "3D Shoes Bundle"
}

F.collectPlayerOutfitEntries = function(targetPlr, isMySessionActive)
    if not targetPlr then return nil end
    local standaloneList, bundleCompQueue, faceCandidates, emoteList = {}, {}, {}, {}
    local seenAssets, seenBundles = {}, {}

    local function pushStandalone(idVal, catLabel, initName, prio)
        local n = tonumber(idVal)
        if n and n > 0 then
            n = math.floor(n)
            if not seenAssets[n] then
                seenAssets[n] = true
                standaloneList[#standaloneList + 1] = {
                    kind = "Asset", id = n, category = catLabel, initialName = initName, priority = prio or 1
                }
            end
        end
    end

    local function pushBundleComp(idVal, prefType, initName, fallbackCat)
        if idVal == nil then return end
        for tok in tostring(idVal):gmatch("(%d+)") do
            local n = tonumber(tok)
            if n and n > 0 then
                n = math.floor(n)
                if not seenAssets[n] then
                    seenAssets[n] = true
                    bundleCompQueue[#bundleCompQueue + 1] = {
                        id = n, prefType = prefType, initialName = initName, fallbackCat = fallbackCat
                    }
                end
            end
        end
    end

    local desc = nil
    if acquireApiSlot(isMySessionActive) then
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
                local bPref = BUNDLE_COMP_TYPES[fullKey] or BUNDLE_COMP_TYPES[accTypeName]
                if bPref then
                    local fbCat = (accTypeName == "LeftShoe" or fullKey == "LeftShoeAccessory") and "3D Shoes" or nil
                    pushBundleComp(accId, bPref, nil, fbCat)
                else
                    pushStandalone(accId, STANDALONE_ACC_TYPES[fullKey] or STANDALONE_ACC_TYPES[accTypeName] or accTypeName, nil, 1)
                end
            end
        end)

        local function parseCsv(csv, label)
            if type(csv) ~= "string" then return end
            for tok in csv:gmatch("(%d+)") do pushStandalone(tonumber(tok), label, nil, 1) end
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

        local faceNum = tonumber(desc.Face)
        if faceNum and faceNum > 0 then faceCandidates[#faceCandidates + 1] = { id = math.floor(faceNum), name = nil } end

        pushBundleComp(desc.Head, "DynamicHead", nil, "Head")
        pushBundleComp(desc.Torso, "BodyParts")
        pushBundleComp(desc.RightArm, "BodyParts")
        pushBundleComp(desc.LeftArm, "BodyParts")
        pushBundleComp(desc.RightLeg, "BodyParts")
        pushBundleComp(desc.LeftLeg, "BodyParts")
        pushBundleComp(desc.MoodAnimation, "DynamicHead")
        pushBundleComp(desc.IdleAnimation, "AvatarAnimations")
        pushBundleComp(desc.WalkAnimation, "AvatarAnimations")
        pushBundleComp(desc.RunAnimation, "AvatarAnimations")
        pushBundleComp(desc.JumpAnimation, "AvatarAnimations")
        pushBundleComp(desc.FallAnimation, "AvatarAnimations")
        pushBundleComp(desc.ClimbAnimation, "AvatarAnimations")
        pushBundleComp(desc.SwimAnimation, "AvatarAnimations")

        pcall(function()
            local allEmotes = desc:GetEmotes() or {}
            local equipped = desc:GetEquippedEmotes() or {}
            if #equipped > 0 then
                table.sort(equipped, function(a, b) return (tonumber(a.Slot) or 99) < (tonumber(b.Slot) or 99) end)
                for _, eq in ipairs(equipped) do
                    local idTbl = eq.Name and allEmotes[eq.Name]
                    local eid = (type(idTbl) == "table" and idTbl[1]) or (type(idTbl) == "number" and idTbl) or nil
                    local cleanEid = eid and tonumber(eid) and math.floor(tonumber(eid)) or 0
                    if cleanEid > 0 and not seenAssets[cleanEid] then
                        seenAssets[cleanEid] = true
                        emoteList[#emoteList + 1] = {
                            kind = "Asset", id = cleanEid,
                            category = "Emote (Slot " .. tostring(eq.Slot or "?") .. ")", initialName = eq.Name
                        }
                    end
                end
            else
                local emoteNames = {}
                for eName in pairs(allEmotes) do emoteNames[#emoteNames + 1] = eName end
                table.sort(emoteNames)
                for idx, eName in ipairs(emoteNames) do
                    local idTbl = allEmotes[eName]
                    local eid = (type(idTbl) == "table" and idTbl[1]) or (type(idTbl) == "number" and idTbl) or nil
                    local cleanEid = eid and tonumber(eid) and math.floor(tonumber(eid)) or 0
                    if cleanEid > 0 and not seenAssets[cleanEid] then
                        seenAssets[cleanEid] = true
                        emoteList[#emoteList + 1] = {
                            kind = "Asset", id = cleanEid,
                            category = "Emote #" .. tostring(idx), initialName = eName
                        }
                    end
                end
            end
        end)
    end

    if isMySessionActive and not isMySessionActive() then return nil end

    local resolvedBundles = {}
    for _, comp in ipairs(bundleCompQueue) do
        if isMySessionActive and not isMySessionActive() then return nil end
        local bInfo = resolveBundleForComponentAsset(comp.id, comp.prefType, isMySessionActive)
        if bInfo then
            if not seenBundles[bInfo.bundleId] then
                seenBundles[bInfo.bundleId] = true
                resolvedBundles[#resolvedBundles + 1] = {
                    kind = "Bundle", id = bInfo.bundleId,
                    category = BUNDLE_CAT_LABELS[bInfo.bundleType] or "Bundle",
                    initialName = bInfo.name, bundleInfo = bInfo
                }
            end
        elseif comp.fallbackCat then
            standaloneList[#standaloneList + 1] = {
                kind = "Asset", id = comp.id, category = comp.fallbackCat,
                initialName = comp.initialName, priority = 3
            }
        end
    end

    local resolvedFaces = {}
    for _, fc in ipairs(faceCandidates) do
        if isMySessionActive and not isMySessionActive() then return nil end
        if not seenAssets[fc.id] then
            seenAssets[fc.id] = true
            local fMeta = fetchAssetMetadata(fc.id, fc.name, isMySessionActive)
            if isMySessionActive and not isMySessionActive() then return nil end

            local parentBid = bundleComponentMap[fc.id]
            if fMeta and (fMeta.isForSale or fMeta.isLimited) then
                resolvedFaces[#resolvedFaces + 1] = {
                    kind = "Asset", id = fc.id, category = "Classic Face", initialName = fMeta.name or fc.name
                }
            elseif not (parentBid and seenBundles[parentBid]) then
                local fBundle = resolveBundleForComponentAsset(fc.id, "BodyParts", isMySessionActive)
                if fBundle then
                    if not seenBundles[fBundle.bundleId] then
                        seenBundles[fBundle.bundleId] = true
                        resolvedBundles[#resolvedBundles + 1] = {
                            kind = "Bundle", id = fBundle.bundleId,
                            category = BUNDLE_CAT_LABELS[fBundle.bundleType] or "Bundle",
                            initialName = fBundle.name, bundleInfo = fBundle
                        }
                    end
                else
                    resolvedFaces[#resolvedFaces + 1] = {
                        kind = "Asset", id = fc.id, category = "Classic Face",
                        initialName = (fMeta and fMeta.name) or fc.name
                    }
                end
            end
        end
    end

    if isMySessionActive and not isMySessionActive() then return nil end

    table.sort(standaloneList, function(a, b) return (a.priority or 1) < (b.priority or 1) end)

    local finalEntries, uncachedAssets, uncachedBundles = {}, {}, {}
    local function appendEntry(e)
        finalEntries[#finalEntries + 1] = e
        if e.kind == "Bundle" then
            if not (e.bundleInfo and e.bundleInfo.enriched) then uncachedBundles[#uncachedBundles + 1] = e.id end
        elseif not assetMetaCache[e.id] then
            uncachedAssets[#uncachedAssets + 1] = e.id
        end
    end

    for _, v in ipairs(standaloneList) do appendEntry(v) end
    for _, v in ipairs(resolvedFaces) do appendEntry(v) end
    for _, v in ipairs(resolvedBundles) do appendEntry(v) end
    for _, v in ipairs(emoteList) do appendEntry(v) end

    if #uncachedAssets > 0 then
        batchPrefetchMetadata(uncachedAssets, Enum.AvatarItemType.Asset, assetMetaCache, isMySessionActive)
    end
    if #uncachedBundles > 0 then
        batchPrefetchMetadata(uncachedBundles, Enum.AvatarItemType.Bundle, bundleMetaCache, isMySessionActive)
        for _, e in ipairs(finalEntries) do
            if e.kind == "Bundle" and bundleMetaCache[e.id] then
                e.bundleInfo = bundleMetaCache[e.id]
                e.initialName = e.bundleInfo.name or e.initialName
            end
        end
    end

    return finalEntries
end

track({
    Disconnect = function()
        table.clear(metaTaskQueue)
        apiBusy = false
        if inspectUnlockedByHub then
            inspectUnlockedByHub = false
            pcall(function() Svc.GuiService:SetInspectMenuEnabled(false) end)
        end
    end
})

return true
