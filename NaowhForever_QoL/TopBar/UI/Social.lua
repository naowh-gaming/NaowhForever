-- Social.lua: the Friends and Guild lists the Top Bar shows on hover, at Tooltip Size: click a name to whisper, Shift-click to invite (ns.TopBar.Social).
local ns = _G.NaowhForever
local T = ns.THEME

local TB = ns.TopBar
local S = TB.Settings
local C = TB.C
local St = TB.Style
local Info = TB.Info
local Look = TB.Look

local Tone, Accent = Look.Tone, Look.Accent
local PERCENT = C.PERCENT
local WHITE, LABEL_GREY, EMPTY_GREY, MORE_GREY = St.WHITE, St.LABEL_GREY, St.EMPTY_GREY, St.MORE_GREY
local GOOD, GUILD_COUNT, GUILD_NAME, BNET = St.FRIENDS_RGB, St.GUILD_COUNT_RGB, St.GUILD_NAME_RGB, St.BNET_RGB
local NO_CLASS, NOTE = St.NO_CLASS_RGB, St.NOTE_COLOR
local ROSTER_CAP, ROSTER_EVERY = 30, 10
local AFK, DND = 1, 2
local ROW_H, PAD, COLUMN_GAP, LEFT_MAX, BRIDGE = 16, 8, 24, 360, 2
local HOVER_ALPHA = 0.08
local STRATA = "TOOLTIP"
local HALF = 2

local TEXT_FRIENDS, TEXT_GUILD = ns.L("Friends"), ns.L("Guild")
local TEXT_ONLINE, TEXT_NO_FRIENDS, TEXT_NO_GUILD = ns.L("Online"), ns.L("No friends online"), ns.L("Not in a guild")
local TEXT_OPEN_FRIENDS, TEXT_OPEN_GUILD = ns.L("Click to open Friends"), ns.L("Click to open Guild")
local TEXT_CLICKS = ns.L("Click a name: whisper    Shift-click: invite")
local TEXT_CHARACTER = ns.L("Right-click a Battle.net friend: whisper their character")
local TEXT_LOCKED = ns.L("Whispers cannot be sent here.")
local TEXT_MORE = ns.L("... and %d more")
local TEXT_AFK, TEXT_DND = ns.L("<AFK>"), ns.L("<DND>")
local TEXT_UNKNOWN = "?"
local NAME_GAP, AREA_GAP = "  ", " - "
local NOTE_OPEN, NOTE_CLOSE = " |cffffffff(|r" .. NOTE, "|r|cffffffff)|r"

local panel, owner
local rows, used = {}, 0
local lastRoster = 0

local function Short(name)
    return name:match("[^%-]+") or name
end

local function WithNote(text, note)
    if not S.Get("showNotes") or not note or note == "" then return text end
    return text .. NOTE_OPEN .. ns.PlainText(note) .. NOTE_CLOSE
end

local function Whisper(target)
    if C_ChatInfo.InChatMessagingLockdown() then
        ns.Print(TEXT_LOCKED)
        return
    end
    if target.account then
        ChatFrameUtil.SendBNetTell(target.account)
    else
        ChatFrameUtil.SendTell(target.name, DEFAULT_CHAT_FRAME)
    end
end

local function RowClick(self, button)
    local target = self.target
    local game = target.game
    if button == "LeftButton" and IsShiftKeyDown() then
        if game then
            C_BattleNet.InviteFriend(game.gameAccountID)
            return
        elseif not target.account then
            C_PartyInfo.InviteUnit(target.name)
            return
        end
    elseif button == "RightButton" and game and game.characterName
        and game.factionName == UnitFactionGroup("player") then
        Whisper({ name = game.characterName })
        return
    end
    Whisper(target)
end

local function Check()
    if not panel:IsShown() or panel:IsMouseOver() or owner:IsMouseOver() then return end
    if panel:IsMouseOver(BRIDGE, -BRIDGE, -BRIDGE, BRIDGE) then
        C_Timer.After(0, Check)
        return
    end
    panel:Hide()
end

local function Leave()
    C_Timer.After(0, Check)
end

local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, panel)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", RowClick)
    row:SetScript("OnLeave", Leave)
    row.hover = ns.Solid(row, "HIGHLIGHT", T.fg, HOVER_ALPHA)
    row.hover:SetAllPoints()
    row.left = ns.Font(row, St.TEXT_SIZE)
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    row.left:SetPoint("LEFT", PAD, 0)
    row.right = ns.Font(row, St.TEXT_SIZE)
    row.right:SetJustifyH("RIGHT")
    row.right:SetPoint("RIGHT", -PAD, 0)
    rows[i] = row
    return row
end

local function Line(left, right, lr, lg, lb, rr, rg, rb, target)
    used = used + 1
    local row = Row(used)
    row.left:SetText(left)
    if lr then row.left:SetTextColor(lr, lg, lb) end
    row.right:SetText(right or "")
    if rr then row.right:SetTextColor(rr, rg, rb) end
    row.wide = right == nil
    row.target = target
    row:EnableMouse(target ~= nil)
    row:Show()
end

local function Blank()
    Line(" ")
end

local function More(shown)
    if shown > ROSTER_CAP then Line(TEXT_MORE:format(shown - ROSTER_CAP), nil, Tone("muted", MORE_GREY)) end
end

local function BattleNetRight(ga)
    local right = ga.characterName or ""
    if ga.areaName and ga.areaName ~= "" then
        right = (right ~= "" and right .. AREA_GAP or "") .. ga.areaName
    end
    return right
end

local function AddFriendsRoster()
    local shown = 0
    local lr, lg, lb = Tone("muted", LABEL_GREY)
    for i = 1, (BNGetNumFriends() or 0) do
        local acc = C_BattleNet.GetFriendAccountInfo(i)
        local ga = acc and acc.gameAccountInfo
        if ga and ga.isOnline and ga.clientProgram == BNET_CLIENT_WOW then
            shown = shown + 1
            if shown <= ROSTER_CAP then
                Line(WithNote(acc.accountName or TEXT_UNKNOWN, acc.note), BattleNetRight(ga),
                    BNET.r, BNET.g, BNET.b, lr, lg, lb,
                    acc.accountName and { account = acc.accountName, game = ns.ForeverAccount(i) })
            end
        end
    end
    for i = 1, C_FriendList.GetNumFriends() do
        local fi = C_FriendList.GetFriendInfoByIndex(i)
        if fi and fi.connected then
            shown = shown + 1
            if shown <= ROSTER_CAP then
                local fr, fg, fb = Tone("fg", WHITE)
                Line(WithNote(fi.name .. (fi.level and fi.level > 0 and NAME_GAP .. fi.level or ""), fi.notes),
                    fi.area, fr, fg, fb, lr, lg, lb, { name = fi.name })
            end
        end
    end
    More(shown)
    return shown
end

local function Away(status, grey)
    if status == AFK then return NAME_GAP .. grey .. TEXT_AFK .. "|r" end
    if status == DND then return NAME_GAP .. grey .. TEXT_DND .. "|r" end
    return ""
end

local function AddGuildRoster()
    if GetTime() - lastRoster >= ROSTER_EVERY then
        lastRoster = GetTime()
        C_GuildInfo.GuildRoster()
    end
    local gname = GetGuildInfo("player")
    if gname then Line(gname, nil, GUILD_NAME.r, GUILD_NAME.g, GUILD_NAME.b) end
    local shown = 0
    local lr, lg, lb = Tone("muted", LABEL_GREY)
    local grey = ns.ThemeTint("muted", nil) and ns.Color("muted") or St.AWAY_GREY
    for i = 1, GetNumGuildMembers() do
        local name, _, _, level, _, zone, note, _, online, status, class = GetGuildRosterInfo(i)
        if online then
            shown = shown + 1
            if shown <= ROSTER_CAP then
                local cc = RAID_CLASS_COLORS[class] or NO_CLASS
                Line(WithNote(level .. NAME_GAP .. Short(name), note) .. Away(status, grey), zone or "",
                    cc.r, cc.g, cc.b, lr, lg, lb, { name = name })
            end
        end
    end
    More(shown)
end

local function FriendsList()
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    Line(TEXT_FRIENDS, nil, Tone("fg", WHITE))
    Line(TEXT_ONLINE, tostring(Info.FriendsOnline()), mr, mg, mb, GOOD.r, GOOD.g, GOOD.b)
    local ok, count
    if not InCombatLockdown() then
        Blank()
        ok, count = pcall(AddFriendsRoster)
        if ok and count == 0 then Line(TEXT_NO_FRIENDS, nil, Tone("muted", EMPTY_GREY)) end
    end
    Blank()
    Line(TEXT_OPEN_FRIENDS, nil, Accent())
    if ok and count > 0 then
        Line(TEXT_CLICKS, nil, Accent())
        Line(TEXT_CHARACTER, nil, Accent())
    end
end

local function GuildList()
    local mr, mg, mb = Tone("muted", LABEL_GREY)
    Line(TEXT_GUILD, nil, Tone("fg", WHITE))
    local n = Info.GuildOnline()
    local listed
    if n then
        Line(TEXT_ONLINE, tostring(n), mr, mg, mb, GUILD_COUNT.r, GUILD_COUNT.g, GUILD_COUNT.b)
        if not InCombatLockdown() then
            Blank()
            listed = pcall(AddGuildRoster)
        end
    else
        Line(TEXT_NO_GUILD, nil, mr, mg, mb)
    end
    Blank()
    Line(TEXT_OPEN_GUILD, nil, Accent())
    if listed then Line(TEXT_CLICKS, nil, Accent()) end
end

local LIST = { friends = FriendsList, guild = GuildList }

local function Fit()
    local leftW, rightW = 0, 0
    for i = 1, used do
        local row = rows[i]
        leftW = math.max(leftW, math.min(math.ceil(row.left:GetUnboundedStringWidth()), LEFT_MAX))
        rightW = math.max(rightW, math.ceil(row.right:GetStringWidth()))
    end
    local width = leftW + (rightW > 0 and COLUMN_GAP + rightW or 0) + PAD * HALF
    for i = 1, used do
        local row = rows[i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -PAD - (i - 1) * ROW_H)
        row:SetWidth(width)
        row.left:SetWidth(row.wide and width - PAD * HALF or leftW)
    end
    panel:SetSize(width, used * ROW_H + PAD * HALF)
end

local function Build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata(STRATA)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:Hide()
    ns.Solid(panel, "BACKGROUND", T.bg, St.BACKDROP_ALPHA):SetAllPoints()
    ns.Border(panel, T.line)
    panel:SetScript("OnLeave", Leave)
    panel:SetScript("OnHide", function() owner.onHover() end)
end

local Social = {}
TB.Social = Social

function Social.Show(b)
    if not panel then Build() end
    owner = b
    for i = 1, used do rows[i]:Hide() end
    used = 0
    LIST[b.key]()
    Fit()
    panel:ClearAllPoints()
    local bs, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local screen = UIParent:GetHeight() * us
    local _, y = b:GetCenter()
    local room
    if y * bs > screen / HALF then
        panel:SetPoint("TOP", b, "BOTTOM")
        room = b:GetBottom() * bs / us
    else
        panel:SetPoint("BOTTOM", b, "TOP")
        room = (screen - b:GetTop() * bs) / us
    end
    panel:SetScale(math.min(S.Get("tooltipScale") / PERCENT, room / panel:GetHeight()))
    panel:Show()
end

function Social.Leave(b)
    if panel and owner == b then Leave() end
end

function Social.Shown()
    return panel ~= nil and panel:IsShown()
end
