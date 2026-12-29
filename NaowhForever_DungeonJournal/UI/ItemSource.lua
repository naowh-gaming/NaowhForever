-- ItemSource.lua: Where It Drops: where an item comes from (its bosses, dungeon and chance, the quests and factions that reward it, else its known source), on its tooltip anywhere.
local ns = _G.NaowhForever

local T = ns.THEME
local Parts = ns.Shared.Parts
local J = ns.Journal
local S = J.Settings
local Quests = J.Quests
local Rep = J.Reputation

local MAX_LINES = 3
local FACTION_TABS = { "reputation", "pvp" }
local TEXT_DROPS = ns.L("Drops from %s")
local TEXT_REWARD = ns.L("Reward from %s")
local TEXT_SOURCE = ns.L("Source: %s")
local TEXT_MORE = ns.L("and %d more")
local TEXT_TRASH = ns.L("Trash")
local TEXT_REALS = ns.L("Sold for %d Tarnished Undermine Reals by the Undermine Trader")
local PLACE = "%s, %s"
local CHANCE = " (%d%%)"

local sources, rewards
local said = {}
local hooked = false

local function ByChance(a, b)
    return a.chance > b.chance
end

local function Add(index, id, entry)
    local list = index[id] or {}
    list[#list + 1] = entry
    index[id] = list
end

local function AddQuest(quest, place)
    local got = Quests.Rewards(quest)
    if not got then return end
    for _, id in ipairs(got.get or {}) do Add(rewards, id, { quest = quest, place = place }) end
    for _, id in ipairs(got.choose or {}) do Add(rewards, id, { quest = quest, place = place }) end
end

local function Index()
    sources, rewards = {}, {}
    for _, dungeon in ipairs(J.Dungeons()) do
        for _, wing in ipairs(dungeon.wings) do
            for _, boss in ipairs(wing.bosses) do
                local where = PLACE:format(boss.trash and TEXT_TRASH or boss.name, dungeon.name)
                for i, id in ipairs(boss.loot or {}) do
                    Add(sources, id, { where = where, chance = boss.chance and boss.chance[i] or 0 })
                end
            end
        end
    end
    for _, list in pairs(sources) do table.sort(list, ByChance) end
    for _, tab in ipairs(FACTION_TABS) do
        for _, faction in ipairs(J.Factions(tab)) do
            for _, tier in ipairs(faction.tiers) do
                for _, id in ipairs(tier.items) do Add(rewards, id, { tier = tier }) end
            end
        end
    end
    for _, dungeon in ipairs(J.QuestData) do
        local place = J.PlaceName(dungeon.name)
        for _, quest in ipairs(dungeon.quests) do AddQuest(quest, place) end
    end
end

local function RewardText(reward)
    local tier = reward.tier
    if tier then return TEXT_REWARD:format(PLACE:format(tier.faction.name, Rep.Label(tier.standing))) end
    return TEXT_REWARD:format(PLACE:format(Quests.Name(reward.quest), reward.place))
end

local function AddRewards(tooltip, list, color)
    wipe(said)
    local shown, more = 0, 0
    for _, reward in ipairs(list) do
        local text = RewardText(reward)
        if not said[text] then
            said[text] = true
            if shown < MAX_LINES then
                tooltip:AddLine(text, color.r, color.g, color.b)
                shown = shown + 1
            else
                more = more + 1
            end
        end
    end
    if more > 0 then tooltip:AddLine(TEXT_MORE:format(more), color.r, color.g, color.b) end
end

local function On()
    return S.Get("enabled") and S.Get("itemSources")
end

local function OnItemTooltip(tooltip, data)
    local id = data and data.id
    if not id or issecretvalue(id) or not On() then return end
    local owner = tooltip:GetOwner()
    if owner and owner.journalItem then return end
    if not sources then Index() end
    local muted = T.muted
    local reals = J.Reals.On() and J.Reals.Cost(id)
    if reals then tooltip:AddLine(TEXT_REALS:format(reals), muted.r, muted.g, muted.b) end
    local list, rewarded = sources[id], rewards[id]
    for i = 1, list and math.min(#list, MAX_LINES) or 0 do
        local source = list[i]
        local text = TEXT_DROPS:format(source.where)
        if source.chance > 0 then text = text .. CHANCE:format(source.chance) end
        tooltip:AddLine(text, muted.r, muted.g, muted.b)
    end
    if list and #list > MAX_LINES then tooltip:AddLine(TEXT_MORE:format(#list - MAX_LINES), muted.r, muted.g, muted.b) end
    if rewarded then AddRewards(tooltip, rewarded, muted) end
    local source = not (list or rewarded) and J.ItemSources[id]
    if source then tooltip:AddLine(TEXT_SOURCE:format(Parts.Plain(source)), muted.r, muted.g, muted.b, true) end
end

local function Sync()
    if hooked or not On() then return end
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
end

local function OnSettingChanged(key)
    if key == "enabled" or key == "itemSources" then Sync() end
end

S.OnChange(OnSettingChanged)
ns.OnApply(Sync)
