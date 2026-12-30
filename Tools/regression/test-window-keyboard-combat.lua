-- Run with Lua 5.1 from the repository root: a window first opened in combat leaves the keyboard to the
-- game. Setting OnKeyDown turns a frame's keyboard on, a frame keeps the keys it takes until it is told to
-- pass them on, and the game refuses SetPropagateKeyboardInput in combat: the bag window, made at login and
-- first opened in a fight, kept every key, so nothing moved the player until it was closed with the mouse.
-- The real shared window and menus run here against frames that refuse as the game does, and the options
-- windows' and the dialogs' own OnShow, cut from their files.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local NOTHING = function() end
local WHITE = { r = 1, g = 1, b = 1 }

local function World()
    local state = { combat = false, refused = 0 }
    local frames, timers, events = {}, {}, {}
    local Frame
    local METHODS = {}

    local function Protected(f)
        if rawget(f, "secure") then return true end
        for _, child in ipairs(frames) do
            if rawget(child, "parent") == f and Protected(child) then return true end
        end
        return false
    end
    local function Refused(refuse)
        if refuse then state.refused = state.refused + 1 end
        return refuse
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
        if not Refused(Protected(f)) then f.keyboard = on end
    end
    function METHODS.SetPropagateKeyboardInput(f, on)
        if not Refused(state.combat or Protected(f)) then f.propagate = on end
    end
    function METHODS.GetPropagateKeyboardInput(f) return rawget(f, "propagate") == true end
    function METHODS.IsProtected(f) return Protected(f) end
    function METHODS.RegisterEvent(f, event) events[f] = event end
    function METHODS.UnregisterEvent(f) events[f] = nil end
    function METHODS.GetParent(f) return rawget(f, "parent") end
    function METHODS.GetWidth() return 380 end
    function METHODS.GetHeight() return 24 end
    function METHODS.GetStringWidth() return 40 end
    function METHODS.GetFrameLevel() return 1 end
    function METHODS.GetEffectiveScale() return 1 end
    function METHODS.CreateTexture(f) return Frame(f) end
    function METHODS.CreateMaskTexture(f) return Frame(f) end
    function METHODS.CreateFontString(f) return Frame(f) end
    function METHODS.IsShown(f) return rawget(f, "shown") ~= false end
    function METHODS.Show(f)
        if f:IsShown() then return end
        f.shown = true
        if f.scripts.OnShow then f.scripts.OnShow(f) end
    end
    function METHODS.Hide(f)
        if not f:IsShown() then return end
        f.shown = false
        if f.scripts.OnHide then f.scripts.OnHide(f) end
    end

    local META = { __index = function(_, key)
        if METHODS[key] then return METHODS[key] end
        if type(key) == "string" and key:find("^%u") then return NOTHING end
    end }
    function Frame(parent, template)
        local f = setmetatable({ scripts = {}, parent = parent,
            secure = template ~= nil and template:find("^Secure") ~= nil }, META)
        frames[#frames + 1] = f
        return f
    end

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
        AllowOffscreen = NOTHING, Hairline = NOTHING, PixelInset = NOTHING, PadWindow = NOTHING, OnApply = NOTHING,
        UIScale = function() return 1 end, UIFontPath = function() return "font" end,
        ThemeAlpha = function() return 1 end,
        AccountSettings = function() return {} end,
        Print = NOTHING,
    }
    local env = setmetatable({
        NaowhForever = ns, UIParent = Frame(), GameTooltip = Frame(), GameTooltip_Hide = NOTHING,
        CreateFrame = function(_, _, parent, template) return Frame(parent, template) end,
        CreateColor = function() return { SetRGBA = NOTHING } end,
        InCombatLockdown = function() return state.combat end,
        hooksecurefunc = NOTHING,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        GetCursorPosition = function() return 0, 0 end,
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
        C_AddOns = { IsAddOnLoaded = function() return false end },
        Enum = { UITextureSliceMode = { Stretched = 1 } },
    }, { __index = _G })
    env._G = env

    -- What a shared window does with a key, as CloseOnEscape in Core/Options/Window.lua.
    ns.UI = { CloseOnEscape = function(self, key)
        if state.combat then return end
        if key == "ESCAPE" then
            self:Hide()
            self:SetPropagateKeyboardInput(false)
            timers[#timers + 1] = function()
                if not state.combat then self:SetPropagateKeyboardInput(true) end
            end
        else
            self:SetPropagateKeyboardInput(true)
        end
    end }
    Load({ "Shared/Shared.lua", "Shared/Style.lua", "Shared/UI/Parts.lua", "Shared/UI/Panels.lua",
        "Shared/UI/Window.lua" }, env)
    dofile("Tools/regression/menus.lua")(ns, env)

    -- The first shown frame that takes the key and does not pass it on keeps it from the game.
    function state.Press(key)
        for i = #frames, 1, -1 do
            local f = frames[i]
            if rawget(f, "keyboard") and f:IsShown() then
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
    function state.EndCombat()
        state.combat = false
        local due = {}
        for f, event in pairs(events) do
            if event == "PLAYER_REGEN_ENABLED" then due[#due + 1] = f end
        end
        for _, f in ipairs(due) do f.scripts.OnEvent(f, "PLAYER_REGEN_ENABLED") end
        return #due
    end
    -- A window with a key handler of its own, as the bags, the Journal and the Market set.
    function state.Window()
        local window = ns.Shared.Parts.Window(400, 300, "testWindow")
        window:SetScript("OnKeyDown", function(self, key) ns.UI.CloseOnEscape(self, key) end)
        return window
    end
    function state.Menu()
        return ns.ContextMenu(Frame(), function(_, root) root:CreateButton("Sort", NOTHING) end)
    end
    -- A frame made as the options windows and the dialogs are, with the file's real OnShow.
    function state.Own(path, first, last, name)
        local f = assert(io.open(path, "rb"))
        local source = f:read("*a"):gsub("\r\n", "\n")
        f:close()
        local from = assert(source:find(first, 1, true), first)
        local to = assert(source:find(last, from, true), last)
        local chunk = assert(loadstring(source:sub(from, to - 1) .. "\nreturn " .. name))
        setfenv(chunk, setmetatable({ ns = ns, wrappers = {}, shells = {}, FitMainWindow = NOTHING,
            LoadedNow = NOTHING, InvalidatePages = NOTHING, ShowPage = NOTHING, ShowModulePage = NOTHING,
            OnModalKeyDown = ns.UI.CloseOnEscape, OnModalHide = NOTHING, ModalFirst = NOTHING,
            ModalPanel = function(parent) return Frame(parent) end,
            nextModalLevel = 1, MODAL_LEVEL_CAP = 150, MODAL_LEVEL_BASE = 1, MODAL_LEVEL_STEP = 10,
            MODAL_PANEL_RAISE = 5 }, { __index = env }))
        return chunk()
    end
    function state.Options(first, last, name)
        local OnShow = state.Own("Core/Options/Window.lua", first, last, name)
        local window = Frame()
        window:SetScript("OnKeyDown", ns.UI.CloseOnEscape)
        window:Hide()
        window:SetScript("OnShow", OnShow)
        return window
    end
    function state.Modal()
        ns.UI.BeginReusableRows = NOTHING
        return state.Own("Core/Core.lua", "function ns.MakeModal(", "function ns.NewEditBox(", "nil") or ns.MakeModal(300, 200)
    end
    state.Own("Core/Core.lua", "do\nlocal keylessFrames = {}", "local nextModalLevel", "nil")
    state.Frame = Frame
    return state
end

do
    local w = World()
    local window = w.Window()
    check("made at login, the window stays closed", not window:IsShown())
    w.combat = true
    window:Show()
    check("first opened in combat, a movement key reaches the game", w.Press("W"))
    check("and so does Escape", w.Press("ESCAPE") and window:IsShown())
    window:Hide()
    window:Show()
    check("opened again in the same fight, keys still do", w.Press("W"))
    w.combat = false
    check("and after it", w.Press("W"))
    check("when Escape closes the window", not w.Press("ESCAPE") and not window:IsShown())
    check("with nothing the game refuses", w.refused == 0)
end

do
    local w = World()
    w.combat = true
    local window = w.Window()
    window:Show()
    check("made in combat too, as after a /reload in a fight, keys reach the game", w.Press("W"))
    w.EndCombat()
    check("still open when the fight ends, it closes on Escape", w.Press("W") and not w.Press("ESCAPE")
        and not window:IsShown())
    check("and stops listening for the end of a fight", w.EndCombat() == 0)
    check("with nothing the game refuses", w.refused == 0)
end

do
    local w = World()
    w.combat = true
    local window = w.Window()
    window:Show()
    window:Hide()
    w.EndCombat()
    window:Show()
    check("the next open out of combat takes Escape again", w.Press("W") and not w.Press("ESCAPE")
        and not window:IsShown())
    check("with nothing the game refuses", w.refused == 0)
end

do
    local w = World()
    local window = w.Window()
    window:Show()
    check("Escape closes it out of combat", not w.Press("ESCAPE") and not window:IsShown())
    w.combat = true
    w.NextFrame()
    window:Show()
    check("a fight that starts on that very press leaves the keys to the game", w.Press("W"))
end

do
    local w = World()
    w.combat = true
    local window = w.Window()
    w.Frame(window, "SecureActionButtonTemplate")
    window:Show()
    check("a protected window asks nothing of the game in combat", window:IsProtected() and w.refused == 0)
end

do
    local w = World()
    w.combat = true
    local menu = w.Menu()
    check("a menu first opened in combat leaves the keys to the game", menu.IsShown() and w.Press("W"))
    w.EndCombat()
    check("and closes on Escape once the fight ends", w.Press("W") and not w.Press("ESCAPE") and not menu.IsShown())
    check("with nothing the game refuses", w.refused == 0)
end

for label, Make in pairs({
    ["the options window"] = function(w)
        return w.Options("local function OnWindowShow(", "local function OnWindowHide(", "OnWindowShow")
    end,
    ["a module's options window"] = function(w)
        return w.Options("local function OnModuleWindowShow(", "local function OnModuleWindowHide(", "OnModuleWindowShow")
    end,
    ["a dialog"] = function(w) return w.Modal() end,
}) do
    local w = World()
    local window = Make(w)
    w.combat = true
    window:Show()
    check(label .. " first opened in combat leaves the keys to the game", w.Press("W"))
    w.EndCombat()
    check(label .. " closes on Escape once the fight ends", w.Press("W") and not w.Press("ESCAPE") and not window:IsShown())
    check(label .. " asks nothing the game refuses", w.refused == 0)
end

print(checks .. " window keyboard in combat checks passed")
