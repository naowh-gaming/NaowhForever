-- Run with Lua 5.1 from the repository root: a left-click on an Up Next row with the panel showing puts the item in
-- Blizzard's Sell tab through SetPostItem, whose hook picks it on the panel, and a click on it again does so again;
-- with Full Window covering Blizzard's window it only picks the item.

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local Page = dofile("Tools/regression/market_sell_page.lua")
local Stack, COMMODITY, ITEM = Page.Stack, Page.COMMODITY, Page.ITEM

local ORE, GEAR = 2770, 9999
local t = Page.Setup({ bags = { [0] = { Stack(ORE, 20), Stack(GEAR, 1, { hyperlink = "item:9999:a" }) } },
    status = { [ORE] = COMMODITY, [GEAR] = ITEM }, scan = { [ORE] = 500 }, vendor = { [ORE] = 5, [GEAR] = 2000 } })
local Sell = t.M.Sell
local posted = {}
function t.env.AuctionHouseFrame:SetPostItem(location)
    posted[#posted + 1] = location
    t.page.PickLocation(location)
end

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
Check("a click with the panel showing goes to Blizzard's SetPostItem", #posted == 1)
Check("with the clicked item's bag slot", posted[1].bag == 0 and posted[1].slot == 2)
Check("which the hook picks on the panel", Sell.Focus().itemID == GEAR)
Check("and The Market searches its listings", #t.searches == searches + 1)

t.ready = true
t.Click(Row(GEAR))
Check("the same item again goes to SetPostItem again", #posted == 2 and Sell.Focus().itemID == GEAR)
Check("with a location of its own, as Blizzard's tab keeps it", posted[2] ~= posted[1])
Check("and The Market searches again", #t.searches == searches + 2)

t.docked = false
t.ready = true
t.Click(Row(ORE))
Check("with the panel not showing a click only picks the item", #posted == 2 and Sell.Focus().itemID == ORE)

print("market sell to Blizzard: " .. checks .. " checks passed")
