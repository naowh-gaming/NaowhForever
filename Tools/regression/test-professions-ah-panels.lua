-- Run with Lua 5.1 from the repository root: the edge the Professions panels at the auction house sit
-- beside: Blizzard's auction house window, or The Market's while it covers it. And Search AH: it sends
-- the search itself and changes nothing on Blizzard's window.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Frame()
    local f = { points = {} }
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, relative, relativePoint) self.points[#self.points + 1] = { point, relative, relativePoint } end
    function f:SetSize() end
    return f
end

local ah, market = Frame(), Frame()
local covering = false
local printed, sent, noted = {}, {}, {}
local ahShown, marketOn = true, true
local ns = { Professions = { Settings = {}, Recipes = {} }, L = function(text) return text end,
    Print = function(text) printed[#printed + 1] = text end, AuctionHouseShown = function() return ahShown end }
function ns.MarketAuctionWindow() if covering then return market end end
local MODES = { Buy = 1, ItemBuy = 2, CommoditiesBuy = 3, ItemSell = 4 }
local env = setmetatable({ CreateFrame = function() return Frame() end, UIParent = Frame(), AuctionHouseFrame = ah,
    AuctionHouseFrameDisplayMode = MODES,
    C_AuctionHouse = { SendBrowseQuery = function(query) sent[#sent + 1] = query end },
    Enum = { AuctionHouseFilter = { PoorQuality = 3, CommonQuality = 4, UncommonQuality = 5, RareQuality = 6,
        EpicQuality = 7, LegendaryQuality = 8 } } },
    { __index = _G })
env._G = env
env.NaowhForever = ns
local fn = assert(loadfile("NaowhForever_Professions/AuctionHouse.lua"))
setfenv(fn, env)
fn()
local AH = ns.Professions.AH

ns.AuctionWindowChanged()
local edge = AH.Edge()
check("with no panel placed yet, a change does nothing", edge ~= nil)
check("the panels sit beside Blizzard's auction house", #edge.points == 1 and edge.points[1][2] == ah
    and edge.points[1][3] == "TOPRIGHT")
covering = true
ns.AuctionWindowChanged()
check("beside The Market while it covers it", #edge.points == 1 and edge.points[1][2] == market)
check("on the same edge, so every panel anchored to it follows", AH.Edge() == edge)
covering = false
ns.AuctionWindowChanged()
check("and back beside Blizzard's when The Market steps aside", edge.points[1][2] == ah)
ns.MarketAuctionWindow = nil
check("without The Market, Blizzard's window", AH.Edge().points[1][2] == ah)

local function Side(right, shown)
    local f = Frame()
    f.shown, f.right = shown, right
    function f:IsShown() return self.shown end
    function f:GetRight() return self.right end
    function f:GetEffectiveScale() return 1 end
    function f:GetPoint() local p = self.points[1]; return p[1], p[2], p[3] end
    return f
end
check("with no panel beside the auction house, nothing reaches past it", ns.AuctionSideRight() == nil)
local list, deals, away = Side(1500, true), Side(1700, false), Side(1900, true)
list:SetPoint("TOPLEFT", AH.Edge(list), "TOPLEFT")
deals:SetPoint("TOPLEFT", AH.Edge(deals), "TOPLEFT")
away:SetPoint("TOPLEFT", AH.Edge(away), "TOPLEFT")
away:ClearAllPoints()
away:SetPoint("CENTER", env.UIParent, "CENTER")
check("the shown panels at the edge say how far right they reach, so a game window can open past them",
    ns.AuctionSideRight() == 1500)

local mode, alpha = MODES.Buy, 1
local function Refuse(name) return function() error("Search AH calls " .. name .. " on Blizzard's window") end end
ah.SearchBar = { SetSearchText = Refuse("SetSearchText"), StartSearch = Refuse("StartSearch") }
ah.SetDisplayMode, ah.SendBrowseQuery = Refuse("SetDisplayMode"), Refuse("SendBrowseQuery")
function ah:GetDisplayMode() return mode end
function ah:GetAlpha() return alpha end
function ah:GetBrowseSearchContext() return "browse" end
function ah:GetSortsForContext(context) return { context } end
ns.Market = { On = function() return marketOn end,
    Searches = { Note = function(search) noted[#noted + 1] = search end } }

AH.Search("Copper Bar")
check("Search AH sends the search itself, of every quality and in the order of Blizzard's list", #sent == 1
    and sent[1].searchString == "Copper Bar" and #sent[1].filters == 6 and sent[1].sorts[1] == "browse")
check("The Market keeps it under Recent", #noted == 1 and noted[1].text == "Copper Bar")
check("with Blizzard's Buy tab up, nothing is said", #printed == 0)
mode = MODES.ItemSell
AH.Search("Copper Bar")
check("on another tab, chat says to click Buy", #printed == 1 and printed[1]:find("Buy tab", 1, true))
mode = MODES.CommoditiesBuy
AH.Search("Copper Bar")
check("on an item's page, chat says to press Back", #printed == 2 and printed[2]:find("Press Back", 1, true))
alpha = 0
AH.Search("Copper Bar")
check("behind The Market's full window, nothing is said", #printed == 2 and #sent == 4)
marketOn = false
AH.Search("Copper Bar")
ns.Market = nil
AH.Search("Copper Bar")
check("The Market off or not loaded: searched, not noted", #sent == 6 and #noted == 4)
ahShown = false
AH.Search("Copper Bar")
AH.Search(nil)
check("with the auction house closed, or no name, nothing is sent", #sent == 6)

print(("test-professions-ah-panels: %d checks passed"):format(checks))
