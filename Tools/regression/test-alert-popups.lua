-- Run with Lua 5.1 from the repository root: Move Alert Pop-ups (NaowhForever_QoL/Loot/AlertPopups.lua).
-- With it on, the game's column of pop-ups starts at our anchor, also while a roll popup is up and the game would start
-- it on that; a shop that took the pop-ups keeps them. Off by default, it builds nothing and hooks nothing, and turned
-- off again the game's own anchoring stands. Its box shows only in the HUD Editor.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local settings = { enabled = true, moveAlerts = false,
    moveAlertsPos = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 148 } }
local listeners, frames, hooks, movers = {}, {}, 0, {}
local card, unlocked

local function NewFrame()
    local f = { shown = true }
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:ClearAllPoints() self.point = nil end
    function f:SetPoint(point, rel, relPoint, x, y) self.point = { point, rel, relPoint, x, y } end
    function f:SetShown(on) self.shown = on and true or false end
    function f:IsShown() return self.shown end
    return f
end

local function At(frame, point, rel, relPoint, x, y)
    local p = frame.point
    return p and p[1] == point and p[2] == rel and p[3] == relPoint and p[4] == x and p[5] == y
end

local S = {}
function S.Get(k) return settings[k] end
function S.Set(k, v)
    settings[k] = v
    for _, fn in ipairs(listeners) do fn(k, v) end
end
function S.OnChange(fn) listeners[#listeners + 1] = fn end

local ns = { QoLSettings = S, UI = {} }
function ns.OnApply(fn) ns.Apply = fn end
function ns.ShowUnlockMode() unlocked = true end
function ns.HideUnlockMode() unlocked = false end
function ns.IsUnlockModeActive() return unlocked end
function ns.UI.AttachMover(frame, label, onMoved, page, feature)
    local mover = NewFrame()
    mover.shown = false
    movers[#movers + 1] = { frame = frame, label = label, save = onMoved, page = page, feature = feature }
    return mover
end
ns.Shared = { Settings = { Page = function(page)
    return { Card = function(_, spec) spec.page = page; card = spec end }
end } }

-- The game's alert column: a subsystem that is a frame of its own (the roll popups) is stacked on while it is up, one
-- with a pool anchors each of its pop-ups on the one before.
local function Pool()
    local pool = { active = {} }
    function pool:GetNextActive(current) return (next(self.active, current)) end
    return pool
end
local rolls, loot, recipes = NewFrame(), Pool(), Pool()
rolls.shown = false
local AlertFrame = { alertFrameSubSystems = { { anchorFrame = rolls }, { alertFramePool = loot }, { alertFramePool = recipes } } }
AlertFrame.baseAnchorFrame = AlertFrame
function AlertFrame:UpdateAnchors()
    local on = self.baseAnchorFrame
    for _, system in ipairs(self.alertFrameSubSystems) do
        if system.anchorFrame then
            if system.anchorFrame:IsShown() then on = system.anchorFrame end
        else
            for popup in pairs(system.alertFramePool.active) do
                popup:SetPoint("BOTTOM", on, "TOP", 0, 10)
                on = popup
            end
        end
    end
end

local UIParent = NewFrame()
local env = setmetatable({
    UIParent = UIParent, AlertFrame = AlertFrame,
    CreateFrame = function() local f = NewFrame(); frames[#frames + 1] = f; return f end,
    hooksecurefunc = function(t, name, post)
        hooks = hooks + 1
        local orig = t[name]
        t[name] = function(...) orig(...); post(...) end
    end,
}, { __index = _G })
env._G = env
env.NaowhForever = ns
setfenv(assert(loadfile("NaowhForever_QoL/Loot/AlertPopups.lua")), env)()

check("its switch is on the loot card", card.page == "QoL/Loot & Items" and card.into == "lootTrade"
    and #card.rows == 1 and card.rows[1].key == "moveAlerts" and card.rows[1].toggle)
check("off, it builds and hooks nothing", #frames == 0 and hooks == 0)
ns.Apply()
check("off, applying a profile builds nothing either", #frames == 0 and hooks == 0)

local first = NewFrame()
loot.active[first] = true
AlertFrame:UpdateAnchors()
check("off, the game's spot stands", At(first, "BOTTOM", AlertFrame, "TOP", 0, 10))

S.Set("moveAlerts", true)
local anchor = frames[1]
check("on, one anchor at the game's usual spot", #frames == 1 and At(anchor, "BOTTOM", UIParent, "BOTTOM", 0, 148))
check("its box opens the loot card", movers[1].label == "Alert Pop-ups" and movers[1].page == "QoL/Loot & Items"
    and movers[1].feature == "QoL/Loot & Items:lootTrade")
check("no box outside the HUD Editor", not anchor.mover.shown)
AlertFrame:UpdateAnchors()
check("the first pop-up starts at the anchor", At(first, "BOTTOM", anchor, "BOTTOM", 0, 0))

rolls.shown = true
AlertFrame:UpdateAnchors()
check("also while a roll popup is up", At(first, "BOTTOM", anchor, "BOTTOM", 0, 0))

local recipe = NewFrame()
recipes.active[recipe] = true
AlertFrame:UpdateAnchors()
check("a later pop-up keeps its place on the first", At(first, "BOTTOM", anchor, "BOTTOM", 0, 0)
    and At(recipe, "BOTTOM", first, "TOP", 0, 10))
loot.active[first] = nil
AlertFrame:UpdateAnchors()
check("the first one gone, the next takes the anchor", At(recipe, "BOTTOM", anchor, "BOTTOM", 0, 0))
recipes.active[recipe] = nil
AlertFrame:UpdateAnchors()
rolls.shown = false

local shop = NewFrame()
AlertFrame.baseAnchorFrame = shop
loot.active[first] = true
AlertFrame:UpdateAnchors()
check("a shop that took the pop-ups keeps them", At(first, "BOTTOM", shop, "TOP", 0, 10))
AlertFrame.baseAnchorFrame = AlertFrame

ns.ShowUnlockMode()
check("the HUD Editor shows its box", anchor.mover.shown)
local spot = { point = "CENTER", relPoint = "TOPLEFT", x = 200, y = -90 }
anchor:SetPoint("CENTER", UIParent, "TOPLEFT", 200, -90)
movers[1].save(spot)
check("a drag is saved and left where it was dropped", settings.moveAlertsPos == spot
    and At(anchor, "CENTER", UIParent, "TOPLEFT", 200, -90))
ns.HideUnlockMode()
check("closing the editor hides it", not anchor.mover.shown)

settings.moveAlertsPos = { point = "CENTER", relPoint = "CENTER", x = 5, y = 6 }
ns.Apply()
check("another profile's spot is used at once", At(anchor, "CENTER", UIParent, "CENTER", 5, 6))

local hooked = hooks
S.Set("moveAlerts", false)
AlertFrame:UpdateAnchors()
check("turned off, the game's spot is back", At(first, "BOTTOM", AlertFrame, "TOP", 0, 10))
ns.ShowUnlockMode()
check("and there is no box to move", not anchor.mover.shown)
S.Set("moveAlerts", true)
check("turned on in the editor, the box shows, with nothing built or hooked twice", anchor.mover.shown
    and #frames == 1 and hooks == hooked)
S.Set("enabled", false)
AlertFrame:UpdateAnchors()
check("QoL off leaves the pop-ups to the game", not anchor.mover.shown and At(first, "BOTTOM", AlertFrame, "TOP", 0, 10))

print(checks .. " alert pop-up checks passed")
