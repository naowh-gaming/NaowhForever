-- TotemBar.lua: shaman totem buttons, keybinds and active element timers.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local Parts, St = ns.Shared.Parts, ns.Shared.Style

local SLOTS, PAGES = 4, 3
local TIME_SIZE = 13
local BAR_UPDATE = "MultiCastActionBarFrame_Update"
local CLICK = "CLICK %s:LeftButton"
local OPTIONS = { enabled = true, totemBar = true, totemBarHidden = true, totemBarKeys = true,
    totemBarTimers = true, totemBarScale = true }
local HIDDEN = "Bar is hidden"

local events, bar, baseScale, appliedScale, baseAlpha
local buttons, timers, mouse
local showing, hidingKeys, timing, hooked = false, false, false, false

local function Silence(frame)
    if frame:IsForbidden() then return end
    local click, motion = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled()
    if click or motion then
        mouse[frame] = { click, motion }
        frame:EnableMouse(false)
    end
    for _, child in ipairs({ frame:GetChildren() }) do Silence(child) end
end

local function Reveal()
    if not mouse then return end
    for frame, state in pairs(mouse) do
        if not frame:IsForbidden() then
            frame:SetMouseClickEnabled(state[1])
            frame:SetMouseMotionEnabled(state[2])
        end
    end
    mouse = nil
    if bar:GetAlpha() == 0 then bar:SetAlpha(baseAlpha) end
end

local function AddButton(name)
    local button = _G[name]
    if not button then return end
    local border = ns.Border(button, St.BORDER_RGB)
    buttons[#buttons + 1] = { face = border._frame, command = CLICK:format(name),
        hotkey = button.HotKey or _G[name .. "HotKey"] }
end

local function Build()
    buttons = {}
    AddButton("MultiCastSummonSpellButton")
    AddButton("MultiCastRecallSpellButton")
    for i = 1, SLOTS * PAGES do AddButton("MultiCastActionButton" .. i) end
end

local function BuildTimers()
    timers = {}
    if not (GetTotemDuration and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding) then return end
    for i = 1, SLOTS do
        local slot = _G["MultiCastSlotButton" .. i]
        if slot then
            local text = ns.Font(slot, TIME_SIZE, "OUTLINE", ns.THEME.accentSoft)
            text:SetPoint("TOP", slot, "BOTTOM")
            local binding = C_DurationUtil.CreateDurationTextBinding()
            binding:SetFontString(text)
            binding:SetFormatter(Parts.ShortTime())
            binding:SetZeroDurationText("")
            binding:SetExpiredText("")
            binding:SetEnabled(false)
            timers[#timers + 1] = { slot = slot, binding = binding, text = text }
        end
    end
end

local function RefreshKeys()
    for _, item in ipairs(buttons) do
        local key = item.hotkey
        if key then
            if hidingKeys and GetBindingKey(item.command) then
                if not item.alpha then
                    item.alpha = key:GetAlpha()
                    key:SetAlpha(0)
                end
            elseif item.alpha then
                key:SetAlpha(item.alpha)
                item.alpha = nil
            end
        end
    end
end

local function RefreshTimers(changed)
    for _, timer in ipairs(timers) do
        local id = timer.slot:GetID()
        if not changed or id == changed then
            timer.binding:SetEnabled(false)
            timer.text:SetText("")
            local duration = id > 0 and GetTotemDuration(id)
            if duration then
                timer.binding:SetDuration(duration)
                timer.binding:SetEnabled(true)
            end
        end
    end
end

local function OnBarUpdated()
    if timing then RefreshTimers() end
end

local function Style(visible)
    if visible ~= showing then
        if visible and not buttons then Build() end
        if buttons then
            for _, item in ipairs(buttons) do item.face:SetShown(visible) end
        end
        showing = visible
    end
    local hide = visible and not S.Get("totemBarKeys")
    if hide ~= hidingKeys then
        hidingKeys = hide
        if hide then
            events:RegisterEvent("UPDATE_BINDINGS")
        else
            events:UnregisterEvent("UPDATE_BINDINGS")
        end
        if buttons then RefreshKeys() end
    end
    local track = visible and S.Get("totemBarTimers")
    if track == timing then return end
    timing = track
    if track then
        if not timers then BuildTimers() end
        if #timers == 0 then return end
        if not hooked and type(_G[BAR_UPDATE]) == "function" then
            hooksecurefunc(BAR_UPDATE, OnBarUpdated)
            hooked = true
        end
        if not hooked then
            events:RegisterEvent("UPDATE_MULTI_CAST_ACTIONBAR")
            events:RegisterEvent("PLAYER_ENTERING_WORLD")
        end
        events:RegisterEvent("PLAYER_TOTEM_UPDATE")
        RefreshTimers()
    elseif timers then
        events:UnregisterEvent("PLAYER_TOTEM_UPDATE")
        if not hooked then
            events:UnregisterEvent("UPDATE_MULTI_CAST_ACTIONBAR")
            events:UnregisterEvent("PLAYER_ENTERING_WORLD")
        end
        for _, timer in ipairs(timers) do
            timer.binding:SetEnabled(false)
            timer.text:SetText("")
        end
    end
end

local function ApplyScale(visible)
    if not visible and not baseScale then return end
    local current = bar:GetScale()
    if not visible then
        if current == appliedScale and current ~= baseScale then bar:SetScale(baseScale) end
        baseScale, appliedScale = nil, nil
        return
    end
    if current ~= appliedScale then baseScale = current end
    local scale = tonumber(S.Get("totemBarScale")) or 1
    local low, high = St.SCALE_RANGE[1] * St.PERCENT_SCALE, St.SCALE_RANGE[2] * St.PERCENT_SCALE
    local target = baseScale * math.max(low, math.min(high, scale))
    if current ~= target then bar:SetScale(target) end
    appliedScale = bar:GetScale()
end

local Apply

local function OnEvent(_, event, slot)
    if event == "PLAYER_REGEN_ENABLED" then
        Apply()
    elseif event == "UPDATE_BINDINGS" then
        RefreshKeys()
    elseif event == "PLAYER_TOTEM_UPDATE" then
        RefreshTimers(slot)
    else
        RefreshTimers()
    end
end

Apply = function()
    local enabled = S.Get("enabled") and S.Get("totemBar") and select(2, UnitClass("player")) == "SHAMAN"
    if not enabled and not bar then
        if events then events:UnregisterEvent("PLAYER_REGEN_ENABLED") end
        return
    end
    local frame = bar or _G.MultiCastActionBarFrame
    if not frame or frame:IsForbidden() then return end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    bar = frame
    local visible = enabled and not S.Get("totemBarHidden")
    Style(visible)
    ApplyScale(visible)
    if enabled and not visible then
        if not mouse then
            baseAlpha = bar:GetAlpha()
            mouse = {}
            Silence(bar)
            bar:SetAlpha(0)
        end
    else
        Reveal()
    end
    if not enabled then bar = nil end
end

local function OnChange(key)
    if OPTIONS[key] then Apply() end
end

local function Visible()
    return not S.Get("totemBarHidden")
end

S.OnChange(OnChange)
ns.OnApply(Apply)

ns.Shared.Settings.Page("QoL/Combat", S):Card({
    id = "totemBar", name = "Totem Bar", order = 31, switch = "totemBar",
    help = "Style the shaman totem bar and track each active element.",
    rows = {
        { key = "totemBarHidden", label = "Hide Totem Bar", toggle = true,
          help = "Hide the bar and let clicks pass through while keeping your keybinds." },
        { key = "totemBarScale", label = "Scale", slider = St.SCALE_RANGE, unit = "%", scale = St.PERCENT_SCALE,
          needs = Visible, why = HIDDEN },
        { key = "totemBarKeys", label = "Show Keybinds", toggle = true, needs = Visible, why = HIDDEN,
          help = "Show the keys assigned in the Totem Bar section of Key Bindings." },
        { key = "totemBarTimers", label = "Show Totem Timers", toggle = true, needs = Visible, why = HIDDEN,
          help = "Show time left below each element, even when you switch pages." },
    },
})
