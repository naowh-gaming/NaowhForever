-- FarmPins.lua: farm mode's spots on the minimap, the stop you are on ringed in gold, and arrows on its edge to those just out of view, in place of Glimmer's herbs and veins.
local ns = _G.NaowhForever

local Market = ns.Market
local St = Market.Style
local Farm, Mode, Respawn = Market.Farm, Market.FarmMode, Market.Respawn

local PINS_MAX = 80
local PIN, NEXT_PIN, RING = 10, 15, 2
local FADED_ALPHA = 0.3
local ARROWS_MAX = 4
local ARROW, NEXT_ARROW, ARROW_RIM = 12, 18, 4
local TEXT_NEXT = ns.L("Your next stop")
local TEXT_PICKED = ns.L("Gathered %s")
local TEXT_PICKED_BY = ns.L("Gathered by %s %s")
local TEXT_SEEN = ns.L("Up %d of %d times %d to %d minutes after gathering")
local SECONDS_PER_MINUTE = 60

local KIND_RGB = { herb = St.HERB_RGB, ore = St.ORE_RGB, skin = St.SKIN_RGB, fish = St.FISH_RGB }

local layer

local function OnEnter(pin)
    local spot = pin.at
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(Farm.SpotName(spot, ""), 1, 1, 1)
    local c = St.GOLD_RGB
    if spot == Mode.next then GameTooltip:AddLine(TEXT_NEXT, c.r, c.g, c.b) end
    if spot.picked then
        local up, visits, from, to = Respawn.Seen(spot.id, time() - spot.picked)
        if up or Mode.Faded(spot) then
            local ago = ns.Shared.Ago(spot.picked)
            GameTooltip:AddLine(spot.by and TEXT_PICKED_BY:format(spot.by, ago) or TEXT_PICKED:format(ago))
        end
        if up then GameTooltip:AddLine(TEXT_SEEN:format(up, visits, from / SECONDS_PER_MINUTE, to / SECONDS_PER_MINUTE)) end
    end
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

local function NewArrow()
    local arrow = CreateFrame("Frame", nil, Minimap)
    arrow.rim = arrow:CreateTexture(nil, "ARTWORK")
    arrow.rim:SetPoint("CENTER")
    arrow.rim:SetTexture(St.ARROW)
    arrow.rim:SetVertexColor(0, 0, 0)
    arrow.head = arrow:CreateTexture(nil, "OVERLAY")
    arrow.head:SetAllPoints()
    arrow.head:SetTexture(St.ARROW)
    arrow.level = arrow:GetFrameLevel()
    arrow:SetScript("OnEnter", OnEnter)
    arrow:SetScript("OnLeave", GameTooltip_Hide)
    arrow:SetMouseMotionEnabled(true)
    arrow:SetMouseClickEnabled(false)
    return arrow
end

local function PaintArrow(arrow, spots, i)
    local spot = spots[i]
    local isNext = spot == Mode.next
    local size = isNext and NEXT_ARROW or ARROW
    local c = isNext and St.GOLD_RGB or KIND_RGB[spot.kind]
    arrow.at = spot
    arrow:SetSize(size, size)
    arrow.rim:SetSize(size + ARROW_RIM, size + ARROW_RIM)
    arrow:SetFrameLevel(arrow.level + (isNext and 1 or 0))
    arrow.head:SetVertexColor(c.r, c.g, c.b)
end

local function TurnArrow(arrow, angle)
    arrow.rim:SetRotation(angle)
    arrow.head:SetRotation(angle)
end

local function SkipArrow(spots, i)
    return Mode.Faded(spots[i])
end

local function NextAt()
    for i, spot in ipairs(Mode.spots) do
        if spot == Mode.next then return i end
    end
end

local function XY(spots, i)
    return spots[i].x, spots[i].y
end

function Mode.OnChange()
    local loop = Mode.Loop()
    if loop and not layer then
        layer = ns.Shared.Parts.MinimapLayer({ max = PINS_MAX, new = NewPin, paint = Paint, xy = XY,
            edge = { max = ARROWS_MAX, new = NewArrow, paint = PaintArrow, turn = TurnArrow, skip = SkipArrow } })
    end
    if layer then layer:Set(loop and loop.map, Mode.spots, #Mode.spots, NextAt()) end
    if ns.Glimmer then ns.Glimmer.YieldNodes(loop ~= nil) end
end
