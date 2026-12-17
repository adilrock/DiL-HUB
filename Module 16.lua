local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, UI, F = Hub.Services, Hub.State, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end

S.fpsBoosted = false
if S.farClickEnabled == nil then S.farClickEnabled = true end

for _, hk in ipairs({
  "__nc_spoof_v4", "__nc_farclick_v5", "__nc_farclick_v6", "__idx_farclick_v6",
  "__nc_farclick_v7", "__idx_farclick_v7", "__nc_farclick_v8", "__idx_farclick_v8",
  "__nc_farclick_v81", "__idx_farclick_v81", "__nc_farclick_v82", "__idx_farclick_v82",
  "__nc_farclick_v83", "__idx_farclick_v83", "__nc_farclick_v84", "__idx_farclick_v84"
}) do
  if type(env[hk]) == "table" then
    env[hk].alive = false
    env[hk].active = false
    env[hk].handle = nil
    env[hk].post = nil
    env[hk].handler = nil
    env[hk].state = nil
  end
end

pcall(function()
  local old = tostring(S.SAVE_FOLDER or "DiLHub_CP") .. "/PotatoFPS_Pref.json"
  if type(isfile) == "function" and type(delfile) == "function" and isfile(old) then
    delfile(old)
  end
end)

local function optSvc(n)
  local ok, s = pcall(function()
    local r = game:GetService(n)
    return (cloneref and cloneref(r)) or r
  end)
  return ok and s or nil
end

local MatService = optSvc("MaterialService")
local StatsService = optSvc("Stats")
local SoundSvc = optSvc("SoundService")
local rawWs = workspace
local rawLP = game:GetService("Players").LocalPlayer
local rawUIS = Svc.UIS

local cRaycast = nil
pcall(function() cRaycast = rawWs.Raycast end)

local getHid = (type(gethiddenproperty) == "function" and gethiddenproperty) or (type(get_hidden_prop) == "function" and get_hidden_prop) or nil
local setHid = (type(sethiddenproperty) == "function" and sethiddenproperty) or (type(set_hidden_prop) == "function" and set_hidden_prop) or nil
local fireCD = (type(fireclickdetector) == "function" and fireclickdetector) or nil
local firePP = (type(fireproximityprompt) == "function" and fireproximityprompt) or nil
local fireSig = (type(firesignal) == "function" and firesignal) or nil
local getConns = (type(getconnections) == "function" and getconnections) or nil
local getCaller = (type(getcallingscript) == "function" and getcallingscript) or nil

local plrMouse = nil
pcall(function() plrMouse = (S.player or rawLP):GetMouse() end)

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

local function wmap()
  return setmetatable({}, { __mode = "k" })
end

local function getMemMb()
  if not StatsService then return nil end
  local ok, mb = pcall(function() return StatsService:GetTotalMemoryUsageMb() end)
  return (ok and type(mb) == "number" and mb > 0) and math.floor(mb + 0.5) or nil
end

local function isOtherPlr(p)
  if not p or not S.player then return false end
  local ok, r = pcall(function()
    return p.UserId ~= S.player.UserId and p.Parent ~= nil and p.Parent:IsA("Players")
  end)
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

local IGNORE_SCR = wset("CameraModule Popper ZoomController Poppercam BaseCamera ClassicCamera TransparencyController VehicleCamera ControlModule ClickToMoveController Animate RbxCharacterSounds Sound BubbleChat ChatScript")
local SKIP_TOUCH_GUI = wset("DynamicThumbstickFrame ThumbstickFrame ClassicThumbstickFrame TouchControlFrame MasterControl")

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

local function isSign(o)
  return (F.isSignboardOrGuiPart and F.isSignboardOrGuiPart(o)) or chainHas(o, SIGN_W, 12)
end

local function isCp(o)
  return (F.isInsideCheckpointContainer and F.isInsideCheckpointContainer(o)) or (o ~= nil and chainHas(o.Parent, CP_W, 12))
end

local function isClickBB(b)
  return b and b.ClassName == "BillboardGui" and (b.Active or b:FindFirstChildWhichIsA("GuiButton", true) ~= nil)
end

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

local function isTree(i)
  return chainHas(i, TREE_W, 4) or chainHas(i, FOL_W, 4)
end

local function isProtectedPart(p)
  if not p then return true end
  for _, cls in ipairs({ "TouchTransmitter", "ProximityPrompt", "ClickDetector", "SurfaceGui", "BillboardGui", "Script", "LocalScript" }) do
    if p:FindFirstChildWhichIsA(cls, true) then return true end
  end
  if p:FindFirstChildOfClass("Decal") and (isFlatSign(p) or (not p.CanCollide and p.Transparency >= 0.85 and not isTree(p))) then
    return true
  end
  return chainHas(p, GAME_W, 4) or isSign(p) or isCp(p)
end

local function isFoliage(p, mat)
  if not p or p.CanCollide or not p.Anchored or NON_FOL[p.ClassName] then return false end
  local cam = Svc.Workspace.CurrentCamera
  if cam and p:IsDescendantOf(cam) and not isProtectedPart(p) and (p.Transparency >= 0.75 or chainHas(p, WTH_W, 8, cam)) then
    return true
  end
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
  queue = {}, matVars = {}, engLog = {}, objRestores = {},
  charConns = {}, farConns = {}, pguiConn = nil, wsBbConn = nil,
  queued = wmap(), done = wmap(), dead = wmap(), culled = wmap(), parts = wmap(), objSeen = wmap(),
  cds = wmap(), bbs = wmap(), bbConns = wmap(), cdConns = wmap(), cdTick = wmap(), ppTick = wmap()
}

local FAR_LABEL = "🖱️ Far Click"
local FAR_DIST, FAR_RAY, FAR_CLOSE = 100000, 12000, 4.2

local far = {
  inIdx = false, inNc = false, simCall = false, bootToken = 0, rawIdx = nil,
  chars = {}, partChr = wmap(), chrPlr = wmap(), spoofParts = wmap(),
  incP = RaycastParams.new(), oneP = RaycastParams.new(),
  activeChr = nil, activePart = nil, activeRealPos = nil, spoofExp = 0,
  lastInputKind = (Svc.UIS.TouchEnabled and not Svc.UIS.MouseEnabled) and "touch" or "mouse",
  latestTapInp = nil, lastTapFireT = 0, lastNativeB1T = 0,
  lastCoord = nil, lastCoordVp = false, lastCoordT = 0,
  liveRayCoord = nil, liveRayVp = false, liveRayT = 0,
  cacheT = 0, cacheX = -9999, cacheY = -9999, cacheVp = false,
  cacheChr = nil, cachePart = nil, cachePos = nil
}
far.incP.FilterType, far.incP.IgnoreWater = Enum.RaycastFilterType.Include, true
far.oneP.FilterType, far.oneP.IgnoreWater = Enum.RaycastFilterType.Include, true

local function isTouchContext()
  return far.lastInputKind == "touch" or (Svc.UIS.TouchEnabled and not Svc.UIS.MouseEnabled)
end

local function withSimCall(fn, ...)
  local prev = far.simCall
  far.simCall = true
  local ok, r1, r2 = pcall(fn, ...)
  far.simCall = prev
  return ok, r1, r2
end

local function syncFpsBtn()
  if UI.fpsBtn and UI.fpsBtn.Parent and F.formatToggleText then
    UI.fpsBtn.Text = F.formatToggleText("🥔 Boost FPS (Potato)", S.fpsBoosted == true)
  end
end

local function syncFarBtn()
  if UI.farClickBtn and UI.farClickBtn.Parent and F.formatToggleText then
    UI.farClickBtn.Text = F.formatToggleText(FAR_LABEL, S.farClickEnabled == true)
  end
end

local function rawGet(inst, prop)
  if not inst then return nil end
  if far.rawIdx then
    local ok, v = pcall(far.rawIdx, inst, prop)
    if ok then return v end
  end
  local prev = far.inIdx
  far.inIdx = true
  local ok, v = pcall(function() return inst[prop] end)
  far.inIdx = prev
  return ok and v or nil
end

local function rawCast(origin, dir, params)
  local prevN, prevI = far.inNc, far.inIdx
  far.inNc, far.inIdx = true, true
  local ok, res
  if cRaycast then
    if typeof(params) == "RaycastParams" then
      ok, res = pcall(cRaycast, rawWs, origin, dir, params)
    else
      ok, res = pcall(cRaycast, rawWs, origin, dir)
    end
  else
    if typeof(params) == "RaycastParams" then
      ok, res = pcall(function() return Svc.Workspace:Raycast(origin, dir, params) end)
    else
      ok, res = pcall(function() return Svc.Workspace:Raycast(origin, dir) end)
    end
  end
  far.inNc, far.inIdx = prevN, prevI
  return ok and res or nil
end

local function isIgnoredCaller()
  if far.simCall or not getCaller then return false end
  local ok, scr = pcall(getCaller)
  if not ok or not scr then return false end
  local okN, nm = pcall(function() return scr.Name end)
  if okN and IGNORE_SCR[nm] then return true end
  local okP, pm = pcall(function() return scr:FindFirstAncestor("PlayerModule") end)
  return okP and pm ~= nil
end

local function getCharRoot(chr)
  return chr and (chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("Head")) or nil
end

local function resolvePartCD(inst, rootStop)
  local c = inst
  while c and c ~= Svc.Workspace and c ~= rawWs do
    local cd = c:FindFirstChildOfClass("ClickDetector")
    if cd then return cd end
    if c == rootStop then break end
    c = c.Parent
  end
  return rootStop and rootStop:FindFirstChildWhichIsA("ClickDetector", true) or nil
end

local function upgradeHitPart(chr, hp)
  if not chr then return hp end
  if hp and hp:FindFirstChildOfClass("ClickDetector") then return hp end
  if hp and hp.Parent == chr and BASE_PART[hp.ClassName] then return hp end
  local cdInChr = chr:FindFirstChildWhichIsA("ClickDetector", true)
  if cdInChr and cdInChr.Parent and BASE_PART[cdInChr.Parent.ClassName] then
    return cdInChr.Parent
  end
  return chr:FindFirstChild("UpperTorso") or chr:FindFirstChild("Torso") or chr:FindFirstChild("HumanoidRootPart") or chr:FindFirstChild("Head") or hp
end

local function computeClosePos(myPos, rootPos)
  local diff = rootPos - myPos
  if diff.Magnitude <= 9 then return nil end
  return myPos + (diff.Unit * FAR_CLOSE)
end

local function clearFarSpoof()
  table.clear(far.spoofParts)
  far.activeChr, far.activePart, far.activeRealPos, far.spoofExp = nil, nil, nil, 0
end

local function activateSpoof(chr, hitPart, hitPos, holdSec)
  if not chr or chr.Parent == nil then return end
  local tRoot = getCharRoot(chr)
  local myHrp = F.getHRP(S.player)
  local rPos = (tRoot and rawGet(tRoot, "Position")) or hitPos
  local myPos = myHrp and rawGet(myHrp, "Position") or nil
  local bp = upgradeHitPart(chr, hitPart) or tRoot
  if not rPos or not myPos then return end
  if (rPos - myPos).Magnitude <= 9 then
    if far.activeChr == chr then clearFarSpoof() end
    return
  end
  local now = os.clock()
  if far.activeChr ~= chr then
    table.clear(far.spoofParts)
    for _, d in ipairs(chr:GetDescendants()) do
      if BASE_PART[d.ClassName] then far.spoofParts[d] = chr end
    end
    far.spoofExp = now + (holdSec or 4.0)
  else
    far.spoofExp = math.max(far.spoofExp, now + (holdSec or 4.0))
  end
  if hitPart and BASE_PART[hitPart.ClassName] then far.spoofParts[hitPart] = chr end
  if bp and BASE_PART[bp.ClassName] then far.spoofParts[bp] = chr end
  far.activeChr, far.activePart, far.activeRealPos = chr, bp, rPos
end

local function makeShortRayResult(part, dirU)
  if not part or not BASE_PART[part.ClassName] then return nil end
  local pPos = rawGet(part, "Position")
  if not pPos then return nil end
  local u = (typeof(dirU) == "Vector3" and dirU.Magnitude > 0.01) and dirU.Unit or Vector3.new(0, 0, -1)
  far.oneP.FilterDescendantsInstances = { part }
  local oq = rawGet(part, "CanQuery")
  if oq == false then pcall(function() part.CanQuery = true end) end
  local syn = rawCast(pPos - (u * 3.2), u * 7.0, far.oneP)
  if oq == false then pcall(function() part.CanQuery = false end) end
  return syn
end

local function syncCharListOnly()
  local list = {}
  table.clear(far.chrPlr)
  for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherPlr(p) and p.Character and p.Character.Parent ~= nil then
      local chr = p.Character
      list[#list + 1], far.chrPlr[chr] = chr, p
    end
  end
  far.chars = list
  far.incP.FilterDescendantsInstances = list
end

local function expandCD(cd)
  if not cd or not cd:IsA("ClickDetector") then return end
  if st.cds[cd] == nil then st.cds[cd] = cd.MaxActivationDistance end
  if cd.MaxActivationDistance < FAR_DIST then
    pcall(function() cd.MaxActivationDistance = FAR_DIST end)
  end
  if not st.cdConns[cd] then
    local conns = {}
    st.cdConns[cd] = conns
    pcall(function()
      conns[1] = cd.MouseClick:Connect(function(plr)
        if not plr or plr == S.player or plr == rawLP then st.cdTick[cd] = os.clock() end
      end)
      conns[2] = cd:GetPropertyChangedSignal("MaxActivationDistance"):Connect(function()
        if S.farClickEnabled and Hub.Alive ~= false and cd.MaxActivationDistance < FAR_DIST then
          pcall(function() cd.MaxActivationDistance = FAR_DIST end)
        end
      end)
    end)
  end
end

local function checkAndUncapBB(bb)
  if not bb or bb.Parent == nil or bb.ClassName ~= "BillboardGui" then return end
  local ad = bb.Adornee
  local mdl = (ad and ad.Parent and (ad:IsA("Model") and ad or ad:FindFirstAncestorOfClass("Model"))) or bb:FindFirstAncestorOfClass("Model")
  local myC = S.player and S.player.Character
  if mdl and myC and mdl == myC then return end
  local plr = mdl and Svc.Players:GetPlayerFromCharacter(mdl) or nil
  local relevant = (plr ~= nil and isOtherPlr(plr)) or isClickBB(bb)
  if relevant and bb.MaxDistance > 0 and bb.MaxDistance < FAR_DIST then
    if st.bbs[bb] == nil then st.bbs[bb] = bb.MaxDistance end
    pcall(function() bb.MaxDistance = FAR_DIST end)
  end
end

local function watchBB(bb)
  if not bb or bb.ClassName ~= "BillboardGui" then return end
  checkAndUncapBB(bb)
  if not st.bbConns[bb] then
    local conns = {}
    st.bbConns[bb] = conns
    pcall(function()
      conns[1] = bb:GetPropertyChangedSignal("Adornee"):Connect(function()
        if S.farClickEnabled and Hub.Alive ~= false then checkAndUncapBB(bb) end
      end)
      conns[2] = bb:GetPropertyChangedSignal("MaxDistance"):Connect(function()
        if S.farClickEnabled and Hub.Alive ~= false and st.bbs[bb] ~= nil and bb.MaxDistance > 0 and bb.MaxDistance < FAR_DIST then
          pcall(function() bb.MaxDistance = FAR_DIST end)
        end
      end)
    end)
  end
end

local function restoreFarProps()
  if st.pguiConn then pcall(function() st.pguiConn:Disconnect() end); st.pguiConn = nil end
  if st.wsBbConn then pcall(function() st.wsBbConn:Disconnect() end); st.wsBbConn = nil end
  for bb, conns in pairs(st.bbConns) do
    for i = 1, #conns do pcall(function() conns[i]:Disconnect() end) end
    st.bbConns[bb] = nil
  end
  for cd, conns in pairs(st.cdConns) do
    for i = 1, #conns do pcall(function() conns[i]:Disconnect() end) end
    st.cdConns[cd] = nil
  end
  for cd, d in pairs(st.cds) do
    if cd and cd.Parent ~= nil then pcall(function() cd.MaxActivationDistance = d end) end
  end
  table.clear(st.cds); table.clear(st.cdTick); table.clear(st.ppTick)
  for bb, d in pairs(st.bbs) do
    if bb and bb.Parent ~= nil then pcall(function() bb.MaxDistance = d end) end
  end
  table.clear(st.bbs)
end

local function applyFarDesc(d, chr)
  if BASE_PART[d.ClassName] then
    if chr then
      far.partChr[d] = chr
      if far.activeChr == chr then far.spoofParts[d] = chr end
    end
    if S.fpsBoosted then
      local o = st.parts[d]
      pcall(function() d.CanQuery = (o and o.CanQuery ~= nil) and o.CanQuery or true end)
    end
  elseif d:IsA("ClickDetector") then
    expandCD(d)
  elseif d.ClassName == "BillboardGui" then
    watchBB(d)
  elseif d:IsA("GuiButton") then
    local bb = d:FindFirstAncestorWhichIsA("BillboardGui")
    if bb then watchBB(bb) end
  end
end

local function attachFarChar(chr, skipSync)
  if not chr or not S.farClickEnabled or (S.player and chr == S.player.Character) then return end
  for _, d in ipairs(chr:GetDescendants()) do applyFarDesc(d, chr) end
  if st.farConns[chr] then pcall(function() st.farConns[chr]:Disconnect() end) end
  st.farConns[chr] = chr.DescendantAdded:Connect(function(d)
    if S.farClickEnabled and Hub.Alive ~= false then applyFarDesc(d, chr) end
  end)
  if not skipSync then syncCharListOnly() end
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
    if cls == "BillboardGui" and isClickBB(v) then
      if S.farClickEnabled then watchBB(v) end
      return
    end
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
  if cam then return cam.CFrame.Position end
  local hrp = F.getHRP(S.player)
  return hrp and rawGet(hrp, "Position") or nil
end

local function updateCrowdCull()
  if not S.fpsBoosted or Hub.Alive == false then return end
  local ref = getRefPos()
  if not ref then return end
  local specUid = (S.activeSpectateTarget and S.activeSpectateTarget.UserId) or (S.spectatingPlayer and S.spectatingPlayer.UserId) or nil
  for _, p in ipairs(Svc.Players:GetPlayers()) do
    if isOtherPlr(p) and p.Character and p.Character.Parent ~= nil then
      local chr, uid = p.Character, p.UserId
      local hrp = getCharRoot(chr)
      local hPos = hrp and rawGet(hrp, "Position") or nil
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
        if Hub.Alive ~= false and S.farClickEnabled then attachFarChar(c, false) end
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
      if S.farClickEnabled then task.defer(attachFarChar, c, false) end
    end)
  end)
end

for _, p in ipairs(Svc.Players:GetPlayers()) do bindPlrTracker(p) end
track(Svc.Players.PlayerAdded:Connect(function(p)
  bindPlrTracker(p)
  if isOtherPlr(p) and p.Character then
    if S.fpsBoosted then task.defer(stripOtherChar, p.Character, true) end
    if S.farClickEnabled then task.defer(attachFarChar, p.Character, false) end
  end
end))
track(Svc.Players.PlayerRemoving:Connect(function(p)
  if p and p.Character then
    if st.farConns[p.Character] then
      pcall(function() st.farConns[p.Character]:Disconnect() end)
      st.farConns[p.Character] = nil
    end
    if far.activeChr == p.Character then clearFarSpoof() end
  end
  local list = p and st.charConns[p.UserId]
  if list then
    for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
    st.charConns[p.UserId] = nil
  end
  if S.farClickEnabled then task.defer(syncCharListOnly) end
end))

local function isInvisibleTouchZone(g, area, zoneLimit)
  if SKIP_TOUCH_GUI[g.Name] then return true end
  local tg = g:FindFirstAncestor("TouchGui")
  if tg and g.Name ~= "JumpButton" and not g:FindFirstAncestor("JumpButton") then
    return true
  end
  if (g.BackgroundTransparency or 1) < 0.95 then return false end
  if g:IsA("ImageButton") or g:IsA("ImageLabel") then
    local img = g.Image
    if type(img) == "string" and img ~= "" and (g.ImageTransparency or 0) < 0.95 then return false end
  elseif g:IsA("TextButton") or g:IsA("TextLabel") or g:IsA("TextBox") then
    local txt = g.Text
    if type(txt) == "string" and txt ~= "" and (g.TextTransparency or 0) < 0.95 then return false end
  end
  return area > zoneLimit
end

local function isPointInHubGui(container, sx, sy, maxA, zoneLimit, depth)
  if not container or depth > 4 then return false end
  local kids = container:GetChildren()
  for i = 1, #kids do
    local ch = kids[i]
    if ch ~= UI.espContainer and ch ~= UI.main and ch ~= UI.mainFrame
      and ch ~= UI.chatWindow and ch ~= UI.inspectWindow
      and ch:IsA("GuiObject") and ch.Visible
      and not ch:IsA("BillboardGui") and not ch:IsA("SurfaceGui") then
      local ap, as = ch.AbsolutePosition, ch.AbsoluteSize
      local area = as.X * as.Y
      local inside = sx >= ap.X and sx <= (ap.X + as.X) and sy >= ap.Y and sy <= (ap.Y + as.Y)
      if not isInvisibleTouchZone(ch, area, zoneLimit) then
        if inside and (ch:IsA("GuiButton") or ch:IsA("TextBox")) and ch.Active ~= false and area > 16 and area < maxA then
          return true
        elseif inside and (ch.BackgroundTransparency < 0.95 or ch.Active == true) and area >= 120 and area < maxA then
          return true
        end
      end
      if (not ch.ClipsDescendants or inside) and isPointInHubGui(ch, sx, sy, maxA, zoneLimit, depth + 1) then
        return true
      end
    end
  end
  return false
end

local function toGuiCoord(x, y, isVp)
  if not isVp then return x, y end
  local ins = Vector2.zero
  pcall(function() ins = Svc.GuiService:GetGuiInset() end)
  return x - ins.X, y - ins.Y
end

local function isOnHubUiOnly(x, y, isVp)
  local sx, sy = toGuiCoord(x, y, isVp)
  for _, f in pairs({ UI.main, UI.mainFrame, UI.inspectWindow, UI.chatWindow, UI.icon, UI.minIcon, UI.fcBar, UI.freecamHud }) do
    if typeof(f) == "Instance" and f:IsA("GuiObject") and f.Parent and f.Visible then
      local ap, as = f.AbsolutePosition, f.AbsoluteSize
      if sx >= ap.X and sx <= (ap.X + as.X) and sy >= ap.Y and sy <= (ap.Y + as.Y) then return true end
    end
  end
  local cam = Svc.Workspace.CurrentCamera or S.camera
  local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
  local vpArea = math.max(1, vp.X * vp.Y)
  local maxA, zoneLimit = vpArea * 0.65, vpArea * 0.04
  if typeof(UI.gui) == "Instance" and isPointInHubGui(UI.gui, sx, sy, maxA, zoneLimit, 1) then return true end
  if typeof(UI.freecamGui) == "Instance" and isPointInHubGui(UI.freecamGui, sx, sy, maxA, zoneLimit, 1) then return true end
  return false, sx, sy, maxA, zoneLimit
end

local function isOn2dUi(x, y, isVp)
  local hitHub, sx, sy, maxA, zoneLimit = isOnHubUiOnly(x, y, isVp)
  if hitHub then return true end
  local pg = S.player and S.player:FindFirstChildOfClass("PlayerGui")
  if pg and pg.GetGuiObjectsAtPosition then
    local okG, objs = pcall(function() return pg:GetGuiObjectsAtPosition(sx, sy) end)
    if okG and type(objs) == "table" then
      for _, g in ipairs(objs) do
        if not g:FindFirstAncestorWhichIsA("BillboardGui") and not g:FindFirstAncestorWhichIsA("SurfaceGui") then
          local a = g.AbsoluteSize.X * g.AbsoluteSize.Y
          if not isInvisibleTouchZone(g, a, zoneLimit) then
            if ((g:IsA("GuiButton") or g:IsA("TextBox")) and a < maxA) or (g.Active and g.BackgroundTransparency < 0.92 and a > 400 and a < maxA) then
              return true
            end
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

local function findNearestOtherCharAt(pos, maxRad)
  local bestC, bestD = nil, maxRad or 7.5
  for i = 1, #far.chars do
    local chr = far.chars[i]
    local hrp = getCharRoot(chr)
    local hPos = hrp and rawGet(hrp, "Position") or nil
    if hPos then
      local d = (hPos - pos).Magnitude
      if d <= bestD then bestC, bestD = chr, d end
    end
  end
  return bestC
end

local function isInteractiveWorldObj(i)
  if not i then return false end
  if i:FindFirstChildOfClass("SurfaceGui") then return true end
  local iPos = BASE_PART[i.ClassName] and rawGet(i, "Position") or nil
  local cd = resolvePartCD(i)
  if cd and (not iPos or not findNearestOtherCharAt(iPos, 7.5)) then return true end
  local pp = i:FindFirstChildOfClass("ProximityPrompt")
  if pp and pp.Enabled and (not iPos or not findNearestOtherCharAt(iPos, 7.5)) then return true end
  return false
end

local function isSolidOpaqueBlocker(i)
  if not i then return false end
  if i == Svc.Workspace.Terrain then return true end
  local ltm = 0
  pcall(function() ltm = rawGet(i, "LocalTransparencyModifier") or 0 end)
  local canCol = rawGet(i, "CanCollide")
  local trans = rawGet(i, "Transparency") or 0
  if canCol and trans < 0.14 and ltm < 0.35 then return true end
  return isInteractiveWorldObj(i)
end

local function isLineOfSightClear(orig, targetPos)
  local vec = targetPos - orig
  local dist = vec.Magnitude
  if dist <= 3.0 then return true end
  local dirU = vec.Unit
  local checkLen = dist - 2.4
  local ex = S.player and S.player.Character and { S.player.Character } or {}
  for i = 1, #far.chars do ex[#ex + 1] = far.chars[i] end
  local wp = RaycastParams.new()
  wp.FilterType, wp.IgnoreWater = Enum.RaycastFilterType.Exclude, true
  for _ = 1, 12 do
    wp.FilterDescendantsInstances = ex
    local r = rawCast(orig, dirU * checkLen, wp)
    if not r or not r.Instance then return true end
    if isSolidOpaqueBlocker(r.Instance) then return false end
    ex[#ex + 1] = r.Instance
  end
  return true
end

local function isCharVisibleFrom(orig, chr, rootPos)
  if rootPos and isLineOfSightClear(orig, rootPos) then return true end
  local head = chr and chr:FindFirstChild("Head")
  local hPos = head and rawGet(head, "Position") or nil
  return (hPos ~= nil and isLineOfSightClear(orig, hPos))
end

local function getRayConePerStud()
  local cam = Svc.Workspace.CurrentCamera or S.camera
  local vpY = (cam and cam.ViewportSize.Y > 100) and cam.ViewportSize.Y or 720
  local fov = (cam and cam.FieldOfView) or 70
  local px = isTouchContext() and 50 or 26
  return (2 * math.tan(math.rad(fov * 0.5)) / vpY) * px
end

local function findTargetAlongRay(orig, dirU, allowCone)
  if #far.chars == 0 then syncCharListOnly() end
  if #far.chars == 0 then return nil, nil, nil, false end

  local pierced = false
  local ex = S.player and S.player.Character and { S.player.Character } or {}
  local wp = RaycastParams.new()
  wp.FilterType, wp.IgnoreWater = Enum.RaycastFilterType.Exclude, true
  for _ = 1, 14 do
    wp.FilterDescendantsInstances = ex
    local wr = rawCast(orig, dirU * FAR_RAY, wp)
    if not wr or not wr.Instance then break end
    local hitI = wr.Instance
    local _, chr = findCharFromInst(hitI)
    if chr then
      local sz = rawGet(hitI, "Size") or Vector3.zero
      local tr = rawGet(hitI, "Transparency") or 0
      local ghost = tr >= 0.95 and math.max(sz.X, sz.Y, sz.Z) > 7 and not resolvePartCD(hitI, chr)
      if not ghost then
        return chr, upgradeHitPart(chr, hitI), wr.Position, pierced
      end
      pierced = true
      ex[#ex + 1] = hitI
    else
      local nearChr = resolvePartCD(hitI) and findNearestOtherCharAt(wr.Position, 7.5) or nil
      if nearChr then return nearChr, hitI, wr.Position, pierced end
      if isSolidOpaqueBlocker(hitI) then break end
      pierced = true
      ex[#ex + 1] = hitI
    end
  end

  local cr = rawCast(orig, dirU * FAR_RAY, far.incP)
  if cr and cr.Instance then
    local _, chr = findCharFromInst(cr.Instance)
    if chr and isCharVisibleFrom(orig, chr, cr.Position) then
      return chr, upgradeHitPart(chr, cr.Instance), cr.Position, true
    end
  end

  if not allowCone then return nil, nil, nil, false end

  local coneRatio = getRayConePerStud()
  local bestChr, bestRoot, bestPos, bestScore = nil, nil, nil, math.huge
  for i = 1, #far.chars do
    local chr = far.chars[i]
    local root = getCharRoot(chr)
    local rPos = root and rawGet(root, "Position") or nil
    if rPos and chr.Parent ~= nil then
      local v = rPos - orig
      local along = v:Dot(dirU)
      if along > 4 and along < FAR_RAY then
        local perp = (v - (dirU * along)).Magnitude
        local maxRad = math.clamp(math.max(2.8, along * coneRatio), 2.8, 65.0)
        if perp <= maxRad then
          local score = perp / maxRad
          if score < bestScore and isCharVisibleFrom(orig, chr, rPos) then
            bestChr, bestRoot, bestPos, bestScore = chr, root, rPos, score
          end
        end
      end
    end
  end

  if bestChr and bestRoot and bestPos then
    local bp = upgradeHitPart(bestChr, bestRoot)
    return bestChr, bp, (rawGet(bp, "Position") or bestPos), true
  end
  return nil, nil, nil, false
end

local function findFarTargetAtCoord(cx, cy, isVp)
  local cam = Svc.Workspace.CurrentCamera or S.camera
  if not cam then return nil, nil, nil, false end
  local sRay = isVp and cam:ViewportPointToRay(cx, cy) or cam:ScreenPointToRay(cx, cy)
  local chr, part, pos, pierced = findTargetAlongRay(sRay.Origin, sRay.Direction.Unit, true)
  if chr and part then return chr, part, pos, pierced end

  local padPx = isTouchContext() and 50 or 28
  local bestChr, bestRoot, bestPos, bestScore = nil, nil, nil, math.huge
  for i = 1, #far.chars do
    local c = far.chars[i]
    local root = getCharRoot(c)
    local rPos = root and rawGet(root, "Position") or nil
    if rPos and c.Parent ~= nil then
      local sp, onScr
      if isVp then sp, onScr = cam:WorldToViewportPoint(rPos) else sp, onScr = cam:WorldToScreenPoint(rPos) end
      if onScr and sp.Z > 2 and sp.Z < FAR_RAY then
        local head = c:FindFirstChild("Head")
        local hPos = (head and rawGet(head, "Position")) or (rPos + Vector3.new(0, 1.5, 0))
        local topSp = isVp and cam:WorldToViewportPoint(hPos + Vector3.new(0, 1.0, 0)) or cam:WorldToScreenPoint(hPos + Vector3.new(0, 1.0, 0))
        local botSp = isVp and cam:WorldToViewportPoint(rPos - Vector3.new(0, 3.0, 0)) or cam:WorldToScreenPoint(rPos - Vector3.new(0, 3.0, 0))
        local halfH = math.clamp(math.abs(botSp.Y - topSp.Y) * 0.58, padPx, 155)
        local halfW = math.clamp(halfH * 0.8, padPx, 125)
        local dx, dy = math.abs(cx - sp.X), math.abs(cy - sp.Y)
        if dx <= halfW and dy <= halfH then
          local norm = ((dx / halfW) ^ 2) + ((dy / halfH) ^ 2)
          if norm < bestScore and isCharVisibleFrom(sRay.Origin, c, rPos) then
            bestChr, bestRoot, bestPos, bestScore = c, root, rPos, norm
          end
        end
      end
    end
  end
  if bestChr and bestRoot then
    local bp = upgradeHitPart(bestChr, bestRoot)
    return bestChr, bp, (rawGet(bp, "Position") or bestPos), true
  end
  return nil, nil, nil, false
end

local function getActivePointerCoord()
  local now = os.clock()
  if far.lastCoord and (now - far.lastCoordT) <= 0.5 then
    return far.lastCoord.X, far.lastCoord.Y, far.lastCoordVp
  end
  if not isTouchContext() then
    if plrMouse then
      local mx, my = rawGet(plrMouse, "X"), rawGet(plrMouse, "Y")
      if type(mx) == "number" and type(my) == "number" and (mx > 0 or my > 0) then
        return mx, my, false
      end
    end
    local okL, ml = pcall(function() return Svc.UIS:GetMouseLocation() end)
    if okL and typeof(ml) == "Vector2" and (ml.X > 0 or ml.Y > 0) then
      return ml.X, ml.Y, true
    end
  elseif plrMouse and (now - far.lastCoordT) <= 1.2 then
    local mx, my = rawGet(plrMouse, "X"), rawGet(plrMouse, "Y")
    if type(mx) == "number" and type(my) == "number" and (mx > 0 or my > 0) then
      return mx, my, false
    end
  end
  if far.liveRayCoord and (now - far.liveRayT) <= 0.06 then
    return far.liveRayCoord.X, far.liveRayCoord.Y, far.liveRayVp
  end
  return nil, nil, false
end

local function getCursorFarTargetCached()
  local cx, cy, isVp = getActivePointerCoord()
  if not cx or not cy then
    far.cacheChr, far.cachePart, far.cachePos = nil, nil, nil
    return nil, nil, nil
  end
  local now = os.clock()
  if (now - far.cacheT) < 0.035 and far.cacheVp == isVp and math.abs(cx - far.cacheX) <= 2 and math.abs(cy - far.cacheY) <= 2 then
    if far.cacheChr and far.cacheChr.Parent ~= nil and far.cachePart and far.cachePart.Parent ~= nil then
      return far.cacheChr, far.cachePart, far.cachePos
    end
    return nil, nil, nil
  end
  far.cacheT, far.cacheX, far.cacheY, far.cacheVp = now, cx, cy, isVp
  if isOn2dUi(cx, cy, isVp) then
    far.cacheChr, far.cachePart, far.cachePos = nil, nil, nil
    return nil, nil, nil
  end
  local chr, part, pos = findFarTargetAtCoord(cx, cy, isVp)
  far.cacheChr, far.cachePart, far.cachePos = chr, part, pos
  return chr, part, pos
end

local function fireSignalWithSpoof(sig, arg1, trackCd, beforeTick)
  if not sig then return false end
  local fired = false
  if fireSig then
    if withSimCall(fireSig, sig, arg1) then fired = true end
  end
  if trackCd and (st.cdTick[trackCd] or 0) > beforeTick then return true end
  if getConns then
    local okC, cs = pcall(getConns, sig)
    if okC and type(cs) == "table" and #cs > 0 then
      for _, cn in ipairs(cs) do
        if type(cn.Fire) == "function" then
          withSimCall(cn.Fire, cn, arg1)
          fired = true
        end
      end
      if trackCd and (st.cdTick[trackCd] or 0) > beforeTick then return true end
      for _, cn in ipairs(cs) do
        if type(cn.Function) == "function" then
          fired = true
          task.spawn(function() withSimCall(cn.Function, arg1) end)
        end
      end
    end
  end
  return fired
end

local function findExternalWeldedCDs(chr)
  local out = {}
  local root = getCharRoot(chr)
  local rPos = root and rawGet(root, "Position") or nil
  if not rPos or not Svc.Workspace.GetPartBoundsInRadius then return out end
  local ok, parts = pcall(function() return Svc.Workspace:GetPartBoundsInRadius(rPos, 6.0) end)
  if not ok or type(parts) ~= "table" then return out end
  local myC = S.player and S.player.Character
  for i = 1, #parts do
    local p = parts[i]
    if p and (not myC or not p:IsDescendantOf(myC)) and not p:IsDescendantOf(chr) then
      local _, otherC = findCharFromInst(p)
      if not otherC then
        local cd = resolvePartCD(p)
        if cd then far.spoofParts[p] = chr; out[#out + 1] = cd end
      end
    end
  end
  return out
end

local function tryFireOverlayBillboardBtn(chr)
  local candidates = {}
  local function collectFromBB(bb)
    if not bb or not bb.Enabled then return end
    local btns = {}
    for _, d in ipairs(bb:GetDescendants()) do
      if d:IsA("GuiButton") and d.Visible then btns[#btns + 1] = d end
    end
    if #btns == 1 then candidates[#candidates + 1] = btns[1] end
  end
  for _, d in ipairs(chr:GetDescendants()) do
    if d.ClassName == "BillboardGui" then collectFromBB(d) end
  end
  local pg = S.player and S.player:FindFirstChildOfClass("PlayerGui")
  if pg then
    for _, d in ipairs(pg:GetDescendants()) do
      if d.ClassName == "BillboardGui" and d.Adornee and (d.Adornee == chr or d.Adornee:IsDescendantOf(chr)) then
        collectFromBB(d)
      end
    end
  end
  if #candidates == 1 then
    local btn = candidates[1]
    if getConns then
      local sigOrder = {}
      if isTouchContext() and btn.TouchTap then sigOrder[#sigOrder + 1] = btn.TouchTap end
      sigOrder[#sigOrder + 1] = btn.Activated
      sigOrder[#sigOrder + 1] = btn.MouseButton1Click
      sigOrder[#sigOrder + 1] = btn.MouseButton1Down
      for i = 1, #sigOrder do
        local sig = sigOrder[i]
        local okC, cs = pcall(getConns, sig)
        if okC and type(cs) == "table" and #cs > 0 then
          return fireSignalWithSpoof(sig)
        end
      end
    end
    local f1 = fireSignalWithSpoof(btn.Activated)
    local f2 = fireSignalWithSpoof(btn.MouseButton1Click)
    return f1 or f2
  end
  return false
end

local function tryEmulateMobileMouseTap(tapStartT)
  if not plrMouse or far.lastNativeB1T >= (tapStartT - 0.02) then return end
  if getConns then
    local okM, csM = pcall(getConns, plrMouse.Move)
    if okM and type(csM) == "table" and #csM > 0 then fireSignalWithSpoof(plrMouse.Move) end
    local okD, csD = pcall(getConns, plrMouse.Button1Down)
    if okD and type(csD) == "table" and #csD > 0 then fireSignalWithSpoof(plrMouse.Button1Down) end
    local okU, csU = pcall(getConns, plrMouse.Button1Up)
    if okU and type(csU) == "table" and #csU > 0 then
      task.delay(0.02, function()
        if Hub.Alive ~= false and S.farClickEnabled then fireSignalWithSpoof(plrMouse.Button1Up) end
      end)
    end
  end
end

local function triggerFarCharInteract(chr, hitPart, hitPos, tapStartT, pierced, isTouchTap)
  if not chr or chr.Parent == nil or not hitPart then return end
  local myHrp = F.getHRP(S.player)
  local tRoot = getCharRoot(chr)
  local myPos = myHrp and rawGet(myHrp, "Position") or nil
  local rPos = (tRoot and rawGet(tRoot, "Position")) or hitPos
  local realCharDist = (myPos and rPos) and (rPos - myPos).Magnitude or FAR_RAY
  local cam = Svc.Workspace.CurrentCamera or S.camera
  local camDist = (cam and rPos) and (rPos - cam.CFrame.Position).Magnitude or FAR_RAY

  local cds, seen = {}, {}
  local function push(cd)
    if cd and cd:IsA("ClickDetector") and not seen[cd] then seen[cd] = true; cds[#cds + 1] = cd end
  end
  push(resolvePartCD(hitPart, chr))
  for _, d in ipairs(chr:GetDescendants()) do
    if d:IsA("ClickDetector") then push(d) end
  end
  if #cds == 0 then
    local extCds = findExternalWeldedCDs(chr)
    for i = 1, #extCds do push(extCds[i]) end
  end

  if #cds > 0 then
    for i = 1, #cds do expandCD(cds[i]) end
    task.spawn(function()
      task.wait(0.05)
      if Hub.Alive == false or not S.farClickEnabled then return end
      activateSpoof(chr, hitPart, rPos, 12.0)
      for i = 1, #cds do
        local cd = cds[i]
        local origMax = st.cds[cd] or 32
        local needForce = pierced or isTouchTap or (realCharDist > origMax) or (camDist > 20)
        local beforeTick = tapStartT - 0.02
        if cd and cd.Parent ~= nil and (st.cdTick[cd] or 0) < beforeTick and needForce then
          pcall(fireSignalWithSpoof, cd.MouseHoverEnter, S.player)
          if fireCD then
            if not withSimCall(fireCD, cd, 0) then withSimCall(fireCD, cd) end
          end
          task.wait(0.03)
          if cd.Parent ~= nil and (st.cdTick[cd] or 0) < beforeTick then
            st.cdTick[cd] = os.clock()
            fireSignalWithSpoof(cd.MouseClick, S.player, cd, beforeTick)
          end
        end
      end
    end)
    return
  end

  if (camDist > 18 or (isTouchTap and realCharDist > 10)) and tryFireOverlayBillboardBtn(chr) then
    return
  end

  local pp = hitPart:FindFirstChildOfClass("ProximityPrompt")
  if not (pp and pp.Enabled) then
    pp = nil
    for _, d in ipairs(chr:GetDescendants()) do
      if d:IsA("ProximityPrompt") and d.Enabled then pp = d; break end
    end
  end
  if pp and (pierced or realCharDist > pp.MaxActivationDistance) then
    if (os.clock() - (st.ppTick[pp] or 0)) <= 0.25 then return end
    st.ppTick[pp] = os.clock()
    activateSpoof(chr, hitPart, rPos, 12.0)
    local od, ol = pp.MaxActivationDistance, pp.RequiresLineOfSight
    pcall(function() pp.MaxActivationDistance, pp.RequiresLineOfSight = FAR_DIST, false end)
    if firePP then withSimCall(firePP, pp) end
    pcall(fireSignalWithSpoof, pp.Triggered, S.player)
    task.delay(0.16, function()
      if pp and pp.Parent ~= nil then pcall(function() pp.MaxActivationDistance, pp.RequiresLineOfSight = od, ol end) end
    end)
    return
  end

  if isTouchTap and realCharDist > 9 then
    task.delay(0.04, function()
      if Hub.Alive ~= false and S.farClickEnabled then
        activateSpoof(chr, hitPart, rPos, 12.0)
        tryEmulateMobileMouseTap(tapStartT)
      end
    end)
  end
end

if plrMouse and plrMouse.Button1Down then
  pcall(function()
    track(plrMouse.Button1Down:Connect(function()
      if not far.simCall then far.lastNativeB1T = os.clock() end
    end))
  end)
end

local pendingTaps = wmap()

track(Svc.UIS.InputChanged:Connect(function(inp)
  local ut = inp.UserInputType
  if ut == Enum.UserInputType.MouseMovement then
    far.lastInputKind = "mouse"
  elseif ut == Enum.UserInputType.Touch and inp == far.latestTapInp then
    local rec = pendingTaps[inp]
    if rec then
      local p = Vector2.new(inp.Position.X, inp.Position.Y)
      if (p - rec.pos).Magnitude <= 38 then
        far.lastCoord, far.lastCoordVp, far.lastCoordT = p, false, os.clock()
      end
    end
  end
end))

track(Svc.UIS.InputBegan:Connect(function(inp, gpe)
  local ut = inp.UserInputType
  local isTouch = (ut == Enum.UserInputType.Touch)
  if not isTouch and ut ~= Enum.UserInputType.MouseButton1 then return end
  far.lastInputKind = isTouch and "touch" or "mouse"

  if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false or Svc.UIS:GetFocusedTextBox() then return end
  local sx, sy = inp.Position.X, inp.Position.Y
  if gpe == false then
    if isOnHubUiOnly(sx, sy, false) then return end
  else
    if isOn2dUi(sx, sy, false) then return end
  end

  local pVec, now = Vector2.new(sx, sy), os.clock()
  far.latestTapInp = inp
  far.lastCoord, far.lastCoordVp, far.lastCoordT = pVec, false, now
  far.cacheT = 0

  local chr, part, pos, pierced = findFarTargetAtCoord(sx, sy, false)
  if chr and part then
    far.cacheChr, far.cachePart, far.cachePos = chr, part, pos
    far.cacheX, far.cacheY, far.cacheVp, far.cacheT = sx, sy, false, now
    activateSpoof(chr, part, pos, 12.0)
  end
  pendingTaps[inp] = {
    pos = pVec, t = now, isTouch = isTouch, gpe = (gpe == true),
    chr = chr, part = part, hitPos = pos, pierced = pierced
  }
end))

track(Svc.UIS.InputEnded:Connect(function(inp)
  if far.latestTapInp == inp then far.latestTapInp = nil end
  local rec = pendingTaps[inp]
  if not rec then return end
  pendingTaps[inp] = nil
  if not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false then return end

  local now = os.clock()
  local isTouch = rec.isTouch == true
  local maxMove = isTouch and 38 or 16
  local maxDur = isTouch and 0.78 or 0.52
  local ep = Vector2.new(inp.Position.X, inp.Position.Y)
  if (ep - rec.pos).Magnitude > maxMove or (now - rec.t) > maxDur then return end
  if rec.gpe and isOn2dUi(ep.X, ep.Y, false) then return end
  if not rec.gpe and isOnHubUiOnly(ep.X, ep.Y, false) then return end

  far.lastCoord, far.lastCoordVp, far.lastCoordT = ep, false, now
  local hChr, hPart, hPos, pierced = rec.chr, rec.part, rec.hitPos, rec.pierced
  if not hChr or hChr.Parent == nil then
    hChr, hPart, hPos, pierced = findFarTargetAtCoord(ep.X, ep.Y, false)
  end
  if not hChr or not hPart or hChr.Parent == nil then return end

  far.lastTapFireT = now
  activateSpoof(hChr, hPart, hPos, 12.0)
  triggerFarCharInteract(hChr, hPart, hPos, rec.t, pierced, isTouch)
end))

pcall(function()
  if Svc.UIS.TouchTapInWorld then
    track(Svc.UIS.TouchTapInWorld:Connect(function(vpPos, processedByUI)
      if processedByUI or not S.farClickEnabled or S.clickTpEnabled or Hub.Alive == false or Svc.UIS:GetFocusedTextBox() then return end
      local now = os.clock()
      if (now - far.lastTapFireT) < 0.22 then return end
      far.lastInputKind = "touch"
      if isOnHubUiOnly(vpPos.X, vpPos.Y, true) then return end
      far.lastCoord, far.lastCoordVp, far.lastCoordT = vpPos, true, now
      local chr, part, pos, pierced = findFarTargetAtCoord(vpPos.X, vpPos.Y, true)
      if not chr or not part or chr.Parent == nil then return end
      far.lastTapFireT = now
      activateSpoof(chr, part, pos, 12.0)
      triggerFarCharInteract(chr, part, pos, now, pierced, true)
    end))
  end
end)

local lastRegT, lastHovT = 0, 0
track(Svc.RunService.Heartbeat:Connect(function()
  if not S.farClickEnabled or Hub.Alive == false then return end
  local now = os.clock()
  if (now - lastRegT) >= 1.0 then
    lastRegT = now
    syncCharListOnly()
  end
  if far.activeChr and (now > far.spoofExp or far.activeChr.Parent == nil) then
    clearFarSpoof()
  end
  if not S.clickTpEnabled and not isTouchContext() and Svc.UIS.MouseEnabled and plrMouse and (now - lastHovT) >= 0.06 then
    lastHovT = now
    local mx, my = rawGet(plrMouse, "X"), rawGet(plrMouse, "Y")
    if type(mx) == "number" and type(my) == "number" and not isOn2dUi(mx, my, false) then
      local hc, hp, hpos = findFarTargetAtCoord(mx, my, false)
      if hc and hp then
        far.cacheChr, far.cachePart, far.cachePos = hc, hp, hpos
        far.cacheX, far.cacheY, far.cacheVp, far.cacheT = mx, my, false, now
        activateSpoof(hc, hp, hpos, 0.7)
      end
    end
  end
end))

local IDX_KEYS = { Target = 1, Hit = 2, Position = 3, CFrame = 4, UnitRay = 5 }
local NC_KINDS = {
  Raycast = 1,
  DistanceFromCharacter = 2,
  FindPartOnRay = 3,
  FindPartOnRayWithIgnoreList = 3,
  FindPartOnRayWithWhitelist = 3,
  GetPivot = 4,
  ScreenPointToRay = 5,
  ViewportPointToRay = 6,
  GetMouseLocation = 7
}

pcall(function()
  if type(hookmetamethod) ~= "function" or type(checkcaller) ~= "function" then return end
  local wrapC = (type(newcclosure) == "function") and newcclosure or function(fn) return fn end

  local idxCtl = env.__idx_farclick_v84 or {
    installed = false, alive = false, active = false,
    handle = nil, state = nil, rawIdx = nil
  }
  env.__idx_farclick_v84 = idxCtl
  idxCtl.state = far

  local function spoofPartVal(oldIdx, k, part, chr, realVal)
    if S.clickTpEnabled or os.clock() > far.spoofExp or chr.Parent == nil or isIgnoredCaller() then return nil end
    local myHrp = F.getHRP(S.player)
    local tRoot = getCharRoot(chr)
    if not myHrp or not tRoot then return nil end
    local myPos = oldIdx(myHrp, "Position")
    local rootPos = oldIdx(tRoot, "Position")
    local baseSp = computeClosePos(myPos, rootPos)
    if not baseSp then return nil end
    if k == 3 then return baseSp + (realVal - rootPos) end
    return (realVal - realVal.Position) + (baseSp + (realVal.Position - rootPos))
  end

  local function spoofMouseVal(oldIdx, k, mObj, realVal)
    if S.clickTpEnabled or isIgnoredCaller() then return nil end
    local origTgt = (k == 1 and realVal) or oldIdx(mObj, "Target")
    local myHrp = F.getHRP(S.player)
    local myPos = myHrp and oldIdx(myHrp, "Position") or nil
    local cam = Svc.Workspace.CurrentCamera or S.camera
    local camPos = cam and cam.CFrame.Position or nil

    if origTgt then
      local _, oc = findCharFromInst(origTgt)
      if oc then
        local tRoot = getCharRoot(oc)
        local rPos = tRoot and oldIdx(tRoot, "Position") or nil
        local bp = upgradeHitPart(oc, origTgt)
        if myPos and rPos and (rPos - myPos).Magnitude <= 9 then
          if k == 1 and bp ~= origTgt then return bp end
          return nil
        end
        activateSpoof(oc, bp, rPos, 6.0)
        if k == 1 then return bp end
        if k == 5 then
          local bPos = (bp and oldIdx(bp, "Position")) or rPos
          if camPos and bPos and (bPos - camPos).Magnitude > 0.1 then return Ray.new(camPos, (bPos - camPos).Unit) end
          return nil
        end
        local sp = (myPos and rPos) and computeClosePos(myPos, rPos) or rPos
        return sp and CFrame.new(sp) or nil
      end
    end

    local fc, fp, fpos = getCursorFarTargetCached()
    if (not fc or not fp) and (os.clock() - far.lastCoordT) > 0.05 then
      local uRay = (k == 5 and realVal) or oldIdx(mObj, "UnitRay")
      if typeof(uRay) == "Ray" and uRay.Direction.Magnitude > 0.01 then
        fc, fp, fpos = findTargetAlongRay(uRay.Origin, uRay.Direction.Unit, true)
      end
    end
    if not fc or not fp then return nil end
    if origTgt and isInteractiveWorldObj(origTgt) then
      local oPos = BASE_PART[origTgt.ClassName] and oldIdx(origTgt, "Position") or nil
      if camPos and oPos and fpos and (oPos - camPos).Magnitude < ((fpos - camPos).Magnitude - 2.0) then
        return nil
      end
    end
    local tRoot = getCharRoot(fc)
    local rPos = (tRoot and oldIdx(tRoot, "Position")) or fpos
    activateSpoof(fc, fp, rPos, 6.0)
    if k == 1 then return fp end
    if k == 5 then
      local bPos = (fp and oldIdx(fp, "Position")) or rPos
      if camPos and bPos and (bPos - camPos).Magnitude > 0.1 then return Ray.new(camPos, (bPos - camPos).Unit) end
      return nil
    end
    local sp = (myPos and rPos) and computeClosePos(myPos, rPos) or rPos
    return sp and CFrame.new(sp) or nil
  end

  idxCtl.handle = function(oldIdx, self, key, k)
    if k == 3 or k == 4 then
      local chr = far.spoofParts[self]
      if not chr then return oldIdx(self, key) end
      local realVal = oldIdx(self, key)
      local prevI, prevN = far.inIdx, far.inNc
      far.inIdx, far.inNc = true, true
      local ok, rep = pcall(spoofPartVal, oldIdx, k, self, chr, realVal)
      far.inIdx, far.inNc = prevI, prevN
      if ok and rep ~= nil then return rep end
      return realVal
    end
    if not plrMouse or self ~= plrMouse then return oldIdx(self, key) end
    local realVal = oldIdx(self, key)
    local prevI, prevN = far.inIdx, far.inNc
    far.inIdx, far.inNc = true, true
    local ok, rep = pcall(spoofMouseVal, oldIdx, k, self, realVal)
    far.inIdx, far.inNc = prevI, prevN
    if ok and rep ~= nil then return rep end
    return realVal
  end

  if not idxCtl.installed then
    local oldIdx
    oldIdx = hookmetamethod(game, "__index", wrapC(function(self, key)
      local f = idxCtl.state
      if not idxCtl.alive or not idxCtl.active or not f or f.inIdx or (checkcaller() and not f.simCall) then
        return oldIdx(self, key)
      end
      local k = IDX_KEYS[key]
      local hFn = idxCtl.handle
      if not k or not hFn then return oldIdx(self, key) end
      return hFn(oldIdx, self, key, k)
    end))
    idxCtl.rawIdx = oldIdx
    idxCtl.installed = true
  end
  far.rawIdx = idxCtl.rawIdx
  idxCtl.alive, idxCtl.active = true, (S.farClickEnabled == true)

  if type(getnamecallmethod) ~= "function" then return end
  local ncCtl = env.__nc_farclick_v84 or {
    installed = false, alive = false, active = false,
    post = nil, state = nil
  }
  env.__nc_farclick_v84 = ncCtl
  ncCtl.state = far

  local function isClickOrCamRay(orig, dir)
    if dir.Magnitude < 0.8 then return false, nil end
    local u = dir.Unit
    local cam = Svc.Workspace.CurrentCamera or S.camera
    if cam then
      local cf = cam.CFrame
      local cp = cf.Position
      local dx, dy, dz = orig.X - cp.X, orig.Y - cp.Y, orig.Z - cp.Z
      if (dx * dx + dy * dy + dz * dz) <= 625 and u:Dot(cf.LookVector) >= 0.08 then
        return true, u
      end
    end
    if far.activeChr and os.clock() <= far.spoofExp then
      local myHrp = F.getHRP(S.player)
      local myPos = myHrp and rawGet(myHrp, "Position") or nil
      if myPos and (orig - myPos).Magnitude <= 12 then return true, u end
    end
    return false, nil
  end

  ncCtl.post = function(kind, self, r1, r2, r3, r4, argc, a1, a2, a3)
    if S.clickTpEnabled or isIgnoredCaller() then return nil end

    if kind == 1 and (self == rawWs or self == Svc.Workspace) and typeof(a1) == "Vector3" and typeof(a2) == "Vector3" then
      local myHrp = F.getHRP(S.player)
      local myPos = myHrp and rawGet(myHrp, "Position") or nil
      local holdDur = ((os.clock() - far.lastCoordT) <= 0.85 or Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) and 12.0 or 4.5

      if r1 and r1.Instance then
        local _, oc = findCharFromInst(r1.Instance)
        if oc then
          local tRoot = getCharRoot(oc)
          local rPos = tRoot and rawGet(tRoot, "Position") or r1.Position
          local bp = upgradeHitPart(oc, r1.Instance)
          local charDist = (myPos and rPos) and (rPos - myPos).Magnitude or 0
          if charDist <= 9 and r1.Distance <= 20 and bp == r1.Instance then return nil end
          activateSpoof(oc, bp, rPos, holdDur)
          return makeShortRayResult(bp, a2.Unit) or r1
        end
      end

      local okR, uDir = isClickOrCamRay(a1, a2)
      if not okR or not uDir then return nil end

      if argc >= 3 and typeof(a3) == "RaycastParams" then
        local ext = rawCast(a1, uDir * FAR_RAY, a3)
        if ext and ext.Instance then
          local _, ec = findCharFromInst(ext.Instance)
          if not ec and (a3.FilterType == Enum.RaycastFilterType.Include or resolvePartCD(ext.Instance)) then
            ec = findNearestOtherCharAt(ext.Position, 8.5)
          end
          if ec and isCharVisibleFrom(a1, ec, ext.Position) then
            local usePart = (a3.FilterType == Enum.RaycastFilterType.Include) and ext.Instance or upgradeHitPart(ec, ext.Instance)
            activateSpoof(ec, usePart, ext.Position, holdDur)
            return makeShortRayResult(usePart, uDir) or ext
          end
        end
      end

      local fc, fp, fpos = findTargetAlongRay(a1, uDir, true)
      if not fc or not fp then fc, fp, fpos = getCursorFarTargetCached() end
      if fc and fp then
        local targetWorldPos = fpos or rawGet(fp, "Position")
        if targetWorldPos then
          local tDist = (targetWorldPos - a1).Magnitude
          if r1 and r1.Instance and isInteractiveWorldObj(r1.Instance) and r1.Distance < (tDist - 2.0) then
            return nil
          end
          local chosenPart = fp
          if argc >= 3 and typeof(a3) == "RaycastParams" and a3.FilterType == Enum.RaycastFilterType.Include then
            local incHit = rawCast(targetWorldPos - (uDir * 6), uDir * 12, a3)
            if incHit and incHit.Instance then chosenPart = incHit.Instance end
          end
          activateSpoof(fc, chosenPart, targetWorldPos, holdDur)
          return makeShortRayResult(chosenPart, uDir)
        end
      end

    elseif kind == 2 and (self == rawLP or self == S.player) and typeof(a1) == "Vector3" then
      if type(r1) == "number" and r1 > 9 and far.activeChr and os.clock() <= far.spoofExp then
        local tRoot = getCharRoot(far.activeChr)
        local rPos = (tRoot and rawGet(tRoot, "Position")) or far.activeRealPos
        local myHrp = F.getHRP(S.player)
        local myPos = myHrp and rawGet(myHrp, "Position") or nil
        local sp = (myPos and rPos) and computeClosePos(myPos, rPos) or nil
        if (rPos and (a1 - rPos).Magnitude <= 22) or (sp and (a1 - sp).Magnitude <= 12) then
          return FAR_CLOSE
        end
      end

    elseif kind == 3 and (self == rawWs or self == Svc.Workspace) and typeof(a1) == "Ray" then
      local myHrp = F.getHRP(S.player)
      local myPos = myHrp and rawGet(myHrp, "Position") or nil
      local holdDur = ((os.clock() - far.lastCoordT) <= 0.85 or Svc.UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) and 12.0 or 4.5

      if r1 then
        local _, oc = findCharFromInst(r1)
        if oc then
          local tRoot = getCharRoot(oc)
          local rPos = (tRoot and rawGet(tRoot, "Position")) or r2
          local bp = upgradeHitPart(oc, r1)
          if myPos and rPos and (rPos - myPos).Magnitude <= 9 and bp == r1 then return nil end
          activateSpoof(oc, bp, rPos, holdDur)
          local closeSp = (myPos and rPos and computeClosePos(myPos, rPos)) or r2
          return bp, closeSp, (r3 or -a1.Direction.Unit), (r4 or bp.Material)
        end
      end

      local okR, uDir = isClickOrCamRay(a1.Origin, a1.Direction)
      if not okR or not uDir then return nil end
      local fc, fp, fpos = findTargetAlongRay(a1.Origin, uDir, true)
      if not fc or not fp then fc, fp, fpos = getCursorFarTargetCached() end
      if fc and fp then
        local targetWorldPos = fpos or rawGet(fp, "Position")
        if targetWorldPos then
          local tDist = (targetWorldPos - a1.Origin).Magnitude
          if r1 and r2 and isInteractiveWorldObj(r1) and (r2 - a1.Origin).Magnitude < (tDist - 2.0) then
            return nil
          end
          activateSpoof(fc, fp, targetWorldPos, holdDur)
          local tRoot = getCharRoot(fc)
          local rPos = (tRoot and rawGet(tRoot, "Position")) or targetWorldPos
          local closeSp = (myPos and rPos and computeClosePos(myPos, rPos)) or targetWorldPos
          return fp, closeSp, -uDir, fp.Material
        end
      end

    elseif kind == 4 and typeof(r1) == "CFrame" then
      if not far.activeChr or os.clock() > far.spoofExp or far.activeChr.Parent == nil then return nil end
      local myHrp = F.getHRP(S.player)
      local tRoot = getCharRoot(far.activeChr)
      local myPos = myHrp and rawGet(myHrp, "Position") or nil
      local rPos = tRoot and rawGet(tRoot, "Position") or nil
      if not myPos or not rPos then return nil end
      local sp = computeClosePos(myPos, rPos)
      if not sp then return nil end
      return (r1 - r1.Position) + (sp + (r1.Position - rPos))

    elseif kind == 7 and (self == rawUIS or self == Svc.UIS) and typeof(r1) == "Vector2" then
      if isTouchContext() and far.lastCoord and (os.clock() - far.lastCoordT) <= 0.5 then
        if far.lastCoordVp then return far.lastCoord end
        local ins = Vector2.zero
        pcall(function() ins = Svc.GuiService:GetGuiInset() end)
        return Vector2.new(far.lastCoord.X + ins.X, far.lastCoord.Y + ins.Y)
      end
    end
    return nil
  end

  if not ncCtl.installed then
    local oldNc
    oldNc = hookmetamethod(game, "__namecall", wrapC(function(self, ...)
      local f = ncCtl.state
      if not ncCtl.alive or not ncCtl.active or not f or f.inNc or (checkcaller() and not f.simCall) then
        return oldNc(self, ...)
      end
      local k = NC_KINDS[getnamecallmethod()]
      if not k then return oldNc(self, ...) end
      if k == 5 or k == 6 then
        local origRay = oldNc(self, ...)
        local rx, ry = select(1, ...)
        if type(rx) == "number" and type(ry) == "number" then
          local cam = Svc.Workspace.CurrentCamera or S.camera
          if self == cam and not isIgnoredCaller() then
            local vp = cam.ViewportSize
            local isCenterCrosshair = vp and vp.X > 0 and vp.Y > 0
              and math.abs(rx - (vp.X * 0.5)) <= 1.5
              and math.abs(ry - (vp.Y * 0.5)) <= 1.5
            if not isCenterCrosshair or Svc.UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
              f.liveRayCoord = Vector2.new(rx, ry)
              f.liveRayVp = (k == 6)
              f.liveRayT = os.clock()
            end
          end
        end
        return origRay
      end
      local postFn = ncCtl.post
      if not postFn then return oldNc(self, ...) end
      if k == 1 then
        local origRes = oldNc(self, ...)
        local prevI = f.inIdx
        f.inNc, f.inIdx = true, true
        local ok, rep = pcall(postFn, 1, self, origRes, nil, nil, nil, select("#", ...), ...)
        f.inNc, f.inIdx = false, prevI
        if ok and rep ~= nil then return rep end
        return origRes
      elseif k == 2 then
        local origDist = oldNc(self, ...)
        local prevI = f.inIdx
        f.inNc, f.inIdx = true, true
        local ok, rep = pcall(postFn, 2, self, origDist, nil, nil, nil, select("#", ...), ...)
        f.inNc, f.inIdx = false, prevI
        if ok and type(rep) == "number" then return rep end
        return origDist
      elseif k == 3 then
        local p1, p2, p3, p4 = oldNc(self, ...)
        local prevI = f.inIdx
        f.inNc, f.inIdx = true, true
        local ok, h1, h2, h3, h4 = pcall(postFn, 3, self, p1, p2, p3, p4, select("#", ...), ...)
        f.inNc, f.inIdx = false, prevI
        if ok and h1 ~= nil then return h1, h2, h3, h4 end
        return p1, p2, p3, p4
      elseif k == 4 then
        local origCF = oldNc(self, ...)
        local actC = f.activeChr
        if actC and (self == actC or f.spoofParts[self] ~= nil) then
          local prevI = f.inIdx
          f.inNc, f.inIdx = true, true
          local ok, rep = pcall(postFn, 4, self, origCF)
          f.inNc, f.inIdx = false, prevI
          if ok and typeof(rep) == "CFrame" then return rep end
        end
        return origCF
      else
        local origLoc = oldNc(self, ...)
        local prevI = f.inIdx
        f.inNc, f.inIdx = true, true
        local ok, rep = pcall(postFn, 7, self, origLoc)
        f.inNc, f.inIdx = false, prevI
        if ok and typeof(rep) == "Vector2" then return rep end
        return origLoc
      end
    end))
    ncCtl.installed = true
  end
  ncCtl.alive, ncCtl.active = true, (S.farClickEnabled == true)
end)

local function startDeferredFarBoot(myToken)
  task.spawn(function()
    syncCharListOnly()
    local plrs = Svc.Players:GetPlayers()
    for i = 1, #plrs do
      if Hub.Alive == false or not S.farClickEnabled or far.bootToken ~= myToken then return end
      local p = plrs[i]
      if isOtherPlr(p) then
        bindPlrTracker(p)
        if p.Character then attachFarChar(p.Character, true) end
      end
      if i % 6 == 0 then task.wait() end
    end
    if Hub.Alive == false or not S.farClickEnabled or far.bootToken ~= myToken then return end

    local pg = S.player and S.player:FindFirstChildOfClass("PlayerGui")
    if pg then
      if st.pguiConn then pcall(function() st.pguiConn:Disconnect() end) end
      st.pguiConn = pg.DescendantAdded:Connect(function(d)
        if not S.farClickEnabled or Hub.Alive == false then return end
        if d.ClassName == "BillboardGui" then
          task.defer(watchBB, d)
        elseif d:IsA("GuiButton") then
          local bb = d:FindFirstAncestorWhichIsA("BillboardGui")
          if bb then task.defer(watchBB, bb) end
        end
      end)
      local pgList = pg:GetDescendants()
      for i = 1, #pgList do
        if Hub.Alive == false or not S.farClickEnabled or far.bootToken ~= myToken then return end
        local d = pgList[i]
        if d and d.ClassName == "BillboardGui" then watchBB(d) end
        if i % 600 == 0 then task.wait() end
      end
    end

    if st.wsBbConn then pcall(function() st.wsBbConn:Disconnect() end) end
    st.wsBbConn = Svc.Workspace.DescendantAdded:Connect(function(d)
      if not S.farClickEnabled or Hub.Alive == false then return end
      if d.ClassName == "BillboardGui" then
        task.defer(watchBB, d)
      elseif d.ClassName == "ClickDetector" then
        local mdl = d:FindFirstAncestorOfClass("Model")
        local p = mdl and Svc.Players:GetPlayerFromCharacter(mdl)
        if p and isOtherPlr(p) then task.defer(expandCD, d) end
      end
    end)
  end)
end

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
  far.bootToken = far.bootToken + 1
  if env.__nc_farclick_v84 and env.__nc_farclick_v84.state == far then env.__nc_farclick_v84.active = want end
  if env.__idx_farclick_v84 and env.__idx_farclick_v84.state == far then env.__idx_farclick_v84.active = want end
  syncFarBtn()
  if want then
    startDeferredFarBoot(far.bootToken)
    syncPotatoQuery()
    if not silent and F.Notify then F.Notify("Far Click ON", "Bisa klik / tap pemain jarak jauh di PC & Android!", 2.2) end
  else
    table.clear(pendingTaps)
    far.latestTapInp = nil
    clearFarSpoof()
    far.cacheChr, far.cachePart, far.cachePos, far.cacheT = nil, nil, nil, 0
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
    far.bootToken = far.bootToken + 1
    startDeferredFarBoot(far.bootToken)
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
    far.bootToken = far.bootToken + 1
    if env.__nc_farclick_v84 and env.__nc_farclick_v84.state == far then
      env.__nc_farclick_v84.alive, env.__nc_farclick_v84.active = false, false
      env.__nc_farclick_v84.post, env.__nc_farclick_v84.state = nil, nil
    end
    if env.__idx_farclick_v84 and env.__idx_farclick_v84.state == far then
      env.__idx_farclick_v84.alive, env.__idx_farclick_v84.active = false, false
      env.__idx_farclick_v84.handle, env.__idx_farclick_v84.state = nil, nil
    end
    S.farClickEnabled = false
    table.clear(pendingTaps)
    far.latestTapInp = nil
    clearFarSpoof()
    far.cacheChr, far.cachePart, far.cachePos, far.cacheT = nil, nil, nil, 0
    clearFarConns(); restoreFarProps()
    for uid, list in pairs(st.charConns) do
      for i = 1, #list do pcall(function() list[i]:Disconnect() end) end
      st.charConns[uid] = nil
    end
    if S.fpsBoosted then restoreFpsBoost() else syncAtmospheres() end
  end
})

return true
