-- Exercise recycled slot visuals at both size limits without a client.
local function noop() end
local settings = { squareIcons = false, slotSize = 28, markSize = 12, stackSize = 0, font = "", freeSize = 14, cooldownSize = 12,
    reagentColor = { r = 1 }, soulColor = { r = 2 }, ammoColor = { r = 3 }, otherColor = { r = 4 } }
local function Region()
    local r = setmetatable({}, { __index = function(_, key) if key:find("^%u") then return noop end end })
    function r:GetFrameLevel() return 1 end
    function r:GetFont() return "original", 13, "OUTLINE" end
    function r:SetFont(font, size) self.font, self.size = font, size end
    function r:SetSize(size) self.size = size end
    function r:SetAllPoints(p) self.target = p end
    function r:SetPoint(point, x, y) self.point, self.x, self.y = point, x, y end
    function r:SetCountdownFont(name) self.countdown = name end
    function r:SetText(text) self.text = text end
    function r:SetTextColor(red, green) self.red, self.green = red, green end
    function r:SetVertexColor(red, green) self.red, self.green = red, green end
    function r:SetAlpha(a) self.alpha = a end
    function r:Show() self.hidden = false end
    function r:Hide() self.hidden = true end
    function r:SetShown(on) self.hidden = not on end
    function r:SetDesaturated(on) self.grey = on end
    function r:SetTexCoord(c) self.crop = c end
    function r:AddMaskTexture() self.masked = true end
    function r:RemoveMaskTexture() self.masked = false end
    function r:CreateTexture() return Region() end
    return r
end
local family, bag, color, empty, quest = 0, 5, nil, false, { isQuestItem = false }
local cooldownFont = Region()
local class, classID, level = "PRIEST", 5, 39
local bound, looks = false, { reads = 0 }
local itemID, kind, sub, required, loc = 1, 7, 0, 0, ""
local red = { r = 0.97, g = 0.44, b = 0.44 }
local unusable = {}
local listeners, applied = {}, nil
local B = { Unusable = unusable, On = function() return true end, C = { TOOLS = {}, FISHING_POLE = 20, SLOT = 37, MARK_IN = 2, ICON_ZOOM = 0.08, DIM_ALPHA = 0.25, REAGENT_BAG = 5 }, Themes = { Slot = function() return {} end, Dim = noop },
    Settings = { Get = function(key) return settings[key] end, OnChange = function(fn) listeners[#listeners + 1] = fn end }, Lock = { Is = noop }, News = { Is = noop } }
local env = setmetatable({
    NaowhForever = { Bags = B, THEME = {}, L = tostring, Font = Region, OnApply = function(fn) applied = fn end,
        UI = { FontPath = tostring }, Shared = { Items = {}, ClassLocks = {}, Style = { RED_RGB = red, FOREVER_GOLD_RGB = { r = 6 } }, Parts = { HudFont = function(fs, _, size) fs.size = size end } },
        Border = function() return { SetColor = function(_, value) color = value end } end },
    UnitClass = function() return class, class, classID end, UnitLevel = function() return level end,
    Enum = { ItemQuality = { Poor = 0 }, ItemClass = { Armor = 4, Weapon = 2 } },
    C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, loc, nil, kind, sub end,
        GetItemInfo = function() return "Item", nil, 3, 68, required end, GetDetailedItemLevelInfo = function() return 68 end },
    C_TransmogCollection = {
        GetItemInfo = function()
            looks.reads = looks.reads + 1
            if looks.source then return 1, looks.source end
        end,
        GetAppearanceInfoBySource = function() return looks.info end,
        PlayerHasTransmogByItemInfo = function() return looks.has == true end,
        PlayerCanCollectSource = function() return true, looks.mine == true end,
        AccountCanCollectSource = function() return true, looks.account == true end,
    },
    C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end },
    wipe = function(t) for key in pairs(t) do t[key] = nil end end,
    C_Container = { GetContainerNumFreeSlots = function() return 1, family end,
        GetContainerItemInfo = function() return not empty and { quality = 3, iconFileID = 10, itemID = itemID, hyperlink = "item:" .. itemID, stackCount = 1, isBound = bound } or nil end,
        GetContainerItemQuestInfo = function() return quest end },
    bit = { band = function(value) return value % 4 end }, ITEM_QUALITY_COLORS = { [3] = { r = 5 } },
    SetItemButtonCount = noop, SetItemButtonDesaturated = noop,
    SetItemButtonTexture = function(button) button.icon:SetTexCoord(0) end,
    CreateFont = function(name) cooldownFont.name = name return cooldownFont end,
    CreateFrame = function()
        local button = Region()
        function button:GetID() return 1 end
        function button:HasItem() return not empty end
        function button:UpdateCooldown(hasItem)
            if hasItem then self.icon:SetVertexColor(1, 1, 1) end
        end
        button.GetParent = function() return { GetID = function() return bag end } end
        button.icon, button.Count, button.Mask = Region(), Region(), Region()
        button.NormalTexture, button.PushedTexture, button.IconBorder = Region(), Region(), Region()
        button.IconQuestTexture, button.IconOverlay, button.Cooldown = Region(), Region(), Region()
        button.IconOverlay2, button.Highlight, button.HighlightTexture = Region(), Region(), Region()
        button.NewItemTexture, button.flash, button.rim = Region(), Region(), false
        -- The game's item button shows its border with the quality, and its SetAlpha sets the border's alpha.
        function button:SetItemButtonQuality(quality) if quality then self.IconBorder:Show() else self.IconBorder:Hide() end end
        function button:SetAlpha(a) self.IconBorder:SetAlpha(a) end
        local frame = setmetatable({ SetAlpha = function(self, a) self.faded = a end }, getmetatable(button))
        return setmetatable(button, { __index = frame })
    end,
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("Shared/Game/Search.lua")), env)()
setfenv(assert(loadfile("Shared/Game/Bags.lua")), env)()
setfenv(assert(loadfile("Shared/Game/Gear.lua")), env)()
setfenv(assert(loadfile("NaowhForever_Bags/Rules/Items.lua")), env)()
setfenv(assert(loadfile("NaowhForever_Bags/View/Skins.lua")), env)()
setfenv(assert(loadfile("NaowhForever_Bags/View/Button.lua")), env)()

-- Whether gear is an upgrade: the Stat Weights' word for it, and an upgrade when they can't say.
do
    local Items, ns = B.Items, env.NaowhForever
    local made, refreshed, verdict, changed = {}, 0, nil, nil
    local create = env.CreateFrame
    env.CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(name) self.events[name] = true end
        function f:SetScript(_, fn) self.fn = fn end
        made[#made + 1] = f
        return f
    end
    B.Window = { Refresh = function() refreshed = refreshed + 1 end }
    B.BankWindow = { Relayout = function() refreshed = refreshed + 1 end }
    local gear, cloth = { gear = true, id = 1, link = "item:1" }, { id = 2, link = "item:2" }
    local Up = ns.Shared.Search.Matcher("upgrade")
    assert(Up(gear) and Items.Upgrade(gear) == Items.UNKNOWN, "without the BiS module gear counts as an upgrade")
    assert(not Up(cloth), "what isn't gear never does")
    assert(#made == 0, "and nothing is watched")
    ns.StatWeights = { OnChange = function(fn) changed = fn end,
        IsUpgrade = function(id, link) assert(id == 1 and link == "item:1") return verdict end }
    assert(not Up(cloth) and #made == 0, "nor for a rule that only meets other items")
    assert(Up(gear) and Items.Upgrade(gear) == Items.UNKNOWN, "gear they can't judge counts as one")
    verdict = true
    assert(Up(gear) and Items.Upgrade(gear) == true, "an upgrade is one")
    verdict = false
    assert(not Up(gear) and ns.Shared.Search.Matcher("!upgrade")(gear), "one that isn't is left out")
    assert(#made == 1 and made[1].events.PLAYER_EQUIPMENT_CHANGED, "from then on your gear is watched, once")
    made[1].fn()
    assert(refreshed == 2, "and what you put on sorts both windows again")
    changed()
    assert(refreshed == 4, "as new weights do")
    ns.StatWeights, env.CreateFrame = nil, create
end
local b = B.Button.New({}, bag, 1)
assert(b.size == 28 and b.IconBorder.target == b and b.IconQuestTexture.target == b and b.IconOverlay.target == b)
assert(b.Count.font == "original" and b.Count.size == 13)
assert(b.Count.point == "BOTTOMRIGHT" and b.Count.x == -2 and b.Count.y == 2)
assert(b.marks.level.size == 12 and b.marks.bind.size == 12)
assert(cooldownFont.size == 12 and b.Cooldown.countdown == cooldownFont.name)
settings.cooldownSize, settings.markSize = 9, 16
B.Button.Size(b)
assert(cooldownFont.size == 9 and b.marks.level.size == 16)
settings.squareIcons, settings.slotSize, settings.stackSize, settings.font = true, 56, 17, "custom"
B.Button.Size(b)
B.Button.Draw(b)
B.Button.Dim(b, false)
assert(b.size == 56 and b.icon.masked == false and b.icon.crop == 0.08 and b.IconQuestTexture.crop == 0.08)
assert(b.IconBorder.hidden)
B.Button.Dim(b, true)
assert(b.IconBorder.hidden and b.faded == 0.25, "dimming fades the whole button, its marks included")
assert(b.Count.font == "custom" and b.Count.size == 17 and color == 5)

-- The crop takes the quest border's frame off, so a square quest item's own border is gold.
for _, info in ipairs({ { isQuestItem = true }, { isQuestItem = false, questID = 7 } }) do
    quest = info
    B.Button.Draw(b)
    assert(color == 6)
end
settings.squareIcons = false
B.Button.Size(b)
B.Button.Draw(b)
assert(color == 0)
settings.squareIcons, quest = true, { isQuestItem = false }
B.Button.Size(b)

settings.specialtyColors = true
B.Button.Draw(b)
assert(color == 1)
bag = 1
for mask, expected in pairs({ [1] = 3, [2] = 3, [4] = 2, [8] = 4 }) do
    family = mask
    B.Button.Draw(b)
    assert(color == expected)
end
settings.squareIcons, settings.specialtyColors = false, false
B.Button.Size(b)
B.Button.Draw(b)
B.Button.Dim(b, false)
assert(b.icon.masked and not b.IconBorder.hidden and b.faded == 1 and color == 0)
assert(b.icon.crop == 0 and b.IconQuestTexture.crop == 0)

-- An empty slot's art has the same rounded corners, so it is cropped too.
settings.squareIcons, empty = true, true
B.Button.Size(b)
B.Button.Draw(b)
assert(b.icon.crop == 0.08 and b.IconBorder.hidden)
settings.squareIcons, empty = false, false

-- Wearability uses required level, while the number stays the actual item level.
local function Gear(itemClass, subclass, minLevel, equip)
    itemID = itemID + 1
    kind, sub, required, loc = itemClass, subclass, minLevel, equip or "INVTYPE_CHEST"
end
local function CheckGear(blocked)
    B.Button.Draw(b)
    local detail = class .. " " .. level .. " " .. loc .. " subclass " .. sub .. " requires " .. required
    assert(b.marks.level.text == 68, detail)
    assert(b.marks.level.red == (blocked and red.r or 5), "level color " .. detail)
    assert((b.icon.red > b.icon.green) == blocked, "icon color " .. detail)
end
settings.markLevel = true
Gear(4, 1, 40)
CheckGear(true)
B.Button.Cooldown(b)
assert(b.icon.red > b.icon.green)
local bis = Region()
B.Button.LevelFont(bis, b)
assert(bis.red == red.r)
level = 40
CheckGear(false)
for token, limits in pairs({ PRIEST = {1, 1}, MAGE = {1, 1}, WARLOCK = {1, 1}, DRUID = {2, 2}, ROGUE = {2, 2},
    HUNTER = {2, 3}, SHAMAN = {2, 3}, WARRIOR = {3, 4}, PALADIN = {3, 4} }) do
    class = token
    for index, heaviest in ipairs(limits) do
        level = 38 + index
        for armor = 1, 4 do
            Gear(4, armor, 1)
            CheckGear(armor > heaviest)
        end
    end
end
class = "PRIEST"
Gear(4, 0, 41, "INVTYPE_FINGER")
CheckGear(true)
Gear(4, 4, 1, "INVTYPE_CLOAK")
CheckGear(false)
Gear(4, 6, 1, "INVTYPE_SHIELD")
CheckGear(true)
class = "SHAMAN"
CheckGear(false)
class = "PRIEST"
Gear(4, 1, 1)
env.NaowhForever.Shared.ClassLocks[itemID] = 128
CheckGear(true)
env.NaowhForever.Shared.ClassLocks[itemID] = 16
CheckGear(false)
Gear(2, 20, 1, "INVTYPE_2HWEAPON")
CheckGear(false)
Gear(2, 0, 1, "INVTYPE_WEAPON")
CheckGear(true)
settings.markLevel = false
B.Button.Draw(b)
assert(b.marks.level.text == "" and b.icon.red > b.icon.green)
empty = true
B.Button.Draw(b)
assert(b.icon.green == 1)
empty = false
Gear(7, 0, 60, "")
B.Button.Draw(b)
assert(b.icon.green == 1 and b.marks.level.text == "")

-- Anything else that can't be used is red only with its setting on, and stops being red without a redraw.
do
    local blocked, visible = true, true
    unusable.Is = function(f) assert(f.id == itemID) return blocked end
    b.IsVisible = function() return visible end
    B.Button.Draw(b)
    assert(b.icon.green == 1)
    settings.markUnusable = true
    B.Button.Draw(b)
    assert(b.icon.red == red.r)
    B.Button.Cooldown(b)
    assert(b.icon.red == red.r)
    blocked, visible, b.has = false, false, true
    B.Button.Remark(b)
    assert(b.icon.red == red.r and b.has == nil, "a hidden one waits for the next layout to draw it")
    visible, b.has = true, true
    B.Button.Remark(b)
    assert(b.icon.green == 1 and b.has)
    settings.markUnusable = nil
end

-- A look you don't have: bright for this character, faded for another, gone once you have it from any item.
local function Mark(state)
    state.reads, looks = 0, state
    B.Items.LooksChanged()
    B.Button.Draw(b)
    return not b.marks.look.hidden
end
local missing = { appearanceIsCollected = false, sourceIsCollected = false }
Gear(4, 1, 1)
assert(not Mark({ source = 5, info = missing, mine = true }) and looks.reads == 0, "off, it asks the game nothing")
settings.markLook = true
assert(Mark({ source = 5, info = missing, mine = true }) and not b.marks.look.grey and b.marks.look.alpha == 1)
B.Button.Draw(b)
assert(looks.reads == 1, "an item is looked up once")
assert(Mark({ source = 5, info = missing, account = true }) and b.marks.look.grey and b.marks.look.alpha < 1)
bound = true
Gear(4, 1, 1)
assert(not Mark({ source = 5, info = missing, account = true }), "a look for another character is no use once bound to you")
bound = false
Gear(4, 1, 1)
assert(not Mark({ source = 5, info = missing }), "a look nobody can learn")
assert(not Mark({ source = 5, info = { appearanceIsCollected = true, sourceIsCollected = false }, mine = true }),
    "a look you have from another item")
assert(not Mark({ source = 5, has = true, mine = true }) and Mark({ source = 5, mine = true }), "a look the game says nothing of")
assert(not Mark({ mine = true }), "an item with no look")
local newlook = env.NaowhForever.Shared.Search.Matcher("newlook")
Mark({ source = 5, info = missing, account = true })
assert(newlook(b.facts) and not env.NaowhForever.Shared.Search.Matcher("!newlook")(b.facts))
settings.markLook = false
Mark({ source = 5, info = missing, mine = true })
assert(newlook(b.facts), "the search finds looks with the mark off")
Gear(7, 0, 1, "")
B.Button.Draw(b)
assert(not newlook(b.facts))

-- A guild bank slot has no marks or cooldown, but takes the same look.
local guild = env.CreateFrame()
guild.marks = false
B.Button.Dress(guild)
settings.squareIcons = true
B.Button.Size(guild)
B.Button.Texture(guild, 10)
B.Button.Edge(guild, 3)
assert(guild.size == 56 and guild.icon.crop == 0.08 and guild.icon.masked == false and color == 5)

-- Each mark goes where its setting says; marks in one corner stack in a fixed order, whoever drew them.
do
    local function Word(text)
        local mark = Region()
        mark.hidden, mark.text = false, text
        function mark:IsShown() return not self.hidden end
        function mark:GetText() return self.text end
        function mark:ClearAllPoints() self.point = nil end
        function mark:SetPoint(point, x, y) self.point, self.x, self.y = point, x, y end
        return mark
    end
    local function Icon()
        local mark = Word()
        mark.GetText = false
        return mark
    end
    local corners = { levelCorner = "BOTTOMRIGHT", boundCorner = "TOPLEFT", junkCorner = "TOPRIGHT", lockCorner = "BOTTOMLEFT",
        lookCorner = "RIGHT", starCorner = "BOTTOMLEFT", upgradeCorner = "TOPRIGHT" }
    for key, corner in pairs(corners) do settings[key] = corner end
    local function At(mark, point, x, y) return mark.point == point and mark.x == x and mark.y == y end
    local slot = { Count = Icon(), marks = { level = Word(40), bind = Word("BoE"), junk = Icon(), lock = Icon(), look = Icon() } }
    slot.Count.hidden = true
    local set, Place = slot.marks, B.Button.PlaceMarks
    Place(slot, "junkMark", nil)
    assert(At(set.level, "BOTTOMRIGHT", -2, 2) and At(set.bind, "TOPLEFT", 2, -2) and At(set.junk, "TOPRIGHT", -2, -2)
        and At(set.lock, "BOTTOMLEFT", 2, 2) and At(set.look, "RIGHT", -2, 0), "each in its usual corner")
    settings.lockCorner, settings.lookCorner = "BOTTOMRIGHT", "TOPLEFT"
    Place(slot, "junkMark", nil)
    assert(At(set.lock, "BOTTOMRIGHT", set.level, "TOPRIGHT") and At(set.look, "TOPLEFT", set.bind, "BOTTOMLEFT"),
        "a second mark goes above one at the bottom and below one at the top")
    set.level.text = ""
    Place(slot, "junkMark", nil)
    assert(At(set.lock, "BOTTOMRIGHT", -2, 2), "one with nothing to say takes no room")
    slot.Count.hidden = false
    Place(slot, "junkMark", nil)
    assert(At(set.lock, "BOTTOMRIGHT", slot.Count, "TOPRIGHT"), "the stack count keeps its corner")
    slot.Count.hidden, settings.lockCorner, settings.lookCorner = true, "BOTTOMLEFT", "RIGHT"

    local theirs = Icon()
    theirs.level, theirs.rank, theirs.up, theirs.forever, theirs.shade = Word(40), Word("star"), Icon(), Icon(), Icon()
    Place(slot, "bisMarks", theirs)
    assert(theirs.level.point == nil and theirs.rank.point == nil and not theirs.shade.hidden,
        "the BiS List's own level and star stay as it placed them")
    assert(At(set.lock, "BOTTOMLEFT", theirs.rank, "TOPLEFT") and At(set.bind, "TOPLEFT", theirs.forever, "BOTTOMLEFT")
        and At(set.junk, "TOPRIGHT", theirs.up, "BOTTOMRIGHT"), "and ours make room for them")
    settings.levelCorner, settings.starCorner = "TOPRIGHT", "LEFT"
    settings.lockCorner = "LEFT"
    Place(slot, "bisMarks", theirs)
    assert(At(theirs.level, "TOPRIGHT", -2, -2) and At(theirs.up, "TOPRIGHT", theirs.level, "BOTTOMRIGHT")
        and At(theirs.rank, "LEFT", 2, 0) and At(set.lock, "TOPLEFT", theirs.rank, "BOTTOMLEFT"), "moved, they follow the settings too")
    assert(theirs.shade.hidden, "and the shade behind them goes")
    theirs.hidden = true
    local coin = Icon()
    set.junk.hidden = true
    Place(slot, "junkMark", coin)
    assert(At(coin, "TOPRIGHT", -2, -2) and At(set.lock, "LEFT", 2, 0), "hidden ones take no room; the Junk Marker's coin moves as ours does")
    for key in pairs(corners) do settings[key] = nil end
end

-- Masque: asked for only while the setting is on; then it draws the art, and the look the module gives it stands down.
do
    local asked, added, reskinned, laid, changed, reload = 0, 0, 0, 0, nil, nil
    local function Skin(button)
        button.icon.crop = 0.2
        button.icon.GetTexCoord = function() return 0.2, 0.2, 0.2, 0.8 end
    end
    local group = { db = { Disabled = false },
        AddButton = function(_, button, regions, as)
            assert(regions == nil and as == "Item")
            added = added + 1
            Skin(button)
        end,
        ReSkin = function(_, button) reskinned = reskinned + 1 Skin(button) end,
        RegisterCallback = function(_, fn) changed = fn end }
    env.LibStub = function(name, silent)
        assert(name == "Masque" and silent)
        asked = asked + 1
        return env.masque
    end
    env.NaowhForever.ConfirmReload = function(text) reload = text end
    local slot = B.Button.New({}, bag, 1)
    B.Grid = { Resize = function() B.Button.Size(slot) end }
    B.Window.Relayout = function() laid = laid + 1 end
    local function Set(on) settings.masque = on for _, fn in ipairs(listeners) do fn("masque") end end

    settings.squareIcons, settings.slotSize, settings.markLevel = true, 37, false
    B.Button.Size(slot)
    applied()
    assert(asked == 0 and slot.square, "off, Masque isn't looked for")
    Set(true)
    assert(asked == 1 and added == 0 and slot.square, "without Masque nothing changes")
    env.masque = { Group = function(_, addon, name)
        assert(addon == "Naowh Forever" and name == "Bags")
        return group
    end }
    applied()
    assert(added == 1 and laid == 1 and not slot.square and slot.bg.hidden and slot.icon.masked == false,
        "with it, the skin takes the button over")
    B.Button.Draw(slot)
    assert(slot.icon.crop == 0.2 and not slot.IconBorder.hidden, "its crop outlives a new texture, and the quality border is its own")
    empty = true
    B.Button.Draw(slot)
    assert(slot.icon.crop == 0, "an empty slot's art keeps its own crop")
    empty = false
    applied()
    B.Button.Size(slot)
    assert(added == 1 and reskinned == 0, "it is skinned once")
    settings.slotSize = 44
    B.Button.Size(slot)
    assert(added == 1 and reskinned == 1, "and again for a new size")
    slot.icon.GetTexCoord = function() return 0.3, 0.3, 0.3, 0.7 end
    changed(group, "SkinID", "Other")
    B.Button.Draw(slot)
    assert(slot.icon.crop == 0.3 and reload == nil, "another skin brings its own crop")
    group.db.Disabled = true
    changed(group, "Disabled", true)
    assert(reload, "disabling the skin in Masque asks for a reload")
    group.db.Disabled = false
    changed(group, "Disabled", false)
    assert(laid == 2 and not slot.square, "enabling it again doesn't")
    reload = nil
    Set(false)
    assert(reload and asked == 2, "and so does turning the setting off")
    settings.squareIcons, settings.markLevel = false, nil
end
print("PASS bag slot visuals")
