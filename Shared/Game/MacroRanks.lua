-- MacroRanks.lua: the spells a macro names at a set rank, such as Frostbolt(Rank 3), read from its text (ns.Shared.MacroRanks).
local ns = _G.NaowhForever

local LINE = "[^\n]+"
local COMMAND = "^%s*[/#]%S+%s+(.+)$"
local CONDITIONS = "%b[]"
local RESET = "reset=%S+"
local SPELLS = "[^;,]+"
local RANKED = "^%s*!?(.-)%s*%(([^%)]*)%)%s*$"

function ns.Shared.MacroRanks(body)
    local ranks = {}
    for line in body:gmatch(LINE) do
        local args = line:match(COMMAND)
        if args then
            args = args:gsub(CONDITIONS, ""):gsub(RESET, "")
            for part in args:gmatch(SPELLS) do
                local name, text = part:match(RANKED)
                local rank = tonumber(text and text:match("%d+"))
                if rank and name ~= "" and rank > (ranks[name] or 0) then ranks[name] = rank end
            end
        end
    end
    return ranks
end
