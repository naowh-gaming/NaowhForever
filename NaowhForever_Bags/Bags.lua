-- Bags.lua: the Bags module's settings, its table (ns.Bags), and whether its window runs or steps aside.
local ns = _G.NaowhForever
local F = ns.FEATURES.bags

local S = ns.UI.ModuleSettings("bags", {
    enabled = F.enabled,
    columns = 10,
    barMode = "always", goldPosition = "bottom", mainFree = F.mainFree, squareIcons = F.squareIcons, masque = F.masque,
    specialtyColors = F.specialtyColors, quickActions = F.quickActions,
    reagentColor = { r = 0.2, g = 0.9, b = 0.6 },
    ammoColor = { r = 1, g = 0.72, b = 0.2 },
    soulColor = { r = 0.76, g = 0.45, b = 1 },
    otherColor = { r = 0.25, g = 0.6, b = 1 },
    font = "", stackSize = 0, markSize = 11, goldSize = 12, freeSize = 14, bagCountSize = 10, cooldownSize = 12,
    categorySize = 11, categoryColor = false, goldColor = false,
    categories = true, splitSets = F.splitSets, holdPlaces = F.holdPlaces,
    ammoBag = true, ammoFolded = false, ammoSign = F.ammoSign, ammoStacks = "",
    soulBag = true, soulFolded = false, soulSign = F.soulSign, soulStacks = "", questLast = F.questLast,
    compactHeader = F.compactHeader, quickShortcut = F.quickShortcut,
    showCharacters = true, showView = true, showSort = true,
    showReals = F.showReals, balanceIDs = "",
    bagCorner = "auto", bagX = 90, bagY = 110,
    reagentSection = true,
    keyringSection = true,
    bank = true, bankView = F.bankView,
    guildBank = true,
    scale = 1,
    slotSize = 37,
    spacing = 4,
    fillTopDown = true,
    foldEmpty = true,
    hideEmpty = F.hideEmpty,
    combineStacks = F.combineStacks,
    layout = "flow",
    sorter = "nf",
    sortOrder = "type",
    sortFromEnd = false,
    autoSort = false,
    newKeep = "close", newKinds = F.newKinds, catHidden = {},
    markLevel = true,
    markBound = true,
    markJunk = true,
    markLock = true,
    markLook = F.markLook,
    markUnusable = F.markUnusable,
    levelCorner = "BOTTOMRIGHT", boundCorner = "TOPLEFT", junkCorner = "TOPRIGHT", lockCorner = "BOTTOMLEFT",
    lookCorner = "RIGHT", starCorner = "BOTTOMLEFT", upgradeCorner = "TOPRIGHT",
    theme = "nf",
    dock = true,
    withCharacter = F.withCharacter,
})
ns.BagsSettings = S

local BANK_KEYS = { categories = "bankCategories", columns = "bankColumns", layout = "bankLayout" }
local BANK_TYPES = "catBank"
local TYPE_KEYS = { "catOrder", "catHidden", "catFolded", "catNames", "catCustom", "catPins", "catBreak", "catSpots",
    "catChecks", "catGroups", "catGroup", "catSplit" }

local B = { Settings = S }
ns.Bags = B

function B.Other()
    return ns.Shared.Bags.OtherAddon()
end

function B.On()
    return S.Get("enabled") == true and B.Other() == nil
end

function B.ViewSetting(kind, key)
    if kind == "bank" and S.Get("bankView") then
        local value = S.Raw(BANK_KEYS[key])
        if value ~= nil then return value end
    end
    return S.Get(key)
end

local function BankTypes()
    local own = S.Raw(BANK_TYPES)
    return type(own) == "table" and own or nil
end

function B.TypeDB(kind)
    return kind == "bank" and BankTypes() or S.DB()
end

function B.TypeKind(kind)
    return kind == "bank" and S.Get("bankView") and BankTypes() and "bank" or "bags"
end

function B.SplitTypes()
    if not S.Get("bankView") or BankTypes() then return end
    local own = {}
    for _, key in ipairs(TYPE_KEYS) do
        local saved = S.Raw(key)
        if type(saved) == "table" then own[key] = CopyTable(saved) end
    end
    S.DB()[BANK_TYPES] = own
end

function B.Bind(functions, kind)
    return setmetatable({}, { __index = function(store, name)
        local fn = functions[name]
        if type(fn) ~= "function" then return fn end
        store[name] = function(...) return fn(kind, ...) end
        return store[name]
    end })
end

function B.Table(key)
    local t = S.Raw(key)
    if type(t) ~= "table" then
        t = {}
        S.DB()[key] = t
    end
    return t
end

function B.Changed(key)
    S.Set(key, S.Raw(key))
end

function B.TypeTable(kind, key)
    local db = B.TypeDB(kind)
    if type(db[key]) ~= "table" then db[key] = {} end
    return db[key]
end

function B.TypeChanged(kind, key)
    B.Changed(kind == "bank" and BankTypes() and BANK_TYPES or key)
end
