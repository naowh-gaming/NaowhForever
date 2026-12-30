-- ConjuredCard.lua: conjured supplies for a Mage or Warlock on the Buff Reminders page.
local ns = _G.NaowhForever

local A = ns.AuraBuffs
local S, C = A.Settings, A.Conjured
local Settings = ns.Shared and ns.Shared.Settings
if not Settings then return end
if A.OLD_COPY then return end

local ORDER = 15
local ITEMS = { { both = "Water and Food", water = "Water", food = "Food" }, { "both", "water", "food" } }
local STACKS, SHARDS, STOCK, SIZE = { 1, C.slots, 1 }, { 0, 32, 1 }, { 1, 120, 1 }, { 28, 64, 1 }
local OFF = ns.L("Turn on Buff Reminders")
local MANUAL = ns.L("Turn off Manual Placement Only")
local function NotManual() return not S.Get("conjuredManual") end
local function NotMage() return not C.mage end
local function NotWarlock() return C.mage or #C.types == 0 end

local function Summary(store)
    if #C.types == 0 then return ns.L("Mage or Warlock") end
    if not C.mage then return ns.L("Healthstone") end
    return ns.L(ITEMS[1][store.Get("conjuredItems")] or "Water and Food")
end

Settings.Page(A.PAGE, S):Card({
    id = "conjured", name = "Conjured Items", order = ORDER, switch = "conjured",
    help = "Mages and Warlocks can conjure supplies and add one stack per click to a group member's open trade.",
    summary = Summary,
    rows = {
        { key = "conjuredSolo", label = "Show While Solo", toggle = true, needs = A.Enabled, why = OFF,
          help = "Prepare supplies before grouping up." },
        { key = "conjuredItems", label = "Mage Supplies", choice = ITEMS, hidden = NotMage,
          help = "Shift-left-click a stocked icon outside trade to make more." },
        { key = "conjuredWater", label = "Water Stacks per Trade", slider = STACKS, hidden = NotMage,
          help = "Only full stacks count toward this limit." },
        { key = "conjuredFood", label = "Food Stacks per Trade", slider = STACKS, hidden = NotMage,
          help = "Water and food share six trade slots." },
        { key = "conjuredShards", label = "Warn Below Shards", slider = SHARDS, hidden = NotWarlock,
          help = "Disable creation below this many Soul Shards without blocking an existing stone." },
        { key = "conjuredAuto", label = "Fill Trades Automatically", toggle = true, needs = NotManual, why = MANUAL,
          help = "Adds your supplies when a trade with a group member opens. You still accept it yourself." },
        { key = "conjuredManual", label = "Manual Placement Only", toggle = true,
          help = "Show the bag slot to drag instead of adding an item on click." },
        { key = "conjuredAnnounce", label = "Announcement Menu", toggle = true,
          help = "Right-click outside trade to preview and choose Say, Raid or Copy." },
        { key = "conjuredStock", label = "Ready at Full Stacks", slider = STOCK, hidden = NotMage,
          help = "Show Stock ready and offer an announcement at this many stacks of one item." },
        { key = "conjuredSize", label = "Icon Size", slider = SIZE,
          help = "Move the Conjured Items row in the HUD Editor." },
    },
})
