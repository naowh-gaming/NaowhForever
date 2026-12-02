-- Run with Lua 5.1 from the repository root: the star in the head of The Market's listings. It shows whether the item
-- is one of the auction house's own Favorites and a click adds or removes it there, under the key Blizzard's window
-- uses: a commodity's item ID, a bag item's whole key. A change made in Blizzard's window shows on the star. With the
-- Favorites full a star that is off is dimmed and does nothing, and with no Favorites to keep there is no star.

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local Page = dofile("Tools/regression/market_sell_page.lua")
local Stack, COMMODITY, ITEM = Page.Stack, Page.COMMODITY, Page.ITEM

local ORE, GEAR = 2770, 9999
local ON, OFF = "auctionhouse-icon-favorite", "auctionhouse-icon-favorite-off"

local t = Page.Setup({ bags = { [0] = { Stack(ORE, 20), Stack(GEAR, 1) } }, status = { [ORE] = COMMODITY, [GEAR] = ITEM },
    scan = { [ORE] = 500 }, vendor = { [ORE] = 5, [GEAR] = 20 }, equippable = { [GEAR] = true } })
t.page.Show()

local pane
for _, f in ipairs(t.frames) do
    if rawget(f, "mark") then pane = f end
end
local star = pane.star

local function Click()
    star.scripts.OnClick(star)
end

Check("the listings' head has a star, off for an item not in Favorites", star.shown and star.texture.atlas == OFF
    and star.alpha == 1)
star.scripts.OnEnter(star)
Check("its tooltip says what a click does", t.tips[1] == "Set Favorite")

Click()
Check("a click adds the commodity to the auction house's Favorites by its item ID", t.favourites[ORE .. ":0:0"]
    and star.texture.atlas == ON)
Check("and the tooltip turns to taking it off", t.tips[1] == "Remove Favorite")

t.favourites = {}
t.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
Check("taken off in Blizzard's window, the star turns off", star.texture.atlas == OFF)

t.favouritesFull = true
t.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
Check("with the Favorites full a star that is off is dimmed", star.alpha < 1)
Click()
Check("and a click adds nothing", next(t.favourites) == nil)
star.scripts.OnEnter(star)
Check("its tooltip says the Favorites are full", t.tips[1] == "Favorites full")

t.favourites[ORE .. ":0:0"] = true
t.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
Check("a favourite can still be taken off with the Favorites full", star.alpha == 1)
Click()
Check("and is", next(t.favourites) == nil)
t.favouritesFull = false

t.M.Sell.Pick("item:" .. GEAR)
t.Fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = GEAR })
Click()
Check("a piece of gear is kept under its bag item's whole key, not the level-free key Sell searches with",
    t.favourites[GEAR .. ":30:7"] and not t.favourites[GEAR .. ":0:0"] and star.texture.atlas == ON)

t.noFavourites = true
t.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
Check("with no Favorites to keep there is no star", not star.shown)

print("market favourite: " .. checks .. " checks passed")
