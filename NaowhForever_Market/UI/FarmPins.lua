-- FarmPins.lua: farm mode's spots on the minimap, the stop you are on ringed in gold, in place of Glimmer's herbs and veins.
local ns = _G.NaowhForever

local Market = ns.Market
local St = Market.Style
local Farm, Mode = Market.Farm, Market.FarmMode

local PINS_MAX = 80
local PIN, NEXT_PIN, RING = 10, 15, 2
local FADED_ALPHA = 0.3
local TEXT_NEXT = ns.L("Your next stop")
local TEXT_PICKED = ns.L("Gathered %s")

local KIND_RGB = { herb = St.HERB_RGB, ore = St.ORE_RGB, skin = St.SKIN_RGB, fish = St.FISH_RGB }

local layer

local function OnEnter(pin)
    local spot = pin.at
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(Farm.SpotName(spot, ""), 1, 1, 1)
    local c = St.GOLD_RGB
    if spot == Mode.next then GameTooltip:AddLine(TEXT_NEXT, c.r, c.g, c.b) end
    if Mode.Faded(spot) then GameTooltip:AddLine(TEXT_PICKED:format(ns.Shared.Ago(spot.picked))) end
    GameTooltip:Show()
end

local function NewPin()
    local pin = CreateFrame("Frame", nil, Minimap)
    pin.ring = pin:CreateTexture(nil, "ARTWORK")
    pin.ring:SetAllPoints()
    pin.ring:SetTexture(St.ROUND)
    pin.dot = pin:CreateTexture(nil, "OVERLAY")
    pin.dot:SetPoint("TOPLEFT", RING, -RING)
    pin.dot:SetPoint("BOTTOMRIGHT", -RING, RING)
    pin.dot:SetTexture(St.ROUND)
    pin.level = pin:GetFrameLevel()
    pin:SetScript("OnEnter", OnEnter)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetMouseMotionEnabled(true)
    pin:SetMouseClickEnabled(false)
    return pin
end

local function Paint(pin, spots, i)
    local spot = spots[i]
    local isNext = spot == Mode.next
    pin.at = spot
    pin:SetSize(isNext and NEXT_PIN or PIN, isNext and NEXT_PIN or PIN)
    pin:SetFrameLevel(pin.level + (isNext and 1 or 0))
    local ring, dot = isNext and St.GOLD_RGB or St.BORDER_RGB, KIND_RGB[spot.kind]
    pin.ring:SetVertexColor(ring.r, ring.g, ring.b)
    pin.dot:SetVertexColor(dot.r, dot.g, dot.b)
    pin:SetAlpha(not isNext and Mode.Faded(spot) and FADED_ALPHA or 1)
end

local function XY(spots, i)
    return spots[i].x, spots[i].y
end

function Mode.OnChange()
    local loop = Mode.Loop()
    if loop and not layer then
        layer = ns.Shared.Parts.MinimapLayer({ max = PINS_MAX, new = NewPin, paint = Paint, xy = XY })
    end
    if layer then layer:Set(loop and loop.map, Mode.spots, #Mode.spots) end
    if ns.Glimmer then ns.Glimmer.YieldNodes(loop ~= nil) end
end
