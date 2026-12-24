-- Optional TSM integration, using the same link with and without its variant converter.
local api = {}
local env = setmetatable({ TSM_API = api, TSM_SOURCE = "dbminbuyout", ns = {},
    S = { Get = function() return "tsm" end } }, { __index = _G })

local function Price(file, name, after)
    local f = assert(io.open("NaowhForever_QoL/Loot/" .. file .. ".lua", "rb"))
    local source = f:read("*a")
    f:close()
    local first = assert(source:find("local function " .. name .. "(", 1, true))
    local last = assert(source:find(after, first, true))
    return setfenv(assert(loadstring(source:sub(first, last - 1) .. "return " .. name)), env)()
end

local each = Price("BagSpace", "AuctionEach", "local StackValue")
local unit = Price("LootFeed", "UnitPrice", "local function Kept(")
local calls = 0
function api.GetCustomPriceValue(source, item)
    calls = calls + 1
    assert(source == "dbminbuyout" and item == "i:12:variant")
    return 100
end
local function Fallback()
    assert(each(12, "item:12") == nil and unit("item:12", 33, false) == 33 and calls == 0)
end
Fallback()
api.ToItemString = function() error("bad link") end
Fallback()
api.ToItemString = function() return nil end
Fallback()
api.ToItemString = function(link) assert(link == "item:12"); return "i:12:variant" end
assert(each(12, "item:12") == 100 and unit("item:12", 33, false) == 100 and calls == 2)
print("PASS optional prices")
