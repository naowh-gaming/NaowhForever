-- Check the two shipped representations of quest objectives without loading the Discovery addon.
local env = { NaowhForever = { CompletoQuestData = {} } }
env._G = env
local ns = env.NaowhForever
setfenv(assert(loadfile("NaowhForever_JourneysData/QuestSpots.lua")), env)()
setfenv(assert(loadfile("NaowhForever_DiscoveryData/Objectives.lua")), env)()
local quests, sources, estimates, escorts, deliveries, gaps = 0, 0, 0, 0, 0, 0
for id, entries in pairs(ns.CompletoQuestData.Objectives) do
    local matching = assert(ns.JourneyObjectives[id], id)
    assert(#matching == #entries, id)
    local legacy = ns.JourneyQuestSpots[id]
    if not legacy or #legacy[2] == 0 then gaps = gaps + 1 end
    for i, entry in ipairs(entries) do
        local target = matching[i]
        assert(entry[1] == target[1] and entry[2] == target[2] and #target == #entry + 1, id)
        for j = 3, #entry do
            local src, spot = entry[j], target[j + 1]
            assert(src[1] == spot[1] and src[2] == spot[2] and src[3] == spot[3], id)
            assert(#spot == #src + 2 and #spot >= 7, id)
            for k = 4, #src do assert(src[k] == spot[k + 2], id) end
            if spot[5] > 0 then
                assert(spot[5] <= 100 and spot[4] > 0 and target[3] > 0 and target[2] == 1, id)
                estimates = estimates + 1
            end
            sources = sources + 1
        end
    end
    quests = quests + 1
end
local rewards, groups = 0, 0
for id, hint in pairs(ns.JourneyHints) do
    if hint.group then groups = groups + 1 end
    if hint.rewards or hint.choices then
        local seen = {}
        for _, items in ipairs({ hint.choices or {}, hint.rewards or {} }) do
            for _, item in ipairs(items) do
                assert(item > 0 and not seen[item], id)
                seen[item] = true
            end
        end
        rewards = rewards + 1
    end
    if hint.escort then
        assert(hint.approach and hint.tip and not hint.delivery, id)
        escorts = escorts + 1
    end
    if hint.delivery then
        assert(hint.npc and not ns.JourneyObjectives[id], id)
        deliveries = deliveries + 1
    end
    if hint.step then assert(hint.step >= 1 and hint.step <= hint.total, id) end
end
assert(rewards > 2200 and groups > 1000 and ns.JourneyHints[176].group)
assert(quests > 1800 and estimates > 0 and escorts > 0 and deliveries > 0)
print(("Journey data: %d quests, %d source rows, %d estimates, %d escorts, %d deliveries, %d without prior camps")
    :format(quests, sources, estimates, escorts, deliveries, gaps))
