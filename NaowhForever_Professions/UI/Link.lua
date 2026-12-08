-- Link.lua: the Link button on the profession window's title bar: puts your profession's trade link in the open chat box, or opens your last chat with it, to send with Enter.
local ns = _G.NaowhForever

local P = ns.Professions
local W = P.State
local R = P.Recipes
local TitleButtons = P.TitleButtons

local OPEN_W, OPEN_H, OPEN_ORDER = 50, 22, 7
local TEXT_OPEN = ns.L("Link")

local opener

local function PutLink()
    local link = C_TradeSkillUI.GetTradeSkillListLink()
    if not ChatFrameUtil.InsertLink(link) then ChatFrameUtil.OpenChat(link) end
end

local function PlaceOpener()
    local win = W.frame
    if not win then return end
    local on = R.Own() and R.Profession() ~= nil and C_TradeSkillUI.CanTradeSkillListLink()
    if not opener then
        if not on then return end
        opener = ns.Button(win, TEXT_OPEN, OPEN_W, OPEN_H, PutLink)
        ns.Tooltip(opener, TEXT_OPEN, LINK_TRADESKILL_TOOLTIP)
        opener:Hide()
        TitleButtons.Add(opener, OPEN_ORDER)
    end
    opener:SetShown(on)
end

local function HideOpener()
    if opener then opener:Hide() end
end

hooksecurefunc(P.Window, "Render", PlaceOpener)
hooksecurefunc(P.Book, "Render", HideOpener)
