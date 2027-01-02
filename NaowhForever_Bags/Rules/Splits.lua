-- Splits.lua: a By Type section shown as smaller ones, a part for each kind of item, gear slot or quality in it, for each window (Bags.Splits).
local ns = _G.NaowhForever

local GetItemClassInfo = C_Item.GetItemClassInfo
local GetItemSubClassInfo = C_Item.GetItemSubClassInfo

local B = ns.Bags

local SPLITS, FOLDED = "catSplit", "catFolded"
local KIND_STEP = 100
local PART_KEY = "%s>%s"
local QUALITY_NAME = "ITEM_QUALITY%d_DESC"
local BEST = 7
local SAME_SLOT = { INVTYPE_ROBE = "INVTYPE_CHEST", INVTYPE_RANGEDRIGHT = "INVTYPE_RANGED" }
local TEXT_REST = ns.L("The Rest")

local slotAt = {}
for i, name in ipairs(B.C.SLOTS) do slotAt[name] = i end
local LAST = #B.C.SLOTS + 1

local function SlotName(f)
    return SAME_SLOT[f.equipLoc] or f.equipLoc
end

local MODES = {
    kind = {
        At = function(f) return (f.classID or 0) * KIND_STEP + (f.subclassID or 0) end,
        Name = function(f)
            local name = f.classID and f.subclassID and GetItemSubClassInfo(f.classID, f.subclassID)
            if name and name ~= "" then return name end
            return f.classID and GetItemClassInfo(f.classID)
        end,
    },
    slot = {
        At = function(f) return slotAt[SlotName(f)] or LAST end,
        Name = function(f) return slotAt[SlotName(f)] and _G[SlotName(f)] end,
    },
    quality = {
        At = function(f) return BEST - (f.quality or 0) end,
        Name = function(f) return _G[QUALITY_NAME:format(f.quality or 0)] end,
    },
}

local Splits = { ORDER = { "kind", "slot", "quality" } }
local stores = { bags = B.Bind(Splits, "bags"), bank = B.Bind(Splits, "bank") }
B.Splits = stores.bags

function Splits.For(_, kind)
    return stores[kind]
end

function Splits.Is(_, mode)
    return MODES[mode] ~= nil
end

function Splits.Of(kind, section)
    local splits = B.TypeDB(kind)[SPLITS]
    local mode = type(splits) == "table" and splits[section]
    return MODES[mode] and mode or nil
end

function Splits.Forget(kind, section)
    B.TypeTable(kind, SPLITS)[section] = nil
    local folded, first = B.TypeTable(kind, FOLDED), PART_KEY:format(section, "")
    for key in pairs(folded) do
        if key:sub(1, #first) == first then folded[key] = nil end
    end
end

function Splits.Set(kind, section, mode)
    if mode == Splits.Of(kind, section) then return end
    Splits.Forget(kind, section)
    B.TypeTable(kind, SPLITS)[section] = mode
    B.TypeChanged(kind, SPLITS)
end

function Splits.Key(kind, section, f)
    return PART_KEY:format(section, MODES[Splits.Of(kind, section)].At(f))
end

function Splits.Parts(kind, section, buttons)
    local mode = MODES[Splits.Of(kind, section)]
    local parts, byAt = {}, {}
    for _, button in ipairs(buttons) do
        local at = button.gap and button.at or mode.At(button.facts)
        local part = byAt[at]
        if not part then
            local name = button.gap and button.name or mode.Name(button.facts) or TEXT_REST
            part = { at = at, key = PART_KEY:format(section, at), name = name, list = {} }
            byAt[at], parts[#parts + 1] = part, part
        end
        part.list[#part.list + 1] = button
    end
    table.sort(parts, function(a, b) return a.at < b.at end)
    return parts
end
