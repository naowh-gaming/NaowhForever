-- Loads Tooltip Position (NaowhForever_QoL/Interface/TooltipPosition.lua) against a stub GameTooltip and the game's
-- default anchor, and checks: Default hooks and registers nothing; At Cursor puts a default-anchored tooltip at the
-- cursor in and out of combat; Hybrid puts it at the cursor out of combat and at the game's own spot in combat,
-- moving an open tooltip when combat starts or ends without clearing it; the hold key moves an open tooltip to the
-- game's spot and back out of combat and does nothing in combat; a tooltip placed by its owner is never moved; it
-- works with the Tooltips card's switch off; a tooltip at the cursor hides where the game would fade it; a forbidden
-- owner and a secret point are left alone; and it stands down in the Gamepad interface style.
-- Run from the repo root: lua Tools/regression/test-tooltip-position.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local SPOT = { "BOTTOMRIGHT", "EditModeSpot", "BOTTOMRIGHT", -20, 80 }
local settings = { enabled = true, tooltipDisplay = false, tooltipPosition = "default", tooltipHoldKey = "none" }
local combat, shift, ctrl, alt = false, false, false, false
local hooks, frames = 0, {}
local gamepad, secret = false, {}
local function Owner(name, forbidden) return { name = name, IsForbidden = function() return forbidden == true end } end
local UNIT = Owner("unit")

local GameTooltip = { shown = false, lines = 0, scripts = {} }
function GameTooltip:SetOwner(owner, anchor)
    assert(type(owner) ~= "table" or not owner:IsForbidden() or anchor == "ANCHOR_NONE", "owned to a forbidden frame")
    self.owner, self.anchor, self.lines, self.point = owner, anchor, 0, nil
end
function GameTooltip:SetAnchorType(anchor) self.anchor = anchor end
function GameTooltip:ClearAllPoints() self.point = nil end
function GameTooltip:SetPoint(...) self.point = { ... } end
function GameTooltip:GetPoint() if self.point then return unpack(self.point) end end
function GameTooltip:IsForbidden() return false end
function GameTooltip:FadeOut() self.fading = true end
function GameTooltip:IsShown() return self.shown end
function GameTooltip:HookScript(name, fn) self.scripts[name] = fn end
function GameTooltip:AddLine() self.lines = self.lines + 1 end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end

local env = {}
function env.GameTooltip_SetDefaultAnchor(tooltip, parent)
    tooltip:SetOwner(parent, "ANCHOR_NONE")
    tooltip:ClearAllPoints()
    tooltip:SetPoint(unpack(SPOT))
end
function env.hooksecurefunc(t, k, fn)
    hooks = hooks + 1
    if type(t) == "string" then t, k, fn = env, t, k end
    local old = t[k]
    t[k] = function(...) old(...) fn(...) end
end
function env.CreateFrame()
    local f = { events = {} }
    function f:SetScript(_, fn) self.onEvent = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterAllEvents() self.events = {} end
    frames[#frames + 1] = f
    return f
end
env.issecretvalue = function(value) return value ~= nil and secret[value] == true end
env.InCombatLockdown = function() return combat end
env.IsShiftKeyDown = function() return shift end
env.IsControlKeyDown = function() return ctrl end
env.IsAltKeyDown = function() return alt end
env.GameTooltip = GameTooltip

local apply
local S = { Get = function(k) return settings[k] end }
function S.Set(k, v) settings[k] = v end
local ns = { QoLSettings = S, OnApply = function(fn) apply = fn end,
    GamepadStandDown = function() return gamepad end }
env._G = { NaowhForever = ns }
setmetatable(env, { __index = _G })
local chunk = assert(loadfile("NaowhForever_QoL/Interface/TooltipPosition.lua"))
setfenv(chunk, env)
chunk()

local function Set(k, v) S.Set(k, v) end
local function Hover(owner)
    GameTooltip.fading = nil
    env.GameTooltip_SetDefaultAnchor(GameTooltip, owner or UNIT)
    GameTooltip:AddLine("Name")
    GameTooltip:Show()
end
local function Fire(event)
    local f = frames[1]
    if f.events[event] then f.onEvent(f, event) end
end
local function AtSpot()
    local p = GameTooltip.point
    return GameTooltip.anchor == "ANCHOR_NONE" and p ~= nil and p[2] == SPOT[2] and p[4] == SPOT[4] and p[5] == SPOT[5]
end
local function AtCursor() return GameTooltip.anchor == "ANCHOR_CURSOR" end

-- Default: nothing hooked, nothing registered, the game's spot.
local setHooks = hooks
apply()
Hover()
Check("Default hooks nothing and makes no frame", hooks == setHooks and #frames == 0)
Check("Default leaves the tooltip at the game's spot", AtSpot())
GameTooltip:Hide()

-- At Cursor, with the Tooltips card's switch off.
Set("tooltipPosition", "cursor")
Hover()
Check("At Cursor puts the tooltip at the cursor, with the card's switch off", AtCursor() and GameTooltip.owner == UNIT)
Check("At Cursor listens for no events", next(frames[1].events) == nil)
GameTooltip:Hide()
combat = true
Hover()
Check("At Cursor stays at the cursor in combat", AtCursor())
GameTooltip:Hide()
combat = false

GameTooltip:SetOwner("bag item", "ANCHOR_RIGHT")
GameTooltip:Show()
Check("a tooltip that sets its own anchor is left alone", GameTooltip.anchor == "ANCHOR_RIGHT")
GameTooltip:Hide()

Hover()
GameTooltip:FadeOut()
Check("a tooltip at the cursor hides at once instead of fading there", not GameTooltip.shown)
GameTooltip:SetOwner("bag item", "ANCHOR_RIGHT")
GameTooltip:Show()
GameTooltip:FadeOut()
Check("a tooltip placed by its owner still fades", GameTooltip.shown and GameTooltip.fading)
GameTooltip:Hide()
Hover(Owner("nameplate aura", true))
Check("a forbidden owner's tooltip stays at the game's spot", AtSpot())
GameTooltip:Hide()

-- Hybrid: cursor out of combat, the game's spot in combat, moved while open.
Set("tooltipPosition", "hybrid")
Check("Hybrid listens for combat starting and ending", frames[1].events.PLAYER_REGEN_DISABLED
    and frames[1].events.PLAYER_REGEN_ENABLED and not frames[1].events.MODIFIER_STATE_CHANGED)
Hover()
Check("Hybrid is at the cursor out of combat", AtCursor())
combat = true
Fire("PLAYER_REGEN_DISABLED")
Check("combat starting moves an open tooltip to the game's spot and keeps it", AtSpot() and GameTooltip.lines == 1)
combat = false
Fire("PLAYER_REGEN_ENABLED")
Check("combat ending moves it back to the cursor and keeps it", AtCursor() and GameTooltip.lines == 1)
GameTooltip:Hide()
combat = true
Fire("PLAYER_REGEN_DISABLED")
Hover()
Check("a tooltip opened in combat opens at the game's spot", AtSpot())
GameTooltip:Hide()
combat = false
Fire("PLAYER_REGEN_ENABLED")

GameTooltip:SetOwner("window", "ANCHOR_BOTTOM")
GameTooltip:Show()
combat = true
Fire("PLAYER_REGEN_DISABLED")
Check("combat starting never moves a tooltip placed by its owner", GameTooltip.anchor == "ANCHOR_BOTTOM")
combat = false
Fire("PLAYER_REGEN_ENABLED")
GameTooltip:Hide()

combat = true
Fire("PLAYER_REGEN_DISABLED")
Hover()
GameTooltip:FadeOut()
combat = false
Fire("PLAYER_REGEN_ENABLED")
Check("a tooltip fading at the game's spot stays there when combat ends", GameTooltip.shown and AtSpot())
GameTooltip:Hide()
secret.hidden = true
local readable = SPOT[1]
SPOT[1] = "hidden"
Hover()
SPOT[1] = readable
combat = true
Fire("PLAYER_REGEN_DISABLED")
Check("a secret point is never used: the last readable one is", AtSpot() and GameTooltip.point[1] == readable)
combat = false
Fire("PLAYER_REGEN_ENABLED")
GameTooltip:Hide()

-- The hold key, only in Hybrid and only out of combat.
Set("tooltipHoldKey", "shift")
Check("a hold key listens for modifier changes", frames[1].events.MODIFIER_STATE_CHANGED)
Hover()
shift = true
Fire("MODIFIER_STATE_CHANGED")
Check("holding the key moves an open tooltip to the game's spot and keeps it", AtSpot() and GameTooltip.lines == 1)
shift = false
Fire("MODIFIER_STATE_CHANGED")
Check("letting go moves it back to the cursor", AtCursor() and GameTooltip.lines == 1)
GameTooltip:Hide()
shift = true
Hover()
Check("a tooltip opened with the key held opens at the game's spot", AtSpot())
shift = false
Fire("MODIFIER_STATE_CHANGED")
Check("and goes to the cursor when the key is let go", AtCursor())
combat = true
Fire("PLAYER_REGEN_DISABLED")
shift = true
Fire("MODIFIER_STATE_CHANGED")
shift = false
Fire("MODIFIER_STATE_CHANGED")
Check("in combat the key does nothing", AtSpot())
combat = false
Fire("PLAYER_REGEN_ENABLED")
GameTooltip:Hide()
ctrl = true
Hover()
Check("another key isn't the hold key", AtCursor())
ctrl = false
GameTooltip:Hide()

Set("tooltipPosition", "cursor")
Check("At Cursor drops the combat and key events", next(frames[1].events) == nil)
shift = true
Hover()
Check("and ignores the hold key", AtCursor())
shift = false
GameTooltip:Hide()

-- Back to Default: no events, and the hooks do nothing.
Set("tooltipPosition", "default")
Hover()
Check("back on Default, nothing is registered and the game's spot is kept", next(frames[1].events) == nil and AtSpot())
GameTooltip:Hide()
Set("tooltipPosition", "cursor")
Set("enabled", false)
Hover()
Check("with QoL off the tooltip stays at the game's spot", AtSpot())

GameTooltip:Hide()
gamepad = true
Set("enabled", true)
Hover()
Check("in the Gamepad interface style too", AtSpot())

print(("PASS tooltip position: %d checks"):format(checks))
