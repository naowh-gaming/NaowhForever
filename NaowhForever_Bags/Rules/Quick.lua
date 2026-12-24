-- Quick.lua: the bag items Comprehend Scroll, Disenchant and Pick Lock can take now, and which one is next (Bags.Quick).
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo

local B = ns.Bags
local C = B.C

local COMPREHEND, DISENCHANT, PICK_LOCK = 1296017, 13262, 1804
local COMPREHENSION, LOCKPICKING = 3012, 633
local SLOT_KEY_SCALE = 1000
local SCROLLS = {
    [211780] = 1, [211785] = 1, [211786] = 1, [211787] = 1,
    [211784] = 15, [211853] = 15, [211854] = 15, [211855] = 15,
    [213543] = 50, [213544] = 50, [213545] = 50, [213546] = 50, [213547] = 50,
    [281015] = 175, [281016] = 175, [281017] = 175, [281018] = 175,
}
local ACTIONS = {
    { spell = COMPREHEND, skill = COMPREHENSION, items = {}, at = {} },
    { spell = DISENCHANT, items = {}, at = {} },
    { spell = PICK_LOCK, skill = LOCKPICKING, items = {}, at = {} },
}

local tries = {}

local Quick = { ACTIONS = ACTIONS }
B.Quick = Quick

local function Key(bag, slot)
    return bag * SLOT_KEY_SCALE + slot
end

local function Rank(action)
    local info = C_SkillInfo.GetSkillLineInfoByID(action.skill)
    return info and info.rank + info.modifier or math.huge
end

local function StillLocked(bag, slot)
    local data = C_TooltipInfo.GetBagItem(bag, slot)
    if not data then return false end
    for _, line in ipairs(data.lines) do
        if line.leftText == LOCKED then return true end
    end
    return false
end

local function Add(action, bag, slot, link, quality)
    local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
    local r = { bag = bag, slot = slot, link = link, quality = quality or 0, guid = C_Item.GetItemGUID(location) }
    if not r.guid then return end
    action.items[#action.items + 1] = r
    action.at[Key(bag, slot)] = r
end

local function ScanDisenchant(action)
    local D = ns.Professions and ns.Professions.Disenchant
    if not D then return end
    local records, count = D.Collect()
    for i = 1, count do
        local r = records[i]
        if D.Ready(r) then Add(action, r.bag, r.slot, r.link, r.quality) end
    end
end

local function ScanSkill(action, needs)
    local rank = Rank(action)
    for bag = BACKPACK_CONTAINER, C.REAGENT_BAG do
        for slot = 1, GetContainerNumSlots(bag) do
            local info = GetContainerItemInfo(bag, slot)
            local need = info and not info.isLocked and needs[info.itemID]
            if need and need <= rank and not B.Lock.Is(info.itemID)
                and (action.spell ~= PICK_LOCK or StillLocked(bag, slot)) then
                Add(action, bag, slot, info.hyperlink, info.quality)
            end
        end
    end
end

function Quick.Scan()
    for _, action in ipairs(ACTIONS) do
        wipe(action.items)
        wipe(action.at)
        if C_SpellBook.IsSpellKnown(action.spell) then
            if action.spell == DISENCHANT then
                ScanDisenchant(action)
            elseif action.spell == COMPREHEND then
                ScanSkill(action, SCROLLS)
            elseif ns.LockboxSkills then
                ScanSkill(action, ns.LockboxSkills)
            end
        end
    end
end

function Quick.At(action, bag, slot)
    return action.at[Key(bag, slot)]
end

local function Before(a, b)
    local tried, other = tries[a.guid] or 0, tries[b.guid] or 0
    if tried ~= other then return tried < other end
    return a.quality < b.quality
end

function Quick.Next(action)
    local best
    for _, r in ipairs(action.items) do
        if not best or Before(r, best) then best = r end
    end
    return best
end

function Quick.Tried(r)
    tries[r.guid] = (tries[r.guid] or 0) + 1
end

function Quick.Casting(action)
    return C_Spell.IsCurrentSpell(action.spell) and not SpellIsTargeting()
end
