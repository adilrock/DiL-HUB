local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.fpsBoosted = false
if S.farClickEnabled == nil then S.farClickEnabled = true end

pcall(function()
  local oldPref = tostring(S.SAVE_FOLDER or "DiLHub_CP") .. "/PotatoFPS_Pref.json"
  if type(isfile) == "function" and type(delfile) == "function" and isfile(oldPref) then delfile(oldPref) end
end)

local function getOptSvc(name)
  local ok, s = pcall(function() local r = game:GetService(name); return (cloneref and cloneref(r)) or r end)
  return ok and s or nil
end

local MatService, StatsService, SoundSvc = getOptSvc("MaterialService"), getOptSvc("Stats"), getOptSvc("SoundService")
local rawWs, rawLP = workspace, game:GetService("Players").LocalPlayer

local getHid = (type(gethiddenproperty) == "function" and gethiddenproperty) or (type(get_hidden_prop) == "function" and get_hidden_prop) or nil
local setHid = (type(sethiddenproperty) == "function" and sethiddenproperty) or (type(set_hidden_prop) == "function" and set_hidden_prop) or nil
local fireCD = (type(fireclickdetector) == "function" and fireclickdetector) or nil
local firePP = (type(fireproximityprompt) == "function" and fireproximityprompt) or nil
local getConns = (type(getconnections) == "function" and getconnections) or nil

local function getPropSafe(inst, prop)
  if not inst then return false, nil end
  if getHid then
    local okH, vH = pcall(getHid, inst, prop)
    if okH and vH ~= nil then return true, vH end
  end
  local ok, v = pcall(function() return inst[prop] end)
  return (ok and v ~= nil), v
end

local function setPropSafe(inst, prop, val)
  if not inst or val == nil then return false end
  if setHid and pcall(setHid, inst, prop, val) then return true end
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

local function getMemoryMb()
  if not StatsService then return nil end
  local ok, mb = pcall(function() return StatsService:GetTotalMemoryUsageMb() end)
  return (ok and type(mb) == "number" and mb > 0) and math.floor(mb + 0.5) or nil
end

local function isOtherPlr(p)
  if not p or not S.player then return false end
  local ok, r = pcall(function() return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players") end)
  return ok and r == true
end

local SIGN_W = splitWords("board sign papan plang leaderboard list display menu petunjuk arah kode clue arrow panah guide aturan rules banner poster info rune")
local CP_W = splitWords("checkpoints checkpoint stages stage cps cp pos puncak summit spawns spawnlocations")
local FOLIAGE_W = splitWords("leaf leaves foliage daun bush semak grass rumput fern ilalang lalang weed vine moss lumut flower bunga petal kelopak shrub hedge ivy ranting twig canopy pineneedle dandelion sakura mushroom jamur pebble kerikil debris ornament hiasan decor lantern lentera icicle firefly butterfly cobweb spiderweb seaweed coral")
local TREE_W = splitWords("tree pohon pine cemara sakura palm kelapa bamboo bambu plant tanaman forest hutan")
local WEATHER_W = splitWords("rain snow weather fog mist wind cloud dust storm hujan salju kabut awan vignette blur")
local GAMEPLAY_W = splitWords("kill lava laser trap damage dmg hurt dead tele portal pad zone trigger sensor stage cp pos check summit puncak spawn finish goal waypoint aoe telegraph warning danger indicator marker circle ring reticle attack hitbox skill projectile orb chest loot drop crate treasure reward key door gate lever switch button puzzle altar shrine crystal")
local SKY_PROPS = splitWords("SkyboxBk SkyboxDn SkyboxFt SkyboxLf SkyboxRt SkyboxUp SunTextureId MoonTextureId")
local LIGHT_ZERO = splitWords("EnvironmentDiffuseScale EnvironmentSpecularScale ShadowSoftness")
local REND_ZERO = splitWords("FRMMinGrassDistance FRMMaxGrassDistance FRMMinShadowDistance FRMMaxShadowDistance")
local WATER_PROPS = splitWords("WaterWaveSize WaterWaveSpeed WaterReflectance WaterTransparency")

local PURGE_VFX = splitSet("ParticleEmitter Trail Sparkles Smoke Fire Explosion Atmosphere Clouds BloomEffect BlurEffect DepthOfFieldEffect SunRaysEffect ForceField PointLight SpotLight SurfaceLight TerrainDetail EchoSoundEffect ReverbSoundEffect EqualizerSoundEffect ChorusSoundEffect CompressorSoundEffect DistortionSoundEffect FlangeSoundEffect PitchShiftSoundEffect TremoloSoundEffect", 1)
PURGE_VFX.Highlight, PURGE_VFX.ColorCorrectionEffect, PURGE_VFX.Beam = 2, 3, 4

local BASE_PART = splitSet("Part MeshPart UnionOperation IntersectOperation WedgePart CornerWedgePart TrussPart SpawnLocation Seat VehicleSeat SkateboardPlatform FlagStand")
local CSG_PART = { UnionOperation = true, IntersectOperation = true }
local NON_FOLIAGE = splitSet("SpawnLocation Seat VehicleSeat TrussPart SkateboardPlatform FlagStand")
local PLR_STRIP = splitSet("Accessory Hat CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local NPC_STRIP = splitSet("CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local MESH_OBJ = { SpecialMesh = true, FileMesh = true }
local STREAM_TGT = splitSet("SurfaceAppearance SpecialMesh FileMesh Texture Decal MaterialVariant Sky Sound BillboardGui SurfaceGui Humanoid VideoFrame")
for k in pairs(BASE_PART) do STREAM_TGT[k] = true end
for k in pairs(PLR_STRIP) do STREAM_TGT[k] = true end

local WS_PROPS = {
  ClientAnimatorThrottling = Enum.ClientAnimatorThrottlingMode.Enabled,
  InterpolationThrottling = Enum.InterpolationThrottlingMode.Enabled,
  PhysicsSteppingMethod = Enum.PhysicsSteppingMethod.Adaptive,
  Retargeting = Enum.AnimatorRetargetingMode.Disabled,
  MeshPartHeadsAndAccessories = Enum.MeshPartHeadsAndAccessories.Disabled,
  RenderingCacheOptimizations = Enum.RenderingCacheOptimizationMode.Enabled
}

local function hasWord(s, words)
  for i = 1, #words do if s:find(words[i], 1, true) then return true end end
  return false
end

local function chainMatches(inst, words, maxD, stopAt)
  local c, d, lim = inst, 0, stopAt or Svc.Workspace
  while c and c ~= lim and d < (maxD or 32) do
    if hasWord(c.Name:lower(), words) then return true end
    c, d = c.Parent, d + 1
  end
  return false
end

local function isSignObj(o) return (F.isSignboardOrGuiPart and F.isSignboardOrGuiPart(o)) or chainMatches(o, SIGN_W, 12) end
local function isCpObj(o) return (F.isInsideCheckpointContainer and F.isInsideCheckpointContainer(o)) or (o ~= nil and chainMatches(o.Parent, CP_W, 12)) end

local function classifyRel(inst, memo)
  local myChar = S.player.Character
  if myChar and (inst == myChar or inst:IsDescendantOf(myChar)) then return 1, myChar end
  local chain, c, rel, mdl = {}, inst and inst.Parent, 0, nil
  while c and c ~= Svc.Workspace do
    local hit = memo[c]
    if hit ~= nil then rel, mdl = hit.rel, hit.mdl; break end
    chain[#chain + 1] = c
    if c.ClassName == "Model" then
      if Svc.Players:GetPlayerFromCharacter(c) ~= nil then
        rel, mdl = (c == myChar) and 1 or 2, c; break
      elseif c:FindFirstChildOfClass("Humanoid") or c:FindFirstChildOfClass("AnimationController") then
        rel, mdl = 3, c; break
      end
    end
    c = c.Parent
  end
  local entry = { rel = rel, mdl = mdl }
  for i = 1, #chain do memo[chain[i]] = entry end
  return rel, mdl
end

local origAtm = setmetatable({}, { __mode = "k" })
local function neutralizeAtm(atm, destroyNow)
  if not atm or atm.ClassName ~= "Atmosphere" then return end
  if not destroyNow and origAtm[atm] == nil then origAtm[atm] = { atm.Density, atm.Haze, atm.Glare } end
  pcall(function() atm.Density, atm.Haze, atm.Glare = 0, 0, 0 end)
  if destroyNow then origAtm[atm] = nil; pcall(function() atm:Destroy() end) end
end

local function syncAtmospheres()
  if S.fpsBoosted or S.fullbrightEnabled then
    for _, v in ipairs(Svc.Lighting:GetDescendants()) do
      if v.ClassName == "Atmosphere" then neutralizeAtm(v, S.fpsBoosted == true) end
    end
    if S.fpsBoosted then table.clear(origAtm) end
  else
    for atm, o in pairs(origAtm) do
      if atm and atm.Parent then pcall(function() atm.Density, atm.Haze, atm.Glare = o[1], o[2], o[3] end) end
    end
    table.clear(origAtm)
  end
end
F.syncAtmospheres = syncAtmospheres

local function isFlatSign(p)
  local sx, sy, sz = p.Size.X, p.Size.Y, p.Size.Z
  local mn, mx = math.min(sx, sy, sz), math.max(sx, sy, sz)
  return mn <= 0.65 and ((sx + sy + sz) - mn - mx) >= 1.0 and mx <= 8.5
end

local function hasTreeChain(i) return chainMatches(i, TREE_W, 4) or chainMatches(i, FOLIAGE_W, 4) end

local function isProtectedPart(p)
  if not p then return true end
  if p:FindFirstChildOfClass("TouchTransmitter") or p:FindFirstChildWhichIsA("ProximityPrompt", true)
    or p:FindFirstChildWhichIsA("ClickDetector", true) or p:FindFirstChildWhichIsA("SurfaceGui", true)
    or p:FindFirstChildWhichIsA("BillboardGui", true) or p:FindFirstChildWhichIsA("Script", true)
    or p:FindFirstChildWhichIsA("LocalScript", true) then
    return true
  end
  if p:FindFirstChildOfClass("Decal") and (isFlatSign(p) or (not p.CanCollide and p.Transparency >= 0.85 and not hasTreeChain(p))) then return true end
  return chainMatches(p, GAMEPLAY_W, 4) or isSignObj(p) or isCpObj(p)
end

local function isFoliagePart(p, mat)
  if not p or p.CanCollide or not p.Anchored or NON_FOLIAGE[p.ClassName] then return false end
  local cam = Svc.Workspace.CurrentCamera
  if cam and p:IsDescendantOf(cam) and not isProtectedPart(p) then
    if p.Transparency >= 0.75 or chainMatches(p, WEATHER_W, 8, cam) then return true end
  end
  if p.Transparency >= 0.88 or isProtectedPart(p) then return false end
  if mat == Enum.Material.LeafyGrass or mat == Enum.Material.Grass then return true end
  local sm = p:FindFirstChildOfClass("SpecialMesh")
  if (sm and hasWord(sm.Name:lower(), FOLIAGE_W)) or chainMatches(p, FOLIAGE_W, 4) then return true end
  if chainMatches(p.Parent, TREE_W, 3) and (p.ClassName == "MeshPart" or sm ~= nil) then
    local dbl = false
    if p.ClassName == "MeshPart" then pcall(function() dbl = p.DoubleSided end) end
    return dbl or sm ~= nil or p.Transparency > 0.01 or mat == Enum.Material.Fabric
  end
  return false
end

local function keepMeshTex(i)
  local p = BASE_PART[i.ClassName] and i or i.Parent
  return p ~= nil and (isSignObj(p) or isCpObj(p) or p:FindFirstChildOfClass("SurfaceGui") ~= nil or p:FindFirstChildOfClass("BillboardGui") ~= nil)
end

local function keepDecal(i)
  local p = i and i.Parent
  if not p then return false end
  if keepMeshTex(p) or chainMatches(i, GAMEPLAY_W, 4) or hasWord((i.Name .. " " .. p.Name):lower(), SIGN_W) then return true end
  return i.ClassName == "Decal" and BASE_PART[p.ClassName] and (isFlatSign(p) or (not p.CanCollide and p.Transparency >= 0.85 and not hasTreeChain(p)))
end

local function isInteractiveBB(bb)
  return bb and bb.ClassName == "BillboardGui" and (bb.Active or bb:FindFirstChildWhichIsA("GuiButton", true) ~= nil)
end

local function weakMap() return setmetatable({}, { __mode = "k" }) end

local st = {
  busy = false, sweeping = false, draining = false,
  purged = 0, foliage = 0, acc = 0, lastPos = nil, savedEng = nil,
  queue = {}, matVars = {}, charConns = {}, farConns = {},
  queued = weakMap(), done = weakMap(), dead = weakMap(), culled = weakMap(),
  parts = weakMap(), meshes = weakMap(), skies = weakMap(), sounds = weakMap(),
  hums = weakMap(), guis = weakMap(), vids = weakMap(),
  cds = weakMap(), bbs = weakMap(), cdConns = weakMap(), cdTick = weakMap()
}

local FAR_LABEL, FAR_DIST, FAR_RAY, FAR_CLOSE = "🖱️ Far Click", 10000, 5000, 4.2
local plrMouse = nil
pcall(function() plrMouse = (S.player or rawLP):GetMouse() end)

local far = {
  inIdx = false, inNc = false,
  camPos = Vector3.zero, camLook = Vector3.new(0, 0, -1), ptrDir = nil,
  chars = {}, partChr = weakMap(), chrPlr = weakMap(), spoof = weakMap(),
  incParams = RaycastParams.new(), oneParams = RaycastParams.new(),
  hChr = nil, hPart = nil, hCF = nil, hReal = nil, hSp = nil, hExp = 0,
  cChr = nil, cPart = nil, cCF = nil, cReal = nil, cSp = nil, cExp = 0,
  actPart = nil, actCF = nil, prevIdx = nil
}
far.incParams.FilterType, far.incParams.IgnoreWater = Enum.RaycastFilterType.Include, true
far.oneParams.FilterType, far.oneParams.IgnoreWater = Enum.RaycastFilterType.Include, true

local function syncFpsBtn()
  if UI.fpsBtn and UI.fpsBtn.Parent and F.formatToggleText then UI.fpsBtn.Text = F.formatToggleText("🥔 Boost FPS (Potato)", S.fpsBoosted == true) end
end

local function syncFarBtn()
  if UI.farClickBtn and UI.farClickBtn.Parent and F.formatToggleText then UI.farClickBtn.Text = F.formatToggleText(FAR_LABEL, S.farClickEnabled == true) end
end

local function truePos(part)
  if not part then return nil end
  far.inIdx = true
  local ok, p = pcall(function() return part.CFrame.Position end)
  far.inIdx = false
  return ok and p or nil
end

local function rebuildFarChars()
  local list = {}
  table.clear(far.chrPlr)
  for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherPlr(p) and p.Character and p.Character.Parent ~= nil then
      local chr = p.Character
      list[#list + 1], far.chrPlr[chr] = chr, p
      for _, d in ipairs(chr:GetDescendants()) do
        if BASE_PART[d.ClassName] then far.partChr[d] = chr end
      end
    end
  end
  far.chars, far.incParams.FilterDescendantsInstances = list, list
end

local function refreshFarSpoof()
  table.clear(far.spoof)
  far.hSp, far.cSp, far.actPart, far.actCF = nil, nil, nil, nil
  if not S.farClickEnabled or Hub.Alive == false then return end
  local now = os.clock()
  if far.hChr and (now > far.hExp or far.hChr.Parent == nil) then far.hChr, far.hPart, far.hCF, far.hReal = nil, nil, nil, nil end
  if far.cChr and (now > far.cExp or far.cChr.Parent == nil) then far.cChr, far.cPart, far.cCF, far.cReal = nil, nil, nil, nil end
  if far.cPart and far.cPart.Parent ~= nil and now <= far.cExp then
    far.actPart, far.actCF = far.cPart, far.cCF
  elseif far.hPart and far.hPart.Parent ~= nil then
    far.actPart, far.actCF = far.hPart, far.hCF
  end
  local myPos = truePos(F.getHRP(S.player))
  if not myPos then return end
  local function mapChar(chr, isClick)
    if not chr or chr.Parent == nil then return end
    local root = chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("Head")
    local rPos = truePos(root)
    if not rPos then return end
    if isClick then far.cReal = rPos else far.hReal = rPos end
    local diff = rPos - myPos
    if diff.Magnitude <= 8 then return end
    local sp = myPos + (diff.Unit * FAR_CLOSE)
    if isClick then far.cSp = sp else far.hSp = sp end
    for _, ch in ipairs(chr:GetChildren()) do
      if BASE_PART[ch.ClassName] then far.spoof[ch] = sp end
    end
  end
  if far.cChr then mapChar(far.cChr, true) end
  if far.hChr and far.hChr ~= far.cChr then
    mapChar(far.hChr, false)
  elseif far.hChr and far.hChr == far.cChr then
    far.hReal, far.hSp = far.cReal, far.cSp
  end
end

local function isNearFarTarget(pt)
  if typeof(pt) ~= "Vector3" then return false end
  return (far.cReal ~= nil and (pt - far.cReal).Magnitude <= 18)
    or (far.hReal ~= nil and (pt - far.hReal).Magnitude <= 18)
    or (far.cSp ~= nil and (pt - far.cSp).Magnitude <= 10)
    or (far.hSp ~= nil and (pt - far.hSp).Magnitude <= 10)
end

local function expandCD(cd)
  if not cd or not cd:IsA("ClickDetector") then return end
  if st.cds[cd] == nil then st.cds[cd] = cd.MaxActivationDistance end
  pcall(function() cd.MaxActivationDistance = FAR_DIST end)
  if not st.cdConns[cd] then
    local ok, c = pcall(function()
      return cd.MouseClick:Connect(function(plr)
        if not plr or plr == S.player or plr == rawLP then st.cdTick[cd] = os.clock() end
      end)
    end)
    if ok and c then st.cdConns[cd] = c end
  end
end

local function expandBB(bb)
  if not isInteractiveBB(bb) then return end
  local d = bb.MaxDistance
  if d > 0 and d < FAR_DIST then
    if st.bbs[bb] == nil then st.bbs[bb] = d end
    pcall(function() bb.MaxDistance = FAR_DIST end)
  end
end

local function restoreFarProps()
  for cd, c in pairs(st.cdConns) do pcall(function() c:Disconnect() end); st.cdConns[cd] = nil end
  for cd, d in pairs(st.cds) do if cd and cd.Parent ~= nil then pcall(function() cd.MaxActivationDistance = d end) end end
  table.clear(st.cds); table.clear(st.cdTick)
  for bb, d in pairs(st.bbs) do if bb and bb.Parent ~= nil then pcall(function() bb.MaxDistance = d end) end end
  table.clear(st.bbs)
end

local function applyFarDesc(desc, chr)
  if BASE_PART[desc.ClassName] then
    if chr then far.partChr[desc] = chr end
    if S.fpsBoosted then
      local o = st.parts[desc]
      pcall(function() desc.CanQuery = (o and o.CanQuery ~= nil) and o.CanQuery or true end)
    end
  elseif desc:IsA("ClickDetector") then
    expandCD(desc)
  elseif desc:IsA("BillboardGui") then
    expandBB(desc)
  elseif desc:IsA("GuiButton") then
    local bb = desc:FindFirstAncestorWhichIsA("BillboardGui")
    if bb and chr and bb:IsDescendantOf(chr) then expandBB(bb) end
  end
end

local function attachFarChar(chr)
  if not chr or not S.farClickEnabled or (S.player and chr == S.player.Character) then return end
  for _, d in ipairs(chr:GetDescendants()) do applyFarDesc(d, chr) end
  if st.farConns[chr] then pcall(function() st.farConns[chr]:Disconnect() end) end
  st.farConns[chr] = chr.DescendantAdded:Connect(function(d)
    if S.farClickEnabled and Hub.Alive ~= false then applyFarDesc(d, chr) end
  end)
  rebuildFarChars()
end

local function clearFarConns()
  for chr, c in pairs(st.farConns) do pcall(function() c:Disconnect() end); st.farConns[chr] = nil end
end

local function isHubProtected(v)
  return not v or v == S.spectateHighlight
    or (UI.gui ~= nil and (v == UI.gui or v:IsDescendantOf(UI.gui)))
    or (UI.espContainer ~= nil and (v == UI.espContainer or v:IsDescendantOf(UI.espContainer)))
end

local function simplifyPart(part, mode, chrMdl)
  if not part or part.Parent == nil then return end
  local cls = part.ClassName
  local rec = st.parts[part]
  if not rec then
    rec = { Material = part.Material, Reflectance = part.Reflectance, CastShadow = part.CastShadow }
    st.parts[part] = rec
  end
  if mode == "player" then
    if rec.CanCollide == nil then rec.CanCollide, rec.CanTouch, rec.CanQuery = part.CanCollide, part.CanTouch, part.CanQuery end
    local keepQ = S.farClickEnabled and ((rec.CanQuery ~= nil) and rec.CanQuery or true) or false
    pcall(function()
      part.CanCollide, part.CanTouch, part.CanQuery = false, false, keepQ
      if not S.farClickEnabled and chrMdl and st.culled[chrMdl] and part.Name ~= "HumanoidRootPart" then part.LocalTransparencyModifier = 1 end
    end)
  elseif mode == "world" and not part.CanCollide and part.Anchored and not isProtectedPart(part) then
    if rec.CanTouch == nil then rec.CanTouch, rec.CanQuery = part.CanTouch, part.CanQuery end
    pcall(function()
      if part.CanTouch then part.CanTouch = false end
      if part.CanQuery then part.CanQuery = false end
    end)
  end
  pcall(function() part.Material, part.Reflectance, part.CastShadow = Enum.Material.SmoothPlastic, 0, false end)
  if cls == "MeshPart" and (mode == "player" or not keepMeshTex(part)) then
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

local function hardPurge(inst, deferDel, tag)
  if isHubProtected(inst) or inst.Parent == nil then return false end
  if st.dead[inst] then return true end
  st.dead[inst] = true
  local cls = inst.ClassName
  pcall(function()
    if cls == "ParticleEmitter" or cls == "Trail" then inst.Enabled = false; inst:Clear()
    elseif cls == "Atmosphere" then inst.Density, inst.Haze, inst.Glare = 0, 0, 0
    elseif cls == "Explosion" or cls == "ForceField" then inst.Visible = false
    elseif cls == "Decal" or cls == "Texture" then inst.Transparency, inst.Texture = 1, ""
    elseif BASE_PART[cls] then inst.Transparency, inst.CanTouch, inst.CanQuery = 1, false, false
    else inst.Enabled = false end
  end)
  if tag == "acc" then st.acc = st.acc + 1
  elseif tag == "foliage" then st.foliage = st.foliage + 1
  else st.purged = st.purged + 1 end
  if deferDel then
    task.defer(function() if inst and inst.Parent ~= nil and not isHubProtected(inst) then pcall(function() inst:Destroy() end) end end)
  else
    pcall(function() inst:Destroy() end)
  end
  return true
end

local function tryPurgeVfx(v, cls, deferDel)
  local m = PURGE_VFX[cls]
  if not m then return false end
  if isHubProtected(v) then return true end
  if m == 3 then
    local okB, br = pcall(function() return v.Brightness end)
    if okB and br <= -0.5 then return true end
  elseif m == 4 then
    local p = v.Parent
    if p and (chainMatches(v, GAMEPLAY_W, 4) or isCpObj(p) or isSignObj(p)) then return true end
  end
  return hardPurge(v, deferDel)
end

local function muteSound(snd)
  if st.sounds[snd] == nil then st.sounds[snd] = { snd.Volume, snd.IsPlaying } end
  pcall(function() snd.Volume = 0; if snd.IsPlaying or snd.Looped then snd:Stop() end end)
end

local function optimizeInst(v, memo, deferDel)
  if isHubProtected(v) or v.Parent == nil or st.done[v] or st.dead[v] then return end
  local cls = v.ClassName
  if tryPurgeVfx(v, cls, deferDel) then return end
  if cls == "Sky" then
    if st.skies[v] == nil then
      local rec = { Celestial = v.CelestialBodiesShown, Stars = v.StarCount }
      for i = 1, #SKY_PROPS do rec[SKY_PROPS[i]] = v[SKY_PROPS[i]] end
      st.skies[v] = rec
    end
    pcall(function()
      v.CelestialBodiesShown, v.StarCount = false, 0
      for i = 1, #SKY_PROPS do v[SKY_PROPS[i]] = "" end
    end)
    st.done[v] = true
    return
  elseif cls == "MaterialVariant" then
    if v.Parent == MatService then
      if not table.find(st.matVars, v) then st.matVars[#st.matVars + 1] = v end
      pcall(function() v.Parent = nil end)
    else
      hardPurge(v, deferDel)
    end
    return
  elseif cls == "VideoFrame" then
    if st.vids[v] == nil then st.vids[v] = { v.Playing, v.Visible, v.Volume } end
    pcall(function() v.Playing, v.Volume, v.Visible = false, 0, false end)
    st.done[v] = true
    return
  end

  if not STREAM_TGT[cls] then return end
  local isPart, isMesh = BASE_PART[cls] == true, MESH_OBJ[cls] == true
  local rel, mdl = classifyRel(v, memo)
  if rel == 1 then
    if isPart then
      if not st.parts[v] then st.parts[v] = { Material = v.Material, Reflectance = v.Reflectance, CastShadow = v.CastShadow } end
      pcall(function() v.CastShadow = false end)
    elseif cls == "BillboardGui" then
      if st.guis[v] == nil then st.guis[v] = v.Enabled end
      pcall(function() v.Enabled = false end)
    end
    return
  elseif rel == 2 then
    if cls == "BillboardGui" and S.farClickEnabled and isInteractiveBB(v) then expandBB(v); return end
    if PLR_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Decal" or cls == "Texture" or cls == "BillboardGui" or cls == "SurfaceGui" then
      hardPurge(v, deferDel, "acc")
    elseif cls == "Humanoid" then
      if not st.hums[v] then st.hums[v] = { v.DisplayDistanceType, v.HealthDisplayType, v.NameDisplayDistance, v.HealthDisplayDistance } end
      pcall(function()
        v.DisplayDistanceType, v.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
        v.NameDisplayDistance, v.HealthDisplayDistance = 0, 0
      end)
    elseif cls == "Sound" then
      muteSound(v)
    elseif isMesh then
      if st.meshes[v] == nil then st.meshes[v] = v.TextureId end
      pcall(function() v.TextureId = "" end)
    elseif isPart then
      simplifyPart(v, "player", mdl)
    end
    return
  elseif rel == 3 then
    if NPC_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Texture" or (cls == "Decal" and not keepDecal(v)) then
      hardPurge(v, deferDel, "acc")
    elseif isMesh and not keepMeshTex(v) then
      if st.meshes[v] == nil then st.meshes[v] = v.TextureId end
      pcall(function() v.TextureId = "" end)
    elseif isPart then
      simplifyPart(v, "npc")
    end
    return
  end

  if cls == "Sound" then
    if v.Parent and (BASE_PART[v.Parent.ClassName] or v.Parent.ClassName == "Attachment") and v.Looped then muteSound(v); st.done[v] = true end
  elseif cls == "SurfaceAppearance" then
    if not keepMeshTex(v) then hardPurge(v, deferDel) end
  elseif isMesh then
    if not keepMeshTex(v) then
      if st.meshes[v] == nil then st.meshes[v] = v.TextureId end
      pcall(function() v.TextureId = "" end)
    end
    st.done[v] = true
  elseif cls == "Texture" or cls == "Decal" then
    if not keepDecal(v) then hardPurge(v, deferDel) else st.done[v] = true end
  elseif isPart then
    if isFoliagePart(v, v.Material) then hardPurge(v, deferDel, "foliage") else simplifyPart(v, "world"); st.done[v] = true end
  end
end

local function stripOtherChar(chr, deferDel)
  if not chr or chr.Parent == nil or not S.fpsBoosted or (S.player and chr == S.player.Character) then return end
  local memo = { [chr] = { rel = 2, mdl = chr } }
  for _, d in ipairs(chr:GetDescendants()) do optimizeInst(d, memo, deferDel) end
end

local function getRefPos()
  local cam = Svc.Workspace.CurrentCamera or S.camera
  return (cam and cam.CFrame.Position) or truePos(F.getHRP(S.player))
end

local function updateCrowdCull()
  if not S.fpsBoosted or Hub.Alive == false then return end
  local ref = getRefPos()
  if not ref then return end
  local specUid = (S.activeSpectateTarget and S.activeSpectateTarget.UserId) or (S.spectatingPlayer and S.spectatingPlayer.UserId) or nil
  for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherPlr(p) and p.Character and p.Character.Parent ~= nil then
      local chr, uid = p.Character, p.UserId
      local hPos = truePos(chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head"))
      local isFr = (S.friendCache and S.friendCache[uid] == true)
      local lim = st.culled[chr] and (isFr and 242 or 102) or (isFr and 260 or 115)
      local want = not S.farClickEnabled and not (specUid and uid == specUid) and hPos ~= nil and ((hPos - ref).Magnitude > lim)
      if (st.culled[chr] == true) ~= want then
        st.culled[chr] = want and true or nil
        local mv = want and 1 or 0
        for _, ch in ipairs(chr:GetChildren()) do
          if BASE_PART[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then pcall(function() ch.LocalTransparencyModifier = mv end) end
        end
      end
    end
  end
end

local function bindPlrTracker(p)
  if not isOtherPlr(p) or st.charConns[p.UserId] then return end
  local conns = {}
  st.charConns[p.UserId] = conns
  conns[1] = p.CharacterAdded:Connect(function(c)
    if Hub.Alive == false then return end
    if S.farClickEnabled then task.delay(0.2, function() if Hub.Alive ~= false and S.farClickEnabled then attachFarChar(c) end end) end
    if not S.fpsBoosted then return end
    for _, d in ipairs({ 0.25, 1.5 }) do
      task.delay(d, function() if Hub.Alive ~= false and S.fpsBoosted then stripOtherChar(c, true); pcall(updateCrowdCull) end end)
    end
  end)
  pcall(function()
    conns[2] = p.CharacterAppearanceLoaded:Connect(function(c)
      if Hub.Alive == false then return end
      if S.fpsBoosted then task.defer(stripOtherChar, c, true) end
      if S.farClickEnabled then task.defer(attachFarChar, c) end
    end)
  end)
end

for _, p in ipairs(Svc.Players:GetPlayers()) do bindPlrTracker(p) end
track(Svc.Players.PlayerAdded:Connect(function(p)
  bindPlrTracker(p)
  if isOtherPlr(p) and p.Character then
    if S.fpsBoosted then task.defer(stripOtherChar, p.Character, true) end
    if S.farClickEnabled then task.defer(attachFarChar, p.Character) end
  end
end))
track(Svc.Players.PlayerRemoving:Connect(function(p)
  if p and p.Character then
    if st.farConns[p.Character] then pcall(function() st.farConns[p.Character]:Disconnect() end); st.farConns[p.Character] = nil end
    if far.hChr == p.Character then far.hChr = nil end
    if far.cChr == p.Character then far.cChr = nil end
  end
  local list = p and st.charConns[p.UserId]
  if list then
    for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
    st.charConns[p.UserId] = nil
  end
  if S.farClickEnabled then task.defer(rebuildFarChars) end
end))

local function isOn2dUi(gx, gy)
  for _, f in pairs({ UI.main, UI.mainFrame, UI.inspectWindow, UI.chatWindow, UI.icon, UI.minIcon }) do
    if typeof(f) == "Instance" and f:IsA("GuiObject") and f.Parent and f.Visible then
      local ap, as = f.AbsolutePosition, f.AbsoluteSize
      if gx >= ap.X and gx <= (ap.X + as.X) and gy >= ap.Y and gy <= (ap.Y + as.Y) then return true end
    end
  end
  local pGui = S.player and S.player:FindFirstChildOfClass("PlayerGui")
  if pGui and pGui.GetGuiObjectsAtPosition then
    local cam = Svc.Workspace.CurrentCamera or S.camera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local maxA = math.max(1, vp.X * vp.Y) * 0.65
    local okG, objs = pcall(function() return pGui:GetGuiObjectsAtPosition(gx, gy) end)
    if okG and type(objs) == "table" then
      for _, g in ipairs(objs) do
        if not g:FindFirstAncestorWhichIsA("BillboardGui") and not g:FindFirstAncestorWhichIsA("SurfaceGui") then
          local a = g.AbsoluteSize.X * g.AbsoluteSize.Y
          if ((g:IsA("GuiButton") or g:IsA("TextBox")) and a < maxA)
            or (g.Active and g.BackgroundTransparency < 0.92 and a > 400 and a < maxA) then
            return true
          end
        end
      end
    end
  end
  return false
end

local function findCharFromInst(inst)
  if not inst then return nil, nil end
  local qc = far.partChr[inst]
  if qc and qc.Parent ~= nil then
    local qp = far.chrPlr[qc] or Svc.Players:GetPlayerFromCharacter(qc)
    if qp and isOtherPlr(qp) then return qp, qc end
  end
  local c = inst
  while c and c ~= Svc.Workspace and c ~= rawWs do
    if c.ClassName == "Model" then
      local p = Svc.Players:GetPlayerFromCharacter(c)
      if p and isOtherPlr(p) then
        if BASE_PART[inst.ClassName] then far.partChr[inst] = c end
        far.chrPlr[c] = p
        return p, c
      end
    end
    c = c.Parent
  end
  return nil, nil
end

local function isWorldBlocker(inst)
  if not inst then return false end
  if inst:FindFirstChildOfClass("ClickDetector") or inst:FindFirstChildOfClass("SurfaceGui") then return true end
  local pp = inst:FindFirstChildOfClass("ProximityPrompt")
  if pp and pp.Enabled then return true end
  local par = inst.Parent
  return par ~= nil and par ~= Svc.Workspace and par ~= rawWs and par.ClassName == "Model" and par:FindFirstChildOfClass("ClickDetector") ~= nil
end

local function isBlockedBySolid(rayFn, wsObj, orig, dirU, dist)
  local len = dist - 1.25
  if len <= 0.8 then return false end
  local ex = {}
  if S.player and S.player.Character then ex[1] = S.player.Character end
  for i = 1, #far.chars do ex[#ex + 1] = far.chars[i] end
  local wp = RaycastParams.new()
  wp.FilterType, wp.IgnoreWater = Enum.RaycastFilterType.Exclude, true
  for _ = 1, 8 do
    wp.FilterDescendantsInstances = ex
    local r = rayFn(wsObj, orig, dirU * len, wp)
    if not r or not r.Instance then return false end
    local wi = r.Instance
    if wi == Svc.Workspace.Terrain or isWorldBlocker(wi) or (wi.CanCollide and wi.Transparency < 0.08) then return true end
    ex[#ex + 1] = wi
  end
  return false
end

local function castFarCharRay(rayFn, wsObj, orig, dirU)
  if #far.chars == 0 then rebuildFarChars() end
  if #far.chars == 0 then return nil, nil, nil end
  local cr = rayFn(wsObj, orig, dirU * FAR_RAY, far.incParams)
  if cr and cr.Instance then
    local p, c = findCharFromInst(cr.Instance)
    if p and c and not isBlockedBySolid(rayFn, wsObj, orig, dirU, (cr.Position - orig).Magnitude) then return p, c, cr end
  end

  local bChr, bRoot, bPos, bSc = nil, nil, nil, math.huge
  for i = 1, #far.chars do
    local chr = far.chars[i]
    if chr and chr.Parent ~= nil then
      local root = chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head")
      local rp = truePos(root)
      if rp then
        local v = rp - orig
        local al = v:Dot(dirU)
        if al > 6 and al < FAR_RAY then
          local perp = (v - (dirU * al)).Magnitude
          if perp <= math.clamp(2.0 + (al * 0.015), 2.0, 9.5) and perp < bSc then
            if not isBlockedBySolid(rayFn, wsObj, orig, v.Unit, v.Magnitude) then bChr, bRoot, bPos, bSc = chr, root, rp, perp end
          end
        end
      end
    end
  end

  if bChr and bRoot and bPos then
    local bp = far.chrPlr[bChr] or Svc.Players:GetPlayerFromCharacter(bChr)
    if bp then
      local sv = bPos - orig
      local su = sv.Unit
      local sr = rayFn(wsObj, orig, su * (sv.Magnitude + 6), far.incParams)
      if sr and sr.Instance then
        local sp, sc = findCharFromInst(sr.Instance)
        if sp and sc then return sp, sc, sr end
      end
      far.oneParams.FilterDescendantsInstances = { bRoot }
      local oq = bRoot.CanQuery
      if not oq then pcall(function() bRoot.CanQuery = true end) end
      local synR = rayFn(wsObj, bPos - (su * 5), su * 10, far.oneParams)
      if not oq then pcall(function() bRoot.CanQuery = false end) end
      if synR then return bp, bChr, synR end
    end
  end
  return nil, nil, nil
end

local function directRay(wsObj, o, d, p)
  far.inNc = true
  local ok, r = pcall(function() return Svc.Workspace:Raycast(o, d, p) end)
  far.inNc = false
  return ok and r or nil
end

local function promoteFar(chr, part, pos, isClick)
  if not chr or not part then return end
  local now = os.clock()
  local cf = CFrame.new(pos or truePos(part) or Vector3.zero)
  far.hChr, far.hPart, far.hCF, far.hExp = chr, part, cf, now + 0.55
  if isClick then far.cChr, far.cPart, far.cCF, far.cExp = chr, part, cf, now + 0.45 end
  refreshFarSpoof()
end

local function updateHoverMouse()
  if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false then return end
  local cam = Svc.Workspace.CurrentCamera or S.camera
  if not cam then return end
  local cf = cam.CFrame
  far.camPos, far.camLook = cf.Position, cf.LookVector
  if Svc.UIS.TouchEnabled and not Svc.UIS.MouseEnabled then refreshFarSpoof(); return end

  local ml = Svc.UIS:GetMouseLocation()
  local ins = Vector2.zero
  pcall(function() ins = Svc.GuiService:GetGuiInset() end)
  local vr = cam:ViewportPointToRay(ml.X, ml.Y)
  far.ptrDir = vr.Direction.Unit

  if isOn2dUi(ml.X - ins.X, ml.Y - ins.Y) then
    far.hChr, far.hPart, far.hCF = nil, nil, nil
    refreshFarSpoof()
    return
  end
  local _, chr, cr = castFarCharRay(directRay, Svc.Workspace, vr.Origin, far.ptrDir)
  if chr and cr and cr.Instance then promoteFar(chr, cr.Instance, cr.Position, false)
  else far.hChr, far.hPart, far.hCF = nil, nil, nil; refreshFarSpoof() end
end

local function fireCharCDs(chr, hitPart)
  local list, seen = {}, {}
  local function push(cd) if cd and cd:IsA("ClickDetector") and not seen[cd] then seen[cd] = true; list[#list + 1] = cd end end
  local c = hitPart
  while c and c ~= chr and c ~= Svc.Workspace do push(c:FindFirstChildOfClass("ClickDetector")); c = c.Parent end
  push(chr:FindFirstChildOfClass("ClickDetector"))
  for _, d in ipairs(chr:GetDescendants()) do if d:IsA("ClickDetector") then push(d) end end
  if #list == 0 then return false end

  for i = 1, #list do
    local cd = list[i]
    expandCD(cd)
    local prev = st.cdTick[cd] or 0
    if (os.clock() - prev) > 0.22 then
      if fireCD and not pcall(fireCD, cd, 0) then pcall(fireCD, cd)
