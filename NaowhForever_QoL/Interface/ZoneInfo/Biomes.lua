-- Biomes.lua: Zone Info's biomes: which of WoW: Forever's biomes a zone, and the spot you stand in, counts as.
local ns = _G.NaowhForever
local Z = ns.ZoneInfo
local ZONE = 0
local SEPARATOR = ", "
local EMPTY = {}
local byName
local found, zones, list = {}, {}, {}

local function Areas()
    return ns.BiomeAreas or EMPTY
end

local function Index()
    if byName then return byName end
    byName = {}
    for id in pairs(Areas()) do
        local name = C_Map.GetAreaInfo(id)
        if Z.Plain(name) and type(name) == "string" and name ~= "" then
            local ids = byName[name]
            if not ids then ids = {}; byName[name] = ids end
            ids[#ids + 1] = id
        end
    end
    return byName
end

local function Collect(entry)
    for i = 2, #entry do found[entry[i]] = true end
end

local function Plain(text)
    return Z.Plain(text) and type(text) == "string" and text ~= "" and text or nil
end

local function Listed()
    for i, name in ipairs(ns.BiomeNames or EMPTY) do
        if found[i] then list[#list + 1] = ns.L(name) end
    end
    return list
end

function Z.Biomes(zone, subzone)
    wipe(found)
    wipe(zones)
    wipe(list)
    zone, subzone = Plain(zone), Plain(subzone)
    if not zone then return list end
    local index, areas = Index(), Areas()
    for _, id in ipairs(index[zone] or EMPTY) do
        local entry = areas[id]
        if entry[1] == ZONE then
            zones[id] = true
            Collect(entry)
        end
    end
    if subzone and subzone ~= zone then
        for _, id in ipairs(index[subzone] or EMPTY) do
            local entry = areas[id]
            if zones[entry[1]] then Collect(entry) end
        end
    end
    return Listed()
end

function Z.AreaBiomeText(area)
    wipe(found)
    wipe(list)
    local entry = Areas()[area]
    if entry then
        Collect(entry)
        if entry[1] ~= ZONE then Collect(Areas()[entry[1]]) end
    end
    return table.concat(Listed(), SEPARATOR)
end

function Z.BiomeText(zone, subzone)
    return table.concat(Z.Biomes(zone, subzone), SEPARATOR)
end

function Z.MapBiomes(mapID)
    local info = Z.MapInfo(mapID)
    if not info then return EMPTY end
    if mapID == Z.current then return Z.Biomes(info.name, Z.subzone) end
    return Z.Biomes(info.name)
end

function Z.MapBiomeText(mapID)
    return table.concat(Z.MapBiomes(mapID), SEPARATOR)
end
