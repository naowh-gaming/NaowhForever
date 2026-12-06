-- Run with Lua 5.1 from the repository root: Favorites at the Top lists the learned favourites in their own group first.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end
local function Noop() end
local EMPTY = {}

local CATEGORIES = {
    [10] = { name = "Smelting", uiOrder = 1 },
    [20] = { name = "Transmutes", uiOrder = 2 },
    [30] = { name = "Elixirs", uiOrder = 3 },
}
local RECIPES = {
    { recipeID = 101, name = "Alpha", categoryID = 10 },
    { recipeID = 102, name = "Bravo", categoryID = 10 },
    { recipeID = 201, name = "Charlie", categoryID = 20 },
    { recipeID = 202, name = "Delta", categoryID = 20 },
    { recipeID = 301, name = "Echo", categoryID = 30 },
    { recipeID = 302, name = "Foxtrot", categoryID = 30 },
}
local PROFIT = { [101] = 10, [102] = 5, [202] = 30, [301] = 40, [302] = 50 }
local starred = { [101] = true, [201] = true, [202] = true, [302] = true }

local ids, infoOf = {}, {}
for i, r in ipairs(RECIPES) do
    r.learned = true
    ids[i] = r.recipeID
    infoOf[r.recipeID] = r
end

local db = {}
local defaults = { favoritesOnTop = false, recipeFinder = false, skillUpChances = false, craftProfit = false,
    craftProfitList = false, craftROI = false, sortSkillUps = false, sortProfit = false, sortROI = false,
    filterFavorite = false }
local S = {}
function S.DB() return db end
function S.Get(key)
    if db[key] == nil then return defaults[key] end
    return db[key]
end
function S.Set(key, value) db[key] = value end

local W = { query = "", linked = false }
local P = {
    Settings = S,
    State = W,
    Recipes = { OutputItem = function(id) return id end, Craftable = function() return 1 end, Request = Noop,
        Reagents = function() return EMPTY end, ItemName = Noop },
    Prices = { ProfitShown = function() return true end, RecipeProfit = function(id) return PROFIT[id] end },
    SkillUps = {},
    Auctions = { Ready = function() return true end, Count = function() return 0 end },
    Favorites = { Is = function(info) return starred[info.recipeID or info.spell] == true end },
}
local env = setmetatable({
    NaowhForever = { L = function(text) return text end, Professions = P },
    C_Item = { GetItemInfo = Noop },
    C_TradeSkillUI = {
        GetAllRecipeIDs = function() return ids end,
        GetRecipeInfo = function(id) return infoOf[id] end,
        GetCategoryInfo = function(id) return CATEGORIES[id] end,
    },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
env._G = env
Load({ "NaowhForever_Professions/Filters.lua", "NaowhForever_Professions/Entries.lua" }, env)
local Entries, Filters = P.Entries, P.Filters
local list = Entries.list

local function Listed()
    Entries.Build()
    local out = {}
    for i, e in ipairs(list) do
        out[i] = e.cat and ("#" .. e.cat.name) or e.recipe.name
    end
    return table.concat(out, ",")
end

local function Head(name)
    for _, e in ipairs(list) do
        if e.cat and e.cat.name == name then return e.cat end
    end
end

Entries.Collect()

local BEFORE = "#Learned,#Smelting,Alpha,Bravo,#Transmutes,Charlie,Delta,#Elixirs,Echo,Foxtrot"
Check("off, the list is as it was before Favorites at the Top", Listed() == BEFORE)
Check("off, there is no Favorites header", not Head("Favorites"))

db.favoritesOnTop = true
Check("on, the favourites head the list in category order, each once, and leave their categories",
    Listed() == "#Favorites,Alpha,Charlie,Delta,Foxtrot,#Learned,#Smelting,Bravo,#Elixirs,Echo")
Check("on, the group's header is top level and counts its recipes",
    list[1].cat.name == "Favorites" and not list[1].cat.sub and list[1].cat.count == 4)
Check("on, a category of only favourites is gone", not Head("Transmutes"))
Check("on, Learned's count leaves the favourites out", Head("Learned").count == 2)

W.linked = true
Check("in a linked view there is no group", Listed() == BEFORE)
W.linked = false

W.query = "charlie"
Check("a search narrows the group to the favourite it matches", Listed() == "#Favorites,Charlie")
W.query = ""

Filters.Set("filterFavorite", true)
Check("with the Favorites filter the group holds every listed recipe and there is no Learned header",
    Listed() == "#Favorites,Alpha,Charlie,Delta,Foxtrot")
Filters.Set("filterFavorite", false)

Listed()
Entries.Toggle(list[1].cat)
Check("collapsing the group saves it under its own key", db.profFavoritesCollapsed == true)
Check("collapsed, the header stays and its rows go",
    Listed() == "#Favorites,#Learned,#Smelting,Bravo,#Elixirs,Echo" and Entries.IsCollapsed(list[1].cat))
Entries.Toggle(list[1].cat)
Check("opening it again shows its rows", db.profFavoritesCollapsed == false and Listed():find("^#Favorites,Alpha"))

db.craftProfit, db.craftProfitList, db.sortProfit = true, true, true
Check("sorted by profit, the group comes first in profit order, then the Highest Profit header",
    Listed() == "#Favorites,Foxtrot,Delta,Alpha,Charlie,#Highest Profit,Echo,Bravo")
Check("sorted, the view's header counts only the rest", Head("Highest Profit").count == 2)
db.favoritesOnTop = false
Check("sorted and off, the view is as it was", Listed() == "#Highest Profit,Foxtrot,Echo,Delta,Alpha,Bravo,Charlie")
db.favoritesOnTop = true
db.craftProfit, db.craftProfitList, db.sortProfit = false, false, false

W.selectedID = nil
Listed()
Check("with nothing selected the first favourite is chosen", W.selectedID == 101)
W.selectedID = 301
Listed()
Check("a selected recipe below the group stays selected", W.selectedID == 301)
starred[301] = true
Listed()
Check("starring it moves it into the group and keeps it selected", W.selectedID == 301 and list[5].recipe.name == "Echo")
starred[301] = nil

print(("PASS profession favorites on top: %d checks"):format(checks))
