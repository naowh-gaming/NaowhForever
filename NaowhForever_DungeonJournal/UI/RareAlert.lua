-- RareAlert.lua: Rare Alert: a toast and a chime when one of this dungeon's rares is seen alive; its Target button targets it and marks it with a skull.
local ns = _G.NaowhForever

local J = ns.Journal
local S = J.Settings
local Kills = J.Kills
local Parts = ns.Shared.Parts
local Sounds = ns.Shared.Sounds

local FIRST_GAP = 4
local GAP_GROWTH = 2
local CHIMES = 4
local HORN = "file:gruntlinghorn"
local TOAST_SECONDS = 60
local TOAST_W, TOAST_ICONS = 360, 1
local TARGET_W, DISMISS_W = 100, 90
local GLOW_ALPHA = 0.15
local COVER_LIFT = 1
local FACES, NO_FACES = { "Interface\\Icons\\INV_Misc_QuestionMark" }, {}
local SKULL = 8
local TARGET_MACRO = "/cleartarget\n/targetexact %s"
local SKULL_MACRO = TARGET_MACRO .. "\n/tm [exists] !" .. SKULL
local CONTROL = "%c"
local NAMEPLATE = "^nameplate"
local TOAST_NAME = "NaowhForeverJournalRareToast"
local POS_KEY = "rareAlertPos"
local NO_DUNGEONS = {}
local RARE = { rare = true, rareelite = true }
local HIDDEN, HIDDEN_RARE = "hidden", {}
local HIDDEN_AGAIN = 60
local DUNGEON_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

local TEXT_LINE = ns.L("A rare of this dungeon is up")
local TEXT_COMBAT = ns.L("A rare of this dungeon is up. Leave combat to target it from here.")
local TEXT_TARGET, TEXT_DISMISS = "Target", "Dismiss"

local rares, seen, hiddenUnits = {}, {}, {}
local events, toast, cover, timer
local activeBoss, activeNpc, activeName, activeUnit
local chimes, gap = 0, FIRST_GAP
local hiddenAt = 0

local function On()
    return S.Get("enabled") and S.Get("rareAlert") and true or false
end

local function CanMark()
    return not IsInRaid() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

local function Silence()
    if timer then timer:Cancel() end
    timer = nil
end

local function Chime()
    Sounds.Play(S.Get("rareAlertSoundKey"), HORN)
    chimes = chimes + 1
    if chimes >= CHIMES then
        timer = nil
        return
    end
    timer = C_Timer.NewTimer(gap, Chime)
    gap = gap * GAP_GROWTH
end

local function HideCover()
    if not cover or InCombatLockdown() then return end
    cover:Hide()
    cover:ClearAllPoints()
end

local function End()
    if not activeNpc then return end
    activeBoss, activeNpc, activeName, activeUnit = nil, nil, nil, nil
    Silence()
    HideCover()
    if toast:IsShown() then toast:Hide() end
end

local function OnCoverClick(_, _, down)
    if not down then End() end
end

local function BuildCover()
    cover = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    cover:SetFrameStrata(toast:GetFrameStrata())
    cover:RegisterForClicks("AnyUp", "AnyDown")
    cover:SetAttribute("type", "macro")
    ns.Solid(cover, "HIGHLIGHT", ns.THEME.fg, GLOW_ALPHA):SetAllPoints()
    cover:SetScript("PostClick", OnCoverClick)
    cover:Hide()
end

local function PlaceCover()
    if InCombatLockdown() or not (activeNpc and toast:IsShown()) or issecretvalue(activeName) then return end
    if not cover then BuildCover() end
    local button = toast.buttons[1]
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local macro = CanMark() and SKULL_MACRO or TARGET_MACRO
    cover:SetAttribute("macrotext", macro:format(activeName))
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", button:GetLeft() * scale, button:GetBottom() * scale)
    cover:SetSize(button:GetWidth() * scale, button:GetHeight() * scale)
    cover:SetFrameLevel(button:GetFrameLevel() + COVER_LIFT)
    cover:Show()
end

local function Fill(combat)
    local model, nameless = activeBoss.model, issecretvalue(activeName)
    local line = combat and not nameless and TEXT_COMBAT or TEXT_LINE
    Parts.FillToast(toast, activeName, line, model and FACES or NO_FACES)
    if model then SetPortraitTextureFromCreatureDisplayID(toast.icons[1], model) end
    local target, dismiss = toast.buttons[1], toast.buttons[2]
    target:SetShown(not nameless)
    if not nameless then return end
    dismiss:ClearAllPoints()
    dismiss:SetPoint("CENTER", target, "LEFT", toast.buttonsW / 2, 0)
end

local function Waiting()
    return activeNpc ~= nil
end

local function Build()
    toast = Parts.Toast({ name = TOAST_NAME, width = TOAST_W, icons = TOAST_ICONS, store = S, posKey = POS_KEY,
        on = Waiting, buttons = { { text = TEXT_TARGET, width = TARGET_W, click = Silence, accent = true },
            { text = TEXT_DISMISS, width = DISMISS_W, click = End } } })
    toast:HookScript("OnShow", PlaceCover)
    toast:HookScript("OnHide", End)
    toast:HookScript("OnDragStop", PlaceCover)
end

local function MarkedRare(unit)
    local kind = UnitClassification(unit)
    if issecretvalue(kind) or not RARE[kind] then return false end
    local hostile = UnitCanAttack("player", unit)
    return not issecretvalue(hostile) and hostile
end

local function Alive(unit)
    local dead = UnitIsDead(unit)
    return not issecretvalue(dead) and not dead
end

local function StillSeen()
    for unit in pairs(hiddenUnits) do
        if MarkedRare(unit) and Alive(unit) then return true end
    end
    return false
end

local function SeeHidden(unit)
    local now = GetTime()
    if now - hiddenAt > HIDDEN_AGAIN and not StillSeen() then seen[HIDDEN] = nil end
    hiddenAt = now
    if unit ~= "mouseover" then hiddenUnits[unit] = true end
    if unit == "target" then events:RegisterUnitEvent("UNIT_HEALTH", "target") end
end

local function LoseHidden(unit)
    if not hiddenUnits[unit] then return end
    hiddenUnits[unit] = nil
    if unit == "target" then events:UnregisterEvent("UNIT_HEALTH") end
    hiddenAt = GetTime()
end

local function RareOf(unit)
    local guid = UnitGUID(unit)
    if issecretvalue(guid) then
        if not MarkedRare(unit) then return nil end
        if Alive(unit) then SeeHidden(unit) end
        return HIDDEN, HIDDEN_RARE
    end
    local npc = guid and J.NpcID(guid)
    return npc, npc and rares[npc]
end

local function NameOf(unit, boss)
    local name = UnitName(unit)
    if issecretvalue(name) then return boss.name or name end
    return name and name:gsub(CONTROL, "") or boss.name
end

local function Alert(boss, npc, unit)
    if not toast then Build() end
    End()
    activeBoss, activeNpc, activeName = boss, npc, NameOf(unit, boss)
    activeUnit = unit:find(NAMEPLATE) and unit or nil
    Fill(InCombatLockdown())
    Parts.ShowToast(toast, TOAST_SECONDS)
    if not S.Get("rareAlertSound") then return end
    chimes, gap = 0, FIRST_GAP
    Chime()
    if unit == "target" then Silence() end
end

local function Check(unit)
    local npc, boss = RareOf(unit)
    if not boss then return end
    if npc == activeNpc then
        if unit == "target" or not Alive(unit) then
            End()
        elseif unit:find(NAMEPLATE) then
            activeUnit = unit
        end
        return
    end
    local run = Kills.RunStart()
    if not run or seen[npc] == run or not Alive(unit) then return end
    seen[npc] = run
    Alert(boss, npc, unit)
end

local function Combat(combat)
    if not activeNpc then return end
    Fill(combat)
    if combat then
        HideCover()
    else
        PlaceCover()
    end
end

local function Enter()
    wipe(rares)
    for _, dungeon in ipairs(J.Current() or NO_DUNGEONS) do
        for _, wing in ipairs(dungeon.wings) do
            for _, boss in ipairs(wing.bosses) do
                if boss.rare and boss.npc then rares[boss.npc] = boss end
            end
        end
    end
    if next(rares) then
        for _, event in ipairs(DUNGEON_EVENTS) do events:RegisterEvent(event) end
        return
    end
    for _, event in ipairs(DUNGEON_EVENTS) do events:UnregisterEvent(event) end
    LoseHidden("target")
    wipe(hiddenUnits)
    End()
end

local function OnEvent(_, event, unit)
    if event == "PLAYER_ENTERING_WORLD" then
        Enter()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        Check(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        LoseHidden(unit)
        if unit == activeUnit then End() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        LoseHidden("target")
        Check("target")
    elseif event == "UNIT_HEALTH" then
        if not Alive("target") then LoseHidden("target") end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        Check("mouseover")
    else
        Combat(event == "PLAYER_REGEN_DISABLED")
    end
end

local function Sync()
    local on = On()
    if not (on or events) then return end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    if not on then
        events:UnregisterAllEvents()
        End()
        return
    end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    Enter()
end

function ns.JournalRareHere(npc)
    if not On() or Kills.RunStart() == nil then return false end
    if npc then return rares[npc] ~= nil end
    return next(rares) ~= nil
end

local function OnSettingChanged(key, value)
    if key == "enabled" or key == "rareAlert" then Sync() end
    if key == "rareAlertSound" and not value then Silence() end
end

S.OnChange(OnSettingChanged)
ns.OnApply(Sync)
