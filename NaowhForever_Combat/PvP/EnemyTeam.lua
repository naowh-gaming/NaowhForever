-- EnemyTeam.lua: Enemy Team, the other side's players from the battleground scoreboard, a click on a name targets them and a bar marks those in range; movable in the HUD Editor.
local ns = _G.NaowhForever

local GetTime = GetTime

local P = ns.PvP
local S = P.Settings
local St = P.Style
local T = ns.THEME
local UI = ns.UI
local TargetRow = P.TargetRow

local PAGE, CARD = "PvP/Battlegrounds", "PvP/Battlegrounds:enemyTeam"
local MOVER_LABEL = "Enemy Team"
local HOME_X, HOME_Y = -320, 60
local ROW_W, ROW_H, ROW_GAP = 150, 18, 1
local NEAR_W, TEXT_LEFT = 4, 8
local MAX_ROWS = 15
local SCORE_REQUEST = 10
local READ_GAP = 2
local PVP_INSTANCE = "pvp"
local FACTIONS = { Horde = 0, Alliance = 1 }
local KEYS = { enabled = true, bgEnemies = true, bgEnemiesPos = true }
local PLATE_REMOVED = "NAME_PLATE_UNIT_REMOVED"
local PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", PLATE_REMOVED, "UNIT_NAME_UPDATE" }
local NAMEPLATE = "^nameplate"
local TEXT_WAITING = ns.L("Waiting for the scoreboard")
local TEXT_HIDDEN = ns.L("Names hidden by the game until the match ends")

local Readable = P.Readable

local holder, moving, inBattleground, hidden, ticker, catchUp
local lastRead, shown = 0, ""
local rows, found, names = {}, {}, {}
local plates, near = {}, {}
local events = CreateFrame("Frame")

local function On()
    return P.Enabled() and S.Get("bgEnemies") == true
end

local function ByName(a, b)
    return a.name < b.name
end

local function ReadScores()
    wipe(found)
    hidden = false
    local mine = FACTIONS[UnitFactionGroup("player")]
    for i = 1, GetNumBattlefieldScores() do
        local info = C_PvP.GetScoreInfo(i)
        if info then
            if not (Readable(info.name) and Readable(info.faction)) then
                hidden = true
                wipe(found)
                return
            end
            if info.faction ~= mine then found[#found + 1] = info end
        end
    end
    table.sort(found, ByName)
end

local function Signature()
    if hidden then return TEXT_HIDDEN end
    wipe(names)
    for i = 1, math.min(#found, MAX_ROWS) do names[i] = found[i].name end
    return table.concat(names, "\n")
end

local function PaintNear()
    wipe(near)
    for _, name in pairs(plates) do near[name] = true end
    for _, row in ipairs(rows) do row.near:SetShown(near[row.name] == true) end
end

local function PlayerName(unit)
    local player = UnitIsPlayer(unit)
    return Readable(player) and player and P.FullName(unit) or nil
end

local function OnPlate(event, unit)
    if not (Readable(unit) and unit:find(NAMEPLATE)) then return end
    local name = event ~= PLATE_REMOVED and PlayerName(unit) or nil
    if name == plates[unit] then return end
    plates[unit] = name
    PaintNear()
end

local function ReadPlates()
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.unitToken
        if Readable(unit) then plates[unit] = PlayerName(unit) end
    end
end

local function Render()
    for i, row in ipairs(rows) do
        local info = found[i]
        row.name = info and info.name
        if info then
            local class = Readable(info.classToken) and RAID_CLASS_COLORS[info.classToken]
            TargetRow.Paint(row, info.name, class or T.fg, info.name)
            TargetRow.Aim(row, info.name)
        else
            TargetRow.Paint(row, i == 1 and (hidden and TEXT_HIDDEN or TEXT_WAITING) or "", T.muted)
            TargetRow.Aim(row, nil)
        end
        row:SetShown(info ~= nil or i == 1)
    end
    PaintNear()
end

local function Refresh()
    local signature = Signature()
    if signature == shown then return end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    shown = signature
    Render()
end

local OnScores

local function OnCatchUp()
    catchUp = nil
    OnScores()
end

function OnScores()
    local now = GetTime()
    local wait = lastRead + READ_GAP - now
    if wait > 0 then
        catchUp = catchUp or C_Timer.NewTimer(wait, OnCatchUp)
        return
    end
    lastRead = now
    ReadScores()
    Refresh()
end

local function SavePosition(pos)
    S.Set("bgEnemiesPos", pos)
end

local function Build()
    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(ROW_W, MAX_ROWS * (ROW_H + ROW_GAP) - ROW_GAP)
    holder.mover = UI.AttachMover(holder, MOVER_LABEL, SavePosition, PAGE, CARD)
    for i = 1, MAX_ROWS do
        local row = TargetRow.New(holder, ROW_W, ROW_H)
        row:SetPoint("TOP", holder, "TOP", 0, -(i - 1) * (ROW_H + ROW_GAP))
        row.text:SetPoint("LEFT", TEXT_LEFT, 0)
        row.near = ns.Solid(row, "BORDER", T.accent)
        row.near:SetPoint("TOPLEFT", St.BORDER, -St.BORDER)
        row.near:SetPoint("BOTTOMLEFT", St.BORDER, St.BORDER)
        row.near:SetWidth(NEAR_W)
        rows[i] = row
    end
end

local function Place()
    holder:ClearAllPoints()
    local pos = S.Get("bgEnemiesPos")
    if pos then
        holder:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        holder:SetPoint("CENTER", UIParent, "CENTER", HOME_X, HOME_Y)
    end
end

local function StopRequests()
    if ticker then ticker:Cancel() end
    if catchUp then catchUp:Cancel() end
    ticker, catchUp = nil, nil
end

local function OnZone()
    local _, kind = IsInInstance()
    inBattleground = kind == PVP_INSTANCE
    wipe(found)
    wipe(plates)
    hidden, lastRead = false, 0
    StopRequests()
    if inBattleground then
        events:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
        for _, event in ipairs(PLATE_EVENTS) do events:RegisterEvent(event) end
        ReadPlates()
        if RequestBattlefieldScoreData then
            -- The client's C_Timer rejects a C function as the callback.
            ticker = C_Timer.NewTicker(SCORE_REQUEST, function() RequestBattlefieldScoreData() end)
            RequestBattlefieldScoreData()
        end
    else
        events:UnregisterEvent("UPDATE_BATTLEFIELD_SCORE")
        for _, event in ipairs(PLATE_EVENTS) do events:UnregisterEvent(event) end
    end
end

local Apply

local function OnEvent(_, event, unit)
    if event == "UPDATE_BATTLEFIELD_SCORE" then
        OnScores()
    elseif event == "PLAYER_ENTERING_WORLD" then
        OnZone()
        Apply()
    elseif event == "PLAYER_REGEN_ENABLED" then
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
        Apply()
    else
        OnPlate(event, unit)
    end
end

function Apply()
    if not (On() or holder) then return end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if not On() then
        events:UnregisterAllEvents()
        StopRequests()
        inBattleground = nil
        wipe(found)
        holder:Hide()
        return
    end
    if not holder then Build() end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    if inBattleground == nil then OnZone() end
    Place()
    shown = Signature()
    Render()
    holder.mover:SetShown(moving == true)
    holder:SetShown(inBattleground or moving == true)
end

local function OnSettingChanged(key)
    if KEYS[key] then Apply() end
end

local function OnLogin(self)
    self:UnregisterAllEvents()
    Apply()
end

events:SetScript("OnEvent", OnEvent)
hooksecurefunc(S, "Set", OnSettingChanged)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", function() moving = true; Apply() end)
hooksecurefunc(ns, "HideUnlockMode", function() moving = false; Apply() end)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", OnLogin)
