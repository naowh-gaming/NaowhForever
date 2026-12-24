-- Loads the Bags module's Grid (NaowhForever_Bags/View/Grid.lua) against fake bags and checks the free slots the
-- footers and the folded Empty count use: a plain bag's and the reagent bag's empty slots count, and a profession,
-- ammo or soul bag's don't, since most items can't go in them.
-- Run from the repo root: lua Tools/regression/test-bags-free-slots.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local REAGENT_BAG = 5
local MINING, QUIVER, SOUL = 1024, 1, 4
local bags = {
    [0] = { free = 0, family = 0 },
    [1] = { free = 2, family = MINING },
    [2] = { free = 3, family = 0 },
    [3] = { free = 1, family = QUIVER },
    [4] = { free = 5, family = SOUL },
    [REAGENT_BAG] = { free = 4, family = 0 },
}

local B = { C = { REAGENT_BAG = REAGENT_BAG }, Settings = { Get = function() end }, Button = {},
    Themes = { OnChange = function() end } }
local env = setmetatable({
    _G = { NaowhForever = { Bags = B } },
    C_Container = {
        GetContainerNumSlots = function() return 0 end,
        GetContainerNumFreeSlots = function(bag)
            local b = bags[bag]
            if b then return b.free, b.family end
        end,
    },
}, { __index = _G })
setfenv(assert(loadfile("NaowhForever_Bags/View/Grid.lua")), env)()
local Grid = B.Grid

Check("a full plain bag has no free slots", Grid.Free(0) == 0)
Check("a mining bag's empty slots don't count", Grid.Free(1) == 0)
Check("a plain bag's empty slots count", Grid.Free(2) == 3)
Check("a quiver's empty slots don't count", Grid.Free(3) == 0)
Check("a soul bag's empty slots don't count", Grid.Free(4) == 0)
Check("the reagent bag's empty slots count", Grid.Free(REAGENT_BAG) == 4)
bags[REAGENT_BAG].family = nil
Check("and count when the game gives it no family", Grid.Free(REAGENT_BAG) == 4)
bags[REAGENT_BAG].family = MINING
Check("a mining bag's in the reagent bag's slot don't", Grid.Free(REAGENT_BAG) == 0)
Check("a bag the game doesn't know has none", Grid.Free(9) == 0)

print(("PASS bags free slots: %d checks"):format(checks))
