-- SellCover.lua: what covers Blizzard's sell form after a post from the panel, until it takes another item.
local ns = _G.NaowhForever

local Market = ns.Market
local T, St = ns.THEME, Market.Style

local LEVEL = 10
local TEXT_POSTED = ns.L("Posted from The Market. Right-click an item in your bags to sell it here.")

local cover

local function Build()
    cover = CreateFrame("Frame", nil, _G.AuctionHouseFrame)
    cover:EnableMouse(true)
    ns.Solid(cover, "BACKGROUND", T.bg):SetAllPoints()
    local text = ns.Font(cover, St.TEXT_SIZE, nil, T.muted)
    text:SetPoint("LEFT", St.GAP, 0)
    text:SetPoint("RIGHT", -St.GAP, 0)
    text:SetText(TEXT_POSTED)
end

function Market.Post.onQuiet(form)
    if not form then
        if cover then cover:Hide() end
        return
    end
    if not cover then Build() end
    cover:SetAllPoints(form)
    cover:SetFrameLevel(form.PostButton:GetFrameLevel() + LEVEL)
    cover:Show()
end
