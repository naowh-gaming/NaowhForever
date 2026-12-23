-- Times fn and counts the garbage it makes after warming up (after the collection, so what the
-- collector shrinks has grown back), and checks both against a budget: under budget ms (with
-- timing_slack.lua's room) and under 0.01 KB a run. The time is the fastest batch's, as a busy
-- machine only ever adds to it. Not a test itself (run-all.sh runs only test*.lua). Run from the
-- repo root.
--
--   local Measure = dofile("Tools/regression/measure.lua")(check)
--   Measure("the list redrawn", 2, function() view:Redraw() end)
local RUNS, WARM, MIN_BATCHES = 200, 10, 10
local BATCH_MS = 20   -- a batch at its limit; os.clock ticks once a ms on Windows
local SLACK = dofile("Tools/regression/timing_slack.lua")

return function(check)
    return function(label, budget, fn)
        local limit = budget * SLACK
        local size = math.ceil(BATCH_MS / limit)
        local batches = math.max(MIN_BATCHES, math.ceil(RUNS / size))
        collectgarbage("collect")
        collectgarbage("stop")
        for _ = 1, WARM do fn() end
        local before, fastest = collectgarbage("count"), math.huge
        for _ = 1, batches do
            local start = os.clock()
            for _ = 1, size do fn() end
            fastest = math.min(fastest, os.clock() - start)
        end
        local ms = fastest * 1000 / size
        local kb = (collectgarbage("count") - before) / (size * batches)
        collectgarbage("restart")
        print(("  %s: %.3f ms, %.3f KB"):format(label, ms, kb))
        check(label .. " takes under " .. budget .. " ms", ms < limit)
        check(label .. " makes no garbage", kb < 0.01)
    end
end
