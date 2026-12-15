local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

local MatService = nil
pcall(function()
    local raw = game:GetService("MaterialService")
    MatService = (cloneref and cloneref(raw)) or raw
end)

local StatsService = nil
pcall(function()
    local raw = game:GetService("Stats")
    StatsService = (cloneref and cloneref(raw)) or raw
end)

local SoundSvc = nil
pcall(function()
    local raw = game:GetService("SoundService")
    SoundSvc = (cloneref and cloneref(raw)) or raw
end)

local getHiddenProp = (type(gethiddenproperty) == "function" and gethiddenproperty)
    or (type(get_hidden_prop) == "function" and set_hidden_prop and gethiddenproperty)
    or (type(get_hidden_prop) == "function" and get_hidden_prop)
    or nil

local setHiddenProp = (type(sethiddenproperty) == "function" and sethiddenproperty)
    or (type(set_hidden_prop) == "function" and set_hidden_prop)
    or nil

local function getPropSafe(inst, prop)
    if not inst then return false, nil end
    if getHiddenProp then
        local okH, valH = pcall(getHiddenProp, inst, prop)
        if okH and valH ~= nil then
            return true, valH
        end
    end
    local ok, val = pcall(function() return inst[prop] end)
    if ok and val ~= nil then
        return true, val
    end
    return false, nil
end

local function setPropSafe(inst, prop, val)
    if not inst or val == nil then return false end
    if setHiddenProp then
        local okH = pcall(setHiddenProp, inst, prop, val)
        if okH then return true end
    end
    local ok = pcall(function() inst[prop] = val end)
    return ok
end

local PREF_FILE = tostring(S.SAVE_FOLDER or "DiLHub_CP") .. "/PotatoFPS_Pref.json"

local function readSavedFpsPref()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
    local ok, raw = pcall(function()
        if isfile(PREF_FILE) then return readfile(PREF_FILE) end
        return nil
    end)
    if not ok or type(raw) ~= "string" or raw == "" then return false end
    local okDec, data = pcall(function() return Svc.HttpService:JSONDecode(raw) end)
    return (okDec and type(data) == "table" and data.enabled == true) or false
end

local function writeSavedFpsPref(enabledBool)
    if type(writefile) ~= "function" then return end
    pcall(function()
        local folder = tostring(S.SAVE_FOLDER or "DiLHub_CP")
        if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(folder) then
            makefolder(folder)
        end
        writefile(PREF_FILE, Svc.HttpService:JSONEncode({ enabled = (enabledBool == true) }))
    end)
end

local function getMemoryMb()
    if not StatsService then return nil end
    local ok, mb = pcall(function() return StatsService:GetTotalMemoryUsageMb() end)
    if ok and type(mb) == "number" and mb > 0 then
        return math.floor(mb + 0.5)
    end
    return nil
end

local function isOtherServerPlayer(p)
    if not p or not S.player then return false end
    local ok, res = pcall(function()
        return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and res == true
end

local function fallbackIsSignboardPart(obj)
    if F.isSignboardOrGuiPart and F.isSignboardOrGuiPart(obj) then
        return true
    end
    local curr = obj
    while curr and curr ~= Svc.Workspace do
        local n = curr.Name:lower()
        if n:find("board") or n:find("sign") or n:find("papan") or n:find("plang")
            or n:find("leaderboard") or n:find("list") or n:find("display") or n:find("menu")
            or n:find("petunjuk") or n:find("arah") or n:find("kode") or n:find("clue")
            or n:find("arrow") or n:find("panah") or n:find("guide") or n:find("aturan")
            or n:find("rules") or n:find("banner") or n:find("poster") or n:find("info") then
            return true
        end
        curr = curr.Parent
    end
    return false
end

local function fallbackIsCheckpointPart(obj)
    if F.isInsideCheckpointContainer then
        return F.isInsideCheckpointContainer(obj)
    end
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

local function classifyCharacterRelation(inst, memo)
    local myChar = S.player.Character
    if myChar and (inst == myChar or inst:IsDescendantOf(myChar)) then
        return 1, myChar
    end
    local chain = {}
    local curr = inst and inst.Parent
    local rel = 0
    local ownerModel = nil
    while curr and curr ~= Svc.Workspace do
        local cached = memo[curr]
        if cached ~= nil then
            rel = cached.rel
            ownerModel = cached.model
            break
        end
        chain[#chain + 1] = curr
        if curr.ClassName == "Model" then
            if Svc.Players:GetPlayerFromCharacter(curr) ~= nil then
                rel = (curr == myChar) and 1 or 2
                ownerModel = curr
                break
            elseif curr:FindFirstChildOfClass("Humanoid") ~= nil or curr:FindFirstChildOfClass("AnimationController") ~= nil then
                rel = 3
                ownerModel = curr
                break
            end
        end
        curr = curr.Parent
    end
    local entry = { rel = rel, model = ownerModel }
    for i = 1, #chain do
        memo[chain[i]] = entry
    end
    return rel, ownerModel
end

local origAtmospheres = setmetatable({}, { __mode = "k" })

local function neutralizeAtmosphere(atm, destroyNow)
    if not atm or atm.ClassName ~= "Atmosphere" then return end
    if not destroyNow and origAtmospheres[atm] == nil then
        origAtmospheres[atm] = {
            Density = atm.Density,
            Haze = atm.Haze,
            Glare = atm.Glare
        }
    end
    pcall(function()
        atm.Density = 0
        atm.Haze = 0
        atm.Glare = 0
    end)
    if destroyNow then
        origAtmospheres[atm] = nil
        pcall(function() atm:Destroy() end)
    end
end

local function syncAtmospheres()
    if S.fpsBoosted then
        for _, v in ipairs(Svc.Lighting:GetDescendants()) do
            if v.ClassName == "Atmosphere" then
                neutralizeAtmosphere(v, true)
            end
        end
        table.clear(origAtmospheres)
    elseif S.fullbrightEnabled then
        for _, v in ipairs(Svc.Lighting:GetDescendants()) do
            if v.ClassName == "Atmosphere" then
                neutralizeAtmosphere(v, false)
            end
        end
    else
        for atm, orig in pairs(origAtmospheres) do
            if atm and atm.Parent then
                pcall(function()
                    atm.Density = orig.Density
                    atm.Haze = orig.Haze
                    atm.Glare = orig.Glare
                end)
            end
        end
        table.clear(origAtmospheres)
    end
end
F.syncAtmospheres = syncAtmospheres

local fpsTables = {
    purgeVfx = {
        ParticleEmitter = 1,
        Trail = 1,
        Sparkles = 1,
        Smoke = 1,
        Fire = 1,
        Explosion = 1,
        Atmosphere = 1,
        Clouds = 1,
        BloomEffect = 1,
        BlurEffect = 1,
        DepthOfFieldEffect = 1,
        SunRaysEffect = 1,
        ForceField = 1,
        PointLight = 1,
        SpotLight = 1,
        SurfaceLight = 1,
        TerrainDetail = 1,
        EchoSoundEffect = 1,
        ReverbSoundEffect = 1,
        EqualizerSoundEffect = 1,
        ChorusSoundEffect = 1,
        CompressorSoundEffect = 1,
        DistortionSoundEffect = 1,
        FlangeSoundEffect = 1,
        PitchShiftSoundEffect = 1,
        TremoloSoundEffect = 1,
        Highlight = 2,
        ColorCorrectionEffect = 3,
        Beam = 4
    },
    basePart = {
        Part = true,
        MeshPart = true,
        UnionOperation = true,
        IntersectOperation = true,
        WedgePart = true,
        CornerWedgePart = true,
        TrussPart = true,
        SpawnLocation = true,
        Seat = true,
        VehicleSeat = true,
        SkateboardPlatform = true,
        FlagStand = true
    },
    csgPart = {
        UnionOperation = true,
        IntersectOperation = true
    },
    nonFoliagePart = {
        SpawnLocation = true,
        Seat = true,
        VehicleSeat = true,
        TrussPart = true,
        SkateboardPlatform = true,
        FlagStand = true
    },
    playerAvatarStrip = {
        Accessory = true,
        Hat = true,
        CharacterMesh = true,
        Shirt = true,
        Pants = true,
        ShirtGraphic = true,
        WrapLayer = true,
        WrapTarget = true
    },
    npcClothingStrip = {
        CharacterMesh = true,
        Shirt = true,
        Pants = true,
        ShirtGraphic = true,
        WrapLayer = true,
        WrapTarget = true
    },
    meshObj = {
        SpecialMesh = true,
        FileMesh = true
    },
    streamTarget = {
        Part = true,
        MeshPart = true,
        UnionOperation = true,
        IntersectOperation = true,
        WedgePart = true,
        CornerWedgePart = true,
        TrussPart = true,
        SpawnLocation = true,
        Seat = true,
        VehicleSeat = true,
        SkateboardPlatform = true,
        FlagStand = true,
        Accessory = true,
        Hat = true,
        CharacterMesh = true,
        Shirt = true,
        Pants = true,
        ShirtGraphic = true,
        WrapLayer = true,
        WrapTarget = true,
        SurfaceAppearance = true,
        SpecialMesh = true,
        FileMesh = true,
        Texture = true,
        Decal = true,
        MaterialVariant = true,
        Sky = true,
        Sound = true,
        BillboardGui = true,
        SurfaceGui = true,
        Humanoid = true,
        VideoFrame = true
    },
    foliageWords = {
        "leaf", "leaves", "foliage", "daun", "bush", "semak", "grass", "rumput",
        "fern", "ilalang", "lalang", "weed", "vine", "moss", "lumut", "flower",
        "bunga", "petal", "kelopak", "shrub", "hedge", "ivy", "ranting", "twig",
        "canopy", "pineneedle", "dandelion", "sakura", "mushroom", "jamur",
        "pebble", "kerikil", "debris", "ornament", "hiasan", "decor", "lantern",
        "lentera", "icicle", "firefly", "butterfly", "cobweb", "spiderweb",
        "seaweed", "coral"
    },
    treeWords = {
        "tree", "pohon", "pine", "cemara", "sakura", "palm", "kelapa", "bamboo",
        "bambu", "plant", "tanaman", "forest", "hutan"
    },
    camWeatherWords = {
        "rain", "snow", "weather", "fog", "mist", "wind", "cloud", "dust",
        "storm", "hujan", "salju", "kabut", "awan", "vignette", "blur"
    },
    keepGameplayWords = {
        "kill", "lava", "laser", "trap", "damage", "dmg", "hurt", "dead",
        "tele", "portal", "pad", "zone", "trigger", "sensor", "stage", "cp",
        "pos", "check", "summit", "puncak", "spawn", "finish", "goal", "waypoint",
        "aoe", "telegraph", "warning", "danger", "indicator", "marker", "circle",
        "ring", "reticle", "attack", "hitbox", "skill", "projectile", "orb",
        "chest", "loot", "drop", "crate", "treasure", "reward", "key", "door",
        "gate", "lever", "switch", "button", "puzzle", "altar", "shrine", "crystal"
    }
}

local function isFlatSignShape(part)
    local sx, sy, sz = part.Size.X, part.Size.Y, part.Size.Z
    local minDim = math.min(sx, sy, sz)
    local maxDim = math.max(sx, sy, sz)
    local midDim = (sx + sy + sz) - minDim - maxDim
    return (minDim <= 0.65 and midDim >= 1.0 and maxDim <= 8.5)
end

local function hasGameplayKeywordInChain(inst)
    local curr = inst
    local depth = 0
    while curr and curr ~= Svc.Workspace and depth < 4 do
        local n = curr.Name:lower()
        for i = 1, #fpsTables.keepGameplayWords do
            if n:find(fpsTables.keepGameplayWords[i], 1, true) then
                return true
            end
        end
        curr = curr.Parent
        depth = depth + 1
    end
    return false
end

local function hasTreeKeywordInChain(inst)
    local curr = inst
    local depth = 0
    while curr and curr ~= Svc.Workspace and depth < 4 do
        local n = curr.Name:lower()
        for i = 1, #fpsTables.treeWords do
            if n:find(fpsTables.treeWords[i], 1, true) then
                return true
            end
        end
        for i = 1, #fpsTables.foliageWords do
            if n:find(fpsTables.foliageWords[i], 1, true) then
                return true
            end
        end
        curr = curr.Parent
        depth = depth + 1
    end
    return false
end

local function isProtectedInteractivePart(part)
    if not part then return true end
    if part:FindFirstChildOfClass("TouchTransmitter")
        or part:FindFirstChildWhichIsA("ProximityPrompt", true)
        or part:FindFirstChildWhichIsA("ClickDetector", true)
        or part:FindFirstChildWhichIsA("SurfaceGui", true)
        or part:FindFirstChildWhichIsA("BillboardGui", true)
        or part:FindFirstChildWhichIsA("Script", true)
        or part:FindFirstChildWhichIsA("LocalScript", true) then
        return true
    end
    if part:FindFirstChildOfClass("Decal") and (isFlatSignShape(part) or (not part.CanCollide and part.Transparency >= 0.85 and not hasTreeKeywordInChain(part))) then
        return true
    end
    if hasGameplayKeywordInChain(part) then
        return true
    end
    return fallbackIsSignboardPart(part) or fallbackIsCheckpointPart(part)
end

local function isCameraWeatherPart(part)
    local cam = Svc.Workspace.CurrentCamera
    if not cam or not part:IsDescendantOf(cam) then return false end
    if part.CanCollide or isProtectedInteractivePart(part) then return false end
    if part.Transparency >= 0.75 then return true end
    local curr = part
    while curr and curr ~= cam do
        local n = curr.Name:lower()
        for i = 1, #fpsTables.camWeatherWords do
            if n:find(fpsTables.camWeatherWords[i], 1, true) then
                return true
            end
        end
        curr = curr.Parent
    end
    return false
end

local function isFoliageOrDecorPart(part, origMat)
    if not part or part.CanCollide or not part.Anchored then return false end
    if fpsTables.nonFoliagePart[part.ClassName] then return false end
    if isCameraWeatherPart(part) then return true end
    if part.Transparency >= 0.88 then return false end
    if isProtectedInteractivePart(part) then return false end

    if origMat == Enum.Material.LeafyGrass or origMat == Enum.Material.Grass then
        return true
    end

    local sm = part:FindFirstChildOfClass("SpecialMesh")
    if sm then
        local smName = sm.Name:lower()
        for i = 1, #fpsTables.foliageWords do
            if smName:find(fpsTables.foliageWords[i], 1, true) then
                return true
            end
        end
    end

    local curr = part
    local depth = 0
    local inTreeModel = false
    while curr and curr ~= Svc.Workspace and depth < 4 do
        local n = curr.Name:lower()
        for i = 1, #fpsTables.foliageWords do
            if n:find(fpsTables.foliageWords[i], 1, true) then
                return true
            end
        end
        if curr ~= part then
            for i = 1, #fpsTables.treeWords do
                if n:find(fpsTables.treeWords[i], 1, true) then
                    inTreeModel = true
                    break
                end
            end
        end
        curr = curr.Parent
        depth = depth + 1
    end

    if inTreeModel and (part.ClassName == "MeshPart" or sm ~= nil) then
        local isDouble = false
        if part.ClassName == "MeshPart" then
            pcall(function() isDouble = part.DoubleSided end)
        end
        if isDouble or sm ~= nil or part.Transparency > 0.01 or origMat == Enum.Material.Fabric then
            return true
        end
    end

    return false
end

local function shouldPreserveDecalOrSign(inst)
    local parent = inst and inst.Parent
    if not parent then return false end
    if fallbackIsSignboardPart(parent) or fallbackIsCheckpointPart(parent) then return true end
    if parent:FindFirstChildOfClass("SurfaceGui") or parent:FindFirstChildOfClass("BillboardGui") then return true end
    if hasGameplayKeywordInChain(inst) then return true end

    local n = (inst.Name .. " " .. parent.Name):lower()
    if n:find("sign") or n:find("arrow") or n:find("panah") or n:find("cp") or n:find("pos")
        or n:find("stage") or n:find("number") or n:find("guide") or n:find("map") or n:find("info")
        or n:find("kode") or n:find("clue") or n:find("papan") or n:find("arah") or n:find("rune") then
        return true
    end

    if inst.ClassName == "Decal" and fpsTables.basePart[parent.ClassName] then
        if isFlatSignShape(parent) then
            return true
        end
        if not parent.CanCollide and parent.Transparency >= 0.85 and not hasTreeKeywordInChain(parent) then
            return true
        end
    end
    return false
end

local function shouldPreserveMeshTexture(inst)
    local checkPart = fpsTables.basePart[inst.ClassName] and inst or inst.Parent
    if not checkPart then return false end
    if fallbackIsSignboardPart(checkPart) or fallbackIsCheckpointPart(checkPart) then return true end
    if checkPart:FindFirstChildOfClass("SurfaceGui") or checkPart:FindFirstChildOfClass("BillboardGui") then return true end
    return false
end

local function shouldPreserveBeam(inst)
    local parent = inst and inst.Parent
    if not parent then return false end
    if hasGameplayKeywordInChain(inst) then return true end
    return fallbackIsCheckpointPart(parent) or fallbackIsSignboardPart(parent)
end

local fpsState = {
    busy = false,
    zoneSweeping = false,
    streamWorkerActive = false,
    purgedCount = 0,
    foliagePurged = 0,
    accPurged = 0,
    lastSweepPos = nil,
    savedEngine = nil,
    streamQueue = {},
    queuedSet = setmetatable({}, { __mode = "k" }),
    processedSet = setmetatable({}, { __mode = "k" }),
    purgedSet = setmetatable({}, { __mode = "k" }),
    culledChars = setmetatable({}, { __mode = "k" }),
    detachedMatVariants = {},
    charConns = {},
    origParts = setmetatable({}, { __mode = "k" }),
    origSpecialMeshes = setmetatable({}, { __mode = "k" }),
    origSkies = setmetatable({}, { __mode = "k" }),
    origSounds = setmetatable({}, { __mode = "k" }),
    origHumanoids = setmetatable({}, { __mode = "k" }),
    origGuis = setmetatable({}, { __mode = "k" }),
    origVideos = setmetatable({}, { __mode = "k" })
}

local function syncFpsButtonVisual()
    if UI.fpsBtn and UI.fpsBtn.Parent and F.formatToggleText then
        UI.fpsBtn.Text = F.formatToggleText("🥔 Boost FPS (Potato)", S.fpsBoosted == true)
    end
end

local function isHubProtectedInstance(v)
    if not v then return true end
    if v == S.spectateHighlight then return true end
    if UI.gui and (v == UI.gui or v:IsDescendantOf(UI.gui)) then return true end
    if UI.espContainer and (v == UI.espContainer or v:IsDescendantOf(UI.espContainer)) then return true end
    return false
end

local function silenceHumanoidOverhead(hum)
    if not hum or hum.Parent == nil then return end
    if fpsState.origHumanoids[hum] == nil then
        fpsState.origHumanoids[hum] = {
            dispType = hum.DisplayDistanceType,
            healthType = hum.HealthDisplayType,
            nameDist = hum.NameDisplayDistance,
            healthDist = hum.HealthDisplayDistance
        }
    end
    pcall(function()
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
        hum.NameDisplayDistance = 0
        hum.HealthDisplayDistance = 0
    end)
end

local function potatoPlayerLimbPart(part, chrModel)
    if not part or part.Parent == nil then return end
    local cls = part.ClassName
    local rec = fpsState.origParts[part]
    if rec == nil then
        rec = {
            Material = part.Material,
            Reflectance = part.Reflectance,
            CastShadow = part.CastShadow,
            CanCollide = part.CanCollide,
            CanTouch = part.CanTouch,
            CanQuery = part.CanQuery
        }
        fpsState.origParts[part] = rec
    end
    pcall(function()
        part.Material = Enum.Material.SmoothPlastic
        part.Reflectance = 0
        part.CastShadow = false
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        if chrModel and fpsState.culledChars[chrModel] == true and part.Name ~= "HumanoidRootPart" then
            part.LocalTransparencyModifier = 1
        end
    end)
    if cls == "MeshPart" then
        pcall(function()
            if rec.TextureID == nil then
                rec.TextureID = part.TextureID
            end
            part.TextureID = ""
        end)
        pcall(function()
            if part.DoubleSided then
                if rec.DoubleSided == nil then
                    rec.DoubleSided = true
                end
                part.DoubleSided = false
            end
        end)
        pcall(function()
            if rec.RenderFidelity == nil then
                local okRf, rf = getPropSafe(part, "RenderFidelity")
                if okRf then
                    rec.RenderFidelity = rf
                end
            end
            setPropSafe(part, "RenderFidelity", Enum.RenderFidelity.Performance)
        end)
    end
end

local function potatoNpcPart(part)
    if not part or part.Parent == nil then return end
    local cls = part.ClassName
    local rec = fpsState.origParts[part]
    if rec == nil then
        rec = {
            Material = part.Material,
            Reflectance = part.Reflectance,
            CastShadow = part.CastShadow
        }
        fpsState.origParts[part] = rec
    end
    pcall(function()
        part.Material = Enum.Material.SmoothPlastic
        part.Reflectance = 0
        part.CastShadow = false
    end)
    if cls == "MeshPart" and not shouldPreserveMeshTexture(part) then
        pcall(function()
            if rec.TextureID == nil then
                rec.TextureID = part.TextureID
            end
            part.TextureID = ""
        end)
        pcall(function()
            if part.DoubleSided then
                if rec.DoubleSided == nil then
                    rec.DoubleSided = true
                end
                part.DoubleSided = false
            end
        end)
        pcall(function()
            if rec.RenderFidelity == nil then
                local okRf, rf = getPropSafe(part, "RenderFidelity")
                if okRf then
                    rec.RenderFidelity = rf
                end
            end
            setPropSafe(part, "RenderFidelity", Enum.RenderFidelity.Performance)
        end)
    elseif fpsTables.csgPart[cls] then
        pcall(function()
            if rec.RenderFidelity == nil then
                local okRf, rf = getPropSafe(part, "RenderFidelity")
                if okRf then
                    rec.RenderFidelity = rf
                end
            end
            setPropSafe(part, "RenderFidelity", Enum.RenderFidelity.Performance)
        end)
    end
end

local function hardPurgeVisualEffect(inst, deferredDestroy, kindTag)
    if not inst or inst.Parent == nil or isHubProtectedInstance(inst) then return false end
    if fpsState.purgedSet[inst] then return true end
    fpsState.purgedSet[inst] = true

    local cls = inst.ClassName
    pcall(function()
        if cls == "ParticleEmitter" then
            inst.Enabled = false
            inst.Rate = 0
            inst.Lifetime = NumberRange.new(0)
            inst.Speed = NumberRange.new(0)
            inst.Transparency = NumberSequence.new(1)
            inst:Clear()
            inst.Texture = ""
        elseif cls == "Trail" then
            inst.Enabled = false
            inst.Lifetime = 0
            inst.Transparency = NumberSequence.new(1)
            inst:Clear()
            inst.Texture = ""
        elseif cls == "Beam" then
            inst.Enabled = false
            inst.Transparency = NumberSequence.new(1)
            inst.Texture = ""
        elseif cls == "Explosion" then
            inst.Visible = false
        elseif cls == "Sparkles" or cls == "Smoke" or cls == "Fire" then
            inst.Enabled = false
        elseif cls == "Atmosphere" then
            inst.Density = 0
            inst.Haze = 0
            inst.Glare = 0
        elseif cls == "Clouds" or cls == "Highlight" or cls == "BloomEffect"
            or cls == "BlurEffect" or cls == "DepthOfFieldEffect"
            or cls == "SunRaysEffect" or cls == "ColorCorrectionEffect"
            or cls == "WrapLayer" or cls == "BillboardGui" or cls == "SurfaceGui" then
            inst.Enabled = false
        elseif cls == "ForceField" then
            inst.Visible = false
        elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
            inst.Enabled = false
            inst.Shadows = false
            inst.Brightness = 0
        elseif cls == "Decal" or cls == "Texture" then
            inst.Transparency = 1
            inst.Texture = ""
        elseif cls == "Shirt" then
            inst.ShirtTemplate = ""
        elseif cls == "Pants" then
            inst.PantsTemplate = ""
        elseif cls == "ShirtGraphic" then
            inst.Graphic = ""
        elseif cls == "Accessory" or cls == "Hat" then
            local h = inst:FindFirstChild("Handle")
            if h and fpsTables.basePart[h.ClassName] then
                h.Transparency = 1
                h.CanCollide = false
                h.CanTouch = false
                h.CanQuery = false
            end
        elseif fpsTables.basePart[cls] then
            inst.Transparency = 1
            inst.CanTouch = false
            inst.CanQuery = false
            if cls == "MeshPart" then
                inst.TextureID = ""
            end
        end
    end)

    if kindTag == "acc" then
        fpsState.accPurged = fpsState.accPurged + 1
    elseif kindTag == "foliage" then
        fpsState.foliagePurged = fpsState.foliagePurged + 1
    else
        fpsState.purgedCount = fpsState.purgedCount + 1
    end

    if deferredDestroy then
        task.defer(function()
            pcall(function()
                if inst and inst.Parent ~= nil and not isHubProtectedInstance(inst) then
                    inst:Destroy()
                end
            end)
        end)
    else
        pcall(function()
            if inst and inst.Parent ~= nil then
                inst:Destroy()
            end
        end)
    end
    return true
end

local function tryInstantPurgeByClass(v, cls, deferredDestroy)
    local mode = fpsTables.purgeVfx[cls]
    if not mode then return false end
    if isHubProtectedInstance(v) then return true end

    if mode == 1 or mode == 2 then
        return hardPurgeVisualEffect(v, deferredDestroy)
    elseif mode == 3 then
        local okB, br = pcall(function() return v.Brightness end)
        if not okB or br > -0.5 then
            return hardPurgeVisualEffect(v, deferredDestroy)
        end
        return true
    elseif mode == 4 then
        if not shouldPreserveBeam(v) then
            return hardPurgeVisualEffect(v, deferredDestroy)
        end
        return true
    end
    return false
end

local function stripOtherCharacterAssets(chr, deferred)
    if not chr or chr.Parent == nil or not S.fpsBoosted then return end
    if S.player and chr == S.player.Character then return end

    for _, ch in ipairs(chr:GetChildren()) do
        if ch.Parent ~= nil then
            local c = ch.ClassName
            if fpsTables.playerAvatarStrip[c] then
                hardPurgeVisualEffect(ch, deferred, "acc")
            elseif c == "ForceField" then
                hardPurgeVisualEffect(ch, deferred)
            elseif c == "Humanoid" then
                silenceHumanoidOverhead(ch)
            elseif fpsTables.basePart[c] then
                potatoPlayerLimbPart(ch, chr)
            end
        end
    end

    for _, desc in ipairs(chr:GetDescendants()) do
        if desc.Parent ~= nil then
            local dc = desc.ClassName
            if fpsTables.playerAvatarStrip[dc] then
                hardPurgeVisualEffect(desc, deferred, "acc")
            elseif dc == "SurfaceAppearance" or dc == "Decal" or dc == "Texture"
                or dc == "BillboardGui" or dc == "SurfaceGui" then
                hardPurgeVisualEffect(desc, deferred, "acc")
            elseif dc == "Humanoid" then
                silenceHumanoidOverhead(desc)
            elseif fpsTables.meshObj[dc] then
                if fpsState.origSpecialMeshes[desc] == nil then
                    fpsState.origSpecialMeshes[desc] = desc.TextureId
                end
                pcall(function() desc.TextureId = "" end)
            elseif fpsTables.basePart[dc] then
                potatoPlayerLimbPart(desc, chr)
            else
                tryInstantPurgeByClass(desc, dc, deferred)
            end
        end
    end
end

local function setCharacterCulledState(chr, wantCull)
    if not chr or chr.Parent == nil then return end
    if (fpsState.culledChars[chr] == true) == wantCull then return end
    if wantCull then
        fpsState.culledChars[chr] = true
    else
        fpsState.culledChars[chr] = nil
    end
    local modVal = wantCull and 1 or 0
    for _, ch in ipairs(chr:GetChildren()) do
        if fpsTables.basePart[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then
            pcall(function() ch.LocalTransparencyModifier = modVal end)
        end
    end
end

local function getCurrentReferencePosition()
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if cam then
        return cam.CFrame.Position
    end
    local myHrp = F.getHRP(S.player)
    return myHrp and myHrp.Position or nil
end

local function updateCrowdDistanceCull()
    if not S.fpsBoosted or Hub.Alive == false then return end
    local refPos = getCurrentReferencePosition()
    if not refPos then return end

    local specUid = (S.activeSpectateTarget and S.activeSpectateTarget.UserId)
        or (S.spectatingPlayer and S.spectatingPlayer.UserId)
        or nil

    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if isOtherServerPlayer(p) then
            local chr = p.Character
            if chr and chr.Parent ~= nil then
                local uid = p.UserId
                if specUid and uid == specUid then
                    setCharacterCulledState(chr, false)
                else
                    local hrp = chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head")
                    if not hrp then
                        setCharacterCulledState(chr, false)
                    else
                        local isFr = (S.friendCache and S.friendCache[uid] == true)
                        local cullDist = isFr and 260 or 115
                        local showDist = isFr and 242 or 102
                        local dist = (hrp.Position - refPos).Magnitude
                        local wasCulled = (fpsState.culledChars[chr] == true)
                        local wantCull = wasCulled and (dist > showDist) or (dist > cullDist)
                        setCharacterCulledState(chr, wantCull)
                    end
                end
            end
        end
    end
end

local function unbindOtherPlayerTracker(p)
    local uid = p and p.UserId
    local list = uid and fpsState.charConns[uid]
    if list then
        for _, c in ipairs(list) do
            pcall(function() c:Disconnect() end)
        end
        fpsState.charConns[uid] = nil
    end
end

local function bindOtherPlayerTracker(p)
    if not isOtherServerPlayer(p) then return end
    local uid = p.UserId
    if fpsState.charConns[uid] then return end

    local conns = {}
    fpsState.charConns[uid] = conns

    table.insert(conns, p.CharacterAdded:Connect(function(newChr)
        if not S.fpsBoosted or Hub.Alive == false then return end
        task.delay(0.25, function()
            if Hub.Alive ~= false and S.fpsBoosted then
                stripOtherCharacterAssets(newChr, true)
                pcall(updateCrowdDistanceCull)
            end
        end)
        task.delay(1.5, function()
            if Hub.Alive ~= false and S.fpsBoosted then
                stripOtherCharacterAssets(newChr, true)
                pcall(updateCrowdDistanceCull)
            end
        end)
    end))

    pcall(function()
        table.insert(conns, p.CharacterAppearanceLoaded:Connect(function(appChr)
            if Hub.Alive ~= false and S.fpsBoosted then
                task.defer(stripOtherCharacterAssets, appChr, true)
            end
        end))
    end)
end

for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherServerPlayer(p) then
        bindOtherPlayerTracker(p)
    end
end

track(Svc.Players.PlayerAdded:Connect(function(p)
    if isOtherServerPlayer(p) then
        bindOtherPlayerTracker(p)
        if S.fpsBoosted and p.Character then
            task.defer(stripOtherCharacterAssets, p.Character, true)
        end
    end
end))

track(Svc.Players.PlayerRemoving:Connect(function(p)
    unbindOtherPlayerTracker(p)
end))

local lockingLighting = false

local function enforcePotatoLightingProps()
    if lockingLighting or not S.fpsBoosted or Hub.Alive == false then return end
    lockingLighting = true
    pcall(function()
        if Svc.Lighting.GlobalShadows ~= false then
            if not S.fullbrightEnabled and S.origLighting then
                S.origLighting.GlobalShadows = true
            end
            Svc.Lighting.GlobalShadows = false
        end
        if Svc.Lighting.EnvironmentDiffuseScale ~= 0 then
            if fpsState.savedEngine then
                fpsState.savedEngine.EnvDiffuse = Svc.Lighting.EnvironmentDiffuseScale
            end
            Svc.Lighting.EnvironmentDiffuseScale = 0
        end
        if Svc.Lighting.EnvironmentSpecularScale ~= 0 then
            if fpsState.savedEngine then
                fpsState.savedEngine.EnvSpecular = Svc.Lighting.EnvironmentSpecularScale
            end
            Svc.Lighting.EnvironmentSpecularScale = 0
        end
        if Svc.Lighting.ShadowSoftness ~= 0 then
            if fpsState.savedEngine then
                fpsState.savedEngine.ShadowSoftness = Svc.Lighting.ShadowSoftness
            end
            Svc.Lighting.ShadowSoftness = 0
        end
    end)
    lockingLighting = false
end

for _, propName in ipairs({ "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness" }) do
    pcall(function()
        track(Svc.Lighting:GetPropertyChangedSignal(propName):Connect(enforcePotatoLightingProps))
    end)
end

local function reassertZoneEngineFlags()
    if not S.fpsBoosted or Hub.Alive == false then return end
    pcall(function()
        local rend = settings().Rendering
        rend.QualityLevel = Enum.QualityLevel.Level01
        rend.EditQualityLevel = Enum.QualityLevel.Level01
        pcall(function()
            rend.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04
        end)
        setPropSafe(rend, "EagerBulkExecution", false)
        setPropSafe(rend, "FRMMinGrassDistance", 0)
        setPropSafe(rend, "FRMMaxGrassDistance", 0)
        setPropSafe(rend, "FRMMinShadowDistance", 0)
        setPropSafe(rend, "FRMMaxShadowDistance", 0)
    end)
    if not S.activeSpectateTarget and not S.spectatingPlayer then
        pcall(function()
            setPropSafe(Svc.Workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic)
        end)
    end
    pcall(function() Svc.Workspace.GlobalWind = Vector3.zero end)
    local terrain = Svc.Workspace.Terrain
    if terrain then
        setPropSafe(terrain, "Decoration", false)
        setPropSafe(terrain, "CastShadow", false)
    end
    enforcePotatoLightingProps()
    syncAtmospheres()
end

local function applyEngineFpsSettings()
    if not fpsState.savedEngine then
        local st = {
            EnvDiffuse = Svc.Lighting.EnvironmentDiffuseScale,
            EnvSpecular = Svc.Lighting.EnvironmentSpecularScale,
            ShadowSoftness = Svc.Lighting.ShadowSoftness,
            HasWind = false,
            GlobalWind = Vector3.zero,
            HasReverb = false,
            AmbientReverb = nil,
            WsProps = {},
            RendProps = {},
            HasQuality = false,
            QualityLevel = nil,
            EditQualityLevel = nil,
            HasMeshDetail = false,
            MeshDetail = nil,
            HasTech = false,
            LightingTech = nil,
            HasMat2022 = false,
            Mat2022 = nil,
            HasTerrain = false,
            HasDecoration = false,
            TerrainDecoration = true,
            HasTerrainShadow = false,
            TerrainCastShadow = true
        }
        pcall(function()
            st.GlobalWind = Svc.Workspace.GlobalWind
            st.HasWind = true
        end)
        if SoundSvc then
            pcall(function()
                st.AmbientReverb = SoundSvc.AmbientReverb
                st.HasReverb = (st.AmbientReverb ~= nil)
            end)
        end

        for _, propName in ipairs({
            "StreamOutBehavior",
            "ClientAnimatorThrottling",
            "InterpolationThrottling",
            "PhysicsSteppingMethod",
            "Retargeting",
            "MeshPartHeadsAndAccessories",
            "RenderingCacheOptimizations"
        }) do
            local okP, valP = getPropSafe(Svc.Workspace, propName)
            if okP then
                st.WsProps[propName] = valP
            end
        end

        pcall(function()
            local rend = settings().Rendering
            st.QualityLevel = rend.QualityLevel
            st.EditQualityLevel = rend.EditQualityLevel
            st.HasQuality = true
            pcall(function()
                st.MeshDetail = rend.MeshPartDetailLevel
                st.HasMeshDetail = true
            end)
            for _, rProp in ipairs({
                "EagerBulkExecution",
                "FRMMinGrassDistance",
                "FRMMaxGrassDistance",
                "FRMMinShadowDistance",
                "FRMMaxShadowDistance"
            }) do
                local okR, valR = getPropSafe(rend, rProp)
                if okR then
                    st.RendProps[rProp] = valR
                end
            end
        end)

        local okT, techVal = getPropSafe(Svc.Lighting, "Technology")
        if okT then
            st.LightingTech = techVal
            st.HasTech = true
        end
        if MatService then
            local okM, m22 = getPropSafe(MatService, "Use2022Materials")
            if okM and type(m22) == "boolean" then
                st.Mat2022 = m22
                st.HasMat2022 = true
            end
        end

        local terrain = Svc.Workspace.Terrain
        if terrain then
            st.HasTerrain = true
            st.WaterWaveSize = terrain.WaterWaveSize
            st.WaterWaveSpeed = terrain.WaterWaveSpeed
            st.WaterReflectance = terrain.WaterReflectance
            st.WaterTransparency = terrain.WaterTransparency
            local okD, decVal = getPropSafe(terrain, "Decoration")
            if okD and type(decVal) == "boolean" then
                st.TerrainDecoration = decVal
                st.HasDecoration = true
            end
            local okCs, csVal = getPropSafe(terrain, "CastShadow")
            if okCs and type(csVal) == "boolean" then
                st.TerrainCastShadow = csVal
                st.HasTerrainShadow = true
            end
        end
        fpsState.savedEngine = st
    end

    reassertZoneEngineFlags()

    pcall(function()
        setPropSafe(Svc.Workspace, "ClientAnimatorThrottling", Enum.ClientAnimatorThrottlingMode.Enabled)
    end)
    pcall(function()
        setPropSafe(Svc.Workspace, "InterpolationThrottling", Enum.InterpolationThrottlingMode.Enabled)
    end)
    pcall(function()
        setPropSafe(Svc.Workspace, "PhysicsSteppingMethod", Enum.PhysicsSteppingMethod.Adaptive)
    end)
    pcall(function()
        setPropSafe(Svc.Workspace, "Retargeting", Enum.AnimatorRetargetingMode.Disabled)
    end)
    pcall(function()
        setPropSafe(Svc.Workspace, "MeshPartHeadsAndAccessories", Enum.MeshPartHeadsAndAccessories.Disabled)
    end)
    pcall(function()
        setPropSafe(Svc.Workspace, "RenderingCacheOptimizations", Enum.RenderingCacheOptimizationMode.Enabled)
    end)

    if SoundSvc then
        pcall(function()
            SoundSvc.AmbientReverb = Enum.ReverbType.NoReverb
        end)
        for _, se in ipairs(SoundSvc:GetDescendants()) do
            if fpsTables.purgeVfx[se.ClassName] == 1 then
                hardPurgeVisualEffect(se, false)
            end
        end
    end

    local okCompat = false
    pcall(function()
        okCompat = setPropSafe(Svc.Lighting, "Technology", Enum.Technology.Compatibility)
    end)
    if not okCompat then
        pcall(function()
            setPropSafe(Svc.Lighting, "Technology", Enum.Technology.Voxel)
        end)
    end

    if MatService then
        setPropSafe(MatService, "Use2022Materials", false)
        for _, mv in ipairs(MatService:GetDescendants()) do
            local mCls = mv.ClassName
            if mCls == "MaterialVariant" and mv.Parent == MatService then
                if not table.find(fpsState.detachedMatVariants, mv) then
                    table.insert(fpsState.detachedMatVariants, mv)
                end
                pcall(function() mv.Parent = nil end)
            elseif mCls == "TerrainDetail" then
                hardPurgeVisualEffect(mv, false)
            end
        end
    end

    local terrain = Svc.Workspace.Terrain
    if terrain then
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
        end)
    end
end

local function optimizeSingleInstance(v, memo, deferredDestroy)
    if not v or v.Parent == nil or isHubProtectedInstance(v) then return end
    if fpsState.processedSet[v] or fpsState.purgedSet[v] then return end
    local cls = v.ClassName

    if tryInstantPurgeByClass(v, cls, deferredDestroy) then
        return
    end

    if cls == "Sky" then
        if fpsState.origSkies[v] == nil then
            fpsState.origSkies[v] = {
                Celestial = v.CelestialBodiesShown,
                Stars = v.StarCount,
                Bk = v.SkyboxBk,
                Dn = v.SkyboxDn,
                Ft = v.SkyboxFt,
                Lf = v.SkyboxLf,
                Rt = v.SkyboxRt,
                Up = v.SkyboxUp,
                Sun = v.SunTextureId,
                Moon = v.MoonTextureId
            }
        end
        pcall(function()
            v.CelestialBodiesShown = false
            v.StarCount = 0
            v.SkyboxBk = ""
            v.SkyboxDn = ""
            v.SkyboxFt = ""
            v.SkyboxLf = ""
            v.SkyboxRt = ""
            v.SkyboxUp = ""
            v.SunTextureId = ""
            v.MoonTextureId = ""
        end)
        fpsState.processedSet[v] = true
        return
    elseif cls == "MaterialVariant" then
        if v.Parent == MatService then
            if not table.find(fpsState.detachedMatVariants, v) then
                table.insert(fpsState.detachedMatVariants, v)
            end
            pcall(function() mv_detach = v; v.Parent = nil end)
        else
            hardPurgeVisualEffect(v, deferredDestroy)
        end
        return
    elseif cls == "VideoFrame" then
        if fpsState.origVideos[v] == nil then
            fpsState.origVideos[v] = {
                Playing = v.Playing,
                Visible = v.Visible,
                Volume = v.Volume
            }
        end
        pcall(function()
            v.Playing = false
            v.Volume = 0
            v.Visible = false
        end)
        fpsState.processedSet[v] = true
        return
    end

    local isPart = fpsTables.basePart[cls] == true
    local isPlayerAcc = fpsTables.playerAvatarStrip[cls] == true
    local isMeshObj = fpsTables.meshObj[cls] == true

    if not isPart and not isPlayerAcc and not isMeshObj
        and cls ~= "SurfaceAppearance" and cls ~= "Texture" and cls ~= "Decal"
        and cls ~= "Sound" and cls ~= "BillboardGui" and cls ~= "SurfaceGui"
        and cls ~= "Humanoid" then
        return
    end

    local rel, ownerModel = classifyCharacterRelation(v, memo)

    if rel == 1 then
        if isPart then
            if fpsState.origParts[v] == nil then
                fpsState.origParts[v] = {
                    Material = v.Material,
                    Reflectance = v.Reflectance,
                    CastShadow = v.CastShadow
                }
            end
            pcall(function() v.CastShadow = false end)
        elseif cls == "BillboardGui" then
            if fpsState.origGuis[v] == nil then
                fpsState.origGuis[v] = v.Enabled
            end
            pcall(function() v.Enabled = false end)
        end
        return
    elseif rel == 2 then
        if isPlayerAcc or cls == "SurfaceAppearance" or cls == "Decal" or cls == "Texture"
            or cls == "BillboardGui" or cls == "SurfaceGui" then
            hardPurgeVisualEffect(v, deferredDestroy, "acc")
        elseif cls == "Humanoid" then
            silenceHumanoidOverhead(v)
        elseif cls == "Sound" then
            if fpsState.origSounds[v] == nil then
                fpsState.origSounds[v] = {
                    vol = v.Volume,
                    play = v.IsPlaying
                }
            end
            pcall(function()
                v.Volume = 0
                if v.IsPlaying or v.Looped then
                    v:Stop()
                end
            end)
        elseif isMeshObj then
            if fpsState.origSpecialMeshes[v] == nil then
                fpsState.origSpecialMeshes[v] = v.TextureId
            end
            pcall(function() v.TextureId = "" end)
        elseif isPart then
            potatoPlayerLimbPart(v, ownerModel)
        end
        return
    elseif rel == 3 then
        if fpsTables.npcClothingStrip[cls] or cls == "SurfaceAppearance" or cls == "Texture" then
            hardPurgeVisualEffect(v, deferredDestroy, "acc")
        elseif cls == "Decal" then
            if not shouldPreserveDecalOrSign(v) then
                hardPurgeVisualEffect(v, deferredDestroy, "acc")
            end
        elseif isMeshObj then
            if not shouldPreserveMeshTexture(v) then
                if fpsState.origSpecialMeshes[v] == nil then
                    fpsState.origSpecialMeshes[v] = v.TextureId
                end
                pcall(function() v.TextureId = "" end)
            end
        elseif isPart then
            potatoNpcPart(v)
        end
        return
    end

    if cls == "Sound" then
        if v.Parent and (fpsTables.basePart[v.Parent.ClassName] or v.Parent.ClassName == "Attachment") and v.Looped then
            if fpsState.origSounds[v] == nil then
                fpsState.origSounds[v] = {
                    vol = v.Volume,
                    play = v.IsPlaying
                }
            end
            pcall(function()
                v.Volume = 0
                if v.IsPlaying or v.Looped then
                    v:Stop()
                end
            end)
            fpsState.processedSet[v] = true
        end
        return
    elseif cls == "SurfaceAppearance" then
        if not shouldPreserveMeshTexture(v) then
            hardPurgeVisualEffect(v, deferredDestroy)
        end
        return
    elseif isMeshObj then
        if not shouldPreserveMeshTexture(v) then
            if fpsState.origSpecialMeshes[v] == nil then
                fpsState.origSpecialMeshes[v] = v.TextureId
            end
            pcall(function() v.TextureId = "" end)
        end
        fpsState.processedSet[v] = true
        return
    elseif cls == "Texture" or cls == "Decal" then
        if not shouldPreserveDecalOrSign(v) then
            hardPurgeVisualEffect(v, deferredDestroy)
        else
            fpsState.processedSet[v] = true
        end
        return
    elseif isPart then
        local origMat = v.Material
        if isFoliageOrDecorPart(v, origMat) then
            hardPurgeVisualEffect(v, deferredDestroy, "foliage")
            return
        end

        local rec = fpsState.origParts[v]
        if rec == nil then
            rec = {
                Material = origMat,
                Reflectance = v.Reflectance,
                CastShadow = v.CastShadow
            }
            fpsState.origParts[v] = rec
        end

        if not v.CanCollide and v.Anchored and not isProtectedInteractivePart(v) then
            if rec.CanTouch == nil then
                rec.CanTouch = v.CanTouch
                rec.CanQuery = v.CanQuery
            end
            pcall(function()
                if v.CanTouch then v.CanTouch = false end
                if v.CanQuery then v.CanQuery = false end
            end)
        end

        pcall(function()
            v.Material = Enum.Material.SmoothPlastic
            v.Reflectance = 0
            v.CastShadow = false
        end)

        if cls == "MeshPart" and not shouldPreserveMeshTexture(v) then
            pcall(function()
                if rec.TextureID == nil then
                    rec.TextureID = v.TextureID
                end
                v.TextureID = ""
            end)
            pcall(function()
                if v.DoubleSided then
                    if rec.DoubleSided == nil then
                        rec.DoubleSided = true
                    end
                    v.DoubleSided = false
                end
            end)
            pcall(function()
                if rec.RenderFidelity == nil then
                    local okRf, rf = getPropSafe(v, "RenderFidelity")
                    if okRf then
                        rec.RenderFidelity = rf
                    end
                end
                setPropSafe(v, "RenderFidelity", Enum.RenderFidelity.Performance)
            end)
        elseif fpsTables.csgPart[cls] then
            pcall(function()
                if rec.RenderFidelity == nil then
                    local okRf, rf = getPropSafe(v, "RenderFidelity")
                    if okRf then
                        rec.RenderFidelity = rf
                    end
                end
                setPropSafe(v, "RenderFidelity", Enum.RenderFidelity.Performance)
            end)
        end

        fpsState.processedSet[v] = true
    end
end

local function sweepCameraRig()
    if not S.fpsBoosted or Hub.Alive == false then return end
    local cam = Svc.Workspace.CurrentCamera
    if not cam then return end
    local memo = {}
    for _, cv in ipairs(cam:GetDescendants()) do
        optimizeSingleInstance(cv, memo, true)
    end
end

local function runIncrementalZoneSweep()
    if fpsState.zoneSweeping or fpsState.busy or not S.fpsBoosted or Hub.Alive == false then return end
    fpsState.zoneSweeping = true
    task.spawn(function()
        reassertZoneEngineFlags()
        sweepCameraRig()

        local memo = {}
        for _, lv in ipairs(Svc.Lighting:GetDescendants()) do
            if not fpsState.processedSet[lv] and not fpsState.purgedSet[lv] then
                optimizeSingleInstance(lv, memo, false)
            end
        end

        local list = Svc.Workspace:GetDescendants()
        local newlyTouched = 0
        for idx = 1, #list do
            local item = list[idx]
            if item and not fpsState.processedSet[item] and not fpsState.purgedSet[item] then
                optimizeSingleInstance(item, memo, false)
                newlyTouched = newlyTouched + 1
            end
            if idx % 1100 == 0 or newlyTouched >= 550 then
                newlyTouched = 0
                memo = {}
                task.wait()
                if Hub.Alive == false or not S.fpsBoosted then
                    fpsState.zoneSweeping = false
                    return
                end
            end
        end
        list = nil
        memo = nil
        pcall(collectgarbage, "step", 180)
        fpsState.zoneSweeping = false
    end)
end

track(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if S.fpsBoosted and Hub.Alive ~= false then
        task.defer(sweepCameraRig)
    end
end))

track(S.player.CharacterAdded:Connect(function()
    if S.fpsBoosted and Hub.Alive ~= false then
        task.delay(0.8, function()
            if Hub.Alive ~= false and S.fpsBoosted then
                fpsState.lastSweepPos = getCurrentReferencePosition()
                runIncrementalZoneSweep()
                pcall(updateCrowdDistanceCull)
            end
        end)
    end
end))

task.spawn(function()
    while Hub.Alive ~= false do
        task.wait(1.4)
        if Hub.Alive == false then break end
        if S.fpsBoosted and not fpsState.busy then
            pcall(updateCrowdDistanceCull)
            local refPos = getCurrentReferencePosition()
            if refPos then
                if not fpsState.lastSweepPos or (refPos - fpsState.lastSweepPos).Magnitude >= 95 then
                    fpsState.lastSweepPos = refPos
                    runIncrementalZoneSweep()
                end
            end
        end
    end
end)

local function restoreFpsBoost()
    S.fpsBoosted = false
    fpsState.lastSweepPos = nil
    table.clear(fpsState.streamQueue)
    table.clear(fpsState.queuedSet)
    table.clear(fpsState.processedSet)
    table.clear(fpsState.purgedSet)

    for chr in pairs(fpsState.culledChars) do
        if chr and chr.Parent ~= nil then
            for _, ch in ipairs(chr:GetChildren()) do
                if fpsTables.basePart[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then
                    pcall(function() ch.LocalTransparencyModifier = 0 end)
                end
            end
        end
    end
    table.clear(fpsState.culledChars)

    if MatService then
        for _, mv in ipairs(fpsState.detachedMatVariants) do
            if mv then
                pcall(function() mv.Parent = MatService end)
            end
        end
    end
    table.clear(fpsState.detachedMatVariants)

    for hum, origH in pairs(fpsState.origHumanoids) do
        if hum and hum.Parent ~= nil then
            pcall(function()
                hum.DisplayDistanceType = origH.dispType
                hum.HealthDisplayType = origH.healthType
                hum.NameDisplayDistance = origH.nameDist
                hum.HealthDisplayDistance = origH.healthDist
            end)
        end
    end
    table.clear(fpsState.origHumanoids)

    for guiObj, origEn in pairs(fpsState.origGuis) do
        if guiObj and guiObj.Parent ~= nil then
            pcall(function() guiObj.Enabled = origEn end)
        end
    end
    table.clear(fpsState.origGuis)

    for vid, origV in pairs(fpsState.origVideos) do
        if vid and vid.Parent ~= nil then
            pcall(function()
                vid.Visible = origV.Visible
                vid.Volume = origV.Volume
                vid.Playing = origV.Playing
            end)
        end
    end
    table.clear(fpsState.origVideos)

    for part, orig in pairs(fpsState.origParts) do
        if part and part.Parent ~= nil then
            local cls = part.ClassName
            pcall(function()
                part.Material = orig.Material
                part.Reflectance = orig.Reflectance
                part.CastShadow = orig.CastShadow
                if orig.Transparency ~= nil then
                    part.Transparency = orig.Transparency
                end
                if orig.CanCollide ~= nil then
                    part.CanCollide = orig.CanCollide
                end
                if orig.CanTouch ~= nil then
                    part.CanTouch = orig.CanTouch
                end
                if orig.CanQuery ~= nil then
                    part.CanQuery = orig.CanQuery
                end
            end)
            if cls == "MeshPart" then
                if orig.TextureID ~= nil then
                    pcall(function() part.TextureID = orig.TextureID end)
                end
                if orig.DoubleSided ~= nil then
                    pcall(function() part.DoubleSided = orig.DoubleSided end)
                end
                if orig.RenderFidelity ~= nil then
                    setPropSafe(part, "RenderFidelity", orig.RenderFidelity)
                end
            elseif fpsTables.csgPart[cls] then
                if orig.RenderFidelity ~= nil then
                    setPropSafe(part, "RenderFidelity", orig.RenderFidelity)
                end
            end
        end
    end
    table.clear(fpsState.origParts)

    for sm, origTex in pairs(fpsState.origSpecialMeshes) do
        if sm and sm.Parent ~= nil then
            pcall(function() sm.TextureId = origTex end)
        end
    end
    table.clear(fpsState.origSpecialMeshes)

    for sky, origSky in pairs(fpsState.origSkies) do
        if sky and sky.Parent ~= nil then
            pcall(function()
                sky.CelestialBodiesShown = origSky.Celestial
                sky.StarCount = origSky.Stars
                sky.SkyboxBk = origSky.Bk
                sky.SkyboxDn = origSky.Dn
                sky.SkyboxFt = origSky.Ft
                sky.SkyboxLf = origSky.Lf
                sky.SkyboxRt = origSky.Rt
                sky.SkyboxUp = origSky.Up
                sky.SunTextureId = origSky.Sun
                sky.MoonTextureId = origSky.Moon
            end)
        end
    end
    table.clear(fpsState.origSkies)

    for snd, origSnd in pairs(fpsState.origSounds) do
        if snd and snd.Parent ~= nil then
            pcall(function()
                snd.Volume = origSnd.vol
                if origSnd.play and not snd.IsPlaying then
                    snd:Play()
                end
            end)
        end
    end
    table.clear(fpsState.origSounds)

    if fpsState.savedEngine then
        local st = fpsState.savedEngine
        fpsState.savedEngine = nil
        pcall(function()
            local rend = settings().Rendering
            if st.HasQuality and st.QualityLevel then
                rend.QualityLevel = st.QualityLevel
            end
            if st.HasQuality and st.EditQualityLevel then
                rend.EditQualityLevel = st.EditQualityLevel
            end
            if st.HasMeshDetail and st.MeshDetail then
                pcall(function() rend.MeshPartDetailLevel = st.MeshDetail end)
            end
            for rProp, rVal in pairs(st.RendProps) do
                setPropSafe(rend, rProp, rVal)
            end
        end)

        for wsProp, wsVal in pairs(st.WsProps) do
            setPropSafe(Svc.Workspace, wsProp, wsVal)
        end

        if st.HasWind then
            pcall(function() Svc.Workspace.GlobalWind = st.GlobalWind end)
        end
        if SoundSvc and st.HasReverb and st.AmbientReverb ~= nil then
            pcall(function() SoundSvc.AmbientReverb = st.AmbientReverb end)
        end
        pcall(function()
            Svc.Lighting.EnvironmentDiffuseScale = st.EnvDiffuse
            Svc.Lighting.EnvironmentSpecularScale = st.EnvSpecular
            Svc.Lighting.ShadowSoftness = st.ShadowSoftness
        end)
        if st.HasTech and st.LightingTech ~= nil then
            setPropSafe(Svc.Lighting, "Technology", st.LightingTech)
        end
        if MatService and st.HasMat2022 and st.Mat2022 ~= nil then
            setPropSafe(MatService, "Use2022Materials", st.Mat2022)
        end
        local terrain = Svc.Workspace.Terrain
        if terrain and st.HasTerrain then
            pcall(function()
                terrain.WaterWaveSize = st.WaterWaveSize
                terrain.WaterWaveSpeed = st.WaterWaveSpeed
                terrain.WaterReflectance = st.WaterReflectance
                terrain.WaterTransparency = st.WaterTransparency
            end)
            setPropSafe(terrain, "Decoration", st.HasDecoration and st.TerrainDecoration or true)
            if st.HasTerrainShadow then
                setPropSafe(terrain, "CastShadow", st.TerrainCastShadow)
            end
        end
    end

    if not S.fullbrightEnabled and S.origLighting and S.origLighting.GlobalShadows ~= nil then
        pcall(function() Svc.Lighting.GlobalShadows = S.origLighting.GlobalShadows end)
    end
    syncAtmospheres()
    syncFpsButtonVisual()
end
F.restoreFpsBoost = restoreFpsBoost

local function startStreamDrainWorker()
    if fpsState.streamWorkerActive then return end
    fpsState.streamWorkerActive = true
    task.spawn(function()
        task.wait(0.18)
        local totalDrained = 0
        while Hub.Alive ~= false and S.fpsBoosted do
            local qLen = #fpsState.streamQueue
            if qLen == 0 then
                break
            end

            local batch = fpsState.streamQueue
            fpsState.streamQueue = {}
            local memo = {}

            for idx = 1, qLen do
                local item = batch[idx]
                if item then
                    fpsState.queuedSet[item] = nil
                    optimizeSingleInstance(item, memo, false)
                    totalDrained = totalDrained + 1
                end
                if idx % 650 == 0 then
                    memo = {}
                    task.wait()
                    if Hub.Alive == false or not S.fpsBoosted then
                        fpsState.streamWorkerActive = false
                        table.clear(fpsState.streamQueue)
                        table.clear(fpsState.queuedSet)
                        return
                    end
                end
            end
            memo = nil

            if #fpsState.streamQueue > 0 then
                task.wait(0.06)
            end
        end

        fpsState.streamWorkerActive = false
        if totalDrained >= 1200 then
            pcall(collectgarbage, "step", 220)
        end
        if Hub.Alive ~= false and S.fpsBoosted and #fpsState.streamQueue > 0 then
            startStreamDrainWorker()
        end
    end)
end

local function enqueueStreamedFpsInstance(obj)
    if not Hub.Alive or not obj then return end
    local cls = obj.ClassName

    if not S.fpsBoosted then
        if S.fullbrightEnabled and cls == "Atmosphere" then
            task.defer(neutralizeAtmosphere, obj, false)
        end
        return
    end

    if fpsState.processedSet[obj] or fpsState.purgedSet[obj] then
        return
    end

    if tryInstantPurgeByClass(obj, cls, true) then
        return
    end

    if not fpsTables.streamTarget[cls] or fpsState.queuedSet[obj] then
        return
    end

    fpsState.queuedSet[obj] = true
    fpsState.streamQueue[#fpsState.streamQueue + 1] = obj
    startStreamDrainWorker()
end

track(Svc.Workspace.DescendantAdded:Connect(enqueueStreamedFpsInstance))
track(Svc.Lighting.DescendantAdded:Connect(enqueueStreamedFpsInstance))
if MatService then
    track(MatService.DescendantAdded:Connect(enqueueStreamedFpsInstance))
end
if SoundSvc then
    track(SoundSvc.DescendantAdded:Connect(enqueueStreamedFpsInstance))
end

F.togglePotatoFps = function(isAutoBoot)
    if fpsState.busy then return end
    if S.fpsBoosted then
        if isAutoBoot == true then return end
        writeSavedFpsPref(false)
        restoreFpsBoost()
        if F.Notify then
            F.Notify("Potato Boost OFF", "Tekstur, langit & avatar dikembalikan ke normal!", 2.2)
        end
        return
    end

    if isAutoBoot ~= true then
        writeSavedFpsPref(true)
    end

    fpsState.busy = true
    fpsState.purgedCount = 0
    fpsState.foliagePurged = 0
    fpsState.accPurged = 0
    local memBefore = getMemoryMb()
    if not S.fullbrightEnabled and S.origLighting then
        S.origLighting.GlobalShadows = Svc.Lighting.GlobalShadows
    end
    S.fpsBoosted = true
    syncFpsButtonVisual()

    task.spawn(function()
        applyEngineFpsSettings()
        syncAtmospheres()

        for _, p in ipairs(Svc.Players:GetPlayers()) do
            if isOtherServerPlayer(p) then
                bindOtherPlayerTracker(p)
                if p.Character then
                    stripOtherCharacterAssets(p.Character, false)
                end
            end
        end

        local memo = {}
        for _, lv in ipairs(Svc.Lighting:GetDescendants()) do
            optimizeSingleInstance(lv, memo, false)
        end

        sweepCameraRig()

        local list = Svc.Workspace:GetDescendants()
        for idx = 1, #list do
            local v = list[idx]
            if idx % 900 == 0 then
                memo = {}
                task.wait()
                if Hub.Alive == false or not S.fpsBoosted then
                    fpsState.busy = false
                    return
                end
            end
            optimizeSingleInstance(v, memo, false)
        end
        list = nil
        memo = nil

        fpsState.lastSweepPos = getCurrentReferencePosition()
        pcall(updateCrowdDistanceCull)
        task.wait(0.25)
        pcall(collectgarbage, "collect")
        task.wait(0.15)

        fpsState.busy = false
        if Hub.Alive ~= false and S.fpsBoosted then
            syncFpsButtonVisual()
            if #fpsState.streamQueue > 0 then
                startStreamDrainWorker()
            end
            local memAfter = getMemoryMb()
            if F.Notify then
                local titleTxt = (isAutoBoot == true) and "Auto-Potato Dungeon ON" or "Potato Mode Aktif"
                if memBefore and memAfter then
                    local diff = math.max(0, memBefore - memAfter)
                    F.Notify(
                        titleTxt,
                        string.format(
                            "VFX:%d | Prop:%d | Avatar:%d dihapus! RAM: %d MB (-%d MB)",
                            fpsState.purgedCount,
                            fpsState.foliagePurged,
                            fpsState.accPurged,
                            memAfter,
                            diff
                        ),
                        3.4
                    )
                else
                    F.Notify(
                        titleTxt,
                        string.format(
                            "VFX:%d | Prop:%d | Avatar:%d dihapus + Dungeon Sync ON!",
                            fpsState.purgedCount,
                            fpsState.foliagePurged,
                            fpsState.accPurged
                        ),
                        3.2
                    )
                end
            end
        end
    end)
end

if readSavedFpsPref() then
    task.delay(0.35, function()
        if Hub.Alive ~= false and not S.fpsBoosted and F.togglePotatoFps then
            F.togglePotatoFps(true)
        end
    end)
end

track({
    Disconnect = function()
        for uid, list in pairs(fpsState.charConns) do
            for _, c in ipairs(list) do
                pcall(function() c:Disconnect() end)
            end
            fpsState.charConns[uid] = nil
        end
        if S.fpsBoosted then
            restoreFpsBoost()
        else
            syncAtmospheres()
        end
    end
})

return true
