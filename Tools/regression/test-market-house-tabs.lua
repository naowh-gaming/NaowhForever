-- Run with Lua 5.1 from the repository root: The Market's Farm, Price Graph and Reagents tabs under Blizzard's auction
-- house look like Blizzard's own tabs beside them. On the stock look they copy its tab art (atlases, anchors), its
-- fonts, label offsets, height, layer and the seam between its tabs; under a skin that strips that art (EllesmereUI's
-- flat tabs) they copy the skin's label font, colours and height and draw the same flat block. The picked tab is the
-- page docked beside the auction house. None of Blizzard's frames is written to. Other addons' tabs and these wrap
-- into rows inside the window's width, Blizzard's own three staying where they are.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local writes = 0
local Left, Right, Top, Bottom
function Left(f)
    if f.left then return f.left end
    local _, to, corner, x = unpack(f.points[1])
    return (corner:find("RIGHT") and Right(to) or Left(to)) + (x or 0)
end
function Right(f) return f.right or Left(f) + f.w end
function Top(f)
    if f.top then return f.top end
    local _, to, corner, _, y = unpack(f.points[1])
    return (corner:find("BOTTOM") and Bottom(to) or Top(to)) + (y or 0)
end
function Bottom(f) return f.bottom or Top(f) - f.h end

local function DependsOn(f, on)
    if f == on then return true end
    for _, point in ipairs(f.points or {}) do
        if type(point[2]) == "table" and DependsOn(point[2], on) then return true end
    end
    return false
end

local function Region(kind, parent)
    local r = { kind = kind, parent = parent, points = {}, shown = true, scripts = {}, children = {}, regions = {} }
    if parent then parent.regions[#parent.regions + 1] = r end
    function r:GetObjectType() return self.kind end
    function r:SetPoint(point, to, ...)
        assert(type(to) ~= "table" or not DependsOn(to, self), "Cannot anchor to a region dependent on it")
        self.points[#self.points + 1] = { point, to, ... }
    end
    function r:ClearAllPoints() self.points = {} end
    function r:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
    function r:GetNumPoints() return #self.points end
    function r:SetShown(on) self.shown = on and true or false end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:IsShown() return self.shown end
    function r:SetAtlas(atlas, size) self.atlas, self.atlasSize = atlas, size end
    function r:GetAtlas() return self.atlas end
    function r:GetTexture() return self.file end
    function r:SetAlpha(a) self.alpha = a end
    function r:GetAlpha() return self.alpha or 1 end
    function r:SetBlendMode(m) self.blend = m end
    function r:GetBlendMode() return self.blend or "BLEND" end
    function r:SetHorizTile(t) self.tile = t end
    function r:GetHorizTile() return self.tile or false end
    function r:SetColorTexture(...) self.color = { ... } end
    function r:SetAllPoints() self.all = true end
    function r:SetHeight(h) self.h = h end
    function r:SetText(t) self.text = t end
    function r:GetText() return self.text end
    function r:SetFontObject(f) self.fontObject, self.font = f, nil end
    function r:SetFont(face, size, flags) self.font, self.fontObject = { face, size, flags }, nil end
    function r:GetFont() return unpack(self.font) end
    function r:SetTextColor(...) self.color = { ... } end
    function r:GetTextColor() return unpack(self.color) end
    function r:SetShadowColor(...) self.shadow = { ... } end
    function r:GetShadowColor() return unpack(self.shadow or { 0, 0, 0, 0 }) end
    function r:SetShadowOffset(x, y) self.shadowAt = { x, y } end
    function r:GetShadowOffset() return unpack(self.shadowAt or { 0, 0 }) end
    function r:GetStringWidth() return #(self.text or "") * 6 end
    return r
end

local function Frame(kind, parent)
    local f = Region(kind or "Frame", parent)
    function f:CreateTexture(_, layer) local t = Region("Texture", self); t.layer = layer; return t end
    function f:CreateFontString(_, layer) local t = Region("FontString", self); t.layer = layer; return t end
    function f:GetRegions() return unpack(self.regions) end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:GetHeight() return self.h end
    function f:SetFrameLevel(l) self.level = l end
    function f:GetFrameLevel() return self.level end
    function f:GetParent() return self.parent end
    function f:IsMouseOver() return self.over end
    function f:IsEnabled() return not self.picked end
    function f:GetLeft() return Left(self) end
    function f:GetRight() return Right(self) end
    function f:GetBottom() return Bottom(self) end
    function f:GetWidth() return self.w end
    function f:SetWidth(w)
        local was = self.w
        self.w = w
        if was ~= w and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end
    end
    function f:HookScript(name, hook)
        local original = self.scripts[name]
        self.scripts[name] = function(...) if original then original(...) end; hook(...) end
    end
    function f:GetCenter() return (Left(self) + Right(self)) / 2, (Top(self) + Bottom(self)) / 2 end
    function f:GetChildren() return unpack(self.children) end
    function f:IsObjectType(name) return self.kind == name end
    function f:GetNormalFontObject() return self.normalFont end
    function f:GetHighlightFontObject() return self.hoverFont end
    function f:GetDisabledFontObject() return self.disabledFont end
    return f
end

local NORMAL, HIGHLIGHT = "GameFontNormalSmall", "GameFontHighlightSmall"
local PIECES = { Left = "uiframe-tab-left", Middle = "_uiframe-tab-center", Right = "uiframe-tab-right",
    LeftActive = "uiframe-activetab-left", MiddleActive = "_uiframe-activetab-center",
    RightActive = "uiframe-activetab-right", LeftHighlight = "uiframe-tab-left",
    MiddleHighlight = "_uiframe-tab-center", RightHighlight = "uiframe-tab-right" }

local function BlizzardTab(text, left, picked)
    local tab = Frame("Button")
    tab.h, tab.level, tab.left, tab.right, tab.picked = 32, 5, left, left + 90, picked
    tab.top = 4
    tab.normalFont, tab.hoverFont, tab.disabledFont = NORMAL, HIGHLIGHT, HIGHLIGHT
    tab.Text = Region("FontString", tab)
    tab.Text.text = text
    tab.Text:SetPoint("CENTER", tab, "CENTER", 0, picked and -3 or 2)
    for name, atlas in pairs(PIECES) do
        local piece = Region("Texture", tab)
        piece.atlas = atlas
        tab[name] = piece
    end
    tab.Left:SetPoint("TOPLEFT", tab, "TOPLEFT", -3, 0)
    tab.Right:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 7, 0)
    tab.Middle:SetPoint("TOPLEFT", tab.Left, "TOPRIGHT")
    tab.Middle:SetPoint("TOPRIGHT", tab.Right, "TOPLEFT")
    tab.Middle.tile = true
    tab.LeftHighlight.alpha, tab.LeftHighlight.blend = 0.4, "ADD"
    tab.LeftHighlight:SetPoint("TOPLEFT", tab.Left)
    tab.MiddleHighlight:SetPoint("TOPLEFT", tab.Middle, "TOPLEFT")
    tab.RightHighlight:SetPoint("TOPRIGHT", tab.Right)
    tab.LeftActive:SetPoint("TOPLEFT", tab, "TOPLEFT", -1, 0)
    tab.RightActive:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 8, 0)
    tab.MiddleActive:SetPoint("TOPLEFT", tab.LeftActive, "TOPRIGHT")
    tab.MiddleActive:SetPoint("TOPRIGHT", tab.RightActive, "TOPLEFT")
    local writable = {}
    return setmetatable(tab, {
        __newindex = function(t, k, v) writes = writes + 1; rawset(t, k, v) end,
        __index = writable,
    })
end

local function Blizzard()
    local buy = BlizzardTab("Buy", 20, true)
    local sell = BlizzardTab("Sell", 95)
    local auctions = BlizzardTab("Auctions", 170)
    return { buy, sell, auctions }
end

local sounds, clicked, tip = 0, nil, nil
local ordersOn = true
local T = { accent = { r = 0, g = 0.57, b = 0.93 } }
local ns = {
    THEME = T,
    Market = { Window = { Listed = function(page) return not page.orders or ordersOn end } },
    Shared = { Parts = { TipLines = function(_, _, title, line) tip = { title, line } end } },
    L = function(text) return text end,
    Solid = function(parent, layer, color, alpha)
        local t = parent:CreateTexture(nil, layer)
        t.color = { color.r, color.g, color.b, alpha }
        return t
    end,
}
local fn = assert(loadfile("NaowhForever_Market/UI/HouseTabs.lua"))
setfenv(fn, setmetatable({
    _G = { NaowhForever = ns },
    CreateFrame = function(kind, _, parent)
        local f = Frame(kind, parent)
        if parent then parent.children[#parent.children + 1] = f end
        return f
    end,
    PlaySound = function() sounds = sounds + 1 end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    hooksecurefunc = function(t, name, hook)
        local original = t[name]
        t[name] = function(...) original(...); hook(...) end
    end,
    SOUNDKIT = { IG_CHARACTER_INFO_TAB = 1 },
    GameTooltip = { Hide = function() tip = nil end },
}, { __index = _G }))
fn()
local HouseTabs = ns.Market.HouseTabs

local pages = { { key = "farm", label = "Farm", tip = "farm tip" }, { key = "prices", label = "Price Graph" },
    { key = "reagents", label = "Reagents" } }
local ah = Frame()
ah.left, ah.right, ah.top, ah.bottom = 0, 800, 538, 0
local tabs = Blizzard()
local row = HouseTabs.New(ah, pages, function(key) clicked = key end)
local function Draw(which, key)
    ah.BuyTab, ah.SellTab, ah.AuctionsTab = unpack(tabs)
    HouseTabs.Style(which, tabs)
    HouseTabs.Place(which)
    HouseTabs.Paint(which, key)
end
writes = 0
Draw(row, nil)
local farm, graph, reagents = row.buttons[1], row.buttons[2], row.buttons[3]

check("a tab for each page, on the auction house, in order", row.parent == ah and #row.buttons == 3
    and farm.key == "farm" and graph.key == "prices" and reagents.key == "reagents")
check("never made from Blizzard's tab templates, so nothing joins its tab list", farm.kind == "Button"
    and #ah.children == 1 and not ah.Tabs)
check("Blizzard's tabs are only read", writes == 0)
check("as tall as Blizzard's, on its layer", farm.h == 32 and farm.level == 5)
check("each label in Blizzard's own font, at its offset", farm.label.fontObject == NORMAL
    and farm.label.text == "Farm" and graph.label.text == "Price Graph" and farm.label.points[1][3] == 2)
check("sized as Blizzard sizes its tabs", farm.w == 70 and graph.w == #"Price Graph" * 6 + 40)
local seam = tabs[3].left - tabs[2].right
check("following Blizzard's last tab, with the same seam as between its tabs",
    Left(farm) == Right(tabs[3]) + seam and Left(graph) == Right(farm) + seam
    and Left(reagents) == Right(graph) + seam and Top(farm) == Top(tabs[3]) and Top(reagents) == Top(farm))
check("on Blizzard's tab art, copied piece by piece", farm.art.Left.atlas == PIECES.Left
    and farm.art.MiddleActive.atlas == PIECES.MiddleActive and farm.art.LeftHighlight.atlas == PIECES.LeftHighlight
    and farm.art.Left.atlasSize and farm.art.Middle.tile and farm.art.LeftHighlight.alpha == 0.4
    and farm.art.LeftHighlight.blend == "ADD")
check("anchored as Blizzard's pieces are, to this tab and its own pieces",
    farm.art.Left.points[1][2] == farm and farm.art.Left.points[1][4] == -3
    and farm.art.Middle.points[1][2] == farm.art.Left and farm.art.Middle.points[2][2] == farm.art.Right
    and farm.art.LeftHighlight.points[1][2] == farm.art.Left)
check("unpicked, the idle art shows and the active art does not", farm.art.Left.shown and not farm.art.LeftActive.shown
    and not farm.fill.shown and not farm.line.shown)

farm.over = true
farm.scripts.OnEnter(farm)
check("hovering lights the label as Blizzard's does, with the page's tip", farm.label.fontObject == HIGHLIGHT
    and tip[1] == "Farm" and tip[2] == "farm tip")
farm.over = false
farm.scripts.OnLeave(farm)
check("and leaving puts it back", farm.label.fontObject == NORMAL and tip == nil)

farm.scripts.OnClick(farm)
check("a click names its page, with Blizzard's tab sound", clicked == "farm" and sounds == 1)
HouseTabs.Paint(row, "farm")
check("the page docked is the picked tab, drawn as Blizzard's picked tab", farm.art.LeftActive.shown
    and not farm.art.Left.shown and not farm.art.LeftHighlight.shown and farm.label.fontObject == HIGHLIGHT
    and farm.label.points[1][3] == -3)
check("the others stay idle", graph.art.Left.shown and not graph.art.LeftActive.shown
    and graph.label.fontObject == NORMAL)
HouseTabs.Paint(row, nil)
check("with nothing docked, none is picked", farm.art.Left.shown and not farm.art.LeftActive.shown)

-- A skin that strips Blizzard's art and draws its own label (EllesmereUI).
local function Skin(tab, picked)
    for name in pairs(PIECES) do tab[name].atlas, tab[name].file = "", nil end
    rawset(tab, "h", 30)
    local label = Region("FontString", tab)
    label.text = tab.Text.text
    label.font = { "skin.ttf", 11, "OUTLINE" }
    label.color = { 1, 1, 1, picked and 1 or 0.5 }
    label:SetPoint("CENTER", tab, "CENTER", 0, 0)
end
tabs = Blizzard()
Skin(tabs[1], true)
Skin(tabs[2])
Skin(tabs[3])
rawset(tabs[3], "left", tabs[2].right + 1)
writes = 0
Draw(row, "prices")
check("under a skin, the stock art is hidden and the skin's flat block drawn", not farm.art.Left.shown
    and not farm.art.LeftActive.shown and not farm.art.LeftHighlight.shown and farm.fill.shown)
check("at the skin's height and seam", farm.h == 30 and Left(farm) == Right(tabs[3]) + 1)
check("in the skin's font", farm.label.font[1] == "skin.ttf" and farm.label.font[2] == 11
    and farm.label.font[3] == "OUTLINE" and farm.label.points[1][3] == 0)
check("with its idle and picked label colours", farm.label.color[4] == 0.5 and graph.label.color[4] == 1)
check("and its line under the picked tab only", graph.line.shown and not farm.line.shown)
check("Blizzard's skinned tabs are only read too", writes == 0)

local loadTabs = assert(loadfile("NaowhForever_Market/UI/Tabs.lua"))
setfenv(loadTabs, getfenv(fn))
loadTabs()
local options = {}
ns.ContextMenu = function(owner, build)
    build(owner, { CreateButton = function(_, name, selectPage) options[name] = selectPage end })
end
local tools = ns.Market.Tabs.Grouped({}, {
    { key = "reagents", label = "Reagents" }, { key = "prices", label = "Price Graph" },
    { key = "ledger", label = "Ledger" }, { key = "writs", label = "Writs", orders = true },
})
local grouped = HouseTabs.New(ah, tools, function(key) clicked = key end)
ordersOn = false
HouseTabs.Style(grouped, tabs)
check("empty groups disappear from the auction house", not grouped.buttons[3].shown)
local analytics = grouped.buttons[2]
analytics.scripts.OnClick(analytics)
options.Ledger()
HouseTabs.Paint(grouped, clicked)
check("group stays highlighted for a chosen child", clicked == "ledger" and analytics.line.shown)
ordersOn = true
HouseTabs.Style(grouped, tabs)
check("a group reappears when a child is enabled", grouped.buttons[3].shown)

-- Other addons' tabs: in a frame of their own under the auction house, or right under it.
local function Added(parent, width, after, corner, x)
    local tab = Frame("Button", parent)
    parent.children[#parent.children + 1] = tab
    tab.w, tab.h, tab.LeftActive, tab.Text = width, 32, {}, {}
    tab:SetPoint("TOPLEFT", after, corner or "TOPRIGHT", x or 3, 0)
    return tab
end
local function Holder()
    local holder = Frame("Frame", ah)
    ah.children[#ah.children + 1] = holder
    holder.w, holder.h = 10, 10
    holder:SetPoint("TOPLEFT", tabs[3], "TOPRIGHT")
    return holder
end
local function Laid(list)
    for i, tab in ipairs(list) do
        if Right(tab) > ah.right or Left(tab) < tabs[1].left then return false end
        for j = i + 1, #list do
            local other = list[j]
            if Left(tab) < Right(other) and Left(other) < Right(tab) and Bottom(tab) < Top(other)
                and Bottom(other) < Top(tab) then
                return false
            end
        end
    end
    return true
end

ah.children = {}
tabs = {}
for i, name in ipairs({ "Buy", "Sell", "Auctions" }) do tabs[i] = BlizzardTab(name, 20 + (i - 1) * 93, i == 1) end
row = HouseTabs.New(ah, pages, function() end)
local rowShown = true
function row:IsShown() return rowShown end
farm, graph, reagents = row.buttons[1], row.buttons[2], row.buttons[3]
local placedCalls = 0
ns.AuctionTabsPlaced = function() placedCalls = placedCalls + 1 end
Draw(row, nil)
check("with room for them all, one row", row.first == tabs[1] and row.last == reagents and row.drop == 0
    and Top(reagents) == Top(tabs[3]))
check("Scan Prices is told they were placed", placedCalls == 1)

local shared = Holder()
local shopping = Added(shared, 80, shared, "TOPLEFT")
Draw(row, nil)
check("an added tab that fits stays right where its addon put it", Left(shopping) == tabs[3].right + 3
    and Top(shopping) == Top(tabs[3]))
check("The Market's tabs follow it", Left(farm) == Right(shopping) + 3 and row.drop == 0)

local selling = Added(shared, 80, shopping)
local cancelling = Added(shared, 95, selling)
local own = Holder()
local alone = Added(own, 70, own, "TOPLEFT")
local direct = Added(ah, 70, tabs[3])
local hidden = Added(ah, 400, tabs[3])
hidden:Hide()
local plain = Frame("Button", ah)
ah.children[#ah.children + 1] = plain
plain.w, plain.h = 60, 20
plain:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 700, -40)
local inside = Added(ah, 80, ah, "TOPLEFT")
writes = 0
Draw(row, nil)
local all = { tabs[1], tabs[2], tabs[3], shopping, selling, cancelling, alone, direct, farm, graph, reagents }
check("tabs that addons made on their own no longer sit on top of the library's", Laid({ shopping, selling, cancelling,
    alone, direct }))
check("with more than fit, none passes the window's edge and none covers another", Laid(all))
check("the ones over the edge start a second row under the first tab", row.first ~= tabs[1]
    and Left(row.first) == tabs[1].left and Top(row.first) == Bottom(tabs[1]) - 4)
check("and the drop is that row's height", row.drop == 36 and row.last == reagents)
check("Blizzard's three tabs are only read", writes == 0)
check("a hidden tab takes no room and is left alone", hidden.points[1][2] == tabs[3])
check("nor is a button that is no tab, or a tab inside the window", plain.points[1][2] == ah
    and inside.points[1][2] == ah)

placedCalls = 0
cancelling:ClearAllPoints()
cancelling:SetPoint("TOPLEFT", selling, "TOPRIGHT", 3, 0)
check("a tab its addon puts back is placed again at once, a single time", Laid(all) and placedCalls == 1)
alone:ClearAllPoints()
alone:SetPoint("LEFT", direct, "RIGHT", 3, 0)
check("so is one its addon hangs on a later tab, with no anchor going in a circle", Laid(all))
cancelling:SetWidth(700)
check("a tab that grows moves the ones after it", Laid(all) and row.drop == 72)
cancelling:SetWidth(95)
check("and one that shrinks lets them back up", Laid(all) and row.drop == 36)
placedCalls = 0
rowShown = false
alone:ClearAllPoints()
alone:SetPoint("TOPLEFT", own, "TOPLEFT", 3, 0)
check("with The Market's tabs away, other addons place their own", alone.points[1][2] == own and placedCalls == 0)
rowShown = true

for i = 1, 6 do all[#all + 1] = Added(shared, 120, i == 1 and cancelling or all[#all]) end
Draw(row, nil)
check("many more make a third row, still inside", Laid(all) and row.drop == 72
    and Top(row.first) == Top(tabs[1]) - 72)

ah.right = 2000
Draw(row, nil)
check("in a wider window they go back to one row", Laid(all) and row.drop == 0 and row.first == tabs[1]
    and Top(reagents) == Top(tabs[1]))

print(("test-market-house-tabs: %d checks passed"):format(checks))
