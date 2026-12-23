-- Loads the Top Bar's tooltips (NaowhForever_QoL/TopBar/UI/Tooltips.lua) against a stub GameTooltip and checks
-- where they open: below a bar in the top half of the screen and above one in the bottom half, so a bar at the
-- bottom never has its tooltips over its own buttons, for the bar's own tooltips and a broker's. The FPS / MS readout
-- hangs under the bar, so its tooltip opens above the bar itself.
-- Run from the repo root: lua Tools/regression/test-topbar-tooltips.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local SCREEN_H = 1080
local anchor, point
local function noop() end
local GameTooltip = setmetatable({
    SetOwner = function(_, _, where) anchor, point = where, nil end,
    SetPoint = function(_, ...) point = { ... } end,
    GetScale = function() return 1 end,
}, { __index = function() return noop end })

local broker = { OnTooltipShow = noop }
local TB = {
    Settings = { Get = function() return 100 end },
    C = { HEARTHSTONE = 6948, PERCENT = 100, ROUND = 0.5 },
    Style = {},
    Info = { FmtCD = tostring, Lockouts = function() return {} end },
    Look = { Tone = function() return 1, 1, 1 end, Accent = function() return 1, 1, 1 end },
    LDB = function() return { GetDataObjectByName = function() return broker end } end,
}
local ns = { TopBar = TB, L = function(s) return s end }
local env = setmetatable({
    _G = { NaowhForever = ns },
    GameTooltip = GameTooltip,
    UIParent = { GetHeight = function() return SCREEN_H end, GetEffectiveScale = function() return 1 end },
    C_Item = { GetItemNameByID = noop },
    C_Container = { GetItemCooldown = function() return 0, 0 end },
    GetBindLocation = noop,
    date = os.date,
}, { __index = _G })
local chunk = assert(loadfile("NaowhForever_QoL/TopBar/UI/Tooltips.lua"))
setfenv(chunk, env)
chunk()
local Tooltips = TB.Tooltips

local function Owner(y) return { GetCenter = function() return 500, y end, GetEffectiveScale = function() return 1 end } end
local top, bottom = Owner(SCREEN_H - 10), Owner(10)

Tooltips.Clock(top)
Check("a bar at the top opens its tooltips below it", anchor == "ANCHOR_BOTTOM")
Tooltips.Clock(bottom)
Check("a bar at the bottom opens its tooltips above it", anchor == "ANCHOR_TOP")
Tooltips.Broker(top, "x")
Check("a broker's tooltip opens below a bar at the top", anchor == "ANCHOR_BOTTOM")
Tooltips.Broker(bottom, "x")
Check("and above a bar at the bottom", anchor == "ANCHOR_TOP")

local bar = {}
bottom.under = bar
Tooltips.Clock(bottom)
Check("under a bar at the bottom, a tooltip opens above the bar", anchor == "ANCHOR_NONE" and point[1] == "BOTTOM"
    and point[2] == bar and point[3] == "TOP")
top.under = bar
Tooltips.Clock(top)
Check("under a bar at the top, it opens below", anchor == "ANCHOR_BOTTOM" and point == nil)

print(("PASS top bar tooltips: %d checks"):format(checks))
