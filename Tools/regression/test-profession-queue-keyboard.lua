-- Run with Lua 5.1 from the repository root: the Crafting Queue never keeps the keyboard. On a druid
-- its Start button holds a secure /cancelform layer, which makes the window protected, and the game
-- refuses EnableKeyboard and SetPropagateKeyboardInput from addon code on a protected frame: the
-- window then kept every key, so no keybind, chat or movement key worked while it was open. The real
-- shared window, druid layer and queue window run here against frames that refuse as the game does.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local NOTHING = function() end
local WHITE = { r = 1, g = 1, b = 1 }

local function World(class)
    local state = { class = class, combat = false, refused = 0 }
    local frames, timers = {}, {}
    local Frame
    local METHODS = {}

    local function Visible(f)
        while f do
            if rawget(f, "shown") == false then return false end
            f = rawget(f, "parent")
        end
        return true
    end

    local function Protected(f)
        if rawget(f, "secure") then return true end
        for _, child in ipairs(frames) do
            if rawget(child, "parent") == f and Protected(child) then return true end
        end
        return false
    end

    -- A shown or hidden frame runs OnShow or OnHide on itself and on every child it shows or hides.
    local function Tell(f, script)
        if rawget(f, "shown") == false and script == "OnShow" then return end
        if f.scripts[script] then f.scripts[script](f) end
        for _, child in ipairs(frames) do
            if rawget(child, "parent") == f and rawget(child, "shown") ~= false then Tell(child, script) end
        end
    end

    function METHODS.SetScript(f, script, fn)
        f.scripts[script] = fn
        if script == "OnKeyDown" and fn then f.keyboard = true end
    end
    function METHODS.GetScript(f, script) return f.scripts[script] end
    function METHODS.HookScript(f, script, fn)
        local old = f.scripts[script]
        f.scripts[script] = old and function(...) old(...); fn(...) end or fn
    end
    function METHODS.EnableKeyboard(f, on)
        if Protected(f) then state.refused = state.refused + 1 return end
        f.keyboard = on
    end
    function METHODS.SetPropagateKeyboardInput(f, on)
        if state.combat or Protected(f) then state.refused = state.refused + 1 return end
        f.propagate = on
    end
    function METHODS.RegisterEvent(f, event) f.events[event] = true end
    function METHODS.UnregisterAllEvents(f) f.events = {} end
    function METHODS.IsProtected(f) return Protected(f) end
    function METHODS.SetParent(f, parent) f.parent = parent end
    function METHODS.GetParent(f) return rawget(f, "parent") end
    function METHODS.SetWidth(f, w) f.w = w end
    function METHODS.SetSize(f, w, h) f.w, f.h = w, h end
    function METHODS.GetWidth(f) return rawget(f, "w") or 380 end
    function METHODS.GetHeight(f) return rawget(f, "h") or 24 end
    function METHODS.GetStringWidth() return 40 end
    function METHODS.GetUnboundedStringWidth() return 40 end
    function METHODS.GetFrameLevel() return 1 end
    function METHODS.IsEnabled() return true end
    function METHODS.CreateTexture(f) return Frame(f) end
    function METHODS.CreateMaskTexture(f) return Frame(f) end
    function METHODS.CreateFontString(f) return Frame(f) end
    function METHODS.IsShown(f) return rawget(f, "shown") ~= false end
    function METHODS.Show(f)
        if rawget(f, "shown") ~= false then return end
        f.shown = true
        if Visible(f) then Tell(f, "OnShow") end
    end
    function METHODS.Hide(f)
        if rawget(f, "shown") == false then return end
        local was = Visible(f)
        f.shown = false
        if was then Tell(f, "OnHide") end
    end
    function METHODS.SetShown(f, on) if on then f:Show() else f:Hide() end end

    local META = { __index = function(_, key)
        if METHODS[key] then return METHODS[key] end
        if type(key) == "string" and key:find("^%u") then return NOTHING end
    end }
    function Frame(parent, template)
        local f = setmetatable({ scripts = {}, events = {}, parent = parent,
            secure = template ~= nil and template:find("^Secure") ~= nil }, META)
        frames[#frames + 1] = f
        return f
    end

    local account = {}
    local ns = {
        FitPixels = function(_, fit) fit(1) end,
        L = dofile("Tools/regression/locale_stub.lua").L,
        MEDIA = dofile("Tools/regression/core_media.lua"),
        GamepadStandDown = function() return false end,
        THEME = setmetatable({}, { __index = function() return WHITE end }),
        Color = function(_, text) return tostring(text) end,
        Font = function(parent) return Frame(parent) end,
        Solid = function(parent) return Frame(parent) end,
        Border = function(parent) return { SetColor = NOTHING, _frame = Frame(parent) } end,
        Button = function(parent, _, width, height, onClick)
            local b = Frame(parent)
            b:SetSize(width, height)
            b.label, b._border = Frame(b), { SetColor = NOTHING }
            b.scripts.OnClick = onClick
            return b
        end,
        AccentBorder = NOTHING, AllowOffscreen = NOTHING, SetButtonText = NOTHING, Tooltip = NOTHING,
        Hairline = NOTHING, PixelInset = NOTHING, PadWindow = NOTHING, OnApply = NOTHING,
        UIFontPath = function() return "font" end,
        UIScale = function() return 1 end,
        ThemeAlpha = function() return 1 end,
        AccountSettings = function() return account end,
        OpenOptionsWindow = NOTHING,
        Print = NOTHING,
    }
    local env = setmetatable({
        NaowhForever = ns,
        UIParent = Frame(),
        GameTooltip = Frame(), GameTooltip_Hide = NOTHING,
        CreateFrame = function(_, _, parent, template) return Frame(parent, template) end,
        CreateColor = function() return { SetRGBA = NOTHING } end,
        InCombatLockdown = function() return state.combat end,
        UnitClass = function() return "Class", state.class end,
        UnitFactionGroup = function() return "Alliance" end,
        hooksecurefunc = NOTHING,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        C_AddOns = { IsAddOnLoaded = function() return false end },
        Enum = { UITextureSliceMode = { Stretched = 1 } },
    }, { __index = _G })
    env._G = env

    -- What a shared window does with a key, as CloseOnEscape in Core/Options/Window.lua.
    ns.UI = {
        SlimScroll = function(parent) return Frame(parent) end,
        ModuleSettings = function() return { Get = NOTHING, OnChange = NOTHING } end,
        CloseOnEscape = function(self, key)
            if state.combat then return end
            self:SetPropagateKeyboardInput(key ~= "ESCAPE")
            if key ~= "ESCAPE" then return end
            self:Hide()
            timers[#timers + 1] = function()
                if not state.combat then self:SetPropagateKeyboardInput(true) end
            end
        end,
    }
    Load({ "Shared/Shared.lua", "Shared/Style.lua", "Shared/UI/Parts.lua", "Shared/UI/Panels.lua",
        "Shared/UI/Window.lua", "Shared/UI/Tabs.lua" }, env)

    local on = { enabled = true, shoppingList = true, craftQueue = true }
    ns.Professions = {
        Settings = { Get = function(key) return on[key] end, OnChange = NOTHING },
        CraftQueue = {
            Ordered = function() return {} end, Active = NOTHING, Running = NOTHING, Ready = NOTHING,
            EnableRuntime = NOTHING, Clear = NOTHING, Click = NOTHING, AddMissingToShopping = NOTHING,
        },
        Gather = {}, Text = {},
        Style = setmetatable({}, { __index = function(_, key) return key:find("RGB") and WHITE or 1 end }),
        Widgets = { EnableButton = NOTHING },
        CraftGatherView = { SetWidth = NOTHING },
        Window = { ShowFloating = function(window) window:Show() end },
    }
    Load({ "NaowhForever_Professions/UI/CancelForm.lua", "NaowhForever_Professions/UI/CraftQueue.lua" }, env)

    function state.Window()
        for _, f in ipairs(frames) do
            if rawget(f, "positionKey") == "craftQueueWindow" then return f end
        end
    end
    -- The first shown frame that takes the key and does not pass it on keeps it from the game.
    function state.Press(key)
        for i = #frames, 1, -1 do
            local f = frames[i]
            if rawget(f, "keyboard") and Visible(f) then
                if f.scripts.OnKeyDown then f.scripts.OnKeyDown(f, key) end
                if not rawget(f, "propagate") then return false end
            end
        end
        return true
    end
    function state.NextFrame()
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
    end
    function state.Combat(started)
        local event = started and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
        if not started then state.combat = false end
        for _, f in ipairs(frames) do
            if f.events[event] then f.scripts.OnEvent(f, event) end
        end
        state.combat = started
    end
    state.ns, state.Frame = ns, Frame
    return state
end

for _, class in ipairs({ "WARRIOR", "DRUID" }) do
    local w = World(class)
    local who = class:lower() .. ": "
    w.ns.OpenCraftQueue()
    local window = w.Window()
    check(who .. "the queue opens", window and window:IsShown())
    check(who .. "only a druid's window is protected", window:IsProtected() == (class == "DRUID"))
    check(who .. "a movement key reaches the game with the queue open", w.Press("W"))
    check(who .. "so does Enter, which opens chat", w.Press("ENTER"))
    check(who .. "nothing was asked of a protected frame", w.refused == 0)

    check(who .. "Escape is kept from the game", not w.Press("ESCAPE"))
    check(who .. "and closes the queue", not window:IsShown())
    w.NextFrame()

    w.Combat(true)
    w.ns.OpenCraftQueue()
    check(who .. "opened again in combat, keys still reach the game", window:IsShown() and w.Press("W"))
    w.Combat(false)
    check(who .. "and after combat", w.Press("W"))
end

for _, class in ipairs({ "WARRIOR", "DRUID" }) do
    local w = World(class)
    w.combat = true
    w.ns.OpenCraftQueue()
    check(class:lower() .. ": first opened in combat, it does not take the keyboard", w.Press("W"))
end

local w = World("WARRIOR")
local targeting = true
local window = w.Frame()
window.shown = false
w.ns.Shared.Parts.KeysLayer(window, function() return targeting end)
w.Frame(window, "SecureActionButtonTemplate")
window:Show()
check("while an item cursor is up, Escape goes to the game and the window stays",
    window:IsProtected() and w.Press("ESCAPE") and window:IsShown())
targeting = false
check("without one Escape closes the window", not w.Press("ESCAPE") and not window:IsShown())

print(checks .. " profession queue keyboard checks passed")
