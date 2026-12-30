-- EnemyList.lua: Nearby Enemies on screen: the list, a click that targets, its alerts and the Kill on Sight menu, movable in the HUD Editor.
local ns = _G.NaowhForever

local T = ns.THEME
local P = ns.PvP
local S = P.Settings
local St = P.Style
local Enemies = P.Enemies
local TargetRow = P.TargetRow
local Parts = ns.Shared.Parts
local Ago = ns.Shared.Ago

local PAGE, CARD, FEATURE = "PvP/Nearby Enemies", "nearbyEnemies", "PvP/Nearby Enemies:nearbyEnemies"
local MOVER_LABEL = "Nearby Enemies"
local PLACE = { "LEFT", "LEFT", 40, 120 }
local REFRESH = 10
local CHANNEL = "Master"
local COVER_LIFT = 1
local COVER_DRIVER = "[combat] hide"
local PLACE_DOT = St.PLACE_DOT
local TEXT_TITLE = ns.L("NEARBY ENEMIES")
local TEXT_LEVEL = ns.L("Level %d")
local TEXT_HIGH = ns.L("Level ??")
local TEXT_GUILD = "<%s>"
local TEXT_IN_RANGE = ns.L("in range")
local TEXT_KILL_MARK = St.RED_CODE .. ns.L("KoS") .. "|r "
local TEXT_KILL_SEEN = ns.L("Kill on Sight: %s is nearby.")
local TEXT_ADD = ns.L("Add to Kill on Sight")
local TEXT_REMOVE = ns.L("Remove from Kill on Sight")
local TEXT_TARGET = ns.L("Click to target them.")
local TEXT_COMBAT = ns.L("Leave combat to target them from here.")
local TEXT_HINT = ns.L("Right-click to add or remove them from Kill on Sight.")
local TEXT_NONE = ns.L("Enemy players you see show up here.")
local TEXT_SETTINGS = ns.L("Nearby Enemies settings")
local TEXT_SETTINGS_HINT = ns.L("Opens the Nearby Enemies settings.")

local NONE = { text = TEXT_NONE, color = T.muted }

local panel, cover, hovered, events, ticker, unlocked, dismissed
local pool, rows = {}, {}

local function LoadPosition()
    local pos = S.Get("enemiesPos")
    if pos then return pos.point, pos.relPoint, pos.x, pos.y end
end

local function SavePosition(point, relPoint, x, y)
    S.Set("enemiesPos", { point = point, relPoint = relPoint, x = x, y = y })
end

local function Mover(frame, onMoved)
    return ns.UI.AttachMover(frame, MOVER_LABEL, onMoved, PAGE, FEATURE)
end

local function RowTip(row)
    local entry, hint = row.entry, T.accentSoft
    GameTooltip:SetText(entry.enemy.name, entry.color.r, entry.color.g, entry.color.b)
    GameTooltip:AddLine(InCombatLockdown() and TEXT_COMBAT or TEXT_TARGET, hint.r, hint.g, hint.b)
    GameTooltip:AddLine(TEXT_HINT, hint.r, hint.g, hint.b)
end

local function ToggleKill(enemy)
    Enemies.SetKill(enemy, not enemy.kill)
end

local function OnRowClick(row, button)
    if button ~= "RightButton" then return end
    local enemy = row.entry.enemy
    ns.ContextMenu(UIParent, function(_, root)
        root:CreateTitle(enemy.name)
        root:CreateButton(enemy.kill and TEXT_REMOVE or TEXT_ADD, ToggleKill, enemy)
    end)
end

local function Unhover()
    if not hovered then return end
    hovered = nil
    events:UnregisterAllEvents()
    if cover and not InCombatLockdown() then cover:Hide() end
end

local function ShowTip()
    if not Parts.Tip(hovered, "ANCHOR_LEFT") then return end
    RowTip(hovered)
    GameTooltip:Show()
end

local function OnCoverClick(_, button, down)
    if not down then OnRowClick(hovered, button) end
end

local function OnCoverLeave()
    GameTooltip:Hide()
    Unhover()
end

local function BuildCover()
    cover = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    cover:SetFrameStrata(panel:GetFrameStrata())
    cover:RegisterForClicks("AnyUp", "AnyDown")
    cover:SetAttribute("type1", "macro")
    ns.Solid(cover, "HIGHLIGHT", T.fg, St.ROW_HOVER):SetAllPoints()
    cover:SetScript("PostClick", OnCoverClick)
    cover:SetScript("OnEnter", ShowTip)
    cover:SetScript("OnLeave", OnCoverLeave)
    RegisterStateDriver(cover, "visibility", COVER_DRIVER)
end

local function PlaceCover()
    if not cover then BuildCover() end
    local scale = hovered:GetEffectiveScale() / UIParent:GetEffectiveScale()
    TargetRow.Aim(cover, hovered.entry.enemy.fullName)
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", hovered:GetLeft() * scale, hovered:GetBottom() * scale)
    cover:SetSize(hovered:GetWidth() * scale, hovered:GetHeight() * scale)
    cover:SetFrameLevel(hovered:GetFrameLevel() + COVER_LIFT)
    cover:Show()
end

local function UpdateHover()
    if not hovered then return end
    if not (hovered:IsShown() and hovered.entry.enemy and hovered:IsMouseOver()) then return Unhover() end
    if not InCombatLockdown() then PlaceCover() end
    ShowTip()
end

local function OnCombatEnd(self)
    self:UnregisterAllEvents()
    UpdateHover()
end

local function OnRowEnter(row)
    hovered = row
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        PlaceCover()
    end
end

local function OnRowLeave()
    if cover and cover:IsShown() and cover:IsMouseOver() then return end
    Unhover()
end

local function Fill(i, enemy)
    local row = pool[i]
    if not row then
        row = { tip = RowTip, click = OnRowClick, enter = OnRowEnter, leave = OnRowLeave }
        pool[i] = row
    end
    local level = enemy.level and enemy.level > 0 and TEXT_LEVEL:format(enemy.level) or TEXT_HIGH
    local guild = enemy.guild and PLACE_DOT .. TEXT_GUILD:format(enemy.guild) or ""
    row.enemy = enemy
    row.text = enemy.kill and TEXT_KILL_MARK .. enemy.name or enemy.name
    row.color = enemy.class and RAID_CLASS_COLORS[enemy.class] or T.fg
    row.sub = level .. guild .. PLACE_DOT .. (enemy.near and TEXT_IN_RANGE or Ago(enemy.seen))
    rows[i] = row
end

local function Render()
    wipe(rows)
    for i, enemy in ipairs(Enemies.Sorted()) do Fill(i, enemy) end
    if not rows[1] then rows[1] = NONE end
    panel:Fit(panel:SetRows(rows))
    UpdateHover()
end

local function Alert(enemy)
    if enemy.kill and S.Get("enemiesKillAlert") then
        PlaySound(SOUNDKIT.RAID_WARNING, CHANNEL)
        FlashClientIcon()
        ns.Print(TEXT_KILL_SEEN:format(enemy.name))
    elseif S.Get("enemiesAlert") then
        PlaySound(SOUNDKIT.MAP_PING, CHANNEL)
        FlashClientIcon()
    end
end

local Refresh

local function Close()
    dismissed = true
    Refresh()
end

local function Build()
    panel = Parts.TrackerPanel(TEXT_TITLE, {
        onClose = Close,
        settings = { page = PAGE, card = CARD, tip = TEXT_SETTINGS, hint = TEXT_SETTINGS_HINT },
        load = LoadPosition, save = SavePosition, place = PLACE,
        mover = Mover,
    })
    panel:Place()
    panel:Paint()
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnCombatEnd)
end

function Refresh()
    Enemies.Expire()
    local any = Enemies.list[1] ~= nil
    local show = Enemies.On() and (unlocked or (any and not dismissed))
    if show and any then
        ticker = ticker or C_Timer.NewTicker(REFRESH, Refresh)
    elseif ticker then
        ticker:Cancel()
        ticker = nil
    end
    if not show then
        if panel then panel:Hide() end
        Unhover()
        return
    end
    if not panel then Build() end
    Render()
    panel.mover:SetShown(unlocked == true)
    panel:Show()
end

local function OnChange(added)
    if added then
        dismissed = false
        Alert(added)
    end
    Refresh()
end

local function Replace()
    if panel then panel:Place() end
end

local function OnUnlock()
    unlocked = true
    Refresh()
end

local function OnLock()
    unlocked = false
    Refresh()
end

Enemies.OnChange(OnChange)
ns.OnApply(Replace)
hooksecurefunc(ns, "ShowUnlockMode", OnUnlock)
hooksecurefunc(ns, "HideUnlockMode", OnLock)
