local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.fpsBoosted = false
if S.farClickEnabled == nil then S.farClickEnabled = true end

pcall(function()
  local old = tostring(S.SAVE_FOLDER or "DiLHub_CP") .. "/PotatoFPS_Pref.json"
  if type(isfile) == "function" and type(delfile) == "function" and isfile(old) then delfile(old) end
end)

local function optSvc(n)
  local ok, s = pcall(function()
    local r = game:GetService(n)
    return (cloneref and cloneref(r)) or r
  end)
  return ok and s or nil
end

local MatService, StatsService, SoundSvc = optSvc("MaterialService"), optSvc("Stats"), optSvc("SoundService")
local rawWs, rawLP = workspace, game:GetService("Players").LocalPlayer

local getHid = (type(gethiddenproperty) == "function" and gethiddenproperty) or (type(get_hidden_prop) == "function" and get_hidden_prop) or nil
local setHid = (type(sethiddenproperty) == "function" and sethiddenproperty) or (type(set_hidden_prop) == "function" and set_hidden_prop) or nil
local fireCD = (type(fireclickdetector) == "function" and fireclickdetector) or nil
local firePP = (type(fireproximityprompt) == "function" and fireproximityprompt) or nil
local fireSig = (type(firesignal) == "function" and firesignal) or nil
local getConns = (type(getconnections) == "function" and getconnections) or nil
local getCaller = (type(getcallingscript) == "function" and getcallingscript) or nil

local function getProp(i, p)
  if not i then return false, nil end
  if getHid then
    local okH, vH = pcall(getHid, i, p)
    if okH and vH ~= nil then return true, vH end
  end
  local ok, v = pcall(function() return i[p] end)
  return (ok and v ~= nil), v
end

local function setProp(i, p, v)
  if not i or v == nil then return false end
  if setHid and pcall(setHid, i, p, v) then return true end
  return pcall(function() i[p] = v end)
end

local function words(s)
  local t = {}
  for w in s:gmatch("%S+") do t[#t + 1] = w end
  return t
end

local function wset(s, v)
  local t, x = {}, (v == nil) and true or v
  for w in s:gmatch("%S+") do t[w] = x end
  return t
end

local function wmap() return setmetatable({}, { __mode = "k" }) end

local function getMemMb()
  if not StatsService then return nil end
  local ok, mb = pcall(function() return StatsService:GetTotalMemoryUsageMb() end)
  return (ok and type(mb) == "number" and mb > 0) and math.floor(mb + 0.5) or nil
end

local function isOtherPlr(p)
  if not p or not S.player then return false end
  local ok, r = pcall(function() return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players") end)
  return ok and r == true
end

local SIGN_W = words("board sign papan plang leaderboard list display menu petunjuk arah kode clue arrow panah guide aturan rules banner poster info rune")
local CP_W = words("checkpoints checkpoint stages stage cps cp pos puncak summit spawns spawnlocations")
local FOL_W = words("leaf leaves foliage daun bush semak grass rumput fern ilalang lalang weed vine moss lumut flower bunga petal kelopak shrub hedge ivy ranting twig canopy pineneedle dandelion sakura mushroom jamur pebble kerikil debris ornament hiasan decor lantern lentera icicle firefly butterfly cobweb spiderweb seaweed coral")
local TREE_W = words("tree pohon pine cemara sakura palm kelapa bamboo bambu plant tanaman forest hutan")
local WTH_W = words("rain snow weather fog mist wind cloud dust storm hujan salju kabut awan vignette blur")
local GAME_W = words("kill lava laser trap damage dmg hurt dead tele portal pad zone trigger sensor stage cp pos check summit puncak spawn finish goal waypoint aoe telegraph warning danger indicator marker circle ring reticle attack hitbox skill projectile orb chest loot drop crate treasure reward key door gate lever switch button puzzle altar shrine crystal")
local SKY_P = words("SkyboxBk SkyboxDn SkyboxFt SkyboxLf SkyboxRt SkyboxUp SunTextureId MoonTextureId")
local LIGHT_Z = words("EnvironmentDiffuseScale EnvironmentSpecularScale ShadowSoftness")
local REND_Z = words("FRMMinGrassDistance FRMMaxGrassDistance FRMMinShadowDistance FRMMaxShadowDistance")
local WATER_P = words("WaterWaveSize WaterWaveSpeed WaterReflectance WaterTransparency")

local VFX_SET = wset("ParticleEmitter Trail Sparkles Smoke Fire Explosion Atmosphere Clouds BloomEffect BlurEffect DepthOfFieldEffect SunRaysEffect ForceField PointLight SpotLight SurfaceLight TerrainDetail EchoSoundEffect ReverbSoundEffect EqualizerSoundEffect ChorusSoundEffect CompressorSoundEffect DistortionSoundEffect FlangeSoundEffect PitchShiftSoundEffect TremoloSoundEffect", 1)
VFX_SET.Highlight, VFX_SET.ColorCorrectionEffect, VFX_SET.Beam = 2, 3, 4

local BASE_PART = wset("Part MeshPart UnionOperation IntersectOperation WedgePart CornerWedgePart TrussPart SpawnLocation Seat VehicleSeat SkateboardPlatform FlagStand")
local CSG_PART = { UnionOperation = true, IntersectOperation = true }
local NON_FOL = wset("SpawnLocation Seat VehicleSeat TrussPart SkateboardPlatform FlagStand")
local PLR_STRIP = wset("Accessory Hat CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local NPC_STRIP = wset("CharacterMesh Shirt Pants ShirtGraphic WrapLayer WrapTarget")
local MESH_OBJ = { SpecialMesh = true, FileMesh = true }
local STREAM_TGT = wset("SurfaceAppearance SpecialMesh FileMesh Texture Decal MaterialVariant Sky Sound BillboardGui SurfaceGui Humanoid VideoFrame")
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

local function hasW(s, list)
  for i = 1, #list do
    if s:find(list[i], 1, true) then return true end
  end
  return false
end

local function chainHas(i, list, md, stop)
  local c, d, lim = i, 0, stop or Svc.Workspace
  while c and c ~= lim and d < (md or 32) do
    if hasW(c.Name:lower(), list) then return true end
    c, d = c.Parent, d + 1
  end
  return false
end

local function isSign(o) return (F.isSignboardOrGuiPart and F.isSignboardOrGuiPart(o)) or chainHas(o, SIGN_W, 12) end
local function isCp(o) return (F.isInsideCheckpointContainer and F.isInsideCheckpointContainer(o)) or (o ~= nil and chainHas(o.Parent, CP_W, 12)) end
local function isClickBB(b) return b and b.ClassName == "BillboardGui" and (b.Active or b:FindFirstChildWhichIsA("GuiButton", true) ~= nil) end

local function classifyRel(inst, memo)
  local myC = S.player.Character
  if myC and (inst == myC or inst:IsDescendantOf(myC)) then return 1, myC end
  local ch, c, rel, mdl = {}, inst and inst.Parent, 0, nil
  while c and c ~= Svc.Workspace do
    local hit = memo[c]
    if hit ~= nil then rel, mdl = hit.rel, hit.mdl; break end
    ch[#ch + 1] = c
    if c.ClassName == "Model" then
      if Svc.Players:GetPlayerFromCharacter(c) ~= nil then
        rel, mdl = (c == myC) and 1 or 2, c; break
      elseif c:FindFirstChildOfClass("Humanoid") or c:FindFirstChildOfClass("AnimationController") then
        rel, mdl = 3, c; break
      end
    end
    c = c.Parent
  end
  local e = { rel = rel, mdl = mdl }
  for i = 1, #ch do memo[ch[i]] = e end
  return rel, mdl
end

local origAtm = wmap()
local function clearAtm(a, del)
  if not a or a.ClassName ~= "Atmosphere" then return end
  if not del and origAtm[a] == nil then origAtm[a] = { a.Density, a.Haze, a.Glare } end
  pcall(function() a.Density, a.Haze, a.Glare = 0, 0, 0 end)
  if del then origAtm[a] = nil; pcall(function() a:Destroy() end) end
end

local function syncAtmospheres()
  if S.fpsBoosted or S.fullbrightEnabled then
    for _, v in ipairs(Svc.Lighting:GetDescendants()) do
      if v.ClassName == "Atmosphere" then clearAtm(v, S.fpsBoosted == true) end
    end
    if S.fpsBoosted then table.clear(origAtm) end
  else
    for a, o in pairs(origAtm) do
      if a and a.Parent then pcall(function() a.Density, a.Haze, a.Glare = o[1], o[2], o[3] end) end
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

local function isTree(i) return chainHas(i, TREE_W, 4) or chainHas(i, FOL_W, 4) end

local function isProtectedPart(p)
  if not p then return true end
  for _, cls in ipairs({ "TouchTransmitter", "ProximityPrompt", "ClickDetector", "SurfaceGui", "BillboardGui", "Script", "LocalScript" }) do
    if p:FindFirstChildWhichIsA(cls, true) then return true end
  end
  if p:FindFirstChildOfClass("Decal") and (isFlatSign(p) or (not p.CanCollide and p.Transparency >= 0.85 and not isTree(p))) then return true end
  return chainHas(p, GAME_W, 4) or isSign(p) or isCp(p)
end

local function isFoliage(p, mat)
  if not p or p.CanCollide or not p.Anchored or NON_FOL[p.ClassName] then return false end
  local cam = Svc.Workspace.CurrentCamera
  if cam and p:IsDescendantOf(cam) and not isProtectedPart(p) and (p.Transparency >= 0.75 or chainHas(p, WTH_W, 8, cam)) then return true end
  if p.Transparency >= 0.88 or isProtectedPart(p) then return false end
  if mat == Enum.Material.LeafyGrass or mat == Enum.Material.Grass then return true end
  local sm = p:FindFirstChildOfClass("SpecialMesh")
  if (sm and hasW(sm.Name:lower(), FOL_W)) or chainHas(p, FOL_W, 4) then return true end
  if chainHas(p.Parent, TREE_W, 3) and (p.ClassName == "MeshPart" or sm ~= nil) then
    local dbl = false
    if p.ClassName == "MeshPart" then pcall(function() dbl = p.DoubleSided end) end
    return dbl or sm ~= nil or p.Transparency > 0.01 or mat == Enum.Material.Fabric
  end
  return false
end

local function keepMeshTex(i)
  local p = BASE_PART[i.ClassName] and i or i.Parent
  return p ~= nil and (isSign(p) or isCp(p) or p:FindFirstChildOfClass("SurfaceGui") ~= nil or p:FindFirstChildOfClass("BillboardGui") ~= nil)
end

local function keepDecal(i)
  local p = i and i.Parent
  if not p then return false end
  if keepMeshTex(p) or chainHas(i, GAME_W, 4) or hasW((i.Name .. " " .. p.Name):lower(), SIGN_W) then return true end
  return i.ClassName == "Decal" and BASE_PART[p.ClassName] and (isFlatSign(p) or (not p.CanCollide and p.Transparency >= 0.85 and not isTree(p)))
end

local st = {
  busy = false, sweeping = false, draining = false, engSaved = false,
  purged = 0, foliage = 0, acc = 0, lastPos = nil,
  queue = {}, matVars = {}, engLog = {}, objRestores = {}, charConns = {}, farConns = {}, pguiConn = nil,
  queued = wmap(), done = wmap(), dead = wmap(), culled = wmap(), parts = wmap(), objSeen = wmap(),
  cds = wmap(), bbs = wmap(), cdConns = wmap(), cdTick = wmap()
}

local FAR_LABEL, FAR_DIST, FAR_RAY, FAR_CLOSE = "🖱️ Far Click", 10000, 5000, 4.2
local plrMouse = nil
pcall(function() plrMouse = (S.player or rawLP):GetMouse() end)

local far = {
  inIdx = false, inNc = false, chars = {},
  partChr = wmap(), chrPlr = wmap(), spoof = wmap(),
  incP = RaycastParams.new(), oneP = RaycastParams.new(),
  tChr = nil, tPart = nil, tCF = nil, tReal = nil, tSp = nil, tExp = 0,
  pinChr = nil, pinReal = nil, pinSp = nil, pinExp = 0,
  lastTapGui = nil, lastTapT = 0, mCacheT = 0, prevIdx = nil
}
far.incP.FilterType, far.incP.IgnoreWater = Enum.RaycastFilterType.Include, true
far.oneP.FilterType, far.oneP.IgnoreWater = Enum.RaycastFilterType.Include, true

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

local function isCoreCam()
  if not getCaller then return false end
  local ok, scr = pcall(getCaller)
  if not ok or not scr then return false end
  local okN, fn = pcall(function() return scr:GetFullName() end)
  return okN and type(fn) == "string" and (fn:find("PlayerModule", 1, true) ~= nil or fn:find("Popper", 1, true) ~= nil)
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
  far.chars, far.incP.FilterDescendantsInstances = list, list
end

local function pickBodyPart(chr, hp)
  if hp and (hp.Parent == chr or hp:FindFirstChildOfClass("ClickDetector")) then return hp end
  return chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head") or hp
end

local function syncSpoofMap()
  table.clear(far.spoof)
  far.tReal, far.tSp, far.pinReal, far.pinSp = nil, nil, nil, nil
  local now = os.clock()
  if far.tChr and (now > far.tExp or far.tChr.Parent == nil) then far.tChr, far.tPart, far.tCF = nil, nil, nil end
  if far.pinChr and (now > far.pinExp or far.pinChr.Parent == nil) then far.pinChr = nil end
  local myP = truePos(F.getHRP(S.player))
  if not myP then return end
  local function mapChr(chr, allLimbs)
    if not chr or chr.Parent == nil then return nil, nil end
    local hrp = chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("Head")
    local rP = truePos(hrp)
    if not rP then return nil, nil end
    local diff = rP - myP
    if diff.Magnitude <= 8 then return rP, nil end
    local sp = myP + (diff.Unit * FAR_CLOSE)
    if allLimbs then
      for _, ch in ipairs(chr:GetChildren()) do
        if BASE_PART[ch.ClassName] then far.spoof[ch] = sp end
      end
    elseif hrp then
      far.spoof[hrp] = sp
    end
    return rP, sp
  end
  if far.pinChr then far.pinReal, far.pinSp = mapChr(far.pinChr, false) end
  if far.tChr then far.tReal, far.tSp = mapChr(far.tChr, true) end
end

local function promoteFar(chr, hp, hitPos, hold, pinHold)
  if not chr or chr.Parent == nil or not hp then return end
  local bp, now = pickBodyPart(chr, hp), os.clock()
  far.tChr, far.tPart, far.tCF = chr, bp, CFrame.new(hitPos or truePos(bp) or Vector3.zero)
  far.tExp = math.max(far.tExp, now + (hold or 0.55))
  if pinHold then far.pinChr, far.pinExp = chr, now + pinHold end
  syncSpoofMap()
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
  if not bb or bb.ClassName ~= "BillboardGui" then return end
  local ad = bb.Adornee
  local okT = isClickBB(bb) or (ad ~= nil and ad.Parent ~= nil and Svc.Players:GetPlayerFromCharacter(ad:FindFirstAncestorOfClass("Model")) ~= nil)
  if okT and bb.MaxDistance > 0 and bb.MaxDistance < FAR_DIST then
    if st.bbs[bb] == nil then st.bbs[bb] = bb.MaxDistance end
    pcall(function() bb.MaxDistance = FAR_DIST end)
  end
end

local function restoreFarProps()
  if st.pguiConn then pcall(function() st.pguiConn:Disconnect() end); st.pguiConn = nil end
  for cd, c in pairs(st.cdConns) do pcall(function() c:Disconnect() end); st.cdConns[cd] = nil end
  for cd, d in pairs(st.cds) do
    if cd and cd.Parent ~= nil then pcall(function() cd.MaxActivationDistance = d end) end
  end
  table.clear(st.cds); table.clear(st.cdTick)
  for bb, d in pairs(st.bbs) do
    if bb and bb.Parent ~= nil then pcall(function() bb.MaxDistance = d end) end
  end
  table.clear(st.bbs)
end

local function applyFarDesc(d, chr)
  if BASE_PART[d.ClassName] then
    if chr then far.partChr[d] = chr end
    if S.fpsBoosted then
      local o = st.parts[d]
      pcall(function() d.CanQuery = (o and o.CanQuery ~= nil) and o.CanQuery or true end)
    end
  elseif d:IsA("ClickDetector") then
    expandCD(d)
  elseif d:IsA("BillboardGui") then
    expandBB(d)
  elseif d:IsA("GuiButton") then
    local bb = d:FindFirstAncestorWhichIsA("BillboardGui")
    if bb then expandBB(bb) end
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

local function hookPguiBB()
  local pg = S.player and S.player:FindFirstChildOfClass("PlayerGui")
  if not pg then return end
  for _, d in ipairs(pg:GetDescendants()) do
    if d.ClassName == "BillboardGui" then expandBB(d) end
  end
  if st.pguiConn then pcall(function() st.pguiConn:Disconnect() end) end
  st.pguiConn = pg.DescendantAdded:Connect(function(d)
    if not S.farClickEnabled or Hub.Alive == false then return end
    if d.ClassName == "BillboardGui" then
      task.defer(expandBB, d)
    elseif d:IsA("GuiButton") then
      local bb = d:FindFirstAncestorWhichIsA("BillboardGui")
      if bb then expandBB(bb) end
    end
  end)
end

local function clearFarConns()
  for chr, c in pairs(st.farConns) do pcall(function() c:Disconnect() end); st.farConns[chr] = nil end
end

local function isHubUi(v)
  return not v or v == S.spectateHighlight or (UI.gui ~= nil and (v == UI.gui or v:IsDescendantOf(UI.gui))) or (UI.espContainer ~= nil and (v == UI.espContainer or v:IsDescendantOf(UI.espContainer)))
end

local function recRestore(obj, fn)
  if not st.objSeen[obj] then st.objSeen[obj] = true; st.objRestores[#st.objRestores + 1] = { obj, fn } end
end

local function simplifyPart(part, mode, chrMdl)
  if not part or part.Parent == nil then return end
  local cls, rec = part.ClassName, st.parts[part]
  if not rec then rec = { Material = part.Material, Reflectance = part.Reflectance, CastShadow = part.CastShadow }; st.parts[part] = rec end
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
    local okRf, rf = getProp(part, "RenderFidelity")
    if okRf and rec.RenderFidelity == nil then rec.RenderFidelity = rf end
    setProp(part, "RenderFidelity", Enum.RenderFidelity.Performance)
  elseif CSG_PART[cls] then
    local okRf, rf = getProp(part, "RenderFidelity")
    if okRf and rec.RenderFidelity == nil then rec.RenderFidelity = rf end
    setProp(part, "RenderFidelity", Enum.RenderFidelity.Performance)
  end
end

local function hardPurge(inst, deferDel, tag)
  if isHubUi(inst) or inst.Parent == nil then return false end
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
  if tag == "acc" then st.acc = st.acc + 1 elseif tag == "foliage" then st.foliage = st.foliage + 1 else st.purged = st.purged + 1 end
  if deferDel then
    task.defer(function()
      if inst and inst.Parent ~= nil and not isHubUi(inst) then pcall(function() inst:Destroy() end) end
    end)
  else
    pcall(function() inst:Destroy() end)
  end
  return true
end

local function tryPurgeVfx(v, cls, deferDel)
  local m = VFX_SET[cls]
  if not m then return false end
  if isHubUi(v) then return true end
  if m == 3 then
    local okB, br = pcall(function() return v.Brightness end)
    if okB and br <= -0.5 then return true end
  elseif m == 4 then
    local p = v.Parent
    if p and (chainHas(v, GAME_W, 4) or isCp(p) or isSign(p)) then return true end
  end
  return hardPurge(v, deferDel)
end

local function muteSound(s)
  local vol, play = s.Volume, s.IsPlaying
  recRestore(s, function() s.Volume = vol; if play and not s.IsPlaying then s:Play() end end)
  pcall(function() s.Volume = 0; if s.IsPlaying or s.Looped then s:Stop() end end)
end

local function stripMeshTex(m)
  local tx = m.TextureId
  recRestore(m, function() m.TextureId = tx end)
  pcall(function() m.TextureId = "" end)
end

local function optimizeInst(v, memo, deferDel)
  if isHubUi(v) or v.Parent == nil or st.done[v] or st.dead[v] then return end
  local cls = v.ClassName
  if tryPurgeVfx(v, cls, deferDel) then return end
  if cls == "Sky" then
    local cel, stars, sp = v.CelestialBodiesShown, v.StarCount, {}
    for i = 1, #SKY_P do sp[i] = v[SKY_P[i]] end
    recRestore(v, function() v.CelestialBodiesShown, v.StarCount = cel, stars; for i = 1, #SKY_P do v[SKY_P[i]] = sp[i] end end)
    pcall(function() v.CelestialBodiesShown, v.StarCount = false, 0; for i = 1, #SKY_P do v[SKY_P[i]] = "" end end)
    st.done[v] = true; return
  elseif cls == "MaterialVariant" then
    if v.Parent == MatService then
      if not table.find(st.matVars, v) then st.matVars[#st.matVars + 1] = v end
      pcall(function() v.Parent = nil end)
    else
      hardPurge(v, deferDel)
    end
    return
  elseif cls == "VideoFrame" then
    local pl, vis, vol = v.Playing, v.Visible, v.Volume
    recRestore(v, function() v.Visible, v.Volume, v.Playing = vis, vol, pl end)
    pcall(function() v.Playing, v.Volume, v.Visible = false, 0, false end)
    st.done[v] = true; return
  end
  if not STREAM_TGT[cls] then return end
  local isPart, isMesh = BASE_PART[cls] == true, MESH_OBJ[cls] == true
  local rel, mdl = classifyRel(v, memo)
  if rel == 1 then
    if isPart then
      if not st.parts[v] then st.parts[v] = { Material = v.Material, Reflectance = v.Reflectance, CastShadow = v.CastShadow } end
      pcall(function() v.CastShadow = false end)
    elseif cls == "BillboardGui" then
      local en = v.Enabled
      recRestore(v, function() v.Enabled = en end)
      pcall(function() v.Enabled = false end)
    end
    return
  elseif rel == 2 then
    if cls == "BillboardGui" and S.farClickEnabled and isClickBB(v) then expandBB(v); return end
    if PLR_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Decal" or cls == "Texture" or cls == "BillboardGui" or cls == "SurfaceGui" then
      hardPurge(v, deferDel, "acc")
    elseif cls == "Humanoid" then
      local ddt, hdt, ndd, hdd = v.DisplayDistanceType, v.HealthDisplayType, v.NameDisplayDistance, v.HealthDisplayDistance
      recRestore(v, function() v.DisplayDistanceType, v.HealthDisplayType, v.NameDisplayDistance, v.HealthDisplayDistance = ddt, hdt, ndd, hdd end)
      pcall(function() v.DisplayDistanceType, v.HealthDisplayType, v.NameDisplayDistance, v.HealthDisplayDistance = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff, 0, 0 end)
    elseif cls == "Sound" then
      muteSound(v)
    elseif isMesh then
      stripMeshTex(v)
    elseif isPart then
      simplifyPart(v, "player", mdl)
    end
    return
  elseif rel == 3 then
    if NPC_STRIP[cls] or cls == "SurfaceAppearance" or cls == "Texture" or (cls == "Decal" and not keepDecal(v)) then
      hardPurge(v, deferDel, "acc")
    elseif isMesh and not keepMeshTex(v) then
      stripMeshTex(v)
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
    if not keepMeshTex(v) then stripMeshTex(v) end
    st.done[v] = true
  elseif cls == "Texture" or cls == "Decal" then
    if not keepDecal(v) then hardPurge(v, deferDel) else st.done[v] = true end
  elseif isPart then
    if isFoliage(v, v.Material) then hardPurge(v, deferDel, "foliage") else simplifyPart(v, "world"); st.done[v] = true end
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
    if S.farClickEnabled then
      task.delay(0.2, function()
        if Hub.Alive ~= false and S.farClickEnabled then attachFarChar(c) end
      end)
    end
    if not S.fpsBoosted then return end
    for _, d in ipairs({ 0.25, 1.5 }) do
      task.delay(d, function()
        if Hub.Alive ~= false and S.fpsBoosted then stripOtherChar(c, true); pcall(updateCrowdCull) end
      end)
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
    if far.tChr == p.Character then far.tChr, far.tPart, far.tCF = nil, nil, nil end
    if far.pinChr == p.Character then far.pinChr = nil end
    syncSpoofMap()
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
  local pg = S.player and S.player:FindFirstChildOfClass("PlayerGui")
  if pg and pg.GetGuiObjectsAtPosition then
    local cam = Svc.Workspace.CurrentCamera or S.camera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local maxA = math.max(1, vp.X * vp.Y) * 0.65
    local okG, objs = pcall(function() return pg:GetGuiObjectsAtPosition(gx, gy) end)
    if okG and type(objs) == "table" then
      for _, g in ipairs(objs) do
        if not g:FindFirstAncestorWhichIsA("BillboardGui") and not g:FindFirstAncestorWhichIsA("SurfaceGui") then
          local a = g.AbsoluteSize.X * g.AbsoluteSize.Y
          if ((g:IsA("GuiButton") or g:IsA("TextBox")) and a < maxA) or (g.Active and g.BackgroundTransparency < 0.92 and a > 400 and a < maxA) then return true end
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
        far.chrPlr[c] = p; return p, c
      end
    end
    c = c.Parent
  end
  return nil, nil
end

local function isWorldBlocker(i)
  if not i then return false end
  if i == Svc.Workspace.Terrain or (i.CanCollide and i.Transparency < 0.08) or i:FindFirstChildOfClass("ClickDetector") or i:FindFirstChildOfClass("SurfaceGui") then return true end
  local pp = i:FindFirstChildOfClass("ProximityPrompt")
  if pp and pp.Enabled then return true end
  local par = i.Parent
  return par ~= nil and par ~= Svc.Workspace and par ~= rawWs and par.ClassName == "Model" and par:FindFirstChildOfClass("ClickDetector") ~= nil
end

local function isBlockedBySolid(rayFn, wsObj, orig, dirU, dist)
  local len = dist - 1.25
  if len <= 0.8 then return false end
  local ex = S.player and S.player.Character and { S.player.Character } or {}
  for i = 1, #far.chars do ex[#ex + 1] = far.chars[i] end
  local wp = RaycastParams.new()
  wp.FilterType, wp.IgnoreWater = Enum.RaycastFilterType.Exclude, true
  for _ = 1, 8 do
    wp.FilterDescendantsInstances = ex
    local r = rayFn(wsObj, orig, dirU * len, wp)
    if not r or not r.Instance then return false end
    if isWorldBlocker(r.Instance) then return true end
    ex[#ex + 1] = r.Instance
  end
  return false
end

local function castFarCharRay(rayFn, wsObj, orig, dirU)
  if #far.chars == 0 then rebuildFarChars() end
  if #far.chars == 0 then return nil, nil, nil end
  local cr = rayFn(wsObj, orig, dirU * FAR_RAY, far.incP)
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
        if al > 5 and al < FAR_RAY then
          local perp = (v - (dirU * al)).Magnitude
          if perp <= math.clamp(2.2 + (al * 0.015), 2.2, 9.5) and perp < bSc and not isBlockedBySolid(rayFn, wsObj, orig, v.Unit, v.Magnitude) then
            bChr, bRoot, bPos, bSc = chr, root, rp, perp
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
      local sr = rayFn(wsObj, orig, su * (sv.Magnitude + 6), far.incP)
      if sr and sr.Instance then
        local sp, sc = findCharFromInst(sr.Instance)
        if sp and sc then return sp, sc, sr end
      end
      far.oneP.FilterDescendantsInstances = { bRoot }
      local oq = bRoot.CanQuery
      if not oq then pcall(function() bRoot.CanQuery = true end) end
      local synR = rayFn(wsObj, bPos - (su * 5), su * 10, far.oneP)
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

local function tapRay(gx, gy)
  local cam = Svc.Workspace.CurrentCamera or S.camera
  if not cam then return nil, nil, nil end
  local ins = Vector2.zero
  pcall(function() ins = Svc.GuiService:GetGuiInset() end)
  local vr = cam:ViewportPointToRay(gx + ins.X, gy + ins.Y)
  return castFarCharRay(directRay, Svc.Workspace, vr.Origin, vr.Direction.Unit)
end

local function refreshLiveMouseTarget()
  if not plrMouse or S.clickTpEnabled then return end
  local now = os.clock()
  if (now - far.mCacheT) < 0.03 then return end
  far.mCacheT = now
  if far.lastTapGui and (now - far.lastTapT) < 0.25 then
    local _, tc, tr = tapRay(far.lastTapGui.X, far.lastTapGui.Y)
    if tc and tr and tr.Instance then promoteFar(tc, tr.Instance, tr.Position, 0.85, 14); return end
  end
  far.inIdx = true
  local okM, uRay, nTgt, nHit = pcall(function() return plrMouse.UnitRay, plrMouse.Target, plrMouse.Hit end)
  far.inIdx = false
  if not okM or not uRay then return end
  local isDown = Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
  if nTgt then
    local np, nc = findCharFromInst(nTgt)
    if np and nc then promoteFar(nc, nTgt, nHit and nHit.Position or nil, 0.5, isDown and 14 or nil); return end
  end
  local okXY, mx, my = pcall(function() return plrMouse.X, plrMouse.Y end)
  if okXY and isOn2dUi(mx, my) then syncSpoofMap(); return end
  local _, fc, fr = castFarCharRay(directRay, Svc.Workspace, uRay.Origin, uRay.Direction.Unit)
  if fc and fr and fr.Instance then promoteFar(fc, fr.Instance, fr.Position, 0.5, isDown and 14 or nil) else syncSpoofMap() end
end

local function fireCharCDs(chr, hp)
  local list, seen = {}, {}
  local function push(cd)
    if cd and cd:IsA("ClickDetector") and not seen[cd] then seen[cd] = true; list[#list + 1] = cd end
  end
  local c = hp
  while c and c ~= chr and c ~= Svc.Workspace do push(c:FindFirstChildOfClass("ClickDetector")); c = c.Parent end
  push(chr:FindFirstChildOfClass("ClickDetector"))
  for _, d in ipairs(chr:GetDescendants()) do
    if d:IsA("ClickDetector") then push(d) end
  end
  if #list == 0 then return false end
  for i = 1, #list do
    local cd = list[i]
    expandCD(cd)
    local prev = st.cdTick[cd] or 0
    if (os.clock() - prev) > 0.2 then
      if fireCD and not pcall(fireCD, cd, 0) then pcall(fireCD, cd) end
      task.delay(0.04, function()
        if (st.cdTick[cd] or 0) == prev and cd and cd.Parent ~= nil then
          st.cdTick[cd] = os.clock()
          if fireSig then pcall(fireSig, cd.MouseClick, S.player) end
          if getConns then
            local okC, cs = pcall(getConns, cd.MouseClick)
            if okC and type(cs) == "table" then
              for _, cn in ipairs(cs) do
                if type(cn.Fire) == "function" then pcall(cn.Fire, cn, S.player)
                elseif type(cn.Function) == "function" then task.spawn(cn.Function, S.player) end
              end
            end
          end
        end
      end)
    end
  end
  return true
end

local function fireCharPP(chr, hp, hitPos)
  if not firePP then return end
  local pp, c = nil, hp
  while c and c ~= chr and c ~= Svc.Workspace do
    local cand = c:FindFirstChildOfClass("ProximityPrompt")
    if cand and cand.Enabled then pp = cand; break end
    c = c.Parent
  end
  if not pp then
    for _, d in ipairs(chr:GetDescendants()) do
      if d:IsA("ProximityPrompt") and d.Enabled then pp = d; break end
    end
  end
  if not pp then return end
  local myP, tP = truePos(F.getHRP(S.player)), hitPos or truePos(hp)
  if ((myP and tP) and (tP - myP).Magnitude or FAR_RAY) > pp.MaxActivationDistance then
    local od, ol = pp.MaxActivationDistance, pp.RequiresLineOfSight
    pcall(function() pp.MaxActivationDistance, pp.RequiresLineOfSight = FAR_DIST, false end)
    pcall(firePP, pp)
    task.delay(0.15, function()
      if pp and pp.Parent ~= nil then pcall(function() pp.MaxActivationDistance, pp.RequiresLineOfSight = od, ol end) end
    end)
  end
end

local pendingTaps = wmap()
track(Svc.UIS.InputBegan:Connect(function(inp)
  if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false then return end
  local ut = inp.UserInputType
  if (ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch) or Svc.UIS:GetFocusedTextBox() then return end
  local gx, gy = inp.Position.X, inp.Position.Y
  if isOn2dUi(gx, gy) then return end
  far.lastTapGui, far.lastTapT = Vector2.new(gx, gy), os.clock()
  local _, chr, cr = tapRay(gx, gy)
  if chr and cr and cr.Instance then
    promoteFar(chr, cr.Instance, cr.Position, 0.9, 14)
  else
    far.tChr, far.tPart, far.tCF, far.pinChr = nil, nil, nil, nil
    syncSpoofMap()
  end
  pendingTaps[inp] = { pos = far.lastTapGui, t = far.lastTapT, chr = chr, part = cr and cr.Instance or nil, hitPos = cr and cr.Position or nil }
end))

track(Svc.UIS.InputEnded:Connect(function(inp)
  local rec = pendingTaps[inp]
  if not rec then return end
  pendingTaps[inp] = nil
  if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false then return end
  local ep = Vector2.new(inp.Position.X, inp.Position.Y)
  if (ep - rec.pos).Magnitude > 16 or (os.clock() - rec.t) > 0.5 or isOn2dUi(ep.X, ep.Y) then return end
  local hChr, hPart, hPos = rec.chr, rec.part, rec.hitPos
  if not hChr or hChr.Parent == nil then
    local _, c2, r2 = tapRay(ep.X, ep.Y)
    if c2 and r2 and r2.Instance then hChr, hPart, hPos = c2, r2.Instance, r2.Position end
  end
  if not hChr or not hPart or hChr.Parent == nil then return end
  promoteFar(hChr, hPart, hPos, 0.9, 14)
  task.defer(function()
    if Hub.Alive == false or not S.farClickEnabled or not hChr or hChr.Parent == nil then return end
    if not fireCharCDs(hChr, hPart) then fireCharPP(hChr, hPart, hPos) end
  end)
end))

local lastRegT = 0
track(Svc.RunService.Heartbeat:Connect(function()
  if not S.farClickEnabled or Hub.Alive == false then return end
  local now = os.clock()
  if (now - lastRegT) >= 0.8 then lastRegT = now; rebuildFarChars() end
  if far.tChr or far.pinChr then syncSpoofMap() end
end))

local NC_KINDS = { Raycast = 1, DistanceFromCharacter = 2, FindPartOnRay = 3, FindPartOnRayWithIgnoreList = 3, FindPartOnRayWithWhitelist = 3 }
pcall(function()
  if type(hookmetamethod) ~= "function" or type(checkcaller) ~= "function" then return end
  local wrapC = (type(newcclosure) == "function") and newcclosure or function(fn) return fn end
  local idxCtl = env.__idx_spoof_v4
  if idxCtl and type(idxCtl.handler) == "function" then
    local baseIdx = idxCtl.handler
    far.prevIdx = baseIdx
    idxCtl.handler = function(self, key)
      local hit, res = baseIdx(self, key)
      if hit then return true, res end
      if not S.farClickEnabled or far.inIdx or (key ~= "Position" and key ~= "Target" and key ~= "Hit") then return false, nil end
      if key == "Position" then
        local sp = far.spoof[self]
        if sp then return true, sp end
      elseif plrMouse and self == plrMouse and not isCoreCam() then
        refreshLiveMouseTarget()
        if far.tPart and far.tPart.Parent ~= nil then
          if key == "Target" then return true, far.tPart
          elseif key == "Hit" and far.tCF then return true, far.tCF end
        end
      end
      return false, nil
    end
  end
  if type(getnamecallmethod) ~= "function" then return end
  local ncCtl = env.__nc_spoof_v4 or { installed = false, alive = false, active = false }
  env.__nc_spoof_v4 = ncCtl
  local function checkCamRay(orig, dir)
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if not cam then return false, nil end
    local cf = cam.CFrame
    local cp = cf.Position
    local dx, dy, dz = orig.X - cp.X, orig.Y - cp.Y, orig.Z - cp.Z
    if (dx * dx + dy * dy + dz * dz) > 36 then return false, nil end
    local dm = dir.Magnitude
    if dm < 6 or dm > 2500 then return false, nil end
    local u = dir.Unit
    return (u:Dot(cf.LookVector) >= 0.2), u
  end
  local function isNearSpoofed(pt)
    return (far.tReal and (pt - far.tReal).Magnitude <= 18) or (far.pinReal and (pt - far.pinReal).Magnitude <= 18) or (far.tSp and (pt - far.tSp).Magnitude <= 10) or (far.pinSp and (pt - far.pinSp).Magnitude <= 10)
  end
  ncCtl.handler = function(oldNc, self, kind, a1, a2, a3, a4)
    if far.inNc then return false end
    if kind == 1 and (self == rawWs or self == Svc.Workspace) and typeof(a1) == "Vector3" and typeof(a2) == "Vector3" then
      local okR, uDir = checkCamRay(a1, a2)
      if okR and uDir and not isCoreCam() then
        local pinT = ((os.clock() - far.lastTapT) < 0.35 or Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) and 14 or nil
        far.inNc = true; local origRes = oldNc(self, a1, a2, a3); far.inNc = false
        if origRes and origRes.Instance then
          local op, oc = findCharFromInst(origRes.Instance)
          if op and oc then promoteFar(oc, origRes.Instance, origRes.Position, 0.65, pinT); return true, origRes end
          if isWorldBlocker(origRes.Instance) then return true, origRes end
        end
        far.inNc = true; local extRes = oldNc(self, a1, uDir * FAR_RAY, a3); far.inNc = false
        if extRes and extRes.Instance then
          local ep, ec = findCharFromInst(extRes.Instance)
          if ep and ec then promoteFar(ec, extRes.Instance, extRes.Position, 0.65, pinT); return true, extRes end
        end
        local rawFn = function(w, o, d, p) far.inNc = true; local r = oldNc(w, o, d, p); far.inNc = false; return r end
        local fp, fc, fr = castFarCharRay(rawFn, self, a1, uDir)
        if fp and fc and fr and typeof(fr) == "RaycastResult" then promoteFar(fc, fr.Instance, fr.Position, 0.65, pinT); return true, fr end
        return true, origRes
      end
    elseif kind == 2 and (self == rawLP or self == S.player) and typeof(a1) == "Vector3" then
      if isNearSpoofed(a1) then return true, FAR_CLOSE end
    elseif kind == 3 and (self == rawWs or self == Svc.Workspace) and typeof(a1) == "Ray" then
      local okR, uDir = checkCamRay(a1.Origin, a1.Direction)
      if okR and uDir and not isCoreCam() then
        local pinT = ((os.clock() - far.lastTapT) < 0.35 or Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) and 14 or nil
        far.inNc = true; local hp, hPos, hN, hM = oldNc(self, a1, a2, a3, a4); far.inNc = false
        if hp then
          local op, oc = findCharFromInst(hp)
          if op and oc then promoteFar(oc, hp, hPos, 0.65, pinT); return true, hp, hPos, hN, hM end
          if isWorldBlocker(hp) then return true, hp, hPos, hN, hM end
        end
        local fp, fc, fr = castFarCharRay(directRay, Svc.Workspace, a1.Origin, uDir)
        if fp and fc and fr and fr.Instance then
          local bp = pickBodyPart(fc, fr.Instance)
          promoteFar(fc, bp, fr.Position, 0.65, pinT)
          return true, bp, fr.Position, (fr.Normal or -uDir), (fr.Material or bp.Material)
        end
        return true, hp, hPos, hN, hM
      end
    end
    return false
  end
  ncCtl.alive, ncCtl.active = true, (S.farClickEnabled == true)
  if not ncCtl.installed then
    local oldNc
    oldNc = hookmetamethod(game, "__namecall", wrapC(function(self, ...)
      if ncCtl.alive and ncCtl.active and ncCtl.handler and not checkcaller() then
        local k = NC_KINDS[getnamecallmethod()]
        if k then
          local hit, r1, r2, r3, r4 = ncCtl.handler(oldNc, self, k, ...)
          if hit then return r1, r2, r3, r4 end
        end
      end
      return oldNc(self, ...)
    end))
    ncCtl.installed = true
  end
end)

local function syncPotatoQuery()
  if not S.fpsBoosted then return end
  for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherPlr(p) and p.Character then
      for _, d in ipairs(p.Character:GetDescendants()) do
        if BASE_PART[d.ClassName] then
          local o = st.parts[d]
          pcall(function() d.CanQuery = S.farClickEnabled and ((o and o.CanQuery ~= nil) and o.CanQuery or true) or false end)
        end
      end
    end
  end
  pcall(updateCrowdCull)
end

F.setFarClickState = function(state, silent)
  local want = (state == true)
  S.farClickEnabled = want
  if env.__nc_spoof_v4 then env.__nc_spoof_v4.active = want end
  syncFarBtn()
  if want then
    rebuildFarChars()
    for _, p in ipairs(Svc.Players:GetPlayers()) do
      if isOtherPlr(p) then bindPlrTracker(p); if p.Character then attachFarChar(p.Character) end end
    end
    hookPguiBB(); syncPotatoQuery()
    if not silent and F.Notify then F.Notify("Far Click ON", "Bisa klik pop-up / interaksi pemain dari jarak jauh!", 2.2) end
  else
    table.clear(pendingTaps); table.clear(far.spoof)
    far.tChr, far.tPart, far.tCF, far.tReal, far.tSp, far.pinChr, far.pinReal, far.pinSp = nil, nil, nil, nil, nil, nil, nil, nil
    clearFarConns(); restoreFarProps(); syncPotatoQuery()
    if not silent and F.Notify then F.Notify("Far Click OFF", "Jarak klik pemain kembali normal.", 2) end
  end
end
F.toggleFarClick = function() F.setFarClickState(not S.farClickEnabled, false) end

local function setEngProp(obj, prop, val, record)
  if not obj then return false end
  if record then
    local ok, old = getProp(obj, prop)
    if ok and setProp(obj, prop, val) then st.engLog[#st.engLog + 1] = { obj, prop, old }; return true end
    return false
  end
  return setProp(obj, prop, val)
end

local lockLight = false
local function enforcePotatoLight()
  if lockLight or not S.fpsBoosted or Hub.Alive == false then return end
  lockLight = true
  pcall(function()
    if Svc.Lighting.GlobalShadows ~= false then
      if not S.fullbrightEnabled and S.origLighting then S.origLighting.GlobalShadows = true end
      Svc.Lighting.GlobalShadows = false
    end
    for i = 1, #LIGHT_Z do
      local k = LIGHT_Z[i]
      if Svc.Lighting[k] ~= 0 then Svc.Lighting[k] = 0 end
    end
  end)
  lockLight = false
end
for _, prop in ipairs({ "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness" }) do
  pcall(function() track(Svc.Lighting:GetPropertyChangedSignal(prop):Connect(enforcePotatoLight)) end)
end

local function applyEngSettings(firstRun)
  local rec = firstRun and not st.engSaved
  if rec then st.engSaved = true end
  pcall(function()
    local r = settings().Rendering
    setEngProp(r, "QualityLevel", Enum.QualityLevel.Level01, rec)
    setEngProp(r, "EditQualityLevel", Enum.QualityLevel.Level01, rec)
    setEngProp(r, "MeshPartDetailLevel", Enum.MeshPartDetailLevel.Level04, rec)
    setEngProp(r, "EagerBulkExecution", false, rec)
    for i = 1, #REND_Z do setEngProp(r, REND_Z[i], 0, rec) end
  end)
  if not S.activeSpectateTarget and not S.spectatingPlayer then setEngProp(Svc.Workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic, rec) end
  setEngProp(Svc.Workspace, "GlobalWind", Vector3.zero, rec)
  for i = 1, #LIGHT_Z do setEngProp(Svc.Lighting, LIGHT_Z[i], 0, rec) end
  local tr = Svc.Workspace.Terrain
  if tr then
    setEngProp(tr, "Decoration", false, rec); setEngProp(tr, "CastShadow", false, rec)
    if firstRun then for i = 1, #WATER_P do setEngProp(tr, WATER_P[i], 0, rec) end end
  end
  if firstRun then
    for k, v in pairs(WS_PROPS) do setEngProp(Svc.Workspace, k, v, rec) end
    if SoundSvc then
      setEngProp(SoundSvc, "AmbientReverb", Enum.ReverbType.NoReverb, rec)
      for _, se in ipairs(SoundSvc:GetDescendants()) do
        if VFX_SET[se.ClassName] == 1 then hardPurge(se, false) end
      end
    end
    if not setEngProp(Svc.Lighting, "Technology", Enum.Technology.Compatibility, rec) then setEngProp(Svc.Lighting, "Technology", Enum.Technology.Voxel, rec) end
    if MatService then
      setEngProp(MatService, "Use2022Materials", false, rec)
      for _, mv in ipairs(MatService:GetDescendants()) do
        if mv.ClassName == "MaterialVariant" and mv.Parent == MatService then
          if not table.find(st.matVars, mv) then st.matVars[#st.matVars + 1] = mv end
          pcall(function() mv.Parent = nil end)
        elseif mv.ClassName == "TerrainDetail" then
          hardPurge(mv, false)
        end
      end
    end
  end
  enforcePotatoLight(); syncAtmospheres()
end

local function sweepCamRig()
  local cam = S.fpsBoosted and Hub.Alive ~= false and Svc.Workspace.CurrentCamera or nil
  if not cam then return end
  local memo = {}
  for _, cv in ipairs(cam:GetDescendants()) do optimizeInst(cv, memo, true) end
end

local function runZoneSweep()
  if st.sweeping or st.busy or not S.fpsBoosted or Hub.Alive == false then return end
  st.sweeping = true
  task.spawn(function()
    applyEngSettings(false); sweepCamRig()
    local memo = {}
    for _, lv in ipairs(Svc.Lighting:GetDescendants()) do optimizeInst(lv, memo, false) end
    local list, touched = Svc.Workspace:GetDescendants(), 0
    for idx = 1, #list do
      local it = list[idx]
      if it and not st.done[it] and not st.dead[it] then optimizeInst(it, memo, false); touched = touched + 1 end
      if idx % 1100 == 0 or touched >= 550 then
        touched, memo = 0, {}; task.wait()
        if Hub.Alive == false or not S.fpsBoosted then st.sweeping = false; return end
      end
    end
    pcall(collectgarbage, "step", 180); st.sweeping = false
  end)
end

track(Svc.Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
  if S.fpsBoosted and Hub.Alive ~= false then task.defer(sweepCamRig) end
end))
track(S.player.CharacterAdded:Connect(function()
  if S.fpsBoosted and Hub.Alive ~= false then
    task.delay(0.8, function()
      if Hub.Alive ~= false and S.fpsBoosted then st.lastPos = getRefPos(); runZoneSweep(); pcall(updateCrowdCull) end
    end)
  end
end))

task.spawn(function()
  while Hub.Alive ~= false do
    task.wait(1.4)
    if Hub.Alive == false then break end
    if S.fpsBoosted and not st.busy then
      pcall(updateCrowdCull)
      local ref = getRefPos()
      if ref and (not st.lastPos or (ref - st.lastPos).Magnitude >= 95) then st.lastPos = ref; runZoneSweep() end
    end
  end
end)

local function restoreFpsBoost()
  S.fpsBoosted, st.lastPos, st.engSaved = false, nil, false
  table.clear(st.queue); table.clear(st.queued); table.clear(st.done); table.clear(st.dead); table.clear(st.objSeen)
  for chr in pairs(st.culled) do
    if chr and chr.Parent ~= nil then
      for _, ch in ipairs(chr:GetChildren()) do
        if BASE_PART[ch.ClassName] and ch.Name ~= "HumanoidRootPart" then pcall(function() ch.LocalTransparencyModifier = 0 end) end
      end
    end
  end
  table.clear(st.culled)
  if MatService then
    for _, mv in ipairs(st.matVars) do
      if mv then pcall(function() mv.Parent = MatService end) end
    end
  end
  table.clear(st.matVars)
  for i = #st.objRestores, 1, -1 do
    local r = st.objRestores[i]
    if r[1] and r[1].Parent ~= nil then pcall(r[2]) end
  end
  table.clear(st.objRestores)
  for part, o in pairs(st.parts) do
    if part and part.Parent ~= nil then
      pcall(function()
        part.Material, part.Reflectance, part.CastShadow = o.Material, o.Reflectance, o.CastShadow
        if o.CanCollide ~= nil then part.CanCollide = o.CanCollide end
        if o.CanTouch ~= nil then part.CanTouch = o.CanTouch end
        if o.CanQuery ~= nil then part.CanQuery = o.CanQuery end
      end)
      if part.ClassName == "MeshPart" then
        if o.TextureID ~= nil then pcall(function() part.TextureID = o.TextureID end) end
        if o.DoubleSided ~= nil then pcall(function() part.DoubleSided = o.DoubleSided end) end
      end
      if o.RenderFidelity ~= nil then setProp(part, "RenderFidelity", o.RenderFidelity) end
    end
  end
  table.clear(st.parts)
  for i = #st.engLog, 1, -1 do local r = st.engLog[i]; setProp(r[1], r[2], r[3]) end
  table.clear(st.engLog)
  if not S.fullbrightEnabled and S.origLighting and S.origLighting.GlobalShadows ~= nil then pcall(function() Svc.Lighting.GlobalShadows = S.origLighting.GlobalShadows end) end
  syncAtmospheres(); syncFpsBtn()
  if S.farClickEnabled then
    for _, p in ipairs(Svc.Players:GetPlayers()) do
      if isOtherPlr(p) and p.Character then attachFarChar(p.Character) end
    end
    hookPguiBB()
  end
end
F.restoreFpsBoost = restoreFpsBoost

local function startDrainWorker()
  if st.draining then return end
  st.draining = true
  task.spawn(function()
    task.wait(0.18); local n = 0
    while Hub.Alive ~= false and S.fpsBoosted and #st.queue > 0 do
      local batch, memo = st.queue, {}; st.queue = {}
      for idx = 1, #batch do
        local it = batch[idx]
        if it then st.queued[it] = nil; optimizeInst(it, memo, false); n = n + 1 end
        if idx % 650 == 0 then
          memo = {}; task.wait()
          if Hub.Alive == false or not S.fpsBoosted then st.draining = false; table.clear(st.queue); table.clear(st.queued); return end
        end
      end
      if #st.queue > 0 then task.wait(0.06) end
    end
    st.draining = false
    if n >= 1200 then pcall(collectgarbage, "step", 220) end
    if Hub.Alive ~= false and S.fpsBoosted and #st.queue > 0 then startDrainWorker() end
  end)
end

local function onStreamedInst(obj)
  if not Hub.Alive or not obj then return end
  local cls = obj.ClassName
  if not S.fpsBoosted then
    if S.fullbrightEnabled and cls == "Atmosphere" then task.defer(clearAtm, obj, false) end
    return
  end
  if st.done[obj] or st.dead[obj] or tryPurgeVfx(obj, cls, true) then return end
  if STREAM_TGT[cls] and not st.queued[obj] then st.queued[obj] = true; st.queue[#st.queue + 1] = obj; startDrainWorker() end
end

track(Svc.Workspace.DescendantAdded:Connect(onStreamedInst))
track(Svc.Lighting.DescendantAdded:Connect(onStreamedInst))
if MatService then track(MatService.DescendantAdded:Connect(onStreamedInst)) end
if SoundSvc then track(SoundSvc.DescendantAdded:Connect(onStreamedInst)) end

F.togglePotatoFps = function()
  if st.busy then return end
  if S.fpsBoosted then
    restoreFpsBoost()
    if F.Notify then F.Notify("Potato Boost OFF", "Tekstur, langit & avatar dikembalikan ke normal!", 2.2) end
    return
  end
  st.busy = true; st.purged, st.foliage, st.acc = 0, 0, 0
  local memBefore = getMemMb()
  if not S.fullbrightEnabled and S.origLighting then S.origLighting.GlobalShadows = Svc.Lighting.GlobalShadows end
  S.fpsBoosted = true; syncFpsBtn()
  task.spawn(function()
    applyEngSettings(true)
    for _, p in ipairs(Svc.Players:GetPlayers()) do
      if isOtherPlr(p) then bindPlrTracker(p); if p.Character then stripOtherChar(p.Character, false) end end
    end
    local memo = {}
    for _, lv in ipairs(Svc.Lighting:GetDescendants()) do optimizeInst(lv, memo, false) end
    sweepCamRig()
    local list = Svc.Workspace:GetDescendants()
    for idx = 1, #list do
      if idx % 900 == 0 then
        memo = {}; task.wait()
        if Hub.Alive == false or not S.fpsBoosted then st.busy = false; return end
      end
      optimizeInst(list[idx], memo, false)
    end
    st.lastPos = getRefPos(); pcall(updateCrowdCull)
    task.wait(0.25); pcall(collectgarbage, "collect"); task.wait(0.15); st.busy = false
    if Hub.Alive ~= false and S.fpsBoosted then
      syncFpsBtn()
      if #st.queue > 0 then startDrainWorker() end
      local memAfter = getMemMb()
      if F.Notify then
        local sfx = (memBefore and memAfter) and string.format("RAM: %d MB (-%d MB)", memAfter, math.max(0, memBefore - memAfter)) or "Dungeon Sync ON!"
        F.Notify("Potato Mode Aktif", string.format("VFX:%d | Prop:%d | Avatar:%d dihapus! %s", st.purged, st.foliage, st.acc, sfx), 3.3)
      end
    end
  end)
end

if S.farClickEnabled then F.setFarClickState(true, true) end

track({
  Disconnect = function()
    if env.__nc_spoof_v4 then env.__nc_spoof_v4.alive, env.__nc_spoof_v4.active, env.__nc_spoof_v4.handler = false, false, nil end
    if far.prevIdx and env.__idx_spoof_v4 then env.__idx_spoof_v4.handler = far.prevIdx; far.prevIdx = nil end
    S.farClickEnabled = false
    table.clear(pendingTaps); table.clear(far.spoof)
    clearFarConns(); restoreFarProps()
    for uid, list in pairs(st.charConns) do
      for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
      st.charConns[uid] = nil
    end
    if S.fpsBoosted then restoreFpsBoost() else syncAtmospheres() end
  end
})

return true
