-- Run with Lua 5.1 from the repository root: the Click Casting Button.
-- Off it builds nothing and listens to nothing; on, a secure button that runs the game's Click Casting slash
-- command shows under the spellbook while it is open, out of combat only, and is hidden and unanchored as combat starts.
-- Without the game's Click Casting command it builds nothing and its card says why.
local NOTHING = function() end
local frames = {}
local combat = false

local function Frame()
    local f = { scripts = {}, events = {}, shown = false, attrs = {} }
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterAllEvents() self.events = {} end
    frames[#frames + 1] = f
    return f
end

local settings = { enabled = true }
local setHooks = {}
local S = { Get = function(k) return settings[k] end }
local card, button, made
local gamepad = false
local ns = {
    GamepadStandDown = function() return gamepad end,
    GamepadWhy = function() if gamepad then return "gamepad" end end,
    QoLSettings = S,
    Apply = NOTHING,
    L = function(s) return s end,
    Tooltip = NOTHING,
    Shared = { Settings = { Page = function() return { Card = function(_, c) card = c end } end } },
}
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
function ns.Button(parent, text, w, h, onClick, template)
    made = (made or 0) + 1
    button = { template = template, attrs = {}, shown = false, points = 0, text = text, onClick = onClick }
    function button:SetFrameStrata() end
    function button:RegisterForClicks(...) self.clicks = { ... } end
    function button:SetAttribute(k, v) self.attrs[k] = v end
    function button:Show() assert(not combat, "shown in combat") self.shown = true end
    function button:Hide() assert(not combat, "hidden in combat") self.shown = false end
    function button:ClearAllPoints() assert(not combat, "moved in combat") self.points = 0 end
    function button:SetPoint(_, rel) assert(not combat, "moved in combat") self.points = self.points + 1 self.rel = rel end
    return button
end

local bookHooks = {}
local spellBook = { visible = false }
function spellBook:IsVisible() return self.visible end
function spellBook:HookScript(name, fn) bookHooks[name] = fn end
local playerSpells = { SpellBookFrame = spellBook }
local waiting

local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = Frame,
    InCombatLockdown = function() return combat end,
    SLASH_CLICKCASTING1 = "/clickcast",
    SlashCmdList = { CLICKCASTING = NOTHING },
    EventUtil = { ContinueOnAddOnLoaded = function(addon, fn) assert(addon == "Blizzard_PlayerSpells") waiting = fn end },
    hooksecurefunc = function(t, _, fn) if t == S then setHooks[#setHooks + 1] = fn end end,
}, { __index = _G })
env._G = env
local chunk = assert(loadfile("NaowhForever_QoL/Questing/ClickCasting.lua"))
setfenv(chunk, env)
chunk()
local events, boot = frames[1], frames[2]

local function Set(k, v)
    settings[k] = v
    for _, fn in ipairs(setHooks) do fn(k) end
end

local count = 0
local function Case(name, fn) fn(); count = count + 1; print("PASS " .. name) end

Case("the card has its own switch, and the switch starts off", function()
    assert(card and card.id == "clickCastButton" and card.switch == "clickCastButton")
    local f = assert(io.open("Core/Features.lua", "rb")):read("*a")
    assert(f:find("clickCastButton = false,", 1, true))
end)

Case("off: no events, no hook, no button", function()
    boot.scripts.OnEvent(boot, "PLAYER_LOGIN")
    assert(next(events.events) == nil and not waiting and not button)
end)

Case("the Gamepad interface style: switching on does nothing", function()
    gamepad = true
    Set("clickCastButton", true)
    assert(next(events.events) == nil and not waiting and not button)
    Set("clickCastButton", false)
    gamepad = false
end)

Case("the client has no Click Casting command: switching on does nothing, and the card says why", function()
    assert(card.switchWhy() == nil)
    env.SLASH_CLICKCASTING1 = nil
    Set("clickCastButton", true)
    assert(next(events.events) == nil and not waiting and not button)
    assert(card.switchWhy() == "Click Casting is not available in this client")
    Set("clickCastButton", false)
    env.SLASH_CLICKCASTING1 = "/clickcast"
    env.SlashCmdList.CLICKCASTING = nil
    Set("clickCastButton", true)
    assert(next(events.events) == nil and not waiting and not button and card.switchWhy())
    Set("clickCastButton", false)
    env.SlashCmdList.CLICKCASTING = NOTHING
end)

Case("on: waits for the spellbook, builds nothing while it is closed", function()
    Set("clickCastButton", true)
    assert(events.events.PLAYER_REGEN_DISABLED and events.events.PLAYER_REGEN_ENABLED and waiting)
    env.PlayerSpellsFrame = playerSpells
    waiting()
    assert(bookHooks.OnShow and bookHooks.OnHide and not button)
end)

Case("the spellbook opens: a secure button running the slash command, under it", function()
    spellBook.visible = true
    bookHooks.OnShow()
    assert(button and button.template == "SecureActionButtonTemplate" and button.onClick == nil)
    assert(button.attrs.type == "macro" and button.attrs.macrotext == "/clickcast" and button.attrs.useOnKeyDown == false)
    assert(button.shown and button.points == 1 and button.rel == playerSpells)
end)

Case("combat starts: hidden and unanchored before the lockdown", function()
    events.scripts.OnEvent(events, "PLAYER_REGEN_DISABLED")
    assert(not button.shown and button.points == 0)
    combat = true
end)

Case("the spellbook opened or closed in combat: left alone", function()
    bookHooks.OnHide()
    bookHooks.OnShow()
    assert(not button.shown)
end)

Case("combat ends with the spellbook open: back under it, built once", function()
    combat = false
    events.scripts.OnEvent(events, "PLAYER_REGEN_ENABLED")
    assert(button.shown and button.points == 1 and made == 1)
end)

Case("the spellbook closes: hidden", function()
    spellBook.visible = false
    bookHooks.OnHide()
    assert(not button.shown)
end)

Case("switched off with the spellbook open: hidden and events dropped", function()
    spellBook.visible = true
    bookHooks.OnShow()
    Set("clickCastButton", false)
    assert(not button.shown and next(events.events) == nil)
    bookHooks.OnShow()
    assert(not button.shown)
end)

print(count .. " click-casting checks passed")
