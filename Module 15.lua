local env = (getgenv and getgenv()) or nil
local Hub = env and env.__ui_bridge
if not Hub then return end

local Svc, S, THEME, UI, F = Hub.Services, Hub.State, Hub.THEME, Hub.UI, Hub.Funcs
local track = F.TrackConn or function(c) return c end
local summitPage = UI.summitPage or F.registerTab("SUMMIT", 315)

summitPage.CanvasSize = UDim2.new(0, 0, 0, 315)

S.cpPositions = S.cpPositions or {}
S.cpPaths = S.cpPaths or {}
S.cpScores = S.cpScores or {}
S.cpLabels = S.cpLabels or {}
S.cpTouchParts = S.cpTouchParts or setmetatable({}, { __mode = "v" })

local scanBtn = F.createButton(summitPage, "🔍 Auto-Scan Map Checkpoints", 8, THEME.PRIMARY)

local cpFrame = Instance.new("ScrollingFrame", summitPage)
cpFrame.Size = UDim2.new(0.9, 0, 0, 110)
cpFrame.Position = UDim2.new(0.05, 0, 0, 42)
cpFrame.BackgroundColor3 = THEME.LIGHT
cpFrame.BorderSizePixel = 0
cpFrame.ScrollBarThickness = 3
Instance.new("UICorner", cpFrame).CornerRadius = UDim.new(0, 8)
local cpFrameStroke = Instance.new("UIStroke", cpFrame)
cpFrameStroke.Color = THEME.DARK_LIGHT
cpFrameStroke.Thickness = 1

local cpGrid = Instance.new("UIGridLayout", cpFrame)
cpGrid.CellSize = UDim2.new(0.22, 0, 0, 26)
cpGrid.CellPadding = UDim2.new(0.02, 0, 0, 5)
cpGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
local cpPad = Instance.new("UIPadding", cpFrame)
cpPad.PaddingTop = UDim.new(0, 5)
cpPad.PaddingBottom = UDim.new(0, 5)

local function getMaxExistingCP()
    local maxCP = 10
    for k in pairs(S.cpPositions) do
        if type(k) == "number" and k < 900 and k > maxCP then
            maxCP = k
        end
    end
    return maxCP
end

local function renderCPGrid(maxCP)
    if not cpFrame or not cpFrame.Parent then return end
    for _, child in pairs(cpFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local total = (maxCP and maxCP > 0) and maxCP or getMaxExistingCP()
    for i = 1, total do
        local cpBtn = Instance.new("TextButton", cpFrame)
        local isSummitSlot = (S.cpLabels and S.cpLabels[i] == "SUMMIT") or (i == total and total >= 10)
        cpBtn.Text = isSummitSlot and "SUMMIT" or ("CP " .. i)
        cpBtn.BackgroundColor3 = S.cpPositions[i] and (isSummitSlot and THEME.DANGER or THEME.SECONDARY) or THEME.CARD_ROW
        cpBtn.TextColor3 = Color3.new(1, 1, 1)
        cpBtn.Font = Enum.Font.GothamBold
        cpBtn.TextSize = 9
        Instance.new("UICorner", cpBtn).CornerRadius = UDim.new(0, 6)
        cpBtn.MouseButton1Click:Connect(function()
            if F.tpToCheckpoint then
                task.spawn(F.tpToCheckpoint, i)
            end
        end)
    end
    cpFrame.CanvasSize = UDim2.new(0, 0, 0, (math.ceil(total / 4) * 31) + 10)
end
F.renderCPGrid = renderCPGrid

local isScanningManual = false
scanBtn.MouseButton1Click:Connect(function()
    if isScanningManual or not F.scanAndCacheMapCPs then return end
    isScanningManual = true
    if F.pruneClusteredCPs then
        pcall(F.pruneClusteredCPs)
    end
    task.spawn(function()
        local ok, maxCP, totalCached = pcall(F.scanAndCacheMapCPs)
        isScanningManual = false
        if Hub.Alive == false or not ok then return end
        renderCPGrid(maxCP > 0 and maxCP or 10)
        if totalCached > 0 then
            F.Notify("Smart Scan Selesai", "Tersimpan " .. totalCached .. " titik CP tanpa lag!", 3)
        else
            F.Notify("Scan Info", "Dekati area Pos/Basecamp agar CP ter-stream ke memori!", 3)
        end
    end)
end)

local recBox = F.createCleanTextBox(summitPage, UDim2.new(0.55, 0, 0, 24), UDim2.new(0.05, 0, 0, 158), "CP Number", 10, true)

local recBtn = Instance.new("TextButton", summitPage)
recBtn.Size = UDim2.new(0.33, 0, 0, 24)
recBtn.Position = UDim2.new(0.62, 0, 0, 158)
recBtn.Text = "Save Pos to CP"
recBtn.BackgroundColor3 = THEME.PRIMARY
recBtn.TextColor3 = Color3.new(1, 1, 1)
recBtn.Font = Enum.Font.GothamBold
recBtn.TextSize = 9
Instance.new("UICorner", recBtn).CornerRadius = UDim.new(0, 8)

recBtn.MouseButton1Click:Connect(function()
    local rawInput = recBox.Text:gsub("^%s*(.-)%s*$", "%1")
    local num = tonumber(rawInput)
    local myHrp = F.getHRP(S.player)
    if num and num >= 1 and myHrp then
        num = math.floor(num)
        S.cpPositions[num] = myHrp.CFrame
        S.cpScores[num] = 999
        S.cpPaths[num] = "Manual Record"
        S.cpTouchParts[num] = nil
        if not S.cpLabels[num] then
            S.cpLabels[num] = "CP " .. num
        end
        if F.resolveSafeCPTouchPart then
            pcall(F.resolveSafeCPTouchPart, num, myHrp.Position)
        end
        renderCPGrid(math.max(num, getMaxExistingCP()))
        recBox.Text = tostring(num + 1)
        F.Notify("CP Direkam!", "Koordinat CP " .. num .. " masuk memori (Hijau).", 2)
    else
        F.Notify("Record Gagal", "Masukkan angka CP yang valid!", 2)
    end
end)

local mapNameBox = F.createCleanTextBox(summitPage, UDim2.new(0.55, 0, 0, 24), UDim2.new(0.05, 0, 0, 186), "Wajib Isi Nama File!", 9, true)

local saveFileBtn = Instance.new("TextButton", summitPage)
saveFileBtn.Size = UDim2.new(0.33, 0, 0, 24)
saveFileBtn.Position = UDim2.new(0.62, 0, 0, 186)
saveFileBtn.Text = "Save File"
saveFileBtn.BackgroundColor3 = THEME.SECONDARY
saveFileBtn.TextColor3 = Color3.new(1, 1, 1)
saveFileBtn.Font = Enum.Font.GothamBold
saveFileBtn.TextSize = 9
Instance.new("UICorner", saveFileBtn).CornerRadius = UDim.new(0, 8)

local selectedFile = nil
local selectDropdownBtn = Instance.new("TextButton", summitPage)
selectDropdownBtn.Size = UDim2.new(0.55, 0, 0, 24)
selectDropdownBtn.Position = UDim2.new(0.05, 0, 0, 214)
selectDropdownBtn.Text = "▼ Pilih File Save-an"
selectDropdownBtn.BackgroundColor3 = THEME.CARD_ROW
selectDropdownBtn.TextColor3 = THEME.TEXT
selectDropdownBtn.Font = Enum.Font.GothamMedium
selectDropdownBtn.TextSize = 9
Instance.new("UICorner", selectDropdownBtn).CornerRadius = UDim.new(0, 8)

local loadFileBtn = Instance.new("TextButton", summitPage)
loadFileBtn.Size = UDim2.new(0.33, 0, 0, 24)
loadFileBtn.Position = UDim2.new(0.62, 0, 0, 214)
loadFileBtn.Text = "Load File"
loadFileBtn.BackgroundColor3 = THEME.PRIMARY
loadFileBtn.TextColor3 = Color3.new(1, 1, 1)
loadFileBtn.Font = Enum.Font.GothamBold
loadFileBtn.TextSize = 9
Instance.new("UICorner", loadFileBtn).CornerRadius = UDim.new(0, 8)

local fileListFrame = Instance.new("ScrollingFrame", summitPage)
fileListFrame.Size = UDim2.new(0.55, 0, 0, 85)
fileListFrame.Position = UDim2.new(0.05, 0, 0, 240)
fileListFrame.BackgroundColor3 = THEME.BG
fileListFrame.BorderSizePixel = 0
fileListFrame.Visible = false
fileListFrame.ZIndex = 12
Instance.new("UICorner", fileListFrame).CornerRadius = UDim.new(0, 8)
local flStroke = Instance.new("UIStroke", fileListFrame)
flStroke.Color = THEME.PRIMARY
flStroke.Thickness = 1.2
Instance.new("UIListLayout", fileListFrame).SortOrder = Enum.SortOrder.LayoutOrder

local function refreshFileList()
    for _, child in pairs(fileListFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    if not listfiles then return end
    local foundFiles, seen, count = {}, {}, 0
    pcall(function()
        if isfolder and isfolder(S.SAVE_FOLDER) then
            local ff = listfiles(S.SAVE_FOLDER)
            if type(ff) == "table" then
                for _, f in ipairs(ff) do
                    table.insert(foundFiles, f)
                end
            end
        end
    end)
    for _, filePath in ipairs(foundFiles) do
        local fileName = tostring(filePath):match("([^\\/]+)$")
        if fileName and fileName:find("_CPData%.json$") and not seen[fileName] then
            seen[fileName] = true
            count = count + 1
            local cleanDisplay = fileName:gsub("_CPData%.json$", "")
            local itemBtn = Instance.new("TextButton", fileListFrame)
            itemBtn.Size = UDim2.new(1, 0, 0, 22)
            itemBtn.Text = "📄 " .. cleanDisplay
            itemBtn.BackgroundColor3 = THEME.CARD
            itemBtn.TextColor3 = THEME.TEXT
            itemBtn.Font = Enum.Font.GothamBold
            itemBtn.TextSize = 9
            itemBtn.ZIndex = 13
            itemBtn.MouseButton1Click:Connect(function()
                selectedFile = fileName
                selectDropdownBtn.Text = "📄 " .. cleanDisplay
                fileListFrame.Visible = false
            end)
        end
    end
    fileListFrame.CanvasSize = UDim2.new(0, 0, 0, math.max(count, 1) * 22)
end

selectDropdownBtn.MouseButton1Click:Connect(function()
    fileListFrame.Visible = not fileListFrame.Visible
    if fileListFrame.Visible then
        refreshFileList()
    end
end)

saveFileBtn.MouseButton1Click:Connect(function()
    if not writefile then
        F.Notify("Save Error", "Eksekutor tidak mendukung writefile", 3)
        return
    end
    local cleanName = mapNameBox.Text:gsub("^%s*(.-)%s*$", "%1"):gsub("[^%w_%-]", "_")
    if cleanName == "" then
        F.Notify("Save Error", "Ketik nama file dulu!", 3)
        return
    end
    local dataToSave, c = {}, 0
    for cpNum, cf in pairs(S.cpPositions) do
        c = c + 1
        local row = {
            math.floor(cf.X * 100) / 100,
            math.floor(cf.Y * 100) / 100,
            math.floor(cf.Z * 100) / 100
        }
        if S.cpLabels and S.cpLabels[cpNum] == "SUMMIT" then
            row[4] = "SUMMIT"
        end
        dataToSave[tostring(cpNum)] = row
    end
    if c == 0 then
        F.Notify("Save Gagal", "Belum ada CP yang direkam!", 3)
        return
    end
    local fileName = cleanName .. "_CPData.json"
    local ok = pcall(function()
        if makefolder and isfolder and not isfolder(S.SAVE_FOLDER) then
            makefolder(S.SAVE_FOLDER)
        end
        writefile(S.SAVE_FOLDER .. "/" .. fileName, Svc.HttpService:JSONEncode(dataToSave))
    end)
    if ok then
        selectedFile = fileName
        selectDropdownBtn.Text = "📄 " .. cleanName
        mapNameBox.Text = ""
        F.Notify("Save Sukses!", c .. " CP tersimpan!", 3)
    else
        F.Notify("Save Error", "Gagal menulis file ke folder lokal!", 3)
    end
end)

loadFileBtn.MouseButton1Click:Connect(function()
    if not selectedFile or not readfile then
        F.Notify("Load Error", "Pilih file terlebih dahulu!", 3)
        return
    end
    local path = S.SAVE_FOLDER .. "/" .. selectedFile
    local ok, res = pcall(function()
        return Svc.HttpService:JSONDecode(readfile(path))
    end)
    if ok and type(res) == "table" then
        local tempPos, tempScores, tempLabels = {}, {}, {}
        local maxCP, c = 0, 0
        for k, arr in pairs(res) do
            local n = tonumber(k)
            if n and type(arr) == "table" and #arr >= 3 then
                local px, py, pz = tonumber(arr[1]), tonumber(arr[2]), tonumber(arr[3])
                if px and py and pz then
                    tempPos[n] = CFrame.new(px, py, pz)
                    tempScores[n] = 999
                    tempLabels[n] = (arr[4] == "SUMMIT") and "SUMMIT" or ("CP " .. n)
                    c = c + 1
                    if n > maxCP then maxCP = n end
                end
            end
        end
        S.cpPositions = tempPos
        S.cpScores = tempScores
        S.cpLabels = tempLabels
        S.cpPaths = {}
        table.clear(S.cpTouchParts)
        renderCPGrid(maxCP > 0 and maxCP or 10)
        F.Notify("Load Sukses!", "Berhasil memuat " .. c .. " titik CP!", 3)
    else
        F.Notify("Load Gagal", "File rusak atau tidak ditemukan!", 3)
    end
end)

local fromBox = F.createCleanTextBox(summitPage, UDim2.new(0.25, 0, 0, 24), UDim2.new(0.05, 0, 0, 244), "From (1)", 9, true)
local toBox = F.createCleanTextBox(summitPage, UDim2.new(0.25, 0, 0, 24), UDim2.new(0.33, 0, 0, 244), "To (Max)", 9, true)

local runRangeBtn = Instance.new("TextButton", summitPage)
runRangeBtn.Size = UDim2.new(0.35, 0, 0, 24)
runRangeBtn.Position = UDim2.new(0.60, 0, 0, 244)
runRangeBtn.Text = "Auto Run"
runRangeBtn.BackgroundColor3 = THEME.SECONDARY
runRangeBtn.TextColor3 = Color3.new(1, 1, 1)
runRangeBtn.Font = Enum.Font.GothamBold
runRangeBtn.TextSize = 9
Instance.new("UICorner", runRangeBtn).CornerRadius = UDim.new(0, 8)

local stopAutoBtn = Instance.new("TextButton", summitPage)
stopAutoBtn.Size = UDim2.new(0.9, 0, 0, 26)
stopAutoBtn.Position = UDim2.new(0.05, 0, 0, 274)
stopAutoBtn.Text = "⛔ STOP AUTO RUN"
stopAutoBtn.BackgroundColor3 = THEME.DANGER
stopAutoBtn.TextColor3 = Color3.new(1, 1, 1)
stopAutoBtn.Font = Enum.Font.GothamBold
stopAutoBtn.TextSize = 10
Instance.new("UICorner", stopAutoBtn).CornerRadius = UDim.new(0, 8)

runRangeBtn.MouseButton1Click:Connect(function()
    if S.isAutoSequencing or not F.tpToCheckpoint then return end
    if S.tpEnabled == false then
        F.Notify("Teleport OFF", "Aktifkan tombol Teleport: ON di Tab Teleport!", 2)
        return
    end
    local startCP = tonumber(fromBox.Text) or 1
    local endCP = tonumber(toBox.Text) or getMaxExistingCP()
    S.isAutoSequencing = true
    task.spawn(function()
        local stepDir = (startCP <= endCP) and 1 or -1
        for i = startCP, endCP, stepDir do
            if Hub.Alive == false or not S.isAutoSequencing then break end
            if not F.tpToCheckpoint(i) then break end
            task.wait(1.45 + (math.random() * 0.65))
        end
        S.isAutoSequencing = false
    end)
end)

stopAutoBtn.MouseButton1Click:Connect(function()
    S.isAutoSequencing = false
    if S.activeTween then
        pcall(function() S.activeTween:Cancel() end)
        S.activeTween = nil
    end
    F.Notify("Auto Run", "Auto Run dihentikan!", 2)
end)

renderCPGrid(getMaxExistingCP())

track({
    Disconnect = function()
        S.isAutoSequencing = false
        if fileListFrame then fileListFrame.Visible = false end
    end
})

return true
