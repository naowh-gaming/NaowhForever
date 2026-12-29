-- Run with Lua 5.1 from the repository root: a left-click on an Up Next row picks the item on the panel and searches
-- its listings, a click on it again searches again, and neither ever puts it in Blizzard's Sell tab, which would
-- taint the bags' right-click.

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local Page = dofile("Tools/regression/market_sell_page.lua")
local Stack, COMMODITY, ITEM = Page.Stack, Page.COMMODITY, Page.ITEM

local ORE, GEAR = 2770, 9999
local t = Page.Setup({ bags = { [0] = { Stack(ORE, 20), Stack(GEAR, 1, { hyperlink = "item:9999:a" }) } },
    status = { [ORE] = COMMODITY, [GEAR] = ITEM }, scan = { [ORE] = 500 }, vendor = { [ORE] = 5, [GEAR] = 2000 } })
local Sell = t.M.Sell
local posted = 0
function t.env.AuctionHouseFrame.SetPostItem() posted = posted + 1 end

local function Row(itemID)
    for _, row in ipairs(t.Rows()) do
        if row.kind == "item" and row.entry.itemID == itemID then return row end
    end
end

t.page.Show()
Check("the first item is picked on show", Sell.Focus().itemID == ORE)

t.docked = true
local searches = #t.searches
t.Click(Row(GEAR))
Check("a click with the panel showing picks the item on the panel", Sell.Focus().itemID == GEAR)
Check("and searches its listings", #t.searches == searches + 1)

t.ready = true
t.Click(Row(GEAR))
Check("the same item again searches again", #t.searches == searches + 2 and Sell.Focus().itemID == GEAR)
Check("and Blizzard's Sell tab is never handed it", posted == 0)

local form = t.env.AuctionHouseFrame.ItemSellFrame
local function Covers()
    for _, frame in ipairs(t.frames) do
        if frame.parent == t.env.AuctionHouseFrame and frame.widget == "Frame" and frame.shown then return true end
    end
    return false
end
Check("Blizzard's Sell form is left alone until a post", not Covers())
t.M.Post.onQuiet(form)
Check("a post covers it, so the emptied slot is not hovered or posted from", Covers())
t.M.Post.onQuiet(nil)
Check("and the cover goes when it takes another item", not Covers())

print("market sell to Blizzard: " .. checks .. " checks passed")
