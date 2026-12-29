-- Loads the bag window's Bag Worth line (NaowhForever_Bags/View/WorthBar.lua) against stub frames and a stub Market,
-- and checks: without The Market or with Bag Worth off it makes nothing and takes no room; on, it shows the total and
-- follows it; turning Bag Worth on or off lays the open window out again; and the line grows with Currency Size.
-- Run from the repo root: lua Tools/regression/test-bags-worth-bar.lua
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local made, refreshed, open, hovered, tips, on, total, tell = 0, 0, true, false, 0, false, 10, nil
local center = 900
local Region = {}
Region.__index = function(_, key) return Region[key] or (key:find("^%u") and noop) or nil end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:IsShown() return self.shown end
function Region:SetTextColor(r, g, b) self.color = r .. "," .. g .. "," .. b end
function Region:SetText(text) self.value = text end
function Region:SetPoint(point, _, y) self[point] = y end
function Region:SetHeight(height) self.height = height end
function Region:GetCenter() return center end
function Region:GetEffectiveScale() return 1 end
function Region:SetScript(name, fn) self[name] = fn end
local bar, themed
local left, side, out, size, drawn = 0, nil, nil, 12, nil
local B = { C = { BAG_PAD = 8, BAR_GAP = 4, WORTH_H = 22, WORTH_PAD = 4, LINE_SHARE = 1.2, MARK_SIZE = 11 }, Settings = { Get = function() return size end },
    Themes = { OnChange = function(fn) themed = fn end, Gold = function() return { r = 1, g = 0.5, b = 0 } end },
    Window = { IsShown = function() return open end, Refresh = function() refreshed = refreshed + 1 end } }
local ns = { Bags = B, Font = function() return setmetatable({}, Region) end, Shared = { Parts = { HudFont = function(_, _, points) drawn = points end } } }
setfenv(assert(loadfile("NaowhForever_Bags/View/WorthBar.lua")), setmetatable({ _G = { NaowhForever = ns },
    CreateFrame = function()
        made = made + 1
        bar = setmetatable({ shown = true }, Region)
        return bar
    end, UIParent = { GetCenter = function() return 500 end, GetEffectiveScale = function() return 1 end },
    GameTooltip = { IsOwned = function() return hovered end }, GameTooltip_Hide = noop }, { __index = _G }))()

check("without The Market there is no line", B.WorthBar.Update({}, 24) == 0 and made == 0)
ns.Market = { BagWorth = { On = function() return on end, Text = function() return "worth " .. total end,
    Point = function(_, anchor, x) tips, side, out = tips + 1, anchor, x end, Leave = function() left = left + 1 end, OnChange = function(fn)
        assert(not tell, "it listens once")
        tell = fn
    end } }
check("nor with Bag Worth off", B.WorthBar.Update({}, 24) == 0 and made == 0)
on = true
tell()
check("turned on, the open window is laid out again", refreshed == 1)
check("and the line takes its room above the footer", B.WorthBar.Update({}, 24) == 22 and bar.shown
    and bar.BOTTOMLEFT == 24 and bar.text.value == "worth 10")
check("in the gold's color", bar.text.color == "1,0.5,0")
total = 15
tell()
check("a new total is shown without a new layout", bar.text.value == "worth 15" and refreshed == 1 and tips == 0)
bar.text.value = nil
themed()
check("a new theme draws it again in its color", bar.text.value == "worth 15" and refreshed == 1)
hovered = true
tell()
check("and its open tooltip follows", tips == 1)
check("left of a window on the right of the screen, clear of its edge", side == "ANCHOR_LEFT" and out == -12)
center = 100
bar.OnEnter(bar)
check("and right of one on the left", side == "ANCHOR_RIGHT" and out == 12)
tips = 1
bar.OnLeave(bar)
check("moving off it, or closing the window, lets it go", left == 1 and bar.OnHide == bar.OnLeave)
open, total = false, 20
tell()
check("a closed window does nothing", bar.text.value == "worth 15" and refreshed == 1)
open, on = true, false
tell()
check("turned off, the window is laid out again without it", refreshed == 2 and B.WorthBar.Update({}, 24) == 0
    and not bar.shown and made == 1)
on = true
check("at the default Currency Size its text is a line of 15 in 22", B.WorthBar.Update({}, 20) == 22 and bar.height == 22
    and drawn == 12 and B.WorthBar.Line() == 15)
for points, height in pairs({ [8] = 22, [15] = 22, [16] = 24, [18] = 26, [28] = 38 }) do
    size = points
    check("it makes room for text of " .. points, B.WorthBar.Update({}, 20) == height and bar.height == height
        and drawn == points and B.WorthBar.Line() >= points)
end

print("PASS bags worth bar (" .. checks .. " checks)")
