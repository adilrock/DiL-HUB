local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

if S.farClickEnabled == nil then S.farClickEnabled = false end

local function getOptService(name)
    local ok, svc = pcall(function()
        local raw = game:GetService(name)
        return (cloneref and cloneref(raw)) or raw
    end)
    return ok and svc or nil
end

local MatService = getOptService("MaterialService")
local StatsService = getOptService("Stats")
local SoundSvc = getOptService("SoundService")

local getHiddenProp = (type(gethiddenproperty) == "function" and gethiddenproperty)
    or (type(get_hidden_prop) == "function" and get_hidden_prop) or nil
local setHiddenProp = (type(sethiddenproperty) == "function" and sethiddenproperty)
    or (type(set_hidden_prop) == "function" and set_hidden_prop) or nil
local fireClickDet = (type(fireclickdetector) == "function" and fireclickdetector) or nil
local fireProxPrompt = (type(fireproximityprompt) == "function" and fireproximityprompt) or nil

local function getPropSafe(inst, prop)
    if not inst then return false, nil end
    if getHiddenProp then
        local okH, valH = pcall(getHiddenProp, inst, prop)
        if okH and valH ~= nil then return true, valH end
    end
    local ok, val = pcall(function() return inst[prop] end)
    return (ok and val ~= nil), val
end

local function setPropSafe(inst, prop, val)
    if not inst or val == nil then return false end
    if setHiddenProp and pcall(setHiddenProp, inst, prop, val) then return true end
    return pcall(function() inst[prop] = val end)
end

local function splitWords(str)
    local t = {}
    for w in str:gmatch("%S+") do t[#t + 1] = w end
    return t
end

local function splitSet(str, val)
    local t, v = {}, (val == nil) and true or val
    for w in str:gmatch("%S+") do t[w] = v end
    return t
end

local PREF_FILE = tostring(S.SAVE_FOLDER or "DiLHub_CP") .. "/PotatoFPS_Pref.json"

local function readSavedFpsPref()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
    local ok, raw = pcall(function() return isfile(PREF_FILE) and readfile(PREF_FILE) or nil end)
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
    return (ok and type(mb) == "number" and mb > 0) and math.floor(mb + 0.5) or nil
end

local function isOtherServerPlayer(p)
    if not p or not S.player then return false end
    local ok, res = pcall(function()
        return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players")
    end)
    return ok and res == true
end

local SIGN_WORDS = splitWords("board sign papan plang leaderboard list display menu petunjuk arah kode clue arrow panah guide aturan rules banner poster info rune")
local CP_WORDS = splitWords("checkpoints checkpoint stages stage cps cp pos puncak summit spawns spawnlocations")
local FOLIAGE_WORDS = splitWords("leaf leaves foliage daun bush semak grass rumput fern ilalang lalang weed vine moss lumut flower bunga petal kelopak shrub hedge ivy ranting twig canopy pineneedle dandelion sakura mushroom jamur pebble kerikil debris ornament hiasan decor lantern lentera icicle firefly butterfly cobweb spiderweb seaweed coral")
local TREE_WORDS = splitWords("tree pohon pine cemara sakura palm kelapa bamboo bambu plant tanaman forest hutan")
local CAM_WEATHER_WORDS = splitWords("rain snow weather fog mist wind cloud dust storm hujan salju kabut awan vignette blur")
local KEEP_GAMEPLAY_WORDS = splitWords("kill lava laser trap damage dmg hurt dead tele portal pad zone trigger sensor stage cp pos check summit puncak spawn finish goal waypoint aoe telegraph warning danger indicator marker circle ring reticle attack hitbox skill projectile orb chest loot drop crate treasure reward key door gate lever switch button puzzle altar shrine crystal")
local SKY_TEX_PROPS = splitWords("SkyboxBk SkyboxDn SkyboxFt SkyboxLf SkyboxRt SkyboxUp SunTextureId MoonTextureId")
local LIGHT_ZERO_PROPS = splitWords("EnvironmentDiffuseScale EnvironmentSpecularScale ShadowSoftness")
local REND_ZERO_PROPS = splitWords("FRMMinGrassDistance FRMMaxGrassDistance FRMMinShadowDistance FRMMaxShadowDistance")
local WATER_PROPS = splitWords("WaterWaveSize WaterWaveSpeed WaterReflectance WaterTransparency")

local PURGE_VFX = splitSet("ParticleEmitter Trail Sparkles Smoke Fire Explosion Atmosphere Clouds BloomEffect BlurEffect DepthOfFieldEffect SunRaysEffect ForceField PointLight SpotLight SurfaceLight TerrainDetail EchoSoundEffect ReverbSoundEffect EqualizerSoundEffect ChorusSoundEffect CompressorSoundEffect DistortionSoundEffect FlangeSoundEffect PitchShiftSoundEffect TremoloSoundEffect", 1)
PURGE_VFX.Highlight, PURGE_VFX.ColorCorrectionEffect, PURGE_VFX.Beam = 2, 3, 4

local BASE_PART = splitSet("Part MeshPart UnionOperation IntersectOperation WedgePart CornerWedgePart TrussPart SpawnLocation Seat VehicleSeat SkateboardPlatform FlagStand")
local CSG_PART = { UnionOperation = true, IntersectOperation = true }
local NON_FOLIAGE_PART = splitSet("SpawnLocation Seat VehicleSeat TrussPart SkateboardPlatform FlagStand")
local PLAYER_STRIP = splitSet("Accessory Hat CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local NPC_STRIP = splitSet("CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local MESH_OBJ = { SpecialMesh = true, FileMesh = true }
local STREAM_TARGET = splitSet("SurfaceAppearance SpecialMesh FileMesh Texture Decal MaterialVariant Sky Sound BillboardGui SurfaceGui Humanoid VideoFrame")
for k in pairs(BASE_PART) do STREAM_TARGET[k] = true end
for k in pairs(PLAYER_STRIP) do STREAM_TARGET[k] = true end

local WS_TARGET_PROPS = {
    ClientAnimatorThrottling = Enum.ClientAnimatorThrottlingMode.Enabled,
    InterpolationThrottling = Enum.InterpolationThrottlingMode.Enabled,
    PhysicsSteppingMethod = Enum.PhysicsSteppingMethod.Adaptive,
    Retargeting = Enum.AnimatorRetargetingMode.Disabled,
    MeshPartHeadsAndAccessories = Enum.MeshPartHeadsAndAccessories.Disabled,
    RenderingCacheOptimizations = Enum.RenderingCacheOptimizationMode.Enabled
}

local function hasWord(str, words)
    for i = 1, #words do
        if str:find(words[i], 1, true) then return true end
    end
    return false
end

local function chainMatches(inst, words, maxDepth, stopAt)
    local curr, depth, limit = inst, 0, stopAt or Svc.Workspace
    while curr and curr ~= limit and depth < (maxDepth or 32) do
        if hasWord(curr.Name:lower(), words) then return true end
        curr, depth = curr.Parent, depth + 1
    end
    return false
end

local function isSignboardObj(obj)
    return (F.isSignboardOrGuiPart and F.isSignboardOrGuiPart(obj)) or chainMatches(obj, SIGN_WORDS, 12)
end

local function isCheckpointObj(obj)
    return (F.isInsideCheckpointContainer and F.isInsideCheckpointContainer(obj))
        or (obj ~= nil and chainMatches(obj.Parent, CP_WORDS, 12))
end

local function classifyRelation(inst, memo)
    local myChar = S.player.Character
    if myChar and (inst == myChar or inst:IsDescendantOf(myChar)) then return 1, myChar end
    local chain, curr, rel, ownerModel = {}, inst and inst.Parent, 0, nil
    while curr and curr ~= Svc.Workspace do
        local cached = memo[curr]
        if cached ~= nil then rel, ownerModel = cached.rel, cached.model; break end
        chain[#chain + 1] = curr
        if curr.ClassName == "Model" then
            if Svc.Players:GetPlayerFromCharacter(curr) ~= nil then
                rel, ownerModel = (curr == myChar) and 1 or 2, curr; break
            elseif curr:FindFirstChildOfClass("Humanoid") or curr:FindFirstChildOfClass("AnimationController") then
                rel, ownerModel = 3, curr; break
            end
        end
        curr = curr.Parent
    end
    local entry = { rel = rel, model = ownerModel }
    for i = 1, #chain do memo[chain[i]] = entry end
    return rel, ownerModel
end

local origAtmospheres = setmetatable({}, { __mode = "k" })

local function neutralizeAtmosphere(atm, destroyNow)
    if not atm or atm.ClassName ~= "Atmosphere" then return end
    if not destroyNow and origAtmospheres[atm] == nil then
        origAtmospheres[atm] = { atm.Density, atm.Haze, atm.Glare }
    end
    pcall(function() atm.Density, atm.Haze, atm.Glare = 0, 0, 0 end)
    if destroyNow then origAtmospheres[atm] = nil; pcall(function() atm:Destroy() end) end
end

local function syncAtmospheres()
    if S.fpsBoosted or S.fullbrightEnabled then
        for _, v in ipairs(Svc.Lighting:GetDescendants()) do
            if v.ClassName == "Atmosphere" then neutralizeAtmosphere(v, S.fpsBoosted == true) end
        end
        if S.fpsBoosted then table.clear(origAtmospheres) end
    else
        for atm, orig in pairs(origAtmospheres) do
            if atm and atm.Parent then
                pcall(function() atm.Density, atm.Haze, atm.Glare = orig[1], orig[2], orig[3] end)
            end
        end
        table.clear(origAtmospheres)
    end
end
F.syncAtmospheres = syncAtmospheres

local function isFlatSignShape(part)
    local sx, sy, sz = part.Size.X, part.Size.Y, part.Size.Z
    local minD, maxD = math.min(sx, sy, sz), math.max(sx, sy, sz)
    return minD <= 0.65 and ((sx + sy + sz) - minD - maxD) >= 1.0 and maxD <= 8.5
end

local function hasTreeChain(inst)
    return chainMatches(inst, TREE_WORDS, 4) or chainMatches(inst, FOLIAGE_WORDS, 4)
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
    if part:FindFirstChildOfClass("Decal") and (isFlatSignShape(part) or (not part.CanCollide and part.Transparency >= 0.85 and not hasTreeChain(part))) then
        return true
    end
    return chainMatches(part, KEEP_GAMEPLAY_WORDS, 4) or isSignboardObj(part) or isCheckpointObj(part)
end

local function isFoliageOrDecorPart(part, origMat)
    if not part or part.CanCollide or not part.Anchored or NON_FOLIAGE_PART[part.ClassName] then return false end
    local cam = Svc.Workspace.CurrentCamera
    if cam and part:IsDescendantOf(cam) and not isProtectedInteractivePart(part) then
        if part.Transparency >= 0.75 or chainMatches(part, CAM_WEATHER_WORDS, 8, cam) then return true end
    end
    if part.Transparency >= 0.88 or isProtectedInteractivePart(part) then return false end
    if origMat == Enum.Material.LeafyGrass or origMat == Enum.Material.Grass then return true end
    local sm = part:FindFirstChildOfClass("SpecialMesh")
    if (sm and hasWord(sm.Name:lower(), FOLIAGE_WORDS)) or chainMatches(part, FOLIAGE_WORDS, 4) then return true end
    if chainMatches(part.Parent, TREE_WORDS, 3) and (part.ClassName == "MeshPart" or sm ~= nil) then
        local dbl = false
        if part.ClassName == "MeshPart" then pcall(function() dbl = part.DoubleSided end) end
        return dbl or sm ~= nil or part.Transparency > 0.01 or origMat == Enum.Material.Fabric
    end
    return false
end

local function shouldPreserveMeshTexture(inst)
    local p = BASE_PART[inst.ClassName] and inst or inst.Parent
    return p ~= nil and (isSignboardObj(p) or isCheckpointObj(p)
        or p:FindFirstChildOfClass("SurfaceGui") ~= nil or p:FindFirstChildOfClass("BillboardGui") ~= nil)
end

local function shouldPreserveDecalOrSign(inst)
    local p = inst and inst.Parent
    if not p then return false end
    if shouldPreserveMeshTexture(p) or chainMatches(inst, KEEP_GAMEPLAY_WORDS, 4)
        or hasWord((inst.Name .. " " .. p.Name):lower(), SIGN_WORDS) then
        return true
    end
    return inst.ClassName == "Decal" and BASE_PART[p.ClassName]
        and (isFlatSignShape(p) or (not p.CanCollide and p.Transparency >= 0.85 and not hasTreeChain(p)))
end

local fpsState = {
    busy = false, zoneSweeping = false, streamWorkerActive = false,
    purgedCount = 0, foliagePurged = 0, accPurged = 0,
    lastSweepPos = nil, savedEngine = nil,
    streamQueue = {}, detachedMatVariants = {}, charConns = {}, farCharConns = {},
    queuedSet = setmetatable({}, { __mode = "k" }),
    processedSet = setmetatable({}, { __mode = "k" }),
    purgedSet = setmetatable({}, { __mode = "k" }),
    culledChars = setmetatable({}, { __mode = "k" }),
    origParts = setmetatable({}, { __mode = "k" }),
    origSpecialMeshes = setmetatable({}, { __mode = "k" }),
    origSkies = setmetatable({}, { __mode = "k" }),
    origSounds = setmetatable({}, { __mode = "k" }),
    origHumanoids = setmetatable({}, { __mode = "k" }),
    origGuis = setmetatable({}, { __mode = "k" }),
    origVideos = setmetatable({}, { __mode = "k" }),
    origClickDets = setmetatable({}, { __mode = "k" })
}

local FAR_CLICK_DIST = 10000
local FAR_RAY_DIST = 5000

local function syncFpsButtonVisual()
    if UI.fpsBtn and UI.fpsBtn.Parent and F.formatToggleText then
        UI.fpsBtn.Text = F.formatToggleText("🥔 Boost FPS (Potato)", S.fpsBoosted == true)
    end
end

local function syncFarClickButtonVisual()
    if UI.farClickBtn and UI.farClickBtn.Parent and F.formatToggleText then
        UI.farClickBtn.Text = F.formatToggleText("Far Click", S.farClickEnabled == true)
    end
end

local function expandClickDetectorRange(cd)
    if not cd or not cd:IsA("ClickDetector") then return end
    if fpsState.origClickDets[cd] == nil then
        fpsState.origClickDets[cd] = cd.MaxActivationDistance
    end
    pcall(function() cd.MaxActivationDistance = FAR_CLICK_DIST end)
end

local function restoreAllClickDetectors()
    for cd, origDist in pairs(fpsState.origClickDets) do
        if cd and cd.Parent ~= nil then
            pcall(function() cd.MaxActivationDistance = origDist end)
        end
    end
    table.clear(fpsState.origClickDets)
end

local function attachFarClickToCharacter(chr)
    if not chr or not S.farClickEnabled or (S.player and chr == S.player.Character) then return end
    for _, desc in ipairs(chr:GetDescendants()) do
        if desc:IsA("ClickDetector") then
            expandClickDetectorRange(desc)
        elseif S.fpsBoosted and BASE_PART[desc.ClassName] then
            local orig = fpsState.origParts[desc]
            local wantQ = (orig and orig.CanQuery ~= nil) and orig.CanQuery or true
            pcall(function() desc.CanQuery = wantQ end)
        end
    end
    if fpsState.farCharConns[chr] then
        pcall(function() fpsState.farCharConns[chr]:Disconnect() end)
    end
    fpsState.farCharConns[chr] = chr.DescendantAdded:Connect(function(desc)
        if not S.farClickEnabled or Hub.Alive == false then return end
        if desc:IsA("ClickDetector") then
            expandClickDetectorRange(desc)
        elseif S.fpsBoosted and BASE_PART[desc.ClassName] then
            local orig = fpsState.origParts[desc]
            local wantQ = (orig and orig.CanQuery ~= nil) and orig.CanQuery or true
            pcall(function() desc.CanQuery = wantQ end)
        end
    end)
end

local function clearFarCharConns()
    for chr, conn in pairs(fpsState.farCharConns) do
        pcall(function() conn:Disconnect() end)
        fpsState.farCharConns[chr] = nil
    end
end

local function isHubProtected(v)
    return not v or v == S.spectateHighlight
        or (UI.gui ~= nil and (v == UI.gui or v:IsDescendantOf(UI.gui)))
        or (UI.espContainer ~= nil and (v == UI.espContainer or v:IsDescendantOf(UI.espContainer)))
end

local function simplifyPartVisuals(part, mode, chrModel)
    if not part or part.Parent == nil then return end
    local cls = part.ClassName
    local rec = fpsState.origParts[part]
    if not rec then
        rec = { Material = part.Material, Reflectance = part.Reflectance, CastShadow = part.CastShadow }
        fpsState.origParts[part] = rec
    end
    if mode == "player" then
        if rec.CanCollide == nil then
            rec.CanCollide, rec.CanTouch, rec.CanQuery = part.CanCollide, part.CanTouch, part.CanQuery
        end
        local keepQuery = S.farClickEnabled and ((rec.CanQuery ~= nil) and rec.CanQuery or true) or false
        pcall(function()
            part.CanCollide, part.CanTouch, part.CanQuery = false, false, keepQuery
            if not S.farClickEnabled and chrModel and fpsState.culledChars[chrModel] and part.Name ~= "HumanoidRootPart" then
                part.LocalTransparencyModifier = 1
            end
        end)
    elseif mode == "world" and not part.CanCollide and part.Anchored and not isProtectedInteractivePart(part) then
        if rec.CanTouch == nil then rec.CanTouch, rec.CanQuery = part.CanTouch, part.CanQuery end
        pcall(function()
            if part.CanTouch then part.CanTouch = false end
            if part.CanQuery then part.CanQuery = false end
        end)
    end
    pcall(function() part.Material, part.Reflectance, part.CastShadow = Enum.Material.SmoothPlastic, 0, false end)
    if cls == "MeshPart" and (mode == "player" or not shouldPreserveMeshTexture(part)) then
        pcall(function()
            if rec.TextureID == nil then rec.TextureID = part.TextureID end
            part.TextureID = ""
            if part.DoubleSided then
                if rec.DoubleSided == nil then rec.DoubleSided = true end
                part.DoubleSided = false
            end
        end)
        local okRf, rf = getPropSafe(part, "RenderFidelity")
        if okRf and rec.RenderFidelity == nil then rec.RenderFidelity = rf end
        setPropSafe(part, "RenderFidelity", Enum.RenderFidelity.Performance)
    elseif CSG_PART[cls] then
        local okRf, rf = getPropSafe(part, "RenderFidelity")
        if okRf and rec.RenderFidelity == nil then rec.RenderFidelity = rf end
        setPropSafe(part, "RenderFidelity", Enum.RenderFidelity.Performance)
    end
end

local function hardPurge(inst, deferredDestroy, kindTag)
    if isHubProtected(inst) or inst.Parent == nil then return false end
    if fpsState.purgedSet[inst] then return true end
    fpsState.purgedSet[inst] = true
    local cls = inst.ClassName
    pcall(function()
        if cls == "ParticleEmitter" or cls == "Trail" then
            inst.Enabled = false; inst:Clear()
        elseif cls == "Atmosphere" then
            inst.Density, inst.Haze, inst.Glare = 0, 0, 0
        elseif cls == "Explosion" or cls == "ForceField" then
            inst.Visible = false
        elseif cls == "Decal" or cls == "Texture" then
            inst.Transparency, inst.Texture = 1, ""
        elseif BASE_PART[cls] then
            inst.Transparency, inst.CanTouch, inst.CanQuery = 1, false, false
        else
            inst.Enabled = false
        end
    end)
    if kindTag == "acc" then fpsState.accPurged = fpsState.accPurged + 1
    elseif kindTag == "foliage" then fpsState.foliagePurged = fpsState.foliagePurged + 1
    else fpsState.purgedCount = fpsState.purgedCount + 1 end
    if deferredDestroy then
        task.defer(function()
            if inst and inst.Parent ~= nil and not isHubProtected(inst) then pcall(function() inst:Destroy() end) end
        end)
    else
        pcall(function() inst:Destroy() end)
    end
    return true
end

local function tryInstantPurge(v, cls, deferredDestroy)
    local mode = PURGE_VFX[cls]
    if not mode then return false end
    if isHubProtected(v) then return true end
    if mode == 3 then
        local okB, br = pcall(function() return v.Brightness end)
        if okB and br <= -0.5 then return true end
    elseif mode == 4 then
        local p = v.Parent
        if p and (chainMatches(v, KEEP_GAMEPLAY_WORDS, 4) or isCheckpointObj(p) or isSignboardObj(p)) then return true end
    end
    return hardPurge(v, deferredDestroy)
end

local function muteSoundSafe(snd)
    if fpsState.origSounds[snd] == nil then fpsState.origSounds[snd] = { snd.Volume, snd.IsPlaying } end
    pcall(function() snd.Volume = 0; if snd.IsPlaying or snd.Looped then snd:Stop() end end)
end

local function optimizeSingleInstance(v, memo, deferredDestroy)
    if isHubProtected(v) or v.Parent == nil or fpsState.processedSet[v] or fpsState.purgedSet[v] then return end
    local cls = v.ClassName
    if tryInstantPurge(v, cls, deferredDestroy) then return end

    if cls == "Sky" then
        if fpsState.origSkies[v] == nil then
            local rec = { Celestial = v.CelestialBodiesShown, Stars = v.StarCount }
            for i = 1, #SKY_TEX_PROPS do rec[SKY_TEX_PROPS[i]] = v[SKY_TEX_PROPS[i]] end
            fpsState.origSkies[v] = rec
        end
        pcall(function()
            v.CelestialBodiesShown, v.StarCount = false, 0
            for i = 1, #SKY_TEX_PROPS do v[SKY_TEX_PROPS[i]] = "" end
        end)
        fpsState.processedSet[v] = true
        return
    elseif cls == "MaterialVariant" then
        if v.Parent == MatService then
            if not table.find(fpsState.detachedMatVariants, v) then table.insert(fpsState.detachedMatVariants, v) end
            pcall(function() v.Parent = nil end)
        else
            hardPurge(v, deferredDestroy)
        end
        return
    elseif cls == "VideoFrame" then
        if fpsState.origVideos[v] == nil then fpsState.origVideos[v] = { v.Playing, v.Visible, v.Volume } end
        pcall(function() v.Playing, v.Volume, v.Visible = false, 0, false end)
        fpsState.processedSet[v] = true
        return
    end

    if not STREAM_TARGET[cls] then return end
    local isPart, isMeshObj = BASE_PART[cls] == true, MESH_OBJ[cls] == true
    local rel, ownerModel = classifyRelation(v, memo)

    if rel == 1 then
        if isPart then
            if not fpsState.origParts[v] then
                fpsState.origParts[v] = { Material = v.Material, Reflectance = v.Reflectance, CastShadow = v.CastShadow }
            end
            pcall(function() v.CastShadow = false end)
        elseif cls == "BillboardGui" then
            if fpsState.origGuis[v] == nil then fpsState.origGuis[v] = v.Enabled end
            pcall(function() v.Enabled = false end)
        end
        return
    elseif rel == 2 then
        if PLAYER_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Decal" or cls == "Texture"
            or cls == "BillboardGui" or cls == "SurfaceGui" then
            hardPurge(v, deferredDestroy, "acc")
        elseif cls == "Humanoid" then
            if not fpsState.origHumanoids[v] then
                fpsState.origHumanoids[v] = { v.DisplayDistanceType, v.HealthDisplayType, v.NameDisplayDistance, v.HealthDisplayDistance }
            end
            pcall(function()
                v.DisplayDistanceType, v.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
                v.NameDisplayDistance, v.HealthDisplayDistance = 0, 0
            end)
        elseif cls == "Sound" then
            muteSoundSafe(v)
        elseif isMeshObj then
            if fpsState.origSpecialMeshes[v] == nil then fpsState.origSpecialMeshes[v] = v.TextureId end
            pcall(function() v.TextureId = "" end)
        elseif isPart then
            simplifyPartVisuals(v, "player", ownerModel)
        end
        return
    elseif rel == 3 then
        if NPC_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Texture" then
            hardPurge(v, deferredDestroy, "acc")
        elseif cls == "Decal" and not shouldPreserveDecalOrSign(v) then
            hardPurge(v, deferredDestroy, "acc")
        elseif isMeshObj and not shouldPreserveMeshTexture(v) then
            if fpsState.origSpecialMeshes[v] == nil then fpsState.origSpecialMeshes[v] = v.TextureId end
            pcall(function() v.TextureId = "" end)
        elseif isPart then
            simplifyPartVisuals(v, "npc")
        end
        return
    end

    if cls == "Sound" then
        if v.Parent and (BASE_PART[v.Parent.ClassName] or v.Parent.ClassName == "Attachment") and v.Looped then
            muteSoundSafe(v); fpsState.processedSet[v] = true
        end
    elseif cls == "SurfaceAppearance" then
        if not shouldPreserveMeshTexture(v) then hardPurge(v, deferredDestroy) end
    elseif isMeshObj then
        if not shouldPreserveMeshTexture(v) then
            if fpsState.origSpecialMeshes[v] == nil then fpsState.origSpecialMeshes[v] = v.TextureId end
            pcall(function() v.TextureId = "" end)
        end
        fpsState.processedSet[v] = true
    elseif cls == "Texture" or cls == "Decal" then
        if not shouldPreserveDecalOrSign(v) then hardPurge(v, deferredDestroy) else fpsState.processedSet[v] = true end
    elseif isPart then
        if isFoliageOrDecorPart(v, v.Material) then
            hardPurge(v, deferredDestroy, "foliage")
        else
            simplifyPartVisuals(v, "world")
            fpsState.processedSet[v] = true
        end
    end
end

local function stripOtherCharacterAssets(chr, deferred)
    if not chr or chr.Parent == nil or not S.fpsBoosted or (S.player and chr == S.player.Character) then return end
    local memo = { [chr] = { rel = 2, model = chr } }
    for _, desc in ipairs(chr:GetDescendants()) do optimizeSingleInstance(desc, memo, deferred) end
end

local function getRefPos()
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if cam then return cam.CFrame.Position end
    local myHrp = F.getHRP(S.player)
    return myHrp and myHrp.Position or nil
end

local function updateCrowdDistanceCull()
    if not S.fpsBoosted or Hub.Alive == false then return end
    local refPos = getRefPos()
    if not refPos then return end
    local specUid = (S.activeSpectateTarget and S.activeSpectateTarget.UserId)
        or (S.spectatingPlayer and S.spectatingPlayer.UserId) or nil
    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if isOtherServerPlayer(p) and p.Character and p.Character.Parent ~= nil then
            local chr, uid = p.Character, p.UserId
            local hrp = chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head")
            local isFr = (S.friendCache and S.friendCache[uid] == true)
            local limit = fpsState.culledChars[chr] and (isFr and 242 or 102) or (isFr and 260 or 115)
            local wantCull = not S.farClickEnabled
                and not (specUid and uid == specUid)
                and hrp ~= nil
                and ((hrp.Position - refPos).Magnitude > limit)
            if (fpsState.culledChars[chr] == true) ~= wantCull then
                fpsState.culledChars[chr] = wantCull and true or nil
                local modVal = wantCull and 1 or 0
                for _, ch in ipairs(chr:GetChildren()) do
                    if BASE_PART[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then
                        pcall(function() ch.LocalTransparencyModifier = modVal end)
                    end
                end
            end
        end
    end
end

local function bindOtherPlayerTracker(p)
    if not isOtherServerPlayer(p) or fpsState.charConns[p.UserId] then return end
    local conns = {}
    fpsState.charConns[p.UserId] = conns
    conns[1] = p.CharacterAdded:Connect(function(newChr)
        if Hub.Alive == false then return end
        if S.farClickEnabled then
            task.delay(0.2, function()
                if Hub.Alive ~= false and S.farClickEnabled then attachFarClickToCharacter(newChr) end
            end)
        end
        if not S.fpsBoosted then return end
        for _, d in ipairs({ 0.25, 1.5 }) do
            task.delay(d, function()
                if Hub.Alive ~= false and S.fpsBoosted then
                    stripOtherCharacterAssets(newChr, true); pcall(updateCrowdDistanceCull)
                end
            end)
        end
    end)
    pcall(function()
        conns[2] = p.CharacterAppearanceLoaded:Connect(function(appChr)
            if Hub.Alive == false then return end
            if S.fpsBoosted then task.defer(stripOtherCharacterAssets, appChr, true) end
            if S.farClickEnabled then task.defer(attachFarClickToCharacter, appChr) end
        end)
    end)
end

for _, p in ipairs(Svc.Players:GetPlayers()) do bindOtherPlayerTracker(p) end
track(Svc.Players.PlayerAdded:Connect(function(p)
    bindOtherPlayerTracker(p)
    if isOtherServerPlayer(p) and p.Character then
        if S.fpsBoosted then task.defer(stripOtherCharacterAssets, p.Character, true) end
        if S.farClickEnabled then task.defer(attachFarClickToCharacter, p.Character) end
    end
end))
track(Svc.Players.PlayerRemoving:Connect(function(p)
    if p and p.Character and fpsState.farCharConns[p.Character] then
        pcall(function() fpsState.farCharConns[p.Character]:Disconnect() end)
        fpsState.farCharConns[p.Character] = nil
    end
    local list = p and fpsState.charConns[p.UserId]
    if list then
        for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
        fpsState.charConns[p.UserId] = nil
    end
end))

local function isScreenPointInsideHubUi(posVec)
    for _, frame in pairs({ UI.mainFrame, UI.inspectWindow, UI.chatWindow, UI.minIcon }) do
        if frame and frame.Parent and frame.Visible then
            local ap, as = frame.AbsolutePosition, frame.AbsoluteSize
            if posVec.X >= ap.X and posVec.X <= (ap.X + as.X) and posVec.Y >= ap.Y and posVec.Y <= (ap.Y + as.Y) then
                return true
            end
        end
    end
    return false
end

local function findOtherPlayerCharacterFromPart(inst)
    local curr = inst
    while curr and curr ~= Svc.Workspace do
        if curr.ClassName == "Model" then
            local plr = Svc.Players:GetPlayerFromCharacter(curr)
            if plr and isOtherServerPlayer(plr) then
                return plr, curr
            end
        end
        curr = curr.Parent
    end
    return nil, nil
end

local function resolveCharacterClickDetector(chr, hitPart)
    local curr = hitPart
    while curr and curr ~= chr and curr ~= Svc.Workspace do
        local cd = curr:FindFirstChildOfClass("ClickDetector")
        if cd then return cd end
        curr = curr.Parent
    end
    return chr:FindFirstChildOfClass("ClickDetector") or chr:FindFirstChildWhichIsA("ClickDetector", true)
end

local function resolveCharacterProximityPrompt(chr, hitPart)
    local curr = hitPart
    while curr and curr ~= chr and curr ~= Svc.Workspace do
        local pp = curr:FindFirstChildOfClass("ProximityPrompt")
        if pp and pp.Enabled then return pp end
        curr = curr.Parent
    end
    for _, desc in ipairs(chr:GetDescendants()) do
        if desc:IsA("ProximityPrompt") and desc.Enabled then
            return desc
        end
    end
    return nil
end

local function handleFarClickScreenTap(screenPos)
    if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false then return end
    if Svc.UIS:GetFocusedTextBox() or isScreenPointInsideHubUi(screenPos) then return end

    local cam = Svc.Workspace.CurrentCamera or S.camera
    if not cam then return end

    local unitRay = cam:ScreenPointToRay(screenPos.X, screenPos.Y)
    local excludeList = {}
    if S.player and S.player.Character then
        excludeList[1] = S.player.Character
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true

    local hitChr, hitPart, piercedBarrier = nil, nil, false
    for _ = 1, 8 do
        params.FilterDescendantsInstances = excludeList
        local res = Svc.Workspace:Raycast(unitRay.Origin, unitRay.Direction * FAR_RAY_DIST, params)
        if not res or not res.Instance then break end

        local inst = res.Instance
        local pFound, cFound = findOtherPlayerCharacterFromPart(inst)
        if pFound and cFound then
            local isOversizedGhost = inst.Transparency >= 0.95
                and math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) > 6
            if not isOversizedGhost then
                hitChr, hitPart = cFound, inst
                break
            end
            piercedBarrier = true
            excludeList[#excludeList + 1] = inst
        elseif not inst.CanCollide or inst.Transparency >= 0.15 then
            piercedBarrier = true
            excludeList[#excludeList + 1] = inst
        else
            break
        end
    end

    if not hitChr or not hitPart then return end

    local cd = resolveCharacterClickDetector(hitChr, hitPart)
    if cd then
        expandClickDetectorRange(cd)
        local nativeReached = false
        if not piercedBarrier then
            pcall(function()
                local mouse = S.player:GetMouse()
                local mTarget = mouse and mouse.Target or nil
                local camDist = (hitPart.Position - unitRay.Origin).Magnitude
                if mTarget and mTarget:IsDescendantOf(hitChr) and camDist < 950 then
                    nativeReached = true
                end
            end)
        end
        if not nativeReached and fireClickDet then
            pcall(fireClickDet, cd)
        end
        return
    end

    local pp = resolveCharacterProximityPrompt(hitChr, hitPart)
    if pp and fireProxPrompt then
        local myHrp = F.getHRP(S.player)
        local charDist = myHrp and (hitPart.Position - myHrp.Position).Magnitude or FAR_RAY_DIST
        if piercedBarrier or charDist > pp.MaxActivationDistance then
            local origDist, origLos = pp.MaxActivationDistance, pp.RequiresLineOfSight
            pcall(function()
                pp.MaxActivationDistance = FAR_CLICK_DIST
                pp.RequiresLineOfSight = false
            end)
            pcall(fireProxPrompt, pp)
            task.delay(0.12, function()
                if pp and pp.Parent ~= nil then
                    pcall(function()
                        pp.MaxActivationDistance = origDist
                        pp.RequiresLineOfSight = origLos
                    end)
                end
            end)
        end
    end
end

local pendingFarPointers = setmetatable({}, { __mode = "k" })

track(Svc.UIS.InputBegan:Connect(function(input, gpe)
    if not S.farClickEnabled or gpe then return end
    local ut = input.UserInputType
    if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch then
        pendingFarPointers[input] = {
            pos = Vector2.new(input.Position.X, input.Position.Y),
            t = os.clock()
        }
    end
end))

track(Svc.UIS.InputEnded:Connect(function(input)
    local rec = pendingFarPointers[input]
    if not rec then return end
    pendingFarPointers[input] = nil
    if not S.farClickEnabled then return end
    local endPos = Vector2.new(input.Position.X, input.Position.Y)
    if (endPos - rec.pos).Magnitude <= 12 and (os.clock() - rec.t) <= 0.35 then
        handleFarClickScreenTap(endPos)
    end
end))

local function syncOtherPlayersQueryForPotato()
    if not S.fpsBoosted then return end
    for _, p in ipairs(Svc.Players:GetPlayers()) do
        if isOtherServerPlayer(p) and p.Character then
            for _, desc in ipairs(p.Character:GetDescendants()) do
                if BASE_PART[desc.ClassName] then
                    local orig = fpsState.origParts[desc]
                    local wantQ = S.farClickEnabled and ((orig and orig.CanQuery ~= nil) and orig.CanQuery or true) or false
                    pcall(function() desc.CanQuery = wantQ end)
                end
            end
        end
    end
    pcall(updateCrowdDistanceCull)
end

F.setFarClickState = function(state, silent)
    local want = (state == true)
    S.farClickEnabled = want
    syncFarClickButtonVisual()

    if want then
        for _, p in ipairs(Svc.Players:GetPlayers()) do
            if isOtherServerPlayer(p) then
                bindOtherPlayerTracker(p)
                if p.Character then attachFarClickToCharacter(p.Character) end
            end
        end
        syncOtherPlayersQueryForPotato()
        if not silent and F.Notify then
            F.Notify("Far Click ON", "Bisa klik pop-up / interaksi pemain dari jarak jauh!", 2.2)
        end
    else
        table.clear(pendingFarPointers)
        clearFarCharConns()
        restoreAllClickDetectors()
        syncOtherPlayersQueryForPotato()
        if not silent and F.Notify then
            F.Notify("Far Click OFF", "Jarak klik pemain kembali normal.", 2)
        end
    end
end

F.toggleFarClick = function()
    F.setFarClickState(not S.farClickEnabled, false)
end

local lockingLighting = false
local function enforcePotatoLightingProps()
    if lockingLighting or not S.fpsBoosted or Hub.Alive == false then return end
    lockingLighting = true
    pcall(function()
        if Svc.Lighting.GlobalShadows ~= false then
            if not S.fullbrightEnabled and S.origLighting then S.origLighting.GlobalShadows = true end
            Svc.Lighting.GlobalShadows = false
        end
        for i = 1, #LIGHT_ZERO_PROPS do
            local k = LIGHT_ZERO_PROPS[i]
            if Svc.Lighting[k] ~= 0 then
                if fpsState.savedEngine then fpsState.savedEngine[k] = Svc.Lighting[k] end
                Svc.Lighting[k] = 0
            end
        end
    end)
    lockingLighting = false
end

for _, prop in ipairs({ "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness" }) do
    pcall(function() track(Svc.Lighting:GetPropertyChangedSignal(prop):Connect(enforcePotatoLightingProps)) end)
end

local function reassertZoneEngineFlags()
    if not S.fpsBoosted or Hub.Alive == false then return end
    pcall(function()
        local rend = settings().Rendering
        rend.QualityLevel, rend.EditQualityLevel = Enum.QualityLevel.Level01, Enum.QualityLevel.Level01
        pcall(function() rend.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04 end)
        setPropSafe(rend, "EagerBulkExecution", false)
        for i = 1, #REND_ZERO_PROPS do setPropSafe(rend, REND_ZERO_PROPS[i], 0) end
    end)
    if not S.activeSpectateTarget and not S.spectatingPlayer then
        setPropSafe(Svc.Workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic)
    end
    pcall(function() Svc.Workspace.GlobalWind = Vector3.zero end)
    local tr = Svc.Workspace.Terrain
    if tr then setPropSafe(tr, "Decoration", false); setPropSafe(tr, "CastShadow", false) end
    enforcePotatoLightingProps()
    syncAtmospheres()
end

local function applyEngineFpsSettings()
    if not fpsState.savedEngine then
        local st = { WsProps = {}, RendProps = {} }
        for i = 1, #LIGHT_ZERO_PROPS do st[LIGHT_ZERO_PROPS[i]] = Svc.Lighting[LIGHT_ZERO_PROPS[i]] end
        pcall(function() st.GlobalWind, st.HasWind = Svc.Workspace.GlobalWind, true end)
        if SoundSvc then pcall(function() st.AmbientReverb = SoundSvc.AmbientReverb end) end
        local okS, vS = getPropSafe(Svc.Workspace, "StreamOutBehavior")
        if okS then st.WsProps.StreamOutBehavior = vS end
        for k in pairs(WS_TARGET_PROPS) do
            local okP, valP = getPropSafe(Svc.Workspace, k)
            if okP then st.WsProps[k] = valP end
        end
        pcall(function()
            local rend = settings().Rendering
            st.QualityLevel, st.EditQualityLevel, st.HasQuality = rend.QualityLevel, rend.EditQualityLevel, true
            pcall(function() st.MeshDetail = rend.MeshPartDetailLevel end)
            local okE, vE = getPropSafe(rend, "EagerBulkExecution")
            if okE then st.RendProps.EagerBulkExecution = vE end
            for i = 1, #REND_ZERO_PROPS do
                local okR, valR = getPropSafe(rend, REND_ZERO_PROPS[i])
                if okR then st.RendProps[REND_ZERO_PROPS[i]] = valR end
            end
        end)
        local okT, tech = getPropSafe(Svc.Lighting, "Technology")
        if okT then st.LightingTech = tech end
        if MatService then
            local okM, m22 = getPropSafe(MatService, "Use2022Materials")
            if okM and type(m22) == "boolean" then st.Mat2022 = m22 end
        end
        local tr = Svc.Workspace.Terrain
        if tr then
            st.Water = {}
            for i = 1, #WATER_PROPS do st.Water[i] = tr[WATER_PROPS[i]] end
            local okD, decV = getPropSafe(tr, "Decoration")
            if okD then st.TerrainDec = decV end
            local okC, csV = getPropSafe(tr, "CastShadow")
            if okC then st.TerrainShadow = csV end
        end
        fpsState.savedEngine = st
    end

    reassertZoneEngineFlags()
    for k, v in pairs(WS_TARGET_PROPS) do setPropSafe(Svc.Workspace, k, v) end
    if SoundSvc then
        pcall(function() SoundSvc.AmbientReverb = Enum.ReverbType.NoReverb end)
        for _, se in ipairs(SoundSvc:GetDescendants()) do
            if PURGE_VFX[se.ClassName] == 1 then hardPurge(se, false) end
        end
    end
    if not setPropSafe(Svc.Lighting, "Technology", Enum.Technology.Compatibility) then
        setPropSafe(Svc.Lighting, "Technology", Enum.Technology.Voxel)
    end
    if MatService then
        setPropSafe(MatService, "Use2022Materials", false)
        for _, mv in ipairs(MatService:GetDescendants()) do
            if mv.ClassName == "MaterialVariant" and mv.Parent == MatService then
                if not table.find(fpsState.detachedMatVariants, mv) then table.insert(fpsState.detachedMatVariants, mv) end
                pcall(function() mv.Parent = nil end)
            elseif mv.ClassName == "TerrainDetail" then
                hardPurge(mv, false)
            end
        end
    end
    local tr = Svc.Workspace.Terrain
    if tr then pcall(function() for i = 1, #WATER_PROPS do tr[WATER_PROPS[i]] = 0 end end) end
end

local function sweepCameraRig()
    local cam = S.fpsBoosted and Hub.Alive ~= false and Svc.Workspace.CurrentCamera or nil
    if not cam then return end
    local memo = {}
    for _, cv in ipairs(cam:GetDescendants()) do optimizeSingleInstance(cv, memo, true) end
end

local function runIncrementalZoneSweep()
    if fpsState.zoneSweeping or fpsState.busy or not S.fpsBoosted or Hub.Alive == false then return end
    fpsState.zoneSweeping = true
    task.spawn(function()
        reassertZoneEngineFlags()
        sweepCameraRig()
        local memo = {}
        for _, lv in ipairs(Svc.Lighting:GetDescendants()) do optimizeSingleInstance(lv, memo, false) end
        local list, touched = Svc.Workspace:GetDescendants(), 0
        for idx = 1, #list do
            local item = list[idx]
            if item and not fpsState.processedSet[item] and not fpsState.purgedSet[item] then
                optimizeSingleInstance(item, memo, false)
                touched = touched + 1
            end
            if idx % 1100 == 0 or touched >= 550 then
                touched, memo = 0, {}
                task.wait()
                if Hub.Alive == false or not S.fpsBoosted then fpsState.zoneSweeping = false; return end
            end
        end
        pcall(collectgarbage, "step", 180)
        fpsState.zoneSweeping = false
    end)
end

track(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if S.fpsBoosted and Hub.Alive ~= false then task.defer(sweepCameraRig) end
end))
track(S.player.CharacterAdded:Connect(function()
    if S.fpsBoosted and Hub.Alive ~= false then
        task.delay(0.8, function()
            if Hub.Alive ~= false and S.fpsBoosted then
                fpsState.lastSweepPos = getRefPos(); runIncrementalZoneSweep(); pcall(updateCrowdDistanceCull)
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
            local refPos = getRefPos()
            if refPos and (not fpsState.lastSweepPos or (refPos - fpsState.lastSweepPos).Magnitude >= 95) then
                fpsState.lastSweepPos = refPos; runIncrementalZoneSweep()
            end
        end
    end
end)

local function restoreFpsBoost()
    S.fpsBoosted, fpsState.lastSweepPos = false, nil
    table.clear(fpsState.streamQueue); table.clear(fpsState.queuedSet)
    table.clear(fpsState.processedSet); table.clear(fpsState.purgedSet)

    for chr in pairs(fpsState.culledChars) do
        if chr and chr.Parent ~= nil then
            for _, ch in ipairs(chr:GetChildren()) do
                if BASE_PART[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then
                    pcall(function() ch.LocalTransparencyModifier = 0 end)
                end
            end
        end
    end
    table.clear(fpsState.culledChars)

    if MatService then
        for _, mv in ipairs(fpsState.detachedMatVariants) do if mv then pcall(function() mv.Parent = MatService end) end end
    end
    table.clear(fpsState.detachedMatVariants)

    for hum, h in pairs(fpsState.origHumanoids) do
        if hum and hum.Parent ~= nil then
            pcall(function() hum.DisplayDistanceType, hum.HealthDisplayType, hum.NameDisplayDistance, hum.HealthDisplayDistance = h[1], h[2], h[3], h[4] end)
        end
    end
    table.clear(fpsState.origHumanoids)

    for g, en in pairs(fpsState.origGuis) do if g and g.Parent ~= nil then pcall(function() g.Enabled = en end) end end
    table.clear(fpsState.origGuis)

    for vid, v in pairs(fpsState.origVideos) do
        if vid and vid.Parent ~= nil then pcall(function() vid.Visible, vid.Volume, vid.Playing = v[2], v[3], v[1] end) end
    end
    table.clear(fpsState.origVideos)

    for part, orig in pairs(fpsState.origParts) do
        if part and part.Parent ~= nil then
            pcall(function()
                part.Material, part.Reflectance, part.CastShadow = orig.Material, orig.Reflectance, orig.CastShadow
                if orig.CanCollide ~= nil then part.CanCollide = orig.CanCollide end
                if orig.CanTouch ~= nil then part.CanTouch = orig.CanTouch end
                if orig.CanQuery ~= nil then part.CanQuery = orig.CanQuery end
            end)
            if part.ClassName == "MeshPart" then
                if orig.TextureID ~= nil then pcall(function() part.TextureID = orig.TextureID end) end
                if orig.DoubleSided ~= nil then pcall(function() part.DoubleSided = orig.DoubleSided end) end
            end
            if orig.RenderFidelity ~= nil then setPropSafe(part, "RenderFidelity", orig.RenderFidelity) end
        end
    end
    table.clear(fpsState.origParts)

    for sm, tex in pairs(fpsState.origSpecialMeshes) do if sm and sm.Parent ~= nil then pcall(function() sm.TextureId = tex end) end end
    table.clear(fpsState.origSpecialMeshes)

    for sky, origSky in pairs(fpsState.origSkies) do
        if sky and sky.Parent ~= nil then
            pcall(function()
                sky.CelestialBodiesShown, sky.StarCount = origSky.Celestial, origSky.Stars
                for i = 1, #SKY_TEX_PROPS do sky[SKY_TEX_PROPS[i]] = origSky[SKY_TEX_PROPS[i]] end
            end)
        end
    end
    table.clear(fpsState.origSkies)

    for snd, s in pairs(fpsState.origSounds) do
        if snd and snd.Parent ~= nil then pcall(function() snd.Volume = s[1]; if s[2] and not snd.IsPlaying then snd:Play() end end) end
    end
    table.clear(fpsState.origSounds)

    if fpsState.savedEngine then
        local st = fpsState.savedEngine
        fpsState.savedEngine = nil
        pcall(function()
            local rend = settings().Rendering
            if st.HasQuality then rend.QualityLevel, rend.EditQualityLevel = st.QualityLevel, st.EditQualityLevel end
            if st.MeshDetail then pcall(function() rend.MeshPartDetailLevel = st.MeshDetail end) end
            for k, v in pairs(st.RendProps) do setPropSafe(rend, k, v) end
        end)
        for k, v in pairs(st.WsProps) do setPropSafe(Svc.Workspace, k, v) end
        if st.HasWind then pcall(function() Svc.Workspace.GlobalWind = st.GlobalWind end) end
        if SoundSvc and st.AmbientReverb ~= nil then pcall(function() SoundSvc.AmbientReverb = st.AmbientReverb end) end
        pcall(function() for i = 1, #LIGHT_ZERO_PROPS do Svc.Lighting[LIGHT_ZERO_PROPS[i]] = st[LIGHT_ZERO_PROPS[i]] end end)
        if st.LightingTech ~= nil then setPropSafe(Svc.Lighting, "Technology", st.LightingTech) end
        if MatService and st.Mat2022 ~= nil then setPropSafe(MatService, "Use2022Materials", st.Mat2022) end
        local tr = Svc.Workspace.Terrain
        if tr and st.Water then
            pcall(function() for i = 1, #WATER_PROPS do tr[WATER_PROPS[i]] = st.Water[i] end end)
            setPropSafe(tr, "Decoration", st.TerrainDec ~= nil and st.TerrainDec or true)
            if st.TerrainShadow ~= nil then setPropSafe(tr, "CastShadow", st.TerrainShadow) end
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
        local drained = 0
        while Hub.Alive ~= false and S.fpsBoosted and #fpsState.streamQueue > 0 do
            local batch, memo = fpsState.streamQueue, {}
            fpsState.streamQueue = {}
            for idx = 1, #batch do
                local item = batch[idx]
                if item then
                    fpsState.queuedSet[item] = nil
                    optimizeSingleInstance(item, memo, false)
                    drained = drained + 1
                end
                if idx % 650 == 0 then
                    memo = {}; task.wait()
                    if Hub.Alive == false or not S.fpsBoosted then
                        fpsState.streamWorkerActive = false
                        table.clear(fpsState.streamQueue); table.clear(fpsState.queuedSet)
                        return
                    end
                end
            end
            if #fpsState.streamQueue > 0 then task.wait(0.06) end
        end
        fpsState.streamWorkerActive = false
        if drained >= 1200 then pcall(collectgarbage, "step", 220) end
        if Hub.Alive ~= false and S.fpsBoosted and #fpsState.streamQueue > 0 then startStreamDrainWorker() end
    end)
end

local function enqueueStreamedFpsInstance(obj)
    if not Hub.Alive or not obj then return end
    local cls = obj.ClassName
    if not S.fpsBoosted then
        if S.fullbrightEnabled and cls == "Atmosphere" then task.defer(neutralizeAtmosphere, obj, false) end
        return
    end
    if fpsState.processedSet[obj] or fpsState.purgedSet[obj] or tryInstantPurge(obj, cls, true) then return end
    if STREAM_TARGET[cls] and not fpsState.queuedSet[obj] then
        fpsState.queuedSet[obj] = true
        fpsState.streamQueue[#fpsState.streamQueue + 1] = obj
        startStreamDrainWorker()
    end
end

track(Svc.Workspace.DescendantAdded:Connect(enqueueStreamedFpsInstance))
track(Svc.Lighting.DescendantAdded:Connect(enqueueStreamedFpsInstance))
if MatService then track(MatService.DescendantAdded:Connect(enqueueStreamedFpsInstance)) end
if SoundSvc then track(SoundSvc.DescendantAdded:Connect(enqueueStreamedFpsInstance)) end

F.togglePotatoFps = function(isAutoBoot)
    if fpsState.busy then return end
    if S.fpsBoosted then
        if isAutoBoot == true then return end
        writeSavedFpsPref(false); restoreFpsBoost()
        if F.Notify then F.Notify("Potato Boost OFF", "Tekstur, langit & avatar dikembalikan ke normal!", 2.2) end
        return
    end
    if isAutoBoot ~= true then writeSavedFpsPref(true) end

    fpsState.busy = true
    fpsState.purgedCount, fpsState.foliagePurged, fpsState.accPurged = 0, 0, 0
    local memBefore = getMemoryMb()
    if not S.fullbrightEnabled and S.origLighting then S.origLighting.GlobalShadows = Svc.Lighting.GlobalShadows end
    S.fpsBoosted = true
    syncFpsButtonVisual()

    task.spawn(function()
        applyEngineFpsSettings()
        syncAtmospheres()
        for _, p in ipairs(Svc.Players:GetPlayers()) do
            if isOtherServerPlayer(p) then
                bindOtherPlayerTracker(p)
                if p.Character then stripOtherCharacterAssets(p.Character, false) end
            end
        end
        local memo = {}
        for _, lv in ipairs(Svc.Lighting:GetDescendants()) do optimizeSingleInstance(lv, memo, false) end
        sweepCameraRig()
        local list = Svc.Workspace:GetDescendants()
        for idx = 1, #list do
            if idx % 900 == 0 then
                memo = {}; task.wait()
                if Hub.Alive == false or not S.fpsBoosted then fpsState.busy = false; return end
            end
            optimizeSingleInstance(list[idx], memo, false)
        end
        fpsState.lastSweepPos = getRefPos()
        pcall(updateCrowdDistanceCull)
        task.wait(0.25); pcall(collectgarbage, "collect"); task.wait(0.15)
        fpsState.busy = false
        if Hub.Alive ~= false and S.fpsBoosted then
            syncFpsButtonVisual()
            if #fpsState.streamQueue > 0 then startStreamDrainWorker() end
            local memAfter = getMemoryMb()
            if F.Notify then
                local titleTxt = (isAutoBoot == true) and "Auto-Potato Dungeon ON" or "Potato Mode Aktif"
                local suffix = (memBefore and memAfter)
                    and string.format("RAM: %d MB (-%d MB)", memAfter, math.max(0, memBefore - memAfter))
                    or "Dungeon Sync ON!"
                F.Notify(titleTxt, string.format("VFX:%d | Prop:%d | Avatar:%d dihapus! %s",
                    fpsState.purgedCount, fpsState.foliagePurged, fpsState.accPurged, suffix), 3.3)
            end
        end
    end)
end

if readSavedFpsPref() then
    task.delay(0.35, function()
        if Hub.Alive ~= false and not S.fpsBoosted and F.togglePotatoFps then F.togglePotatoFps(true) end
    end)
end

track({
    Disconnect = function()
        if S.farClickEnabled then
            S.farClickEnabled = false
            table.clear(pendingFarPointers)
            clearFarCharConns()
            restoreAllClickDetectors()
        end
        for uid, list in pairs(fpsState.charConns) do
            for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
            fpsState.charConns[uid] = nil
        end
        if S.fpsBoosted then restoreFpsBoost() else syncAtmospheres() end
    end
})

return true
