local env = (getgenv and getgenv()) or _G
if type(env) ~= "table" then return end

local nowClock = os.clock()
if env.__ldr_busy and type(env.__ldr_tick) == "number" and (nowClock - env.__ldr_tick) < 20 then
    return
end
env.__ldr_busy = true
env.__ldr_tick = nowClock

local GITHUB_CONFIG = {
    Owner = "adilrock",
    Repo = "DiL-HUB",
    Branch = "main",
    Folder = ""
}

local MODULES = {
    { slot = "M01", file = "Module 1.lua", name = "Core Bridge & Spoofer", critical = true },
    { slot = "M02", file = "Module 2.lua", name = "UI Shell & Tabs", critical = true },
    { slot = "M03", file = "Module 3.lua", name = "UI Widgets & TextBox", critical = true },
    { slot = "M04", file = "Module 4.lua", name = "Player Physics" },
    { slot = "M05", file = "Module 5.lua", name = "Player Tab UI" },
    { slot = "M06", file = "Module 6.lua", name = "Freecam Engine" },
    { slot = "M07", file = "Module 7.lua", name = "ESP & Spectate Engine" },
    { slot = "M08", file = "Module 8.lua", name = "Teleport & Bookmarks" },
    { slot = "M09", file = "Module 9.lua", alt = "Module 9.lua", name = "Player List & Friends" },
    { slot = "M10", file = "Module 10.lua", name = "Chat Spy Backend" },
    { slot = "M11", file = "Module 11.lua", name = "Chat Filter Window" },
    { slot = "M12", file = "Module 12.lua", name = "Outfit Backend" },
    { slot = "M13", file = "Module 13.lua", name = "Outfit Window" },
    { slot = "M14", file = "Module 14.lua", name = "Summit Scanner" },
    { slot = "M15", file = "Module 15.lua", name = "Summit Tab UI" },
    { slot = "M16", file = "Module 16.lua", name = "Potato FPS Engine" },
    { slot = "M17", file = "Module 17.lua", name = "Anti-AFK & Admin Guard" },
    { slot = "M18", file = "Module 18.lua", name = "Misc Tab UI" }
}

local WORKER_COUNT = 6
local CACHE_ROOT = "DiLHub_CP"
local CACHE_DIR = CACHE_ROOT .. "/ModCache_GH"
local SHA_CACHE_FILE = CACHE_DIR .. "/_commit_sha.txt"

local HttpService = game:GetService("HttpService")
local compileFn = loadstring or load

local httpReq = (syn and type(syn.request) == "function" and syn.request)
    or (http and type(http.request) == "function" and http.request)
    or (type(http_request) == "function" and http_request)
    or (type(request) == "function" and request)
    or nil

pcall(function()
    if type(makefolder) == "function" and type(isfolder) == "function" then
        if not isfolder(CACHE_ROOT) then makefolder(CACHE_ROOT) end
        if not isfolder(CACHE_DIR) then makefolder(CACHE_DIR) end
    end
end)

env.__dil_clear_cache = function()
    pcall(function()
        if type(listfiles) == "function" and type(delfile) == "function" and type(isfolder) == "function" and isfolder(CACHE_DIR) then
            for _, f in ipairs(listfiles(CACHE_DIR)) do
                pcall(delfile, f)
            end
        end
    end)
end

local function urlEncodeSegment(seg)
    local s = tostring(seg or ""):gsub("\\", "/"):gsub("^/+", ""):gsub("/+$", "")
    s = s:gsub("%%", "%%25"):gsub(" ", "%%20"):gsub("#", "%%23")
    return s
end

local function buildRepoRelativePath(fileName)
    local folderClean = tostring(GITHUB_CONFIG.Folder or ""):gsub("^%s*(.-)%s*$", "%1")
    local encodedFile = urlEncodeSegment(fileName)
    if folderClean ~= "" then
        return urlEncodeSegment(folderClean) .. "/" .. encodedFile
    end
    return encodedFile
end

local function readLocalFile(path)
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
    local ok, content = pcall(function()
        if isfile(path) then return readfile(path) end
        return nil
    end)
    return (ok and type(content) == "string" and #content > 0) and content or nil
end

local function writeLocalFile(path, content, prevContent)
    if type(writefile) ~= "function" or prevContent == content then return end
    pcall(writefile, path, content)
end

local function normalizeLuaSource(src)
    if type(src) ~= "string" then return nil end
    local s = src
    if s:sub(1, 3) == "\239\187\191" then
        s = s:sub(4)
    end
    s = s:gsub("\r\n", "\n"):gsub("\r", "\n")
    s = s:gsub("\194\160", " ")
    s = s:gsub("\226\128\139", ""):gsub("\226\128\140", ""):gsub("\226\128\141", "")
    local head = s:sub(1, 160):lower()
    if #s < 16 or head:find("<!doctype", 1, true) or head:find("<html", 1, true) or head:find("404: not found", 1, true) then
        return nil
    end
    return s
end

local function httpFetch(url)
    if httpReq then
        local ok, res = pcall(httpReq, {
            Url = url,
            Method = "GET",
            Headers = {
                ["Cache-Control"] = "no-cache, max-age=0",
                ["Pragma"] = "no-cache"
            }
        })
        if ok and type(res) == "table" and tonumber(res.StatusCode) == 200 and type(res.Body) == "string" and #res.Body > 0 then
            return res.Body
        end
    end
    local okG, body = pcall(function() return game:HttpGet(url) end)
    if okG and type(body) == "string" and #body > 0 then
        return body
    end
    return nil
end

local sessionBust = tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))

local function resolveLatestCommitSha()
    local owner = tostring(GITHUB_CONFIG.Owner or ""):gsub("^%s*(.-)%s*$", "%1")
    local repo = tostring(GITHUB_CONFIG.Repo or ""):gsub("^%s*(.-)%s*$", "%1")
    local branch = tostring(GITHUB_CONFIG.Branch or "main"):gsub("^%s*(.-)%s*$", "%1")
    if owner == "" or repo == "" or owner == "USERNAME_GITHUB_KAMU" then
        return nil
    end

    local refUrl = string.format(
        "https://api.github.com/repos/%s/%s/git/ref/heads/%s?cb=%s",
        owner,
        repo,
        urlEncodeSegment(branch),
        sessionBust
    )
    local rawJson = httpFetch(refUrl)
    if not rawJson then return nil end

    local ok, decoded = pcall(function() return HttpService:JSONDecode(rawJson) end)
    if not ok or type(decoded) ~= "table" then return nil end

    if type(decoded.object) == "table" and type(decoded.object.sha) == "string" and #decoded.object.sha >= 7 then
        return decoded.object.sha
    end
    return nil
end

local latestSha = resolveLatestCommitSha()
local cachedSha = readLocalFile(SHA_CACHE_FILE)
if cachedSha then
    cachedSha = cachedSha:gsub("%s+", "")
end
local canUseInstantCache = (latestSha ~= nil and cachedSha == latestSha)
local targetRef = latestSha or tostring(GITHUB_CONFIG.Branch or "main")

local function fetchAndCompileModule(item)
    local owner = tostring(GITHUB_CONFIG.Owner or ""):gsub("^%s*(.-)%s*$", "%1")
    local repo = tostring(GITHUB_CONFIG.Repo or ""):gsub("^%s*(.-)%s*$", "%1")
    if owner == "" or repo == "" or owner == "USERNAME_GITHUB_KAMU" then
        return nil, "GITHUB_CONFIG.Owner belum diisi dengan username GitHub kamu!", false
    end

    local safeFileKey = item.slot .. "_" .. tostring(item.file):gsub("[^%w_%-%.]", "_")
    local cachePath = CACHE_DIR .. "/" .. safeFileKey
    local cachedCopy = readLocalFile(cachePath)
    local chunkLabel = "=DiL_" .. item.slot .. "_" .. tostring(item.file)

    local function tryCompileCandidate(rawCandidate, updateDisk)
        local clean = normalizeLuaSource(rawCandidate)
        if not clean then return nil, nil end
        local fn, compErr = compileFn(clean, chunkLabel)
        if type(fn) == "function" then
            if updateDisk then
                writeLocalFile(cachePath, clean, cachedCopy)
            end
            return fn, nil
        end
        return nil, tostring(compErr)
    end

    if canUseInstantCache and cachedCopy then
        local fastFn = tryCompileCandidate(cachedCopy, false)
        if fastFn then
            return fastFn, nil, true
        end
    end

    local candidates = { item.file }
    if item.alt then
        table.insert(candidates, item.alt)
    end

    local lastSyntaxErr = nil
    for _, fName in ipairs(candidates) do
        local relPath = buildRepoRelativePath(fName)
        local rawUrl = string.format(
            "https://raw.githubusercontent.com/%s/%s/%s/%s?cb=%s",
            owner,
            repo,
            targetRef,
            relPath,
            sessionBust
        )
        local rawBody = httpFetch(rawUrl)
        if not rawBody then
            task.wait(0.15)
            rawBody = httpFetch(rawUrl .. "_r")
        end
        local fn, syntaxErr = tryCompileCandidate(rawBody, true)
        if fn then
            return fn, nil, true
        end
        if syntaxErr then
            lastSyntaxErr = syntaxErr
            break
        end
    end

    if lastSyntaxErr then
        return nil, string.format("[%s - %s] Syntax Error: %s", item.slot, item.file, lastSyntaxErr), false
    end

    if cachedCopy then
        local fallbackFn = tryCompileCandidate(cachedCopy, false)
        if fallbackFn then
            return fallbackFn, nil, false
        end
    end

    return nil, string.format("[%s - %s] File '%s' tidak ditemukan di repo %s/%s", item.slot, item.name, item.file, owner, repo), false
end

local totalModules = #MODULES
local results = {}
local nextQueueIdx = 1

for w = 1, math.min(WORKER_COUNT, totalModules) do
    task.spawn(function()
        while true do
            local myIdx = nextQueueIdx
            if myIdx > totalModules then break end
            nextQueueIdx = myIdx + 1

            local item = MODULES[myIdx]
            local fn, err, freshOk = fetchAndCompileModule(item)
            results[myIdx] = {
                ready = true,
                fn = fn,
                err = err,
                freshOk = freshOk
            }
        end
    end)
end

local function notifyIssue(msg)
    warn("[DiL GitHub Loader v4.4] " .. tostring(msg))
    local hub = env.__ui_bridge
    if hub and hub.Funcs and type(hub.Funcs.Notify) == "function" then
        pcall(hub.Funcs.Notify, "Loader Warning", tostring(msg):sub(1, 78), 4)
    end
end

local allFreshSucceeded = true

local okRun, fatalErr = pcall(function()
    for idx = 1, totalModules do
        local item = MODULES[idx]
        local waitStart = os.clock()
        while not results[idx] do
            if (os.clock() - waitStart) > 20 then
                results[idx] = {
                    ready = true,
                    fn = nil,
                    err = string.format("[%s - %s] Timeout > 20s", item.slot, item.file),
                    freshOk = false
                }
                break
            end
            task.wait(0.01)
        end

        local slotRes = results[idx]
        if not slotRes.freshOk then
            allFreshSucceeded = false
        end

        if not slotRes.fn then
            if item.critical then
                error(slotRes.err or ("Gagal memuat modul kritis " .. item.slot), 0)
            else
                notifyIssue(slotRes.err)
            end
        else
            local okExec, execErr = xpcall(slotRes.fn, function(e)
                return tostring(e)
            end)
            if not okExec then
                local msg = string.format("[%s - %s] Runtime Error: %s", item.slot, item.file, tostring(execErr))
                if item.critical then
                    error(msg, 0)
                else
                    notifyIssue(msg)
                end
            end
        end
    end
end)

if okRun and allFreshSucceeded and latestSha and cachedSha ~= latestSha then
    writeLocalFile(SHA_CACHE_FILE, latestSha, cachedSha)
end

env.__ldr_busy = false
env.__ui_bridge = nil
env.DiLHub = nil

if not okRun then
    warn("[DiL GitHub Loader v4.4 Fatal] " .. tostring(fatalErr))
end
