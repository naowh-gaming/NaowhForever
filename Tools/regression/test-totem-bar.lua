-- TotemBar.lua: exercise the visible buttons, hidden input and combat transitions.
local settings = { enabled = true, totemBarScale = 1.25, totemBarKeys = true, totemBarTimers = true }
local class, combat, apply, changed, events, card = "SHAMAN", false
local bindings, keys, onUpdated = {}, {}, nil
local reads = 0
local Frame = {}
Frame.__index = Frame
local function New(parent)
    local f = setmetatable({ children = {}, alpha = 0.8, scale = 1, registered = {} }, Frame)
    if parent then table.insert(parent.children, f) end
    return f
end

function Frame:IsForbidden() return false end
function Frame:GetChildren() return unpack(self.children) end
function Frame:GetID() return self.id end
function Frame:GetAlpha() return self.alpha end
function Frame:GetScale() return self.scale end
function Frame:IsMouseClickEnabled() return self.click end
function Frame:IsMouseMotionEnabled() return self.motion end
function Frame:SetMouseClickEnabled(v) assert(not combat); self.click = v end
function Frame:SetMouseMotionEnabled(v) assert(not combat); self.motion = v end
function Frame:EnableMouse(v) assert(not combat); self.click, self.motion = v, v end
function Frame:SetAlpha(v) assert(not combat); self.alpha = v end
function Frame:SetScale(v) assert(not combat); self.scale = v end
function Frame:SetShown(v) self.shown = v end
function Frame:SetText(v) self.text = v end
function Frame:SetScript(_, fn) self.fire = fn end
function Frame:RegisterEvent(name) self.registered[name] = true end
function Frame:UnregisterEvent(name) self.registered[name] = nil end
function Frame:SetEnabled(v) self.enabled = v end
function Frame:SetDuration(v) self.duration = v end
local function Ignore() end
Frame.SetFontString, Frame.SetFormatter, Frame.SetExpiredText, Frame.SetZeroDurationText = Ignore, Ignore, Ignore, Ignore
Frame.SetPoint = Ignore

local bar = New()
bar.click, bar.motion = true, true
local page = New(bar)
local button = New(page)
button.HotKey, button.click, button.motion = New(), true, false
local slot = New(bar)
slot.id = 3
local env = setmetatable({
    MultiCastActionBarFrame_Update = Ignore,
    MultiCastActionBarFrame = bar, MultiCastActionButton5 = button, MultiCastSlotButton1 = slot,
    UnitClass = function() return "", class end,
    InCombatLockdown = function() return combat end,
    CreateFrame = function(_, _, parent)
        assert(not parent or not combat)
        local f = New(parent)
        if not parent then events = f end
        return f
    end,
    GetBindingKey = function(k) return keys[k] end,
    hooksecurefunc = function(name, callback)
        assert(name == "MultiCastActionBarFrame_Update" and not onUpdated)
        onUpdated = callback
    end,
    GetTotemDuration = function(id) assert(id > 0); reads = reads + 1; return "duration" .. id end,
    C_DurationUtil = { CreateDurationTextBinding = function()
        bindings[1] = New()
        return bindings[1]
    end },
    NaowhForever = {
        QoLSettings = { Get = function(k) return settings[k] end, OnChange = function(fn) changed = fn end },
        THEME = {}, OnApply = function(fn) apply = fn end, Border = function(parent) return { _frame = New(parent) } end,
        Font = function(parent) parent.label = New(); return parent.label end,
        Shared = {
            Style = { SCALE_RANGE = { 50, 150 }, PERCENT_SCALE = 0.01 },
            Parts = { ShortTime = Ignore },
            Settings = { Page = function() return { Card = function(_, value) card = value end } end },
        },
    },
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_QoL/Combat/TotemBar.lua")), env)()
apply()
assert(card.switch == "totemBar" and not events)
class, settings.totemBar = "MAGE", true
apply()
assert(not events)
class, combat = "SHAMAN", true
apply()
assert(events.registered.PLAYER_REGEN_ENABLED and not bindings[1])
settings.totemBar = false
changed("totemBar")
assert(not next(events.registered))
combat, settings.totemBar = false, true
apply()
apply()
assert(bar.scale == 1.25 and #button.children == 1 and button.HotKey.alpha == 0.8 and reads == 1)
assert(bindings[1].enabled and bindings[1].duration == "duration3")
slot.id = 0
onUpdated()
assert(not bindings[1].enabled)
slot.id = 2
onUpdated()
events:fire("PLAYER_TOTEM_UPDATE", 1)
assert(bindings[1].enabled and bindings[1].duration == "duration2")
keys["CLICK MultiCastActionButton5:LeftButton"] = "F5"
assert(not events.registered.UPDATE_BINDINGS and button.HotKey.alpha == 0.8)
settings.totemBarKeys, settings.totemBarTimers = false, false
apply()
assert(button.HotKey.alpha == 0 and not bindings[1].enabled and events.registered.UPDATE_BINDINGS)
keys["CLICK MultiCastActionButton5:LeftButton"] = nil
events:fire("UPDATE_BINDINGS")
assert(button.HotKey.alpha == 0.8, "unbound button keeps its range indicator")
local before = reads
onUpdated()
assert(reads == before and not bindings[1].enabled)
bar.alpha = 0.65
settings.totemBarKeys, settings.totemBarTimers = true, true
apply()
combat, settings.totemBarHidden = true, true
changed("totemBarHidden")
assert(bar.alpha == 0.65 and events.registered.PLAYER_REGEN_ENABLED)
combat = false
events:fire("PLAYER_REGEN_ENABLED")
assert(not button.click and not bar.motion and bar.alpha == 0 and not bindings[1].enabled)
assert(not next(events.registered))
settings.enabled = false
apply()
assert(button.click and not button.motion and bar.motion and bar.alpha == 0.65)
assert(bar.scale == 1 and button.HotKey.alpha == 0.8 and not button.children[1].shown)
bar.scale = 0.9
settings.enabled = true
apply()
assert(bar.scale == 0.9 and bar.alpha == 0)
settings.totemBarHidden = false
apply()
assert(bar.scale == 1.125 and bar.alpha == 0.65 and bindings[1].enabled)
combat = true
settings.totemBar = false
apply()
settings.totemBar = true
settings.totemBarScale = 1
apply()
combat = false
events:fire("PLAYER_REGEN_ENABLED")
assert(bar.scale == 0.9 and events.registered.PLAYER_TOTEM_UPDATE)
-- A change by the layout owner while the feature is active becomes the new baseline.
bar.scale = 0.8
settings.totemBarScale = 1.25
apply()
assert(bar.scale == 1, "scale follows the current layout")
bar.scale = 0.75
settings.totemBar = false
apply()
assert(bar.scale == 0.75, "disable leaves a newer layout alone")
onUpdated()
assert(not next(events.registered) and not bindings[1].enabled)
-- If the client lacks the shared update function the bar must still load.
env.MultiCastActionBarFrame_Update = nil
settings.totemBar = true
setfenv(assert(loadfile("NaowhForever_QoL/Combat/TotemBar.lua")), env)()
apply()
assert(events.registered.UPDATE_MULTI_CAST_ACTIONBAR and events.registered.PLAYER_ENTERING_WORLD)
slot.id = 4
events:fire("UPDATE_MULTI_CAST_ACTIONBAR")
assert(bindings[1].duration == "duration4")
settings.totemBarHidden = true
apply()
bar.alpha = 0.4
settings.totemBar = false
apply()
assert(bar.alpha == 0.4, "disable preserves a newer opacity")
assert(not next(events.registered))
print("test-totem-bar: passed")
