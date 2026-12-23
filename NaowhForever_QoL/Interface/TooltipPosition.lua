-- TooltipPosition.lua: Tooltip Position: a tooltip the game places at its default spot goes to the cursor instead, always or only out of combat, with a key to hold for the Edit Mode spot.
local ns = _G.NaowhForever

local InCombatLockdown = InCombatLockdown
local issecretvalue = issecretvalue

local S = ns.QoLSettings

local DEFAULT, CURSOR_MODE, HYBRID = "default", "cursor", "hybrid"
local AT_CURSOR, AT_POINT = "ANCHOR_CURSOR", "ANCHOR_NONE"
local HELD = { shift = IsShiftKeyDown, ctrl = IsControlKeyDown, alt = IsAltKeyDown }

local mode, held, fighting = DEFAULT, nil, false
local hooked, defaulted, events
local point = {}

local function AtCursor()
    if mode == CURSOR_MODE then return true end
    return not fighting and not (held and held())
end

local function Place(tip)
    if AtCursor() then
        tip:SetAnchorType(AT_CURSOR)
    elseif point[1] then
        tip:SetAnchorType(AT_POINT)
        tip:ClearAllPoints()
        tip:SetPoint(point[1], point[2], point[3], point[4], point[5])
    end
end

local function Anchored(tip, parent)
    if mode == DEFAULT or tip ~= GameTooltip or tip:IsForbidden() or parent:IsForbidden() then return end
    local from, frame, to, x, y = tip:GetPoint(1)
    if not (issecretvalue(from) or issecretvalue(frame)) then
        point[1], point[2], point[3], point[4], point[5] = from, frame, to, x, y
    end
    if AtCursor() then tip:SetOwner(parent, AT_CURSOR) end
    defaulted = true
end

local function Owned()
    defaulted = false
end

local function Faded()
    if defaulted and AtCursor() then GameTooltip:Hide() end
    defaulted = false
end

local function Refresh()
    if defaulted and GameTooltip:IsShown() then Place(GameTooltip) end
end

local function OnEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        fighting = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
    end
    Refresh()
end

local function Apply()
    local want = S.Get("enabled") and not ns.GamepadStandDown() and S.Get("tooltipPosition")
    mode = (want == CURSOR_MODE or want == HYBRID) and want or DEFAULT
    held = mode == HYBRID and HELD[S.Get("tooltipHoldKey")] or nil
    if mode == DEFAULT then
        if events then events:UnregisterAllEvents() end
        defaulted = false
        return
    end
    if not hooked then
        hooked = true
        hooksecurefunc("GameTooltip_SetDefaultAnchor", Anchored)
        hooksecurefunc(GameTooltip, "SetOwner", Owned)
        hooksecurefunc(GameTooltip, "FadeOut", Faded)
        GameTooltip:HookScript("OnHide", Owned)
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:UnregisterAllEvents()
    if mode == HYBRID then
        fighting = InCombatLockdown()
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        if held then events:RegisterEvent("MODIFIER_STATE_CHANGED") end
    end
    Refresh()
end

local function OnSettingChanged(key)
    if key == "enabled" or key == "tooltipPosition" or key == "tooltipHoldKey" then Apply() end
end

hooksecurefunc(S, "Set", OnSettingChanged)
ns.OnApply(Apply)
