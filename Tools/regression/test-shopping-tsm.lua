-- Run with Lua 5.1 from the repository root: the Shopping List's Copy for TSM writes the materials to buy
-- as one TSM search, Name/exact/xCount joined by semicolons, leaving out a name that has not loaded.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local source = Read("NaowhForever_Professions/UI/ShoppingWindow.lua")
local entry = assert(source:match('\nlocal TSM_ENTRY = "([^"]+)"\n'))
local join = assert(source:match('\nlocal TSM_JOIN = "([^"]+)"\n'))
local first = assert(source:find("local function TsmSearch(", 1, true))
local last = assert(source:find("\nend\n", first, true))
local chunk = "local tsmParts = {}\n" .. source:sub(first, last + 4) .. "return TsmSearch"

local env = {
    TSM_ENTRY = entry, TSM_JOIN = join,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}
local fn = assert(loadstring(chunk))
setfenv(fn, setmetatable(env, { __index = _G }))
local TsmSearch = fn()

check("an empty list is an empty search", TsmSearch({}) == "")
check("one material is one exact search with its count",
    TsmSearch({ { item = 2589, qty = 20, name = "Linen Cloth" } }) == "Linen Cloth/exact/x20")
local materials = {
    { item = 2589, qty = 20, name = "Linen Cloth" },
    { item = 2592, qty = 5, name = "" },
    { item = 2320, qty = 5, name = "Coarse Thread" },
}
check("several are joined by semicolons, in list order, without the unnamed one",
    TsmSearch(materials) == "Linen Cloth/exact/x20;Coarse Thread/exact/x5")
check("a second copy does not keep the first one's parts",
    TsmSearch({ materials[3] }) == "Coarse Thread/exact/x5")

print(("shopping tsm: %d checks passed"):format(checks))
