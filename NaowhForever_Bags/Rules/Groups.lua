-- Groups.lua: the groups your By Type sections sit in, each with a name, and which section is in which (Bags.Groups).
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings

local LIST, MEMBERS, FOLDED = "catGroups", "catGroup", "catFolded"
local GROUP_ID = "g%d"
local SET_SECTION, SETS = "^set:", "sets"

local Groups = {}
B.Groups = Groups

local function Saved(key)
    local t = S.Raw(key)
    return type(t) == "table" and t or nil
end

local function Find(id)
    for i, group in ipairs(Saved(LIST) or {}) do
        if group.id == id then return group, i end
    end
end

function Groups.List()
    return Saved(LIST) or {}
end

function Groups.Exists(id)
    return Find(id) ~= nil
end

function Groups.Name(id)
    local group = Find(id)
    return group and group.name or id
end

function Groups.Rename(id, name)
    local group = Find(id)
    name = name and name:match("^%s*(.-)%s*$") or ""
    if not group or name == "" then return end
    group.name = name
    B.Changed(LIST)
end

function Groups.Of(section)
    local members = Saved(MEMBERS)
    if not members then return nil end
    local id = members[section]
    if id == nil and section:find(SET_SECTION) then id = members[SETS] end
    return id and Find(id) and id or nil
end

function Groups.Follows(section)
    local members = Saved(MEMBERS)
    return section:find(SET_SECTION) ~= nil and not (members and members[section] ~= nil)
end

function Groups.New(name)
    local list = B.Table(LIST)
    local n = 1
    while Find(GROUP_ID:format(n)) do n = n + 1 end
    list[#list + 1] = { id = GROUP_ID:format(n), name = name }
    return GROUP_ID:format(n)
end

local function DropEmpty()
    local used = {}
    for _, id in pairs(Saved(MEMBERS) or {}) do used[id] = true end
    local list, folded = Saved(LIST) or {}, Saved(FOLDED) or {}
    for i = #list, 1, -1 do
        if not used[list[i].id] then folded[table.remove(list, i).id] = nil end
    end
end

function Groups.Set(section, id)
    local members = B.Table(MEMBERS)
    members[section] = id
    if not id and Groups.Of(section) then members[section] = false end
    DropEmpty()
    B.Changed(MEMBERS)
end

function Groups.Remove(id)
    local members = Saved(MEMBERS) or {}
    for section, group in pairs(members) do
        if group == id then members[section] = nil end
    end
    DropEmpty()
    B.Changed(MEMBERS)
end

function Groups.Forget(section)
    local members = Saved(MEMBERS)
    if not (members and members[section] ~= nil) then return end
    members[section] = nil
    DropEmpty()
end

function Groups.Arrange(sections)
    local blocks, byGroup = {}, {}
    for _, section in ipairs(sections) do
        local id = Groups.Of(section.id)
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
