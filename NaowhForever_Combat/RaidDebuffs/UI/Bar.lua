-- Bar.lua: the Raid Debuffs bar on Blizzard's AuraContainer, one aura slot over each picked debuff's missing icon, with its events and Unlock Mode.
local ns = _G.NaowhForever

local RD = ns.RaidDebuffs
local S = RD.Settings
local St = RD.Style
local UI = ns.UI
local SPELLS = ns.RaidDebuffSpells

local BORDER, ICON_CROP, ICON_GAP, BLACK = St.BORDER, St.ICON_CROP, St.ICON_GAP, St.BLACK
local SLOT_LIFT, MISSING_ALPHA, PRESENT_DIM, MISSING_RGB = St.SLOT_LIFT, St.MISSING_ALPHA, St.PRESENT_DIM, St.RED_RGB
local FILTER = "HARMFUL"
local UNIT = "target"
local FRAME_NAME = "NaowhForeverRaidDebuffs"
local MOVER_LABEL = "Raid Debuffs"
local CARD = RD.PAGE .. ":bar"
local FADES = { GROUP_ROSTER_UPDATE = true, UNIT_FACTION = true, UNIT_FLAGS = true,
    PLAYER_ENTERING_WORLD = true, ZONE_CHANGED_NEW_AREA = true }
local PVP = { pvp = true, arena = true }

local Icon = ns.Shared.AuraIcon(S, St)
RD.Icon = Icon

local holder, container, unlocked
local cells, slots = {}, {}
local events = CreateFrame("Frame")

local function InitButton(button)
    button.aura = true
    Icon.New(button)
    button:SetIcon(button.icon)
    button:SetDurationCooldown(button.swipe)
    button:SetApplicationCount(button.countText)
    button:EnableMouse(false)
end

local function NewCell(entry)
    local cell = CreateFrame("Frame", nil, holder)
    local ground = cell:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ground:SetColorTexture(BLACK.r, BLACK.g, BLACK.b, 1)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", BORDER, -BORDER)
    cell.icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    cell.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    cell.icon:SetTexture(entry.icon)
    cell.edge = ns.Border(cell, BLACK)
    return cell
end

local function SavePosition(pos)
    S.Set("pos", pos)
end

local function Build()
    holder = CreateFrame("Frame", FRAME_NAME, UIParent)
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    container:SetPoint("TOPLEFT")
    container:SetFrameLevel(holder:GetFrameLevel() + SLOT_LIFT)
    container:SetUnit(UNIT)
    for _, entry in ipairs(SPELLS) do
        local cell = NewCell(entry)
        local slot = container:AddAuraSlot(entry.key, FILTER, {
            candidateFilters = { includeSpellIDs = entry.ids }, initializeFrame = InitButton,
            sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Reverse,
        })
        slot:SetAllPoints(cell)
        cells[entry.key], slots[entry.key] = cell, slot
    end
    holder.mover = UI.AttachMover(holder, MOVER_LABEL, SavePosition, RD.PAGE, CARD)
end

local function PaintCell(cell, slot, size, x, y, corner)
    local lit = S.Get("highlightMissing") or S.Get("missingOnly")
    local edge = lit and MISSING_RGB or BLACK
    cell:SetSize(size, size)
    cell:ClearAllPoints()
    cell:SetPoint(corner, holder, corner, x, y)
    cell.icon:SetDesaturated(not lit)
    cell.icon:SetAlpha(lit and 1 or MISSING_ALPHA)
    cell.edge:SetColor(edge.r, edge.g, edge.b, 1)
    Icon.Style(slot)
    slot.icon:SetDesaturated(lit)
    slot.icon:SetAlpha(lit and PRESENT_DIM or 1)
end

local missingOnly, pending

local function SyncMissing()
    pending = false
    if not missingOnly then return end
    if C_Secrets.ShouldAurasBeSecret() then
        container:SetAlpha(1)
        for _, cell in pairs(cells) do cell:SetAlpha(1) end
        return
    end
    container:SetAlpha(0)
    for key, slot in pairs(slots) do
        cells[key]:SetAlphaFromBoolean(slot:IsShown(), 0, 1)
    end
end

local function QueueSync()
    if not missingOnly or pending then return end
    pending = true
    C_Timer.After(0, SyncMissing)
end

local function Layout()
    local columns = math.max(1, S.Get("perRow"))
    local left = S.Get("growLeft")
    missingOnly = S.Get("missingOnly") and not unlocked
    container:SetAlpha(missingOnly and 0 or 1)
    local size, n = Icon.Size(), 0
    for _, entry in ipairs(SPELLS) do
        local on = RD.Picked(entry)
        container:SetAuraSlotEnabled(entry.key, on)
        cells[entry.key]:SetShown(on)
        if on then
            local step = size + ICON_GAP
            cells[entry.key]:SetAlpha(1)
            PaintCell(cells[entry.key], slots[entry.key], size, (left and -step or step) * (n % columns),
                -math.floor(n / columns) * step, left and "TOPRIGHT" or "TOPLEFT")
            n = n + 1
        end
    end
    n = math.max(n, 1)
    local rows, width = math.ceil(n / columns), math.min(n, columns)
    holder:SetSize(width * (size + ICON_GAP) - ICON_GAP, rows * (size + ICON_GAP) - ICON_GAP)
end

local function Place()
    local pos = S.Get("pos")
    holder:ClearAllPoints()
    holder:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Wanted()
    if unlocked then return true end
    local show = S.Get("show")
    local _, kind = IsInInstance()
    if show == "raid" and kind ~= "raid" then return false end
    if show == "group" and (not IsInGroup() or PVP[kind]) then return false end
    if not UnitExists(UNIT) then return false end
    local hostile = UnitCanAttack("player", UNIT)
    if issecretvalue and issecretvalue(hostile) then return true end
    return hostile == true
end

local function Fade()
    holder:SetAlpha(Wanted() and 1 or 0)
end

local function Hide()
    if not holder then return end
    missingOnly = false
    container:SetEnabled(false)
    holder:Hide()
    holder.mover:Hide()
end

local function Apply()
    RD.Migrate()
    if not RD.On() and not holder then
        events:UnregisterAllEvents()
        return
    end
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        return
    end
    events:UnregisterAllEvents()
    if not RD.On() then return Hide() end
    if not holder then Build() end
    Layout()
    Place()
    container:SetEnabled(true)
    holder:Show()
    if missingOnly then
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        events:RegisterUnitEvent("UNIT_AURA", UNIT)
        QueueSync()
    end
    holder.mover:SetShown(unlocked == true)
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterUnitEvent("UNIT_FACTION", UNIT)
    events:RegisterUnitEvent("UNIT_FLAGS", UNIT)
    Fade()
end

local function OnEvent(_, event)
    if event == "UNIT_AURA" then
        if not C_Secrets.ShouldAurasBeSecret() then QueueSync() end
        return
    end
    if event == "ADDON_RESTRICTION_STATE_CHANGED" and missingOnly then SyncMissing() end
    if event == "PLAYER_TARGET_CHANGED" then
        container:UpdateAllAuras()
        QueueSync()
        return Fade()
    end
    if FADES[event] then return Fade() end
    Apply()
end

local function OnSettingChanged(key)
    if key ~= "pos" then Apply() end
end

local function OnUnlock()
    unlocked = RD.On()
    Apply()
end

local function OnLock()
    unlocked = false
    Apply()
end

events:SetScript("OnEvent", OnEvent)
S.OnChange(OnSettingChanged)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", OnUnlock)
hooksecurefunc(ns, "HideUnlockMode", OnLock)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
