-- Toast.lua: Drop Alert's on-screen alert, live and in its preview (B.Toast).
local ns = _G.NaowhForever

local T = ns.THEME
local B = ns.BiS
local S = B.Settings
local Shared = ns.Shared
local Items, Parts = Shared.Items, Shared.Parts
local St = B.Style

local W, H = St.TOAST_W, 54
local ICON, PAD, STAR = 38, 8, 16
local DETAIL_SMALLER = 2
local NAMED_LINES, NAMED_ROOM = 3, 15
local TAG_ROOM, TAG_GAP, TAG_PAD, TAG_RAISE = 5, 6, 4, 1
local STAR_LIFT = 5
local STAR_GAP = St.STAR_GAP
local STAR_IN = 2
local NAME_DROP = 2
local DETAIL_Y = 2
local GLOW_OUT = 3
local GLOW_LAYER = -2
local GLOW_ALPHA = 0.35
local ROUND = B.C.ROUND
local STACK_GAP = 6
local MAX_SHOWN = 3
local FADE = 0.3
local HOLDER_TOP = 160
local BLACK = St.BORDER_RGB
local DOT = "  \194\183  "
local GLOW_TEXTURE = St.WHITE
local HOLDER_NAME = "NaowhForeverBiSDropAlert"
local MOVER_LABEL = "BiS Drop Alert"
local PAGE, CARD = "BiS List/Settings", "BiS List/Settings:dropAlert"
local TEXT_PICK = ns.L("Your #%d pick")
local RANK_WORDS = { ns.L("Your BiS"), ns.L("Your second pick") }
local EVENTS = {
    roll = { ns.L("Up for a roll"), T.accentSoft }, dropped = { ns.L("Dropped"), T.fg }, yours = { ns.L("Yours!"), St.HAVE_RGB },
}

local parts = {}
local holder, shown, pool = nil, {}, {}

local function Gain(id, slot)
    local SW, spec = ns.StatWeights, B.Lists.CurrentSpec()
    local weights = SW and spec and SW.For(spec.key)
    if not (weights and slot) then return nil end
    local gain = SW.Gain(id, slot, weights, SW.Power(weights))
    return gain and gain >= SW.MIN_GAIN and gain or nil
end

local function AddSource(id)
    local source = ns.BiSSource(id)
    if source then parts[#parts + 1] = Parts.Plain(source) end
end

local function Detail(id, rank, event, slot, used)
    wipe(parts)
    if S.Get("bisToastEvent") then
        local what = EVENTS[event]
        parts[#parts + 1] = ns.Color(what[2], what[1])
    end
    if S.Get("bisToastRank") then
        parts[#parts + 1] = ns.Color(Parts.RankColor(rank), RANK_WORDS[rank] or TEXT_PICK:format(rank))
    end
    if S.Get("bisToastSlot") and slot then parts[#parts + 1] = Items.SlotName(slot) end
    if S.Get("bisToastSource") then AddSource(id) end
    local gain = used and S.Get("bisToastGain") and Gain(id, slot)
    if gain then parts[#parts + 1] = St.UPGRADE_CODE .. "+" .. math.floor(gain + ROUND) .. "%|r" end
    return table.concat(parts, DOT)
end

local function BorderColor(id, color)
    local border = S.Get("bisToastBorder")
    if border == "quality" then return Items.QualityColor(id) or BLACK end
    if border == "rank" then return color end
    if border == "black" then return BLACK end
    return nil
end

local function PlaceStar(f, place)
    f.star:SetShown(place ~= "none")
    f.star:ClearAllPoints()
    f.name:ClearAllPoints()
    if place == "name" then
        f.star:SetPoint("TOPLEFT", f.iconFrame, "TOPRIGHT", PAD, 0)
        f.name:SetPoint("LEFT", f.star, "RIGHT", STAR_GAP, 0)
    else
        if place == "iconRight" then
            f.star:SetPoint("CENTER", f.iconFrame, "TOPRIGHT", -STAR_IN, -STAR_IN)
        else
            f.star:SetPoint("CENTER", f.iconFrame, "TOPLEFT", STAR_IN, -STAR_IN)
        end
        f.name:SetPoint("TOPLEFT", f.iconFrame, "TOPRIGHT", PAD, -NAME_DROP)
    end
    f.name:SetPoint("RIGHT", -PAD, 0)
end

local function PaintLook(f, id, color)
    f:SetScale(S.Get("bisToastScale"))
    f.bg:SetAlpha(S.Get("bisToastAlpha"))
    local font, size, outline = S.Get("bisToastFont"), S.Get("bisToastFontSize"), S.Get("bisToastOutline")
    Parts.HudFont(f.name, font, size, outline)
    Parts.HudFont(f.detail, font, size - DETAIL_SMALLER, outline)
    local border = BorderColor(id, color) or BLACK
    f.edge:SetColor(border.r, border.g, border.b, S.Get("bisToastBorder") == "none" and 0 or 1)
    local glow = S.Get("bisToastGlow") and color
    f.glow:SetShown(glow ~= nil and glow ~= false)
    if glow then f.glow:SetVertexColor(glow.r, glow.g, glow.b, GLOW_ALPHA) end
end

local function IconSize()
    return B.Second.List() and S.Get("bisToastFontSize") * NAMED_LINES + NAMED_ROOM or ICON
end

local function Height()
    return IconSize() + H - ICON
end

local function Tag(f, i, text, color)
    local tag = f.tags[i]
    if not text then
        if tag then tag:Hide() end
        return 0
    end
    if not tag then
        tag = Parts.Pill(f, St.SMALL_SIZE, color)
        tag.text:SetWordWrap(false)
        f.tags[i] = tag
    end
    local size = S.Get("bisToastFontSize")
    Parts.ColorPill(tag, color)
    Parts.HudFont(tag.text, S.Get("bisToastFont"), size - DETAIL_SMALLER, S.Get("bisToastOutline"))
    tag.text:SetWidth(0)
    tag:SetHeight(size + TAG_ROOM)
    tag:Show()
    return Parts.SetPill(tag, text)
end

local function PaintTags(f, rank, second)
    local main, other = B.Second.Labels()
    local first = Tag(f, 1, main and (rank and main or other), rank and Parts.RankColor(rank) or T.accentSoft)
    local last = Tag(f, 2, main and rank and second and other, T.accentSoft)
    if not main then return end
    local room = W - f.iconFrame:GetWidth() - PAD * 3
    if last > 0 then room = (room - TAG_GAP) / 2 end
    local x = PAD
    for i, width in ipairs({ first, last }) do
        local tag = f.tags[i]
        if width > room then
            tag:SetWidth(room)
            tag.text:SetWidth(room - TAG_PAD * 2)
        end
        if tag then
            tag:ClearAllPoints()
            tag:SetPoint("LEFT", f.iconFrame, "RIGHT", x, TAG_RAISE)
        end
        x = x + math.min(width, room) + TAG_GAP
    end
end

local function Place()
    local pos = S.Get("bisToastPos")
    holder:ClearAllPoints()
    if pos then
        holder:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        holder:SetPoint("TOP", UIParent, "TOP", 0, -HOLDER_TOP)
    end
    holder:SetHeight(Height())
    holder:SetScale(S.Get("bisToastScale"))
end

local function Restack()
    local y = 0
    for _, f in ipairs(shown) do
        f:ClearAllPoints()
        f:SetPoint("TOP", holder, "TOP", 0, -y)
        y = y + f:GetHeight() + STACK_GAP
    end
end

local function Release(f)
    f:Hide()
    for i, other in ipairs(shown) do
        if other == f then
            table.remove(shown, i)
            break
        end
    end
    pool[#pool + 1] = f
    Restack()
end

local function Finished(group)
    Release(group:GetParent())
end

local function Fade(group, from, to, order)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(from)
    fade:SetToAlpha(to)
    fade:SetDuration(FADE)
    fade:SetOrder(order)
    return fade
end

local function SaveSpot(pos)
    S.Set("bisToastPos", pos)
end

local function Holder()
    if holder then return holder end
    holder = CreateFrame("Frame", HOLDER_NAME, UIParent)
    holder:SetSize(W, H)
    holder:SetFrameStrata("HIGH")
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    holder.mover = ns.UI.AttachMover(holder, MOVER_LABEL, SaveSpot, PAGE, CARD)
    return holder
end

local function Unlock(on)
    if not (on and B.On() and S.Get("bisLootAlert") and S.Get("bisToast")) then
        if holder then holder.mover:Hide() end
        return
    end
    Holder()
    Place()
    holder.mover:Show()
end

local function Glow(f)
    f.glow = f:CreateTexture(nil, "BACKGROUND", nil, GLOW_LAYER)
    f.glow:SetTexture(GLOW_TEXTURE)
    f.glow:SetPoint("TOPLEFT", -GLOW_OUT, GLOW_OUT)
    f.glow:SetPoint("BOTTOMRIGHT", GLOW_OUT, -GLOW_OUT)
end

local function Star(f, icon)
    f.overlay = CreateFrame("Frame", nil, f)
    f.overlay:SetAllPoints()
    f.overlay:SetFrameLevel(icon:GetFrameLevel() + STAR_LIFT)
    f.star = f.overlay:CreateTexture(nil, "OVERLAY")
    f.star:SetTexture(St.STAR)
    f.star:SetSize(STAR, STAR)
end

local Toast = {}
B.Toast = Toast
Toast.EVENTS = EVENTS

function Toast.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, H)
    Glow(f)
    f.bg = ns.Solid(f, "BACKGROUND", T.bg, 1)
    f.bg:SetAllPoints()
    f.edge = ns.Border(f, BLACK)
    local icon = Parts.ItemIcon(f, ICON)
    icon:SetPoint("LEFT", PAD, 0)
    f.iconFrame, f.icon = icon, icon.texture
    f.tags = {}
    Star(f, icon)
    f.name = ns.Font(f, St.NAME_SIZE)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.detail = ns.Font(f, St.SMALL_SIZE, nil, T.muted)
    f.detail:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", PAD, DETAIL_Y)
    f.detail:SetPoint("RIGHT", -PAD, 0)
    f.detail:SetJustifyH("LEFT")
    f.detail:SetWordWrap(false)
    return f
end

function Toast.Paint(f, item, rank, event, second)
    local id = Items.IDFrom(item)
    local best = rank or second
    local slot = B.Lists.SlotOf(id, not rank and B.Second.List() or nil)
    PaintLook(f, id, rank and Parts.RankColor(rank) or T.accentSoft)
    f:SetHeight(Height())
    f.iconFrame:SetSize(IconSize(), IconSize())
    f.icon:SetTexture(C_Item.GetItemIconByID(id))
    Parts.MarkForever(f.iconFrame, id)
    local color = Parts.RankColor(best)
    f.star:SetVertexColor(color.r, color.g, color.b)
    PlaceStar(f, S.Get("bisToastStar"))
    f.name:SetText(Items.QualityHex(id) .. Items.Name(id) .. "|r")
    f.detail:SetText(Detail(id, best, event, slot, rank ~= nil))
    PaintTags(f, rank, second)
end

local function NewLive()
    local f = Toast.New(holder)
    f:SetScale(1)
    f.fade = f:CreateAnimationGroup()
    Fade(f.fade, 0, 1, 1)
    f.fadeOut = Fade(f.fade, 1, 0, 2)
    f.fade:SetScript("OnFinished", Finished)
    return f
end

function Toast.Show(item, rank, event, second)
    Holder()
    Place()
    local f = table.remove(pool) or NewLive()
    if #shown >= MAX_SHOWN then
        shown[1].fade:Stop()
        Release(shown[1])
    end
    Toast.Paint(f, item, rank, event, second)
    f:SetScale(1)
    shown[#shown + 1] = f
    Restack()
    f.fadeOut:SetStartDelay(S.Get("bisToastTime"))
    f:Show()
    f.fade:Stop()
    f.fade:Play()
end

hooksecurefunc(ns, "ShowUnlockMode", function() Unlock(true) end)
hooksecurefunc(ns, "HideUnlockMode", function() Unlock(false) end)
