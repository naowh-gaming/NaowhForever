-- Groups.lua: the groups your By Type sections sit in, each with a name, and which section is in which, for each window (Bags.Groups).
local ns = _G.NaowhForever

local B = ns.Bags

local LIST, MEMBERS, FOLDED = "catGroups", "catGroup", "catFolded"
local GROUP_ID = "g%d"
local SET_SECTION, SETS = "^set:", "sets"

local Groups = {}
local stores = { bags = B.Bind(Groups, "bags"), bank = B.Bind(Groups, "bank") }
B.Groups = stores.bags

local function Saved(kind, key)
    local t = B.TypeDB(kind)[key]
    return type(t) == "table" and t or nil
end

local function Find(kind, id)
    for i, group in ipairs(Saved(kind, LIST) or {}) do
        if group.id == id then return group, i end
    end
end

function Groups.For(_, kind)
    return stores[kind]
end

function Groups.List(kind)
    return Saved(kind, LIST) or {}
end

function Groups.Exists(kind, id)
    return Find(kind, id) ~= nil
end

function Groups.Name(kind, id)
    local group = Find(kind, id)
    return group and group.name or id
end

function Groups.Rename(kind, id, name)
    local group = Find(kind, id)
    name = name and name:match("^%s*(.-)%s*$") or ""
    if not group or name == "" then return end
    group.name = name
    B.TypeChanged(kind, LIST)
end

function Groups.Of(kind, section)
    local members = Saved(kind, MEMBERS)
    if not members then return nil end
    local id = members[section]
    if id == nil and section:find(SET_SECTION) then id = members[SETS] end
    return id and Find(kind, id) and id or nil
end

function Groups.Follows(kind, section)
    local members = Saved(kind, MEMBERS)
    return section:find(SET_SECTION) ~= nil and not (members and members[section] ~= nil)
end

function Groups.New(kind, name)
    local list = B.TypeTable(kind, LIST)
    local n = 1
    while Find(kind, GROUP_ID:format(n)) do n = n + 1 end
    list[#list + 1] = { id = GROUP_ID:format(n), name = name }
    return GROUP_ID:format(n)
end

local function DropEmpty(kind)
    local used = {}
    for _, id in pairs(Saved(kind, MEMBERS) or {}) do used[id] = true end
    local list, folded = Saved(kind, LIST) or {}, Saved(kind, FOLDED) or {}
    for i = #list, 1, -1 do
        if not used[list[i].id] then folded[table.remove(list, i).id] = nil end
    end
end

function Groups.Set(kind, section, id)
    local members = B.TypeTable(kind, MEMBERS)
    members[section] = id
    if not id and Groups.Of(kind, section) then members[section] = false end
    DropEmpty(kind)
    B.TypeChanged(kind, MEMBERS)
end

function Groups.Remove(kind, id)
    local members = Saved(kind, MEMBERS) or {}
    for section, group in pairs(members) do
        if group == id then members[section] = nil end
    end
    DropEmpty(kind)
    B.TypeChanged(kind, MEMBERS)
end

function Groups.Forget(kind, section)
    local members = Saved(kind, MEMBERS)
    if not (members and members[section] ~= nil) then return end
    members[section] = nil
    DropEmpty(kind)
end

function Groups.Arrange(kind, sections)
    local blocks, byGroup = {}, {}
    for _, section in ipairs(sections) do
        local id = Groups.Of(kind, section.id)
        local block = id and byGroup[id]
        if not block then
            block = { id = id or section.id, group = id, sections = {} }
            blocks[#blocks + 1] = block
            if id then byGroup[id] = block end
        end
        block.sections[#block.sections + 1] = section
    end
    return blocks
end
