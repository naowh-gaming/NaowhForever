-- Marks.lua: your list's rank on item tooltips, the other specs' pre-raid ranks, and Alt+Shift-click to add an item or take it off.
local ns = _G.NaowhForever

local B = ns.BiS
local S = B.Settings
local L = B.Lists
local Items, Parts = ns.Shared.Items, ns.Shared.Parts

local CLASS_ICON = "|TInterface\\Icons\\ClassIcon_%s:0:0:0:%d|t"
local PER_LINE = 4
local EMPTY = {}
local TEXT_REMOVED = ns.L("Removed %s from your BiS list.")
local TEXT_SPECS = ns.L("Pre-raid BiS")

local bySpec
local lines = {}
local linesFor

local function Index()
    bySpec = {}
    local best = {}
    for _, spec in ipairs(ns.BiSData.specs) do
        wipe(best)
        for _, ids in pairs(spec.preRaid or EMPTY) do
            for rank, id in ipairs(ids) do
                if not best[id] or rank < best[id] then best[id] = rank end
            end
        end
        for id, rank in pairs(best) do
            local entry = bySpec[id] or {}
            entry[#entry + 1] = spec
            entry[#entry + 1] = rank
            bySpec[id] = entry
        end
    end
end

local function ClassTwice(entry, spec, own)
    for i = 1, #entry, 2 do
        local other = entry[i]
        if other ~= spec and other.key ~= own and other.class == spec.class then return true end
    end
    return false
end

local function SpecLines(id, own)
    if not bySpec then Index() end
    local entry = bySpec[id]
    if not entry then return EMPTY end
    local out, line, count = {}, ns.Color("muted", TEXT_SPECS), 0
    for i = 1, #entry, 2 do
        local spec, rank = entry[i], entry[i + 1]
        if spec.key ~= own then
            if count == PER_LINE then
                out[#out + 1] = line
                line, count = "", 0
            end
            line = line .. " " .. CLASS_ICON:format(spec.class, -Parts.TOOLTIP_DROP) .. Parts.RankMark(rank)
            if ClassTwice(entry, spec, own) then line = line .. " " .. ns.Color("muted", L.SpecShort(spec)) end
            count = count + 1
        end
    end
    if count > 0 then out[#out + 1] = line end
    return out
end

local function AddSpecLines(tooltip, id)
    local spec = L.CurrentSpec()
    local own = spec and spec.key
    if own ~= linesFor then
        wipe(lines)
        linesFor = own
    end
    local found = lines[id]
    if not found then
        found = SpecLines(id, own)
        if found ~= EMPTY then lines[id] = found end
    end
    for i = 1, #found do tooltip:AddLine(found[i]) end
end

local function AddRankLine(tooltip, rank, name, spec)
    tooltip:AddDoubleLine(B.Second.Icon(spec.key, Parts.TOOLTIP_DROP) .. " " .. Parts.RankLine(rank, name),
        ns.Color("muted", L.SpecShort(spec)))
end

local function AddListLines(tooltip, id)
    local rank, second = ns.IsBisItem(id), B.Second.List()
    if not second then
        if rank then tooltip:AddLine(Parts.RankLine(rank, L.List().name)) end
        return
    end
    if rank then AddRankLine(tooltip, rank, L.List().name, L.CurrentSpec()) end
    local other = B.Second.Rank(id)
    if other then AddRankLine(tooltip, other, second.name, second.spec) end
end

local function OnItemTooltip(tooltip, data)
    local id = data and data.id
    if not id or issecretvalue(id) then return end
    if S.Get("bisTooltip") then AddListLines(tooltip, id) end
    if S.Get("bisTooltipSpecs") and B.On() then AddSpecLines(tooltip, id) end
end

local function OnModifiedClick(link)
    if not (IsAltKeyDown() and IsShiftKeyDown() and B.On()) then return end
    local id = Items.IDFrom(link)
    if not id then return end
    if ns.IsBisItem(id) then
        ns.RemoveBisItem(id)
        ns.Print(TEXT_REMOVED:format(Items.Name(id)))
    else
        ns.AddBisItem(id)
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
hooksecurefunc("HandleModifiedItemClick", OnModifiedClick)
