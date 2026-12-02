-- The calls the BiS List and the Market read the character from (ns.StatWeights.Class and the rest), for
-- tests that load them without Stat Weights: each answers for the player, from the env's game functions,
-- read at call time. Fields already on `into` are kept.
return function(env, into)
    local SW = into or {}
    SW.Planned = SW.Planned or function() return nil end
    SW.Class = SW.Class or function() return (select(2, env.UnitClass("player"))) end
    SW.ClassID = SW.ClassID or function() return (select(3, env.UnitClass("player"))) end
    SW.RaceID = SW.RaceID or function() return (select(3, env.UnitRace("player"))) end
    SW.Level = SW.Level or function() return env.UnitLevel("player") end
    SW.Faction = SW.Faction or function() return env.UnitFactionGroup("player") end
    SW.CanDualWield = SW.CanDualWield or function() return env.CanDualWield() end
    SW.OnPlan = SW.OnPlan or function() end
    return SW
end
