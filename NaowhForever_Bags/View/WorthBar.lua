-- WorthBar.lua: The Market's Bag Worth as a line along the bottom of the bag window, its details on hover (Bags.WorthBar).
local ns = _G.NaowhForever

local Parts = ns.Shared.Parts
local B = ns.Bags
local S = B.Settings
local C = B.C

local TIP_OUT = C.BAG_PAD + C.BAR_GAP

local bar, listening

local WorthBar = {}
B.WorthBar = WorthBar

function WorthBar.Line()
    return math.ceil(S.Get("goldSize") * C.LINE_SHARE)
end

local function Height()
    return math.max(C.WORTH_H, WorthBar.Line() + C.WORTH_PAD)
end

local function Worth()
    return ns.Market and ns.Market.BagWorth
end

local function Shown()
    return bar ~= nil and bar:IsShown()
end

local function Paint()
    local c = B.Themes.FooterColors().muted
    Parts.HudFont(bar.text, S.Get("font"), S.Get("goldSize"), "")
    bar.text:SetTextColor(c.r, c.g, c.b)
    bar.text:SetText(Worth().Text())
end

local function OnRight()
    return bar:GetCenter() * bar:GetEffectiveScale() > UIParent:GetCenter() * UIParent:GetEffectiveScale()
end

local function Enter()
    if OnRight() then
        Worth().Point(bar, "ANCHOR_LEFT", -TIP_OUT)
    else
        Worth().Point(bar, "ANCHOR_RIGHT", TIP_OUT)
    end
end

local function Leave()
    Worth().Leave()
end

local function Changed()
    if not B.Window.IsShown() then return end
    if Worth().On() ~= Shown() then return B.Window.Refresh() end
    if not Shown() then return end
    Paint()
    if GameTooltip:IsOwned(bar) then Enter() end
end

local function Build(window)
    bar = CreateFrame("Frame", nil, window)
    bar.text = ns.Font(bar, C.MARK_SIZE)
    bar.text:SetPoint("LEFT")
    bar.text:SetPoint("RIGHT")
    bar.text:SetJustifyH("RIGHT")
    bar.text:SetWordWrap(false)
    bar:SetMouseMotionEnabled(true)
    bar:SetScript("OnEnter", Enter)
    bar:SetScript("OnLeave", Leave)
    bar:SetScript("OnHide", Leave)
    B.Themes.OnChange(function() if Shown() and B.Window.IsShown() then Paint() end end)
end

function WorthBar.Update(window, bottom)
    local worth = Worth()
    if worth and not listening then
        listening = true
        worth.OnChange(Changed)
    end
    if not (worth and worth.On()) then
        if bar then bar:Hide() end
        return 0
    end
    if not bar then Build(window) end
    bar:SetPoint("BOTTOMLEFT", C.BAG_PAD, bottom)
    bar:SetPoint("BOTTOMRIGHT", -C.BAG_PAD, bottom)
    bar:SetHeight(Height())
    Paint()
    bar:Show()
    return Height()
end
