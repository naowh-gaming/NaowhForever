-- Button.lua: one item button, made from the game's bag button so a click uses the item as the game's own would, with its marks, and which button an item was dragged from and to.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo

local B = ns.Bags
local S = B.Settings
local C = B.C
local T = ns.THEME
local St = ns.Shared.Style
local Items, Unusable, Themes, Skins = B.Items, B.Unusable, B.Themes, B.Skins

local TEMPLATE = "ContainerFrameItemButtonTemplate"
local NAME = "NaowhForeverBagsSlot%d_%d"
local SLOT_ALPHA = 0.6
local AMMO, SOUL = 3, 4
local COOLDOWN_FONT = "NaowhForeverBagsCooldownFont"
local NORMAL_RATIO = 64 / C.SLOT
local OVERLAYS = { "IconBorder", "IconOverlay", "IconOverlay2", "IconQuestTexture", "Highlight",
    "PushedTexture", "HighlightTexture", "NewItemTexture", "flash" }
local MARK_LEVEL = 6
local ALT_LOOK_ALPHA = 0.6
local TEXT_BOE = ns.L("BoE")
local CLICKS = { free = { "LeftButtonUp", "RightButtonUp" }, use = { "LeftButtonUp" }, all = {} }
local MARK_SPOTS = {
    TOPLEFT = { C.MARK_IN, -C.MARK_IN, "TOPLEFT", "BOTTOMLEFT" },
    LEFT = { C.MARK_IN, 0, "TOPLEFT", "BOTTOMLEFT" },
    BOTTOMLEFT = { C.MARK_IN, C.MARK_IN, "BOTTOMLEFT", "TOPLEFT" },
    TOPRIGHT = { -C.MARK_IN, -C.MARK_IN, "TOPRIGHT", "BOTTOMRIGHT" },
    RIGHT = { -C.MARK_IN, 0, "TOPRIGHT", "BOTTOMRIGHT" },
    BOTTOMRIGHT = { -C.MARK_IN, C.MARK_IN, "BOTTOMRIGHT", "TOPRIGHT" },
}
local PAD_KEYS = { PAD1 = "LeftButton", PAD3 = "RightButton" }
local PAD_HINTS = {
    { keys = { "DIRPAD" }, text = ns.L("Move") },
    { keys = { "PAD1" }, text = ns.L("Pick Up") },
    { keys = { "PAD3" }, text = ns.L("Use") },
    { keys = { "PAD4" }, text = ns.L("Menu") },
    { keys = { "PADLSHOULDER", "PADRSHOULDER" }, text = ns.L("Bags") },
    { keys = { "PAD2" }, text = ns.L("Back") },
}

local onMenu, onDrop, onHover, held, cooldownFont
local taken = {}

local Button = {}
B.Button = Button

local function Moved(button)
    local kind, itemID = GetCursorInfo()
    if kind == "item" then
        held = button.facts and button.facts.id == itemID and button or nil
        return
    end
    local from = held
    held = nil
    if from and from ~= button and onDrop and not IsModifierKeyDown() then onDrop(from, button) end
end

local function OnMouseUp(button, mouse)
    local guard, f = button.guard, button.facts
    if guard == "free" or not f or not button:IsMouseOver() then return end
    if mouse ~= "RightButton" and (mouse ~= "LeftButton" or guard ~= "all") then return end
    if mouse == "RightButton" and IsAltKeyDown() then
        if onMenu then onMenu(button) end
    elseif mouse == "RightButton" and IsControlKeyDown() then
        local id = f.id
        C_Timer.After(0, function() B.Lock.Set(id, false) end)
    else
        B.Guard.Say(f.link)
    end
end

local function OnClick(button, mouse)
    if mouse == "RightButton" and button.facts then
        if IsAltKeyDown() then
            if onMenu then onMenu(button) end
        elseif IsControlKeyDown() then
            B.Lock.Toggle(button.facts.id)
        end
    end
    if mouse == "LeftButton" then Moved(button) end
end

local function OnEnter(button)
    if onHover then onHover(button) end
end

local function PadMenu(button)
    if onMenu and button.facts then onMenu(button) end
end

function Button.OnMenu(fn)
    onMenu = fn
end

function Button.OnDrop(fn)
    onDrop = fn
end

function Button.OnHover(fn)
    onHover = fn
end

function Button.Guard(button)
    local guard = button.facts and B.Lock.Is(button.facts.id) and B.Guard.Mode() or "free"
    if guard == button.guard then return end
    button.guard = guard
    button:RegisterForClicks(unpack(CLICKS[guard]))
    if guard == "all" then button:RegisterForDrag() else button:RegisterForDrag("LeftButton") end
end

function Button.Held()
    return held
end

function Button.Take()
    local from = held
    held = nil
    return from
end

local function Marks(button)
    local set = CreateFrame("Frame", nil, button)
    set:SetAllPoints()
    set:SetFrameLevel(button:GetFrameLevel() + MARK_LEVEL)
    set.level = ns.Font(set, C.MARK_SIZE, "OUTLINE", T.fg)
    set.bind = ns.Font(set, C.MARK_SIZE, "OUTLINE", T.accent)
    set.bind:SetText(TEXT_BOE)
    set.junk = set:CreateTexture(nil, "OVERLAY")
    set.junk:SetAtlas(St.SCRAP_ATLAS)
    set.junk:SetSize(C.MARK_ICON, C.MARK_ICON)
    set.lock = set:CreateTexture(nil, "OVERLAY")
    set.lock:SetTexture(St.LOCK)
    set.lock:SetSize(C.MARK_ICON, C.MARK_ICON)
    set.look = set:CreateTexture(nil, "OVERLAY")
    set.look:SetAtlas(St.LOOK_ATLAS)
    set.look:SetSize(C.LOOK_ICON, C.LOOK_ICON)
    return set
end

local function Showing(mark)
    return mark:IsShown() and (not mark.GetText or (mark:GetText() or "") ~= "")
end

local function Put(mark, key)
    if not Showing(mark) then return end
    local corner = S.Get(key)
    local spot, other = MARK_SPOTS[corner], taken[corner]
    local under = taken.free == corner and not mark.GetText
    mark:ClearAllPoints()
    if other and not under then
        mark:SetPoint(spot[3], other, spot[4])
    else
        mark:SetPoint(corner, spot[1], spot[2])
    end
    if under then taken.free = nil else taken[corner] = mark end
end

local function PutBis(bis)
    local top = bis.gearMark and bis.gearMark:IsShown() and bis.gearMark or bis.forever
    if top:IsShown() then taken.TOPLEFT = top end
    if S.Get("levelCorner") == "BOTTOMRIGHT" and S.Get("starCorner") == "BOTTOMLEFT" then
        if Showing(bis.level) then taken.BOTTOMRIGHT = bis.level end
        if Showing(bis.rank) then taken.BOTTOMLEFT = bis.rank end
        taken.free = taken[bis.raised] and bis.raised
    else
        Put(bis.level, "levelCorner")
        Put(bis.rank, "starCorner")
    end
    Put(bis.up, "upgradeCorner")
    if not taken.BOTTOMLEFT and not taken.BOTTOMRIGHT then bis.shade:Hide() end
end

local function Arrange(button)
    local set, bis, junk = button.marks, button.bisMarks, button.junkMark
    wipe(taken)
    if button.Count:IsShown() then taken.BOTTOMRIGHT = button.Count end
    if bis and bis:IsShown() then PutBis(bis) end
    Put(set.level, "levelCorner")
    Put(set.bind, "boundCorner")
    Put(set.junk, "junkCorner")
    if junk then Put(junk, "junkCorner") end
    Put(set.lock, "lockCorner")
    Put(set.look, "lookCorner")
end

function Button.PlaceMarks(button, key, marks)
    button[key] = marks
    Arrange(button)
end

function Button.Theme(button)
    local c = Themes.Slot()
    button.bg:SetColorTexture(c.r, c.g, c.b, SLOT_ALPHA)
end

local function Specialty(bag)
    if not S.Get("specialtyColors") then return end
    if bag == C.REAGENT_BAG then return S.Get("reagentColor") end
    local _, family = C_Container.GetContainerNumFreeSlots(bag)
    if not family or family == 0 then return end
    if bit.band(family, AMMO) ~= 0 then return S.Get("ammoColor") end
    return S.Get(family == SOUL and "soulColor" or "otherColor")
end

function Button.Edge(button, quality, color)
    if button.square then
        button.IconBorder:Hide()
        color = color or ITEM_QUALITY_COLORS[quality] or T.line
    end
    if color then
        button.rim = button.rim or ns.Border(button, color)
        button.rim:SetColor(color.r, color.g, color.b, 1)
    elseif button.rim then
        button.rim:SetColor(0, 0, 0, 0)
    end
end

local function Crop(texture, crop)
    texture:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
end

function Button.Texture(button, texture)
    SetItemButtonTexture(button, texture)
    Skins.Crop(button.icon, texture)
    if button.square then Crop(button.icon, C.ICON_ZOOM) end
end

function Button.LevelFont(text, button)
    ns.Shared.Parts.HudFont(text, S.Get("font"), S.Get("markSize"), "OUTLINE")
    if button and button.marks.unwearable then
        local c = St.RED_RGB
        text:SetTextColor(c.r, c.g, c.b)
    end
end

local function CooldownFont(cooldown)
    cooldownFont = cooldownFont or CreateFont(COOLDOWN_FONT)
    cooldownFont:SetFont(ns.UI.FontPath(S.Get("font")), S.Get("cooldownSize"), "OUTLINE")
    cooldown:SetCountdownFont(COOLDOWN_FONT)
end

function Button.Size(button)
    local size = S.Get("slotSize")
    button:SetSize(size, size)
    local skinned = Skins.On()
    local square = not skinned and S.Get("squareIcons")
    local masked = not skinned and not square
    if masked ~= button.masked then
        local change = masked and "AddMaskTexture" or "RemoveMaskTexture"
        button.icon[change](button.icon, button.Mask)
        button.NormalTexture[change](button.NormalTexture, button.Mask)
        button.PushedTexture[change](button.PushedTexture, button.Mask)
        button.masked = masked
    end
    button.square = square
    button.bg:SetShown(not skinned)
    if skinned then
        Skins.Fit(button, size)
    else
        button.NormalTexture:SetSize(size * NORMAL_RATIO, size * NORMAL_RATIO)
        button.NormalTexture:SetAlpha(square and 0 or 1)
    end
    local font, stack = S.Get("font"), S.Get("stackSize")
    local path, height, flags = unpack(button.stackFont)
    button.Count:SetFont(font ~= "" and ns.UI.FontPath(font) or path, stack > 0 and stack or height, flags)
    if not button.marks then return end
    if not skinned then Crop(button.IconQuestTexture, square and C.ICON_ZOOM or 0) end
    Button.LevelFont(button.marks.level)
    Button.LevelFont(button.marks.bind)
    CooldownFont(button.Cooldown)
end

function Button.Dress(button)
    button.stackFont = { button.Count:GetFont() }
    button.masked = true
    button.Count:ClearAllPoints()
    button.Count:SetPoint("BOTTOMRIGHT", -C.MARK_IN, C.MARK_IN)
    for _, key in ipairs(OVERLAYS) do
        local region = button[key]
        if region then
            region:ClearAllPoints()
            region:SetAllPoints(button)
        end
    end
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    Button.Theme(button)
end

function Button.New(holder, bag, slot)
    local button = CreateFrame("ItemButton", NAME:format(bag, slot), holder, TEMPLATE)
    button:SetID(slot)
    Button.Dress(button)
    button.padSecure, button.padHints, button.padMenu = PAD_KEYS, PAD_HINTS, PadMenu
    button.marks = Marks(button)
    button.guard = "free"
    button:HookScript("OnEnter", OnEnter)
    button:HookScript("OnClick", OnClick)
    button:HookScript("OnMouseUp", OnMouseUp)
    button:HookScript("OnDragStart", Moved)
    button:HookScript("OnReceiveDrag", Moved)
    Button.Size(button)
    return button
end

local function TheyDrawLevel()
    return ns.BiS ~= nil and ns.BiS.On() and ns.QoLSettings.Get("bisBagMarks") == true
end

local function TheyDrawJunk()
    return ns.ScrapMarker ~= nil and ns.ScrapMarker.On() and ns.QoLSettings.Get("scrapMarkerShow") == true
end

function Button.Mark(button, f)
    local set = button.marks
    if not f and set.unwearable then button.icon:SetVertexColor(1, 1, 1) end
    set.unwearable = f and (Items.Unwearable(f) or S.Get("markUnusable") and Unusable.Is(f))
    if not f then return set:Hide() end
    set:Show()
    local level = S.Get("markLevel") and f.ilvl and f.ilvl > 1 and not TheyDrawLevel()
    set.level:SetText(level and f.ilvl or "")
    if level then
        local c = set.unwearable and St.RED_RGB or f.quality and ITEM_QUALITY_COLORS[f.quality] or T.fg
        set.level:SetTextColor(c.r, c.g, c.b)
    end
    set.bind:SetShown(S.Get("markBound") and f.boe == true)
    set.junk:SetShown(S.Get("markJunk") and f.junk == true and not TheyDrawJunk())
    set.lock:SetShown(S.Get("markLock") and f.locked == true)
    local look = S.Get("markLook") and Items.Look(f) or nil
    set.look:SetShown(look ~= nil)
    set.look:SetDesaturated(look == Items.LOOK_ALT)
    set.look:SetAlpha(look == Items.LOOK_ALT and ALT_LOOK_ALPHA or 1)
    Arrange(button)
end

local function Cooldown(button, hasItem)
    button:UpdateCooldown(hasItem)
    if button.marks.unwearable then
        local c = St.RED_RGB
        button.icon:SetVertexColor(c.r, c.g, c.b)
    end
end

function Button.Draw(button)
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local info = GetContainerItemInfo(bag, slot)
    local quality = info and info.quality
    Button.Texture(button, info and info.iconFileID)
    SetItemButtonCount(button, info and info.stackCount or 0)
    button.busy = info ~= nil and info.isLocked
    SetItemButtonDesaturated(button, button.busy)
    button:SetItemButtonQuality(quality, info and info.hyperlink)
    local quest = info and GetContainerItemQuestInfo(bag, slot)
    local wanted = quest and (quest.isQuestItem or quest.questID)
    Button.Edge(button, quality, wanted and button.square and St.FOREVER_GOLD_RGB or Specialty(bag))
    button.facts = info and Items.Facts(bag, slot) or nil
    Button.Mark(button, button.facts)
    Button.Guard(button)
    Cooldown(button, info ~= nil)
    button:UpdateNewItem(quality)
    button:UpdateJunkItem(quality, info and info.hasNoValue)
    button:UpdateQuestItem(quest and quest.isQuestItem, quest and quest.questID, quest and quest.isActive)
    return info ~= nil
end

function Button.Free(button, n)
    local text = button.freeText
    if not n then
        if text then text:Hide() end
        return
    end
    if not text then
        text = ns.Font(button, S.Get("freeSize"), "OUTLINE", T.muted)
        text:SetPoint("CENTER")
        button.freeText = text
    end
    ns.Shared.Parts.HudFont(text, S.Get("font"), S.Get("freeSize"), "OUTLINE")
    text:SetText(n)
    text:Show()
end

function Button.Total(button, n)
    SetItemButtonCount(button, n)
    Arrange(button)
end

function Button.Fade(button, alpha)
    getmetatable(button).__index.SetAlpha(button, alpha)
end

function Button.Dim(button, dim)
    Button.Fade(button, dim and (Themes.Dim() or C.DIM_ALPHA) or 1)
end

function Button.Cooldown(button)
    Cooldown(button, button:HasItem())
end

function Button.Remark(button)
    if not button:IsVisible() then
        button.has = nil
        return
    end
    Button.Mark(button, button.facts)
    Button.Cooldown(button)
end

function Button.Locked(button)
    local info = GetContainerItemInfo(button:GetParent():GetID(), button:GetID())
    button.busy = info ~= nil and info.isLocked
    SetItemButtonDesaturated(button, button.busy)
end
