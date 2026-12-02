-- Run with Lua 5.1 from the repository root: Minimap Buttons.
-- Off it builds nothing and touches no minimap button. On, every LibDBIcon button its addon shows is hidden
-- through the library (never moved or reparented) and kept hidden, and the flyout draws its own buttons from
-- their data objects; protected buttons and ones their addon hides (by db.hide or by hiding it itself) are left
-- alone, nothing is gathered or put back in combat, and switching off shows again only the buttons it took.
local NOTHING = function() end
local combat = false

local function Widget()
    local w = { scripts = {}, hooks = {}, events = {}, shown = true, points = 0 }
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:HookScript(name, fn) self.hooks[name] = self.hooks[name] or {}; table.insert(self.hooks[name], fn) end
    function w:RegisterEvent(e) self.events[e] = true end
    function w:UnregisterEvent(e) self.events[e] = nil end
    function w:Show() self.shown = true; for _, fn in ipairs(self.hooks.OnShow or {}) do fn(self) end end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:ClearAllPoints() self.points = 0 end
    function w:SetPoint() self.points = self.points + 1 end
    function w:SetSize(x, y) self.w, self.h = x, y end
    function w.CreateTexture()
        local t = { SetAllPoints = NOTHING }
        function t:SetTexture(f) self.file = f end
        function t:SetTexCoord(...) self.coords = { ... } end
        function t:SetVertexColor(r, g, b) self.rgb = { r, g, b } end
        return t
    end
    for _, m in ipairs({ "RegisterForClicks", "SetFrameStrata", "SetClampedToScreen", "EnableMouse" }) do w[m] = NOTHING end
    return w
end

local buttons, created = {}, nil
local function MinimapButton(name, opts)
    local b = Widget()
    b.dataObject = { icon = "icon-" .. name, OnClick = function(frame, mouse) b.clicked = { frame, mouse } end }
    b.db = opts and opts.db or {}
    if opts and opts.noDb then b.db = nil end
    b.protected = opts and opts.protected
    function b:IsProtected() return self.protected end
    buttons[name] = b
    return b
end
MinimapButton("Zeta")
MinimapButton("Alpha")
MinimapButton("Hidden", { db = { hide = true } })
MinimapButton("Secure", { protected = true })
MinimapButton("SelfHidden", { noDb = true })
buttons.Hidden.shown = false
buttons.SelfHidden.shown = false
local entered, left = {}, {}
buttons.Alpha.dataObject.OnTooltipShow = function(tip) tip.text = "Alpha" end
buttons.Alpha.dataObject.OnEnter = function() entered.Alpha = true end
buttons.Zeta.dataObject.OnTooltipShow = function(tip) tip.text = "Zeta" end
buttons.Zeta.dataObject.OnLeave = function() left.Zeta = true end

local libCalls = {}
local ICON = { tooltip = Widget() }
function ICON:GetButtonList() local t = {}; for n in pairs(buttons) do t[#t + 1] = n end; return t end
function ICON:GetMinimapButton(name) return buttons[name] end
function ICON:Hide(name) libCalls[#libCalls + 1] = "Hide " .. name; buttons[name]:Hide() end
function ICON:Show(name) libCalls[#libCalls + 1] = "Show " .. name; buttons[name]:Show() end
function ICON.RegisterCallback(_, event, fn) assert(event == "LibDBIcon_IconCreated"); created = fn end
ICON.tooltip.SetOwner = NOTHING

local frames = {}
local settings = { enabled = true, minimapButtonsClose = 5 }
local setHooks = {}
local S = { Get = function(k) return settings[k] end }
local card, toggle
local timers = {}
local ns = {
    QoLSettings = S, Apply = NOTHING, THEME = { bg = {} }, L = function(s) return s end,
    Tooltip = NOTHING, Border = NOTHING,
    Solid = function() return { SetAllPoints = NOTHING } end,
    Shared = {
        Style = { BORDER_RGB = {}, BACKDROP_ALPHA = 1 },
        Parts = { LogoButton = function(_, onClick) toggle = Widget(); toggle.onClick = onClick; return toggle end },
        Settings = { Page = function() return { Card = function(_, c) card = c end } end },
    },
}
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end

local env = setmetatable({
    NaowhForever = ns,
    LibStub = function(name) assert(name == "LibDBIcon-1.0"); return ICON end,
    CreateFrame = function() local f = Widget(); frames[#frames + 1] = f; return f end,
    InCombatLockdown = function() return combat end,
    Minimap = Widget(),
    C_Timer = { NewTimer = function(seconds, fn)
        local t = { seconds = seconds, fn = fn }
        function t:Cancel() self.cancelled = true end
        timers[#timers + 1] = t
        return t
    end },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    hooksecurefunc = function(t, _, fn) if t == S then setHooks[#setHooks + 1] = fn end end,
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/Interface/MinimapButtons.lua"))
setfenv(chunk, env)
chunk()
local events, boot = frames[1], frames[2]

local function Set(k, v)
    settings[k] = v
    for _, fn in ipairs(setHooks) do fn(k) end
end

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

Case("the card has its own switch, off by default, with the close timer", function()
    assert(card and card.switch == "minimapButtons" and card.rows[1].key == "minimapButtonsClose")
    local f = assert(io.open("Core/Features.lua", "rb")):read("*a")
    assert(f:find("minimapButtons = false,", 1, true))
end)

Case("off: nothing built, no button touched", function()
    boot.scripts.OnEvent(boot, "PLAYER_LOGIN")
    assert(not toggle and #libCalls == 0 and buttons.Alpha.shown and buttons.Zeta.shown)
end)

Case("switched on in combat: waits for the end of combat", function()
    combat = true
    Set("minimapButtons", true)
    assert(not toggle and #libCalls == 0 and events.events.PLAYER_REGEN_ENABLED)
    combat = false
    events.scripts.OnEvent(events, "PLAYER_REGEN_ENABLED")
    assert(toggle and toggle.shown and not events.events.PLAYER_REGEN_ENABLED)
end)

Case("gathered: shown buttons hidden through the library, never moved", function()
    assert(not buttons.Alpha.shown and not buttons.Zeta.shown)
    assert(buttons.Alpha.points == 0 and buttons.Zeta.points == 0)
    for _, call in ipairs(libCalls) do assert(call == "Hide Alpha" or call == "Hide Zeta", call) end
end)

Case("protected buttons and ones their addon hides are left alone", function()
    assert(buttons.Secure.shown and not buttons.Secure.hooks.OnShow and not buttons.Hidden.hooks.OnShow)
    assert(not buttons.SelfHidden.hooks.OnShow)
end)

Case("kept hidden when the library or its addon shows it again", function()
    buttons.Alpha:Show()
    assert(not buttons.Alpha.shown)
end)

Case("a button made later is gathered too", function()
    local late = MinimapButton("Late")
    created("LibDBIcon_IconCreated", late, "Late")
    assert(not late.shown)
end)

local bar
local function proxyOf(button)
    for i = 4, #frames do if frames[i].object == button.dataObject then return frames[i] end end
end
Case("the flyout lists the gathered buttons by name and draws their icons", function()
    toggle.onClick()
    bar = frames[3]
    assert(bar.shown and #timers == 0)
    local proxies = {}
    for i = 4, #frames do if frames[i].shown and frames[i].icon then proxies[#proxies + 1] = frames[i] end end
    assert(#proxies == 3, #proxies)
    assert(proxies[1].object == buttons.Alpha.dataObject and proxies[1].icon.file == "icon-Alpha")
    assert(proxies[3].object == buttons.Zeta.dataObject)
    proxies[1].scripts.OnClick(proxies[1], "RightButton")
    assert(buttons.Alpha.clicked[1] == proxies[1] and buttons.Alpha.clicked[2] == "RightButton")
end)

Case("a button's tooltip comes before its OnEnter, and leaving always hides it", function()
    local alpha, zeta = proxyOf(buttons.Alpha), proxyOf(buttons.Zeta)
    alpha.scripts.OnEnter(alpha)
    assert(ICON.tooltip.shown and ICON.tooltip.text == "Alpha" and not entered.Alpha)
    alpha.scripts.OnLeave(alpha)
    zeta.scripts.OnEnter(zeta)
    assert(ICON.tooltip.shown and ICON.tooltip.text == "Zeta")
    zeta.scripts.OnLeave(zeta)
    assert(not ICON.tooltip.shown and left.Zeta)
end)

Case("the mouse on the flyout holds it open; leaving starts the close timer", function()
    bar.scripts.OnEnter(bar)
    for _, t in ipairs(timers) do assert(t.cancelled) end
    bar.scripts.OnLeave(bar)
    local last = timers[#timers]
    assert(not last.cancelled and last.seconds == 5)
    last.fn()
    assert(not bar.shown)
end)

Case("switched off: every gathered button shown again through the library", function()
    libCalls = {}
    Set("minimapButtons", false)
    assert(buttons.Alpha.shown and buttons.Zeta.shown and buttons.Late.shown and not toggle.shown)
    assert(not buttons.Hidden.shown and not buttons.SelfHidden.shown)
    for _, call in ipairs(libCalls) do assert(call ~= "Show SelfHidden" and call ~= "Show Hidden", call) end
    buttons.Alpha:Hide()
    buttons.Alpha:Show()
    assert(buttons.Alpha.shown)
end)

print(count .. " minimap-buttons checks passed")
