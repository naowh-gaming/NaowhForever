-- Run with Lua 5.1 from the repository root: the mouse's Back button presses a window's return link
-- (Parts.MouseBack), as in a web browser. The real shared parts and window run here on frames that
-- show and hide as the game's do: a child is visible only while its parents are, and OnShow and OnHide
-- run on every frame whose visibility changed. Checks which link a press takes, that a press outside
-- the window, on another one or begun elsewhere does nothing, and that nothing listens while no return
-- link shows.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local NOTHING = function() end
local WHITE = { r = 1, g = 1, b = 1 }
local BACK, DOWN, UP = "Button4", "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP"

local frames, focus = {}, nil
local Frame
local METHODS = {}

function METHODS.IsShown(f) return rawget(f, "shown") ~= false end
function METHODS.IsVisible(f)
    while f do
        if not f:IsShown() then return false end
        f = rawget(f, "parent")
    end
    return true
end
local function Change(f, shown)
    if f:IsShown() == shown then return end
    local before = {}
    for i, frame in ipairs(frames) do before[i] = frame:IsVisible() end
    f.shown = shown
    for i = 1, #before do
        local frame = frames[i]
        local now = frame:IsVisible()
        if now ~= before[i] then
            local script = frame.scripts[now and "OnShow" or "OnHide"]
            if script then script(frame) end
        end
    end
end
function METHODS.Show(f) Change(f, true) end
function METHODS.Hide(f) Change(f, false) end
function METHODS.SetShown(f, shown) Change(f, shown and true or false) end
function METHODS.SetScript(f, script, fn) f.scripts[script] = fn end
function METHODS.HookScript(f, script, fn)
    local old = f.scripts[script]
    f.scripts[script] = old and function(...) old(...); fn(...) end or fn
end
function METHODS.Click(f) if f.scripts.OnClick then f.scripts.OnClick(f, "LeftButton") end end
function METHODS.RegisterEvent(f, event) f.events[event] = true end
function METHODS.UnregisterEvent(f, event) f.events[event] = nil end
function METHODS.GetParent(f) return rawget(f, "parent") end
function METHODS.IsForbidden(f) return rawget(f, "forbidden") == true end
function METHODS.IsProtected() return false end
function METHODS.GetPropagateKeyboardInput() return true end
function METHODS.GetWidth() return 380 end
function METHODS.GetHeight() return 24 end
function METHODS.GetStringWidth() return 40 end
function METHODS.GetFrameLevel() return 1 end
function METHODS.GetEffectiveScale() return 1 end
function METHODS.CreateTexture(f) return Frame(f) end
function METHODS.CreateMaskTexture(f) return Frame(f) end
function METHODS.CreateFontString(f) return Frame(f) end

local META = { __index = function(_, key)
    if METHODS[key] then return METHODS[key] end
    if type(key) == "string" and key:find("^%u") then return NOTHING end
end }
function Frame(parent)
    local f = setmetatable({ scripts = {}, events = {}, parent = parent }, META)
    frames[#frames + 1] = f
    return f
end

local screen = Frame()
local ns = {
    FitPixels = function(_, fit) fit(1) end,
    L = dofile("Tools/regression/locale_stub.lua").L,
    MEDIA = dofile("Tools/regression/core_media.lua"),
    GamepadStandDown = function() return false end,
    THEME = setmetatable({}, { __index = function() return WHITE end }),
    Color = function(_, text) return tostring(text) end,
    Font = function(parent) return Frame(parent) end,
    Solid = function(parent) return Frame(parent) end,
    Button = function(parent, _, _, _, onClick)
        local button = Frame(parent)
        button.scripts.OnClick = function() onClick() end
        return button
    end,
    Border = function(parent) return { SetColor = NOTHING, _frame = Frame(parent) } end,
    AllowOffscreen = NOTHING, Hairline = NOTHING, PixelInset = NOTHING, PadWindow = NOTHING, OnApply = NOTHING,
    UIScale = function() return 1 end, UIFontPath = function() return "font" end,
    ThemeAlpha = function() return 1 end,
    AccountSettings = function() return {} end,
    UI = { CloseOnEscape = NOTHING },
}
local env = setmetatable({
    NaowhForever = ns, UIParent = screen, GameTooltip = Frame(), GameTooltip_Hide = NOTHING,
    CreateFrame = function(_, _, parent) return Frame(parent) end,
    CreateColor = function() return { SetRGBA = NOTHING } end,
    GetMouseFoci = function() return { focus } end,
    InCombatLockdown = function() return false end,
    hooksecurefunc = NOTHING,
    C_AddOns = { IsAddOnLoaded = function() return false end },
    Enum = { UITextureSliceMode = { Stretched = 1 } },
}, { __index = _G })
env._G = env
Load({ "Shared/Shared.lua", "Shared/Style.lua", "Shared/UI/Parts.lua", "Shared/UI/Panels.lua",
    "Shared/UI/Window.lua" }, env)
local Parts = ns.Shared.Parts

local function Listening()
    local on = 0
    for _, f in ipairs(frames) do
        assert(f.events[DOWN] == f.events[UP], "the press and the release are heard together")
        if f.events[UP] then on = on + 1 end
    end
    return on
end
local function Mouse(event, over, button)
    focus = over
    for _, f in ipairs(frames) do
        if f.events[event] then return f.scripts.OnEvent(f, event, button or BACK) end
    end
end
local function Press(over, button)
    Mouse(DOWN, over, button)
    Mouse(UP, over, button)
end

local function Window()
    local window = Parts.Window(400, 300, "testWindow")
    Parts.TitleBar(window, "Test", "", "Test")
    window.row = Frame(Frame(window))
    return window
end

check("nothing listens before a window is made", Listening() == 0)
local journal, other = Window(), Window()
local presses = 0
journal.home = Parts.Link(journal, function(link) presses = presses + 1; link:Hide() end, true)
journal.home:Hide()
Parts.MouseBack(journal.home)
check("nor while the windows are closed", Listening() == 0)
journal:Show()
other:Show()
check("nor while they show no return link", Listening() == 0)

journal.home:Show()
check("a return link showing listens, once", Listening() == 1)
Press(journal.row, "LeftButton")
Press(journal.row, "Button5")
check("only the Back button presses it", presses == 0)
Press(other.row)
Press(nil)
Press(screen)
local hidden = Frame(journal)
hidden.forbidden = true
Press(hidden)
check("not over another window, the world or a frame the game keeps from addons", presses == 0)
Press(journal.row)
check("over a row deep in its window it does", presses == 1 and not journal.home:IsShown())
check("and with no link left nothing listens", Listening() == 0)

local backs, options = 0, Frame(screen)
other:Hide()
journal:Hide()
Parts.OpenWithBack(function() journal:Show() end, options, function() backs = backs + 1 end, "Back to Settings")
journal.home:Show()
Press(journal.row)
check("one press takes one step: the page's own link first", presses == 2 and backs == 0 and journal:IsShown())
Press(journal)
check("then the window's, back to where it was opened from", backs == 1 and not journal:IsShown())
check("which closed the window, so nothing listens", Listening() == 0)

journal:Show()
journal.home:Show()
journal:Hide()
check("a window closed with its link showing stops listening", Listening() == 0)
journal:Show()
check("and listens again when it opens", Listening() == 1)

presses = 0
journal:Hide()
Mouse(DOWN, screen)
journal:Show()
Mouse(UP, journal.row)
check("a key on the button that opens the window does not go back on its release", presses == 0)
other:Show()
Mouse(DOWN, other.row)
Mouse(UP, journal.row)
check("nor does a press begun on another window", presses == 0)
Mouse(DOWN, journal.row)
journal:Hide()
journal:Show()
Mouse(UP, journal.row)
check("nor one from before the window closed", presses == 0)
Press(journal.row)
check("a press and release on it still do", presses == 1)

local runs, runsShown = 0, false
journal.runs = Parts.Link(journal, function() runs = runs + 1; runsShown = false end)
Parts.MouseBack(journal.runs, function(link) return link == journal.runs and runsShown end)
journal.home:Show()
Press(journal.row)
check("a button that is not a way back now is passed over", runs == 0 and presses == 2)
runsShown = true
journal.home:Show()
Press(journal.row)
check("and goes first while it is one", runs == 1 and presses == 2)
Parts.MouseBack(journal.home)
runsShown = true
Press(journal.row)
check("a link given again, as a pooled row's is on each draw, keeps its place", runs == 2 and presses == 2)

print(("test-mouse-back: %d checks passed"):format(checks))
