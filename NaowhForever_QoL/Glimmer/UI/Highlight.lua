-- Highlight.lua: the effect, its line and the game's cog at one size on the soft interact target's nameplate.
local ns = _G.NaowhForever

local GetNamePlateForUnit = C_NamePlate.GetNamePlateForUnit
local UnitIsUnit, UnitGUID, UnitIsGameObject = UnitIsUnit, UnitGUID, UnitIsGameObject

local G = ns.Glimmer
local S = G.Settings
local C, St = G.C, G.Style
local Target, Effects, CVars = G.Target, G.Effects, G.CVars
local Plain = G.Plain

local UNIT = C.UNIT

local EVENTS = {
    "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE",
    "SKILL_LINES_CHANGED",
}

local events, watch, fx, line
local plate, shown, shownPlacement, barOwner
local cog, cogPlate
local wantReady, wantSince
local read = {}
local queued, fullQueued, cvarsQueued = false, false, false
local FULL_KEYS = { enabled = true, questSparkle = true, giverHideBar = true, giverOffset = true, corpse = true,
    hideIcon = true, ore = true, herb = true, quest = true, giver = true, chest = true, bobber = true }
local BAR_PARTS = { "HealthBarsContainer", "LevelFrame", "PlayerLevelDiffFrame" }
local CVAR_KEYS = { range = true, arc = true }

local function Paused()
    if InCombatLockdown() then return true end
    return S.Get("hideInstance") and IsInInstance() and true or false
end

local function Placement(category)
    if category == "giver" or category == "corpse" then return category end
    return "object"
end

local PLATYNATOR_GIVER_HOLD = 0.7
local PLATYNATOR_GIVER_RETRY = 0.15
local hiddenParts = {}
local platynatorPlate, giverGUID, releaseAt, returnUntil
local refreshPlate = false

local function HidePlatynatorPart(part)
    local kind = part.kind
    if not Plain(kind) then return end
    local details = part.details
    if not Plain(details) or type(details) ~= "table" then return end
    local role = details.kind
    if not Plain(role) then return end
    local hide = (kind == "bars" and role == "health") or (kind == "texts" and (role == "health" or role == "level"))
        or (kind == "markers" and role == "elite")
        or (kind == "highlights" and role == "target")
    if not hide then return end
    local alpha = part:GetAlpha()
    if Plain(alpha) and type(alpha) == "number" and alpha > 0 then
        part:SetAlpha(0)
        hiddenParts[part] = hiddenParts[part] or alpha
    end
end

local function HideLayout(layout)
    for _, part in ipairs({ layout:GetChildren() }) do pcall(HidePlatynatorPart, part) end
end

local function RehideParts()
    for part in pairs(hiddenParts) do pcall(HidePlatynatorPart, part) end
end

local function HidePlatynator(to)
    for _, layout in ipairs({ to:GetChildren() }) do pcall(HideLayout, layout) end
end

local function ShowBar()
    if platynatorPlate then
        events:UnregisterEvent("PLAYER_TARGET_CHANGED")
        platynatorPlate, refreshPlate, releaseAt = nil, false, nil
    end
    for part, alpha in pairs(hiddenParts) do
        pcall(part.SetAlpha, part, alpha)
        hiddenParts[part] = nil
    end
    if not barOwner then return end
    for _, name in ipairs(BAR_PARTS) do barOwner[name]:SetAlpha(1) end
    barOwner = nil
end

local function HideBar(to)
    local unitFrame = to.UnitFrame
    if not unitFrame then return end
    barOwner = unitFrame
    for _, name in ipairs(BAR_PARTS) do unitFrame[name]:SetAlpha(0) end
end

local function Release(plateRemoved)
    if plateRemoved and giverGUID then
        returnUntil = returnUntil or GetTime() + PLATYNATOR_GIVER_HOLD
    else
        giverGUID, returnUntil = nil, nil
    end
    if not plate and not platynatorPlate then return end
    ShowBar()
    fx:Hide()
    fx:ClearAllPoints()
    fx:SetParent(nil)
    watch:Hide()
    plate, shown, shownPlacement = nil, nil, nil
end

local function ReturningGiver(unit)
    if GetTime() >= returnUntil or Paused() then return Release() end
    local guid = UnitGUID(unit)
    if not Plain(guid) or guid ~= giverGUID then return end
    local to = GetNamePlateForUnit(unit)
    if not Plain(to) or not to then return end
    platynatorPlate, refreshPlate = to, true
    HidePlatynator(to)
    watch:Show()
    return to
end

local function FreeCog()
    if not cog then return end
    cog:SetIgnoreParentScale(false)
    cog:SetScale(1)
    cog:SetAlpha(1)
    cog, cogPlate = nil, nil
end

local function SizeCog()
    FreeCog()
    local to = GetNamePlateForUnit(UNIT)
    if not (to and Plain(to) and to.UnitFrame) then return end
    cog, cogPlate = to.UnitFrame.SoftTargetFrame, to
    cog:SetIgnoreParentScale(true)
    cog:SetScale(UIParent:GetEffectiveScale() * St.COG_SIZE / cog:GetWidth())
    local object = UnitIsGameObject(UNIT)
    if S.Get("hideIcon") or (Plain(object) and not object) then cog:SetAlpha(0) end
end

local function Build()
    if fx then return end
    fx = Effects.New(UIParent)
    fx:Hide()
    line = ns.Font(fx, St.LINE_SIZE)
    ns.Shared.Parts.HudText(line)
    watch = CreateFrame("Frame")
    watch:Hide()
end

local function LineFor(info)
    if info.category == "quest" then return info.line, St.QUEST_LINE_RGB end
    if not info.tier then return end
    return Target.TierText(info.category, info.need, info.tier), St.TIER_RGB[info.tier]
end

local function ColorFor(info)
    if info.tier and S.Get("skillColors") then return St.TIER_RGB[info.tier] end
    return S.Get(info.category .. "Color")
end

local function Paint(info)
    Effects.Set(fx, G.StyleOf(info.category), ColorFor(info), S.Get("brightness"), S.Get("size"),
        info.ready, info.locked)
    local text, color = LineFor(info)
    if text and S.Get("showLine") then
        line:SetText(text)
        line:SetTextColor(color.r, color.g, color.b)
        line:Show()
    else
        line:Hide()
    end
end

local function Attach(to, info, scannedPlate)
    fx:SetParent(to)
    local level = to:GetFrameLevel()
    if Plain(level) then fx:SetFrameLevel(math.max(level - 1, 0)) end
    fx:SetIgnoreParentAlpha(true)
    fx:ClearAllPoints()
    local giver = info.category == "giver"
    local y = St.PLATE_Y
    if giver then
        y = y + S.Get("giverOffset")
    elseif info.category == "bobber" then
        y = St.BOBBER_Y
    end
    fx:SetPoint("CENTER", to, "CENTER", 0, y)
    local hideGiver = giver and S.Get("giverHideBar")
    if info.category == "corpse" or hideGiver then HideBar(to) end
    if hideGiver and C_AddOns.IsAddOnLoaded("Platynator") then
        local guid = UnitGUID(UNIT)
        giverGUID = Plain(guid) and guid or nil
        platynatorPlate, refreshPlate = to, true
        if to == scannedPlate then RehideParts() else HidePlatynator(to) end
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
    end
    line:ClearAllPoints()
    line:SetPoint("TOP", to, "BOTTOM", 0, St.LINE_Y)
    plate, shown, shownPlacement = to, info, Placement(info.category)
    wantReady, wantSince = info.ready, nil
    Paint(info)
    Effects.Start(fx)
    fx:Show()
    watch:Show()
end

local function HoldGiver(to)
    if not Plain(to) or (to and to ~= platynatorPlate) then return false end
    local now = GetTime()
    if returnUntil then return now < returnUntil end
    if not platynatorPlate then return false end
    releaseAt = releaseAt or now + PLATYNATOR_GIVER_HOLD
    return now < releaseAt
end

local function Evaluate(scannedPlate, giverOnly)
    if not G.Lighting() then return Release() end
    if Paused() then
        CVars.SetPlate(false)
        return Release()
    end
    local info = Target.Read(UNIT, read)
    if giverOnly and not (info and info.category == "giver") then return end
    local wanted = info and Target.Wanted(info.category) and not (info.locked and S.Get("hideLocked"))
    if not wanted then
        if not info and (platynatorPlate or returnUntil) and HoldGiver(GetNamePlateForUnit(UNIT)) then return end
        CVars.SetPlate(not S.Get("onlyHighlighted"))
        return Release()
    end
    CVars.SetPlate(true)
    local to = GetNamePlateForUnit(UNIT)
    if info.category == "giver" and Plain(to) and not to and HoldGiver(to) then return end
    if not (to and Plain(to)) then return Release() end
    if returnUntil and platynatorPlate == to and info.category == "giver" then
        returnUntil = nil
    elseif to ~= plate or Placement(info.category) ~= shownPlacement then
        Release()
    end
    if plate then
        releaseAt = nil
        shown = info
        Paint(info)
    else
        Attach(to, info, scannedPlate)
    end
end

local giverCheckQueued = false

local function CheckGiver()
    giverCheckQueued = false
    if not G.Lighting() or not S.Get("giver") or not S.Get("giverHideBar") or Paused() then return end
    local to = GetNamePlateForUnit(UNIT)
    if not Plain(to) or not to then return end
    if to ~= plate then return Evaluate(nil, true) end
    if platynatorPlate and to.UnitFrame and to.UnitFrame.HealthBarsContainer then
        local alpha = to.UnitFrame.HealthBarsContainer:GetAlpha()
        if Plain(alpha) and alpha and alpha > 0 then
            HideBar(to)
            HidePlatynator(to)
        end
    end
end

local function QueueGiverCheck()
    if giverCheckQueued or not S.Get("giverHideBar") or not S.Get("giver") then return end
    if not C_AddOns.IsAddOnLoaded("Platynator") or Paused() then return end
    if not platynatorPlate and not returnUntil then
        local object = UnitIsGameObject(UNIT)
        if Plain(object) and object then return end
        if not cogPlate then
            local guid = UnitGUID(UNIT)
            if Plain(guid) and not guid then return end
        end
    end
    giverCheckQueued = true
    C_Timer.After(PLATYNATOR_GIVER_RETRY, CheckGiver)
end

local function Watch(_, elapsed)
    if returnUntil then
        if GetTime() >= returnUntil or InCombatLockdown() then return Release() end
        if refreshPlate then
            refreshPlate = false
            HidePlatynator(platynatorPlate)
        end
        return
    end
    if releaseAt then
        if GetTime() >= releaseAt then Evaluate() end
        return
    end
    if refreshPlate then
        refreshPlate = false
        if not InCombatLockdown() and GetNamePlateForUnit(UNIT) == plate then HidePlatynator(plate) end
    end
    watch.since = (watch.since or 0) + elapsed
    if watch.since < C.STATE_CHECK then return end
    watch.since = 0
    local ready = Target.Reach(UNIT)
    if ready == shown.ready then
        wantSince = nil
        return
    end
    local now = GetTime()
    if ready ~= wantReady or not wantSince then
        wantReady, wantSince = ready, now
    elseif now - wantSince >= C.STATE_HOLD then
        shown.ready, wantSince = ready, nil
        Paint(shown)
    end
end

local function OnEvent(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        CVars.SetPlate(false)
        Release()
    elseif event == "PLAYER_TARGET_CHANGED" then
        if not InCombatLockdown() then RehideParts() end
        refreshPlate = true
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local scannedPlate
        if returnUntil and not platynatorPlate then scannedPlate = ReturningGiver(unit) end
        local soft = UnitIsUnit(unit, UNIT)
        local known = Plain(soft)
        if known then
            if not soft then return end
            SizeCog()
            if platynatorPlate then refreshPlate = true end
        end
        if not plate then Evaluate(scannedPlate) end
        if known and (not plate or platynatorPlate) then QueueGiverCheck() end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local gone = GetNamePlateForUnit(unit)
        if gone and (gone == plate or gone == platynatorPlate) then
            Release(true)
            if returnUntil then QueueGiverCheck() end
        end
        if cogPlate and gone == cogPlate then FreeCog() end
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        SizeCog()
        if platynatorPlate then
            refreshPlate = true
        elseif not returnUntil then
            Release()
        end
        Evaluate()
        if not plate or platynatorPlate then QueueGiverCheck() end
    elseif event == "QUEST_LOG_UPDATE" or event == "SKILL_LINES_CHANGED" then
        if plate then Evaluate() end
    elseif event == "UNIT_LOOT" then
        local soft = UnitGUID(UNIT)
        if Plain(unit) and Plain(soft) and unit == soft then Evaluate() end
    else
        Evaluate()
    end
end

local function Apply()
    CVars.Apply()
    if not G.Lighting() then
        if events then events:UnregisterAllEvents() end
        Release()
        FreeCog()
        if G.On() then G.CheckOthers() end
        return
    end
    Build()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
        watch:SetScript("OnUpdate", Watch)
    end
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
    if S.Get("corpse") then
        events:RegisterEvent("UNIT_LOOT")
    else
        events:UnregisterEvent("UNIT_LOOT")
    end
    SizeCog()
    Release()
    Evaluate()
    G.CheckOthers()
end

local function RunQueued()
    local full, cvars = fullQueued, cvarsQueued
    queued, fullQueued, cvarsQueued = false, false, false
    if full then return Apply() end
    if cvars then CVars.Apply() end
    if G.Lighting() and events then Evaluate() end
end

local function OnSet(key)
    fullQueued = fullQueued or FULL_KEYS[key] or false
    cvarsQueued = cvarsQueued or CVAR_KEYS[key] or false
    if queued then return end
    queued = true
    C_Timer.After(0, RunQueued)
end

hooksecurefunc(S, "Set", OnSet)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
