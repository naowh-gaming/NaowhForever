-- Consumes.lua: read pre-pull buffs, apply raid requirements and keep the last readable snapshot.
local ns = _G.NaowhForever
local RT = ns.RaidTools
local S = RT.Settings
local C = { columns = { "Flask", "Food", "Elixir", "Juju", "Main hand" },
    roles = { "Tank", "Healer", "Melee", "Caster", "Ranged", "Unassigned" } }
RT.Consumes = C
local MINUTE, MAX_AURAS, MAX_HISTORY = 60, 255, 12
local MAIN_HAND, MILLISECONDS = 0, 1000
local DEFAULTS = { true, true, false, false, false }
local GENERIC = "General"
local history, overrides = {}, {}
local spells = {}
local function Register(column, ids)
    for _, id in ipairs(ids) do spells[id] = column end
end
Register(1, { 17626, 17627, 17628, 17629, 1293740, 1293741, 1293742, 1293743 })
Register(2, ns.WELL_FED)
Register(3, { 17538, 11334, 1250918, 11328, 3160, 2374, 1250986, 1250940, 1250941, 1250981,
    1250985, 1250984, 17537, 11405, 3164, 8212, 2367, 17038, 1245249, 17539, 11390, 439959,
    1250971, 1245244, 11474, 1310077, 7844, 21920, 1250972, 1250926, 1250925, 1250924, 1250922,
    1250989, 17535, 11396, 1250988, 3166, 1250979, 1250978, 1250976, 1250974, 11348, 11349,
    3220, 673, 1250931, 1250928, 1250920, 3593, 2378, 11371, 1250948, 24363, 1250944, 1250942,
    1250932, 24361, 3223, 3222, 3219 })
Register(4, { 16322, 16323, 16325, 16326, 16327, 16329 })
local function Clean(value)
    if not issecretvalue(value) then return value end
    return nil
end

function C.Locked()
    return InCombatLockdown() or C_Secrets.ShouldAurasBeSecret()
end

function C.Raid()
    local name, kind, _, _, _, _, _, instance = GetInstanceInfo()
    if Clean(kind) == "raid" then
        for _, raid in ipairs(RT.Raids) do
            if raid.instance == Clean(instance) then return raid.name end
        end
        if Clean(name) and name ~= "" then return name end
    end
    return RT.RaidList.TargetRaid() or GENERIC
end

function C.Required(raid, role, index, demo)
    local rules = demo or S.Get("consumeRules")
    local group = rules and rules[raid]
    local row = group and group[role]
    if row and row[index] ~= nil then return row[index] end
    return DEFAULTS[index]
end

function C.ToggleRule(raid, role, index, demo)
    local rules = demo or S.Get("consumeRules") or {}
    rules[raid] = rules[raid] or {}
    local row = rules[raid][role] or {}
    row[index] = not C.Required(raid, role, index, demo)
    rules[raid][role] = row
    if not demo then S.Set("consumeRules", rules) end
end

function C.SetRole(name, role)
    overrides[name] = role
end

local DAMAGE = { MAGE = "Caster", WARLOCK = "Caster", PRIEST = "Caster", HUNTER = "Ranged",
    WARRIOR = "Melee", ROGUE = "Melee", PALADIN = "Melee" }
local function Role(unit, class, name)
    if overrides[name] then return overrides[name] end
    local role = Clean(UnitGroupRolesAssigned(unit))
    if role == "TANK" then return "Tank" end
    if role == "HEALER" then return "Healer" end
    if role == "DAMAGER" or class == "MAGE" or class == "WARLOCK" or class == "HUNTER" or class == "ROGUE" then
        return DAMAGE[class] or "Unassigned"
    end
    return "Unassigned"
end

local function Add(row, col, name, expires, icon)
    local cell = row[col]
    if not cell then
        cell = { buffs = {} }
        row[col] = cell
    end
    local buff = { name = name or ns.L(C.columns[col]), expires = expires, icon = icon }
    table.insert(cell.buffs, buff)
    if not cell.first or (expires or math.huge) < (cell.first.expires or math.huge) then cell.first = buff end
end

local function Weapon(row, now)
    local enchants = C_Item.GetWeaponEnchantInfo(MAIN_HAND)
    if not Clean(enchants) then return end
    for _, e in pairs(enchants) do
        local kind = Clean(e.enchantType)
        if Clean(e.hasEnchant) == nil then return end
        if e.hasEnchant then
            if not kind then return end
            if kind == Enum.ItemEnchantType.Temporary or kind == Enum.ItemEnchantType.Imbue then
                local ms = Clean(e.timeLeft)
                Add(row, 5, ns.L("Main hand"), ms and ms > 0 and now + ms / MILLISECONDS or nil)
            end
        end
    end
    row.weaponKnown = true
end

local function Member(unit, now)
    local name = Clean(GetUnitName(unit, true))
    local _, class = UnitClass(unit)
    class = Clean(class)
    local row = { name = name or ns.L("Unknown"), class = class, unit = unit, role = "Unassigned" }
    if not name or name == "" or not Clean(UnitExists(unit)) then return row end
    row.role = Role(unit, class, name)
    row.mine = Clean(UnitIsUnit(unit, "player"))
    local online = Clean(UnitIsConnected(unit))
    if not online then row.offline = online == false; return row end
    if not row.mine and not Clean(UnitIsVisible(unit)) then return row end
    if row.mine then Weapon(row, now) end
    for i = 1, MAX_AURAS do
        local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
        if issecretvalue(aura) then break end
        if not aura then row.known = true; break end
        local id = Clean(aura.spellId)
        if not id then break end
        local col = spells[id]
        if col then
            local ends = Clean(aura.expirationTime)
            if not ends or ends == 0 or ends > now then
                Add(row, col, Clean(aura.name), ends and ends > 0 and ends or nil, Clean(aura.icon))
            end
        end
    end
    return row
end

function C.Update(rows, dirty)
    if C.Locked() then return end
    local now = GetTime()
    for i, row in ipairs(rows) do
        local changed = dirty[row.unit] or (row.mine and dirty.player)
        if not changed then
            for col = 1, #C.columns do
                local first = row[col] and row[col].first
                if first and first.expires and first.expires <= now then changed = true; break end
            end
        end
        if changed then rows[i] = Member(row.unit, now) end
    end
    rows.at = now
end

function C.Scan()
    if C.Locked() then return end
    local now = GetTime()
    local rows = { at = now, raid = C.Raid() }
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do rows[i] = Member("raid" .. i, now) end
    else
        rows[1] = Member("player", now)
        for i = 1, GetNumSubgroupMembers() do rows[i + 1] = Member("party" .. i, now) end
    end
    return rows
end

local SAMPLE = {
    { "Aldren", "WARRIOR", "Tank" }, { "Brindle", "DRUID", "Healer" }, { "Caelia", "MAGE", "Caster" },
    { "Darrow", "ROGUE", "Melee" }, { "Elowen", "PRIEST", "Healer" }, { "Fen", "HUNTER", "Ranged" },
    { "Grimm", "WARLOCK", "Caster" }, { "Helia", "PALADIN", "Healer" }, { "Isen", "WARRIOR", "Tank" },
    { "Juniper", "DRUID", "Caster" }, { "Kestrel", "HUNTER", "Ranged" }, { "Lumen", "PRIEST", "Healer" },
}
local SAMPLE_ICONS = { 134842, 134062, 134812, 134135, 134806 }
local SAMPLE_TIMES = { 102, 24, 38, 12, 26 }
local SAMPLE_NAMES = { "Mira", "Nessa", "Oren", "Perrin", "Quill", "Runa", "Soren", "Tova", "Ulric", "Vera",
    "Wren", "Xara", "Yara", "Zev", "Ansel", "Bryn", "Cora", "Dain", "Eira", "Finn", "Gale", "Holt", "Ivy",
    "Jora", "Kael", "Lyra", "Moss", "Nora" }
function C.Preview(demo)
    local rows = { at = GetTime(), raid = GENERIC, preview = true, demo = demo or {} }
    for i = 1, #SAMPLE + #SAMPLE_NAMES do
        local sample = SAMPLE[(i - 1) % #SAMPLE + 1]
        local row = { name = SAMPLE_NAMES[i - #SAMPLE] or sample[1], class = sample[2], role = sample[3], known = i ~= 6, weaponKnown = i == 1 }
        rows[i] = row
        for j, duration in ipairs(SAMPLE_TIMES) do
            if row.known and not ((i == 2 and j == 1) or (i == 5 and j == 2) or (i == 9 and j < 3))
                and (j < 5 or row.weaponKnown) then
                local minutes = (i == 3 and j == 1 or i == 7 and j == 2) and 2 or math.max(1, duration - ((i - 1) % #SAMPLE + 1))
                Add(row, j, j == 1 and ns.L("Sample flask") or ns.L(C.columns[j]), rows.at + minutes * MINUTE, SAMPLE_ICONS[j])
            end
        end
    end
    return rows
end

function C.Score(rows)
    local counts = { ready = 0, missing = 0, low = 0, unknown = 0 }
    local warn = S.Get("consumeWarn") * MINUTE
    for _, row in ipairs(rows) do
        row.state = row.known and "ready" or "unknown"
        row.issues = row.issues or {}
        wipe(row.issues)
        local required = false
        for i, label in ipairs(C.columns) do
            local need = C.Required(rows.raid, row.role, i, rows.demo)
            local cell = row[i] or {}
            row[i] = cell
            cell.need = need
            local ends = cell.first and cell.first.expires
            cell.left = ends and math.max(0, ends - rows.at)
            local known = (i == 5 and row.weaponKnown) or (i ~= 5 and row.known)
            if cell.first then
                cell.state = cell.left and cell.left <= warn and "low" or "ready"
            else
                cell.state = known and "missing" or "unknown"
            end
            if need then
                required = true
                if cell.state == "missing" or cell.state == "low" then
                    local fmt = cell.state == "low" and "%s expiring" or "%s missing"
                    table.insert(row.issues, ns.L(fmt, ns.L(label)))
                    if row.state ~= "missing" then row.state = cell.state end
                elseif cell.state == "unknown" and row.state == "ready" then row.state = "unknown" end
            end
        end
        if not required then row.state = "unknown" end
        counts[row.state] = counts[row.state] + 1
    end
    return counts
end

function C.Remember(rows, boss)
    if not rows or rows.preview or issecretvalue(boss) or not boss then return end
    for _, row in ipairs(rows) do
        if row.mine and row.known then
            local buffs = {}
            for i = 1, #C.columns do
                for _, buff in ipairs(row[i] and row[i].buffs or {}) do table.insert(buffs, buff.name) end
            end
            table.insert(history, 1, boss .. "   -   " .. (#buffs > 0 and table.concat(buffs, ", ") or ns.L("None")))
            history[MAX_HISTORY + 1] = nil
            return
        end
    end
end

function C.History()
    return table.concat(history, "\n")
end

