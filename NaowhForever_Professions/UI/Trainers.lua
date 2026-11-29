-- Trainers.lua: the Trainers pane in the window's middle column, its ranks and trainers, and the title bar button that opens it.
local ns = _G.NaowhForever

local T = ns.THEME

local P = ns.Professions
local S = P.Settings
local C = P.C
local W = P.State
local R = P.Recipes
local Style = P.Style
local Widgets = P.Widgets
local TitleButtons = P.TitleButtons
local SetColor = Widgets.SetColor

local OPEN_W, OPEN_H, OPEN_ORDER = 70, 22, 9
local SUB_GAP = 4
local HEAD_H = 58
local ROW_H = Style.ROW_H
local SECTION_GAP = 10
local NPC_X = 12
local NAME_W = 170
local TEXT_GAP = 6
local DETAIL_PAD = 4
local APPRENTICE_CAP = 75
local TEXT_TITLE = ns.L("Trainers")
local TEXT_SUB = ns.L("Your faction's trainers, by the highest rank each teaches.")
local TEXT_RANKS = ns.L("Ranks")
local TEXT_APPRENTICE = ns.L("Apprentice %s")
local TEXT_ANY = ns.L("Any trainer below")
local TEXT_CAP = ns.L("Up to %d")
local TEXT_SKILL = ns.L("skill %d")
local TEXT_SKILL_LEVEL = ns.L("skill %d, level %d")
local TEXT_DETAIL = "%s, %s\n%s"
local TEXT_GROUP = ns.L("%s (up to %d)")
local TEXT_APPRENTICE_ONLY = ns.L("Apprentice only (up to %d)")
local TEXT_NPC = "%s - %s %.1f, %.1f"
local TEXT_NONE = ns.L("No trainer is recorded for your faction.")
local TEXT_WAYPOINT = ns.L("Click to set a waypoint.")
local TIP_OPEN_HELP = ns.L("Shows each rank of this profession and the trainers who teach it.")

local pane, opener
local filledID, filledMap, filledBooks
local View = {}
P.TrainersView = View

local function On()
    return S.Get("enabled") and not W.linked and R.Own()
end

local function Close()
    W.trainersOpen = nil
end

local function OnRowClick(self)
    if self.npc then ns.ProfessionRank.Waypoint(self.npc) end
end

local function OnRowEnter(self)
    if not self.npc then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.npc[C.NPC_NAME], 1, 1, 1)
    GameTooltip:AddLine(TEXT_WAYPOINT, T.accent.r, T.accent.g, T.accent.b)
    GameTooltip:Show()
end

local function NewRow(i)
    local row = CreateFrame("Button", nil, pane.body)
    row:SetWidth(Style.PANE_INNER_W)
    ns.Solid(row, "HIGHLIGHT", T.fg, Style.HIGHLIGHT_ALPHA):SetAllPoints()
    row.name = ns.Font(row, Style.FONT, nil)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.detail = ns.Font(row, Style.FONT, nil)
    row.detail:SetPoint("TOPLEFT", NAME_W + TEXT_GAP, -DETAIL_PAD)
    row.detail:SetWidth(Style.PANE_INNER_W - NAME_W - TEXT_GAP)
    row.detail:SetJustifyH("LEFT")
    row.detail:SetWordWrap(true)
    row:SetScript("OnClick", OnRowClick)
    row:SetScript("OnEnter", OnRowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    pane.rows[i] = row
    return row
end

local function AddRow(n, y, text, color, npc, detail, indent)
    local row = pane.rows[n] or NewRow(n)
    row.npc = npc
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", indent or 0, -DETAIL_PAD)
    row.name:SetPoint("RIGHT", detail and row.detail or row, detail and "LEFT" or "RIGHT", -TEXT_GAP, 0)
    row.name:SetText(text)
    SetColor(row.name, color)
    row.detail:SetText(detail or "")
    row.detail:SetShown(detail ~= nil)
    local h = detail and math.max(ROW_H, row.detail:GetStringHeight() + 2 * DETAIL_PAD) or ROW_H
    row:SetHeight(h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, y)
    row:EnableMouse(npc ~= nil)
    row:Show()
    return n + 1, y - h
end

local function Needs(rank)
    local level = ns.ProfessionRank.Level(rank)
    if level then return TEXT_SKILL_LEVEL:format(rank.skill, level) end
    return TEXT_SKILL:format(rank.skill)
end

local function AddRanks(data, prof, n, y)
    n, y = AddRow(n, y, TEXT_RANKS, T.accent)
    n, y = AddRow(n, y, TEXT_APPRENTICE:format(prof), Style.GOLD_RGB, ns.RecipeFinder.Nearest(data.trainers, 1)[1],
        TEXT_CAP:format(APPRENTICE_CAP) .. "\n" .. TEXT_ANY)
    for _, rank in ipairs(data.ranks) do
        local npc, how = ns.ProfessionRank.How(data, rank)
        n, y = AddRow(n, y, ns.ProfessionRank.Name(rank, prof), Style.GOLD_RGB, npc,
            TEXT_DETAIL:format(TEXT_CAP:format(rank.cap), Needs(rank), how))
    end
    return n, y
end

local function GroupTitle(group, prof)
    if not group.rank then return TEXT_APPRENTICE_ONLY:format(APPRENTICE_CAP) end
    return TEXT_GROUP:format(ns.ProfessionRank.Name(group.rank, prof), group.rank.cap)
end

local function AddTrainers(data, prof, n, y)
    local groups = P.Trainers.Groups(data)
    if #groups == 0 then return AddRow(n, y - SECTION_GAP, TEXT_NONE, T.muted) end
    for _, group in ipairs(groups) do
        n, y = AddRow(n, y - SECTION_GAP, GroupTitle(group, prof), T.accent)
        for _, npc in ipairs(group.npcs) do
            n, y = AddRow(n, y, TEXT_NPC:format(npc[C.NPC_NAME], ns.RecipeFinder.ZoneName(npc[C.NPC_MAP]), npc[C.NPC_X],
                npc[C.NPC_Y]), T.fg, npc, nil, NPC_X)
        end
    end
    return n, y
end

local function Books(data)
    local n = 0
    for _, rank in ipairs(data.ranks) do
        if rank.item and C_Item.GetItemNameByID(rank.item) then n = n + 1 end
    end
    return n
end

local function Fill(data)
    local prof = C_Spell.GetSpellName(data.skillSpell) or ""
    local n, y = AddRanks(data, prof, 1, 0)
    n, y = AddTrainers(data, prof, n, y)
    for i = n, #pane.rows do pane.rows[i]:Hide() end
    pane.body:SetHeight(-y)
end

local function Build(mid)
    pane = CreateFrame("Frame", nil, mid)
    pane:SetAllPoints()
    pane.rows = {}
    W.frame.trainers = pane
    pane.title = ns.Font(pane, Style.FONT_NAME, nil, T.accent)
    pane.title:SetPoint("TOPLEFT", Style.PANE_EDGE, -Style.PANE_EDGE)
    pane.title:SetText(TEXT_TITLE)
    pane.sub = ns.Font(pane, Style.FONT, nil, T.muted)
    pane.sub:SetPoint("TOPLEFT", pane.title, "BOTTOMLEFT", 0, -SUB_GAP)
    pane.sub:SetWidth(Style.PANE_INNER_W)
    pane.sub:SetJustifyH("LEFT")
    pane.sub:SetText(TEXT_SUB)
    pane.scroll = ns.UI.SlimScroll(pane)
    pane.scroll:SetPoint("TOPLEFT", Style.PANE_EDGE, -HEAD_H)
    pane.scroll:SetPoint("BOTTOMRIGHT", -Style.PANE_EDGE, Style.PANE_EDGE)
    pane.body = CreateFrame("Frame", nil, pane.scroll)
    pane.body:SetSize(Style.PANE_INNER_W, 1)
    pane.scroll:SetScrollChild(pane.body)
end

function View.Render()
    local id = On() and ns.RecipeFinder.Current()
    local data = id and ns.RecipeData[id]
    if not data then
        Close()
        return false
    end
    local win = W.frame
    win.detail:Hide()
    win.learn:Hide()
    win.empty:Hide()
    if win.plan then win.plan:Hide() end
    if not pane then Build(win.mid) end
    local map, books = C_Map.GetBestMapForUnit("player"), Books(data)
    if id ~= filledID or map ~= filledMap or books ~= filledBooks then
        filledID, filledMap, filledBooks = id, map, books
        Fill(data)
    end
    pane:Show()
    return true
end

local function Toggle()
    W.trainersOpen = not W.trainersOpen or nil
    if W.trainersOpen then W.planOpen, filledID = nil, nil end
    P.Detail.Render()
end

local function PlaceOpener()
    local win = W.frame
    if not win then return end
    local on = On()
    if not on then Close() end
    if not opener then
        if not on then return end
        opener = ns.Button(win, TEXT_TITLE, OPEN_W, OPEN_H, Toggle)
        ns.Tooltip(opener, TEXT_TITLE, TIP_OPEN_HELP)
        opener:Hide()
        TitleButtons.Add(opener, OPEN_ORDER)
    end
    opener:SetShown(on and true or false)
end

local function HideOpener()
    if opener then opener:Hide() end
end

hooksecurefunc(P.Window, "Render", PlaceOpener)
hooksecurefunc(P.Book, "Render", HideOpener)
