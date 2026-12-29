---@type string, WSGForever
local _, GK = ...

-- Match history: one record per finished battleground (result, score, your
-- line from the scoreboard) and per one you left before it ended, kept across sessions, with a window to browse it.
-- It shows as a tab in the settings window (/fc history). Every value read from the game is checked
-- first, because Forever hides some of them from addons.

---@class WSGForever.History : WSGForever.Module
local History = {}
GK.RegisterModule("History", History)

local MAX_RECORDS = 300 -- for each character
local ROWS = 14
local ROW_H = 20

-- Column layout: { title, width, how to align }.
local COLUMNS = {
    { "Date", 96, "LEFT" }, { "Battleground", 112, "LEFT" }, { "Result", 52, "LEFT" }, { "Score", 46, "CENTER" },
    { "Time", 50, "RIGHT" }, { "Kills", 44, "RIGHT" }, { "Deaths", 56, "RIGHT" }, { "Honor", 54, "RIGHT" },
    { "Caps", 40, "RIGHT" }, { "Returns", 62, "RIGHT" },
}

local views = {} -- each place the list is drawn
History.views = views
-- Whether this match is saved is kept in the settings (matchSaved), so a
-- reload on the results screen doesn't save it again.
local startedAt = nil
local offset = 0

local function Num(v)
    v = GK.Plain(v)
    if type(v) == "number" then return v end
end

-- All characters share one saved list, and each match carries the name of the
-- one who played it. The tab lists the character you are on, or everyone with
-- "All characters" ticked. A match without a name can't be placed: always listed.
local function IsListed(m)
    return GK.db.historyAll or m.who == nil or m.who == GK.FullName("player")
end

-- The matches the tab lists, newest first.
local function Listed()
    local list = {}
    for _, m in ipairs(GK.db.matches) do
        if IsListed(m) then list[#list + 1] = m end
    end
    return list
end

-- Drops the oldest matches of any character with more than MAX_RECORDS, so
-- playing one a lot never pushes out another's.
local function Trim(list)
    local count, kept = {}, 0
    for i = 1, #list do
        local m = list[i]
        local who = m.who or ""
        count[who] = (count[who] or 0) + 1
        list[i] = nil
        if count[who] <= MAX_RECORDS then
            kept = kept + 1
            list[kept] = m
        end
    end
end

-- Recording -----------------------------------------------------------------

-- One line of the scoreboard as plain values where the game allows:
-- name, faction (0 Horde, 1 Alliance), class token, then a table of numbers.
local function ScoreLine(i)
    local info = C_PvP and C_PvP.GetScoreInfo and C_PvP.GetScoreInfo(i)
    if not info then return nil end
    ---@type WSGForever.MatchNumbers
    local row = { kills = Num(info.killingBlows), hk = Num(info.honorableKills), deaths = Num(info.deaths),
        honor = Num(info.honorGained), damage = Num(info.damageDone), healing = Num(info.healingDone) }
    -- Battleground-specific columns: in Warsong Gulch, captures then returns.
    local stats = GK.Plain(info.stats)
    if stats then
        row.caps = stats[1] and Num(stats[1].pvpStatValue)
        row.returns = stats[2] and Num(stats[2].pvpStatValue)
    end
    return GK.Plain(info.name), Num(info.faction), GK.Plain(info.classToken), row
end

-- The whole scoreboard at the end of a match: your own line, and both teams
-- as { mine = { player, ... }, theirs = { ... } } with most kills first. A
-- player is { name, classToken, kills, deaths, hk, honor, damage, healing }.
local function Scoreboard()
    local me, short = GK.FullName("player"), GK.Plain((UnitName("player")))
    local side = GK.PlayerFactionIndex()
    local mine, teams = {}, { mine = {}, theirs = {} }
    -- If the scoreboard won't say a player's class, use what was seen of them
    -- during the match: teammates from the raid, enemies from the enemy frames.
    local seen = {}
    for u = 1, 40 do
        local unit = "raid" .. u
        if GK.Plain(UnitExists(unit)) then
            local full, _, token = GK.FullName(unit), UnitClass(unit)
            token = GK.Plain(token)
            if full and token then seen[full] = token end
        end
    end
    local n = GetNumBattlefieldScores and GetNumBattlefieldScores() or 0
    for i = 1, n do
        local name, faction, classToken, row = ScoreLine(i)
        if name then
            if name == me or name == short then mine = row end
            if faction == 0 or faction == 1 then
                local team = faction == side and teams.mine or teams.theirs
                classToken = classToken or seen[name] or (GK.EnemyClass and GK.EnemyClass(name))
                team[#team + 1] = { name, classToken, row.kills, row.deaths, row.hk, row.honor, row.damage, row.healing }
            end
        end
    end
    local function order(a, b)
        if (a[3] or -1) ~= (b[3] or -1) then return (a[3] or -1) > (b[3] or -1) end
        return a[1] < b[1]
    end
    table.sort(teams.mine, order)
    table.sort(teams.theirs, order)
    if #teams.mine + #teams.theirs == 0 then teams = nil end
    return mine, teams
end

-- Flag captures per team from the counts at the top of the screen ("2/3"):
-- the Alliance row is the upper one. Returns alliance, horde, or nil.
local function FlagScore()
    local container = _G.UIWidgetTopCenterContainerFrame
    if not container then return nil end
    local found = {}
    local function scan(frame, depth)
        if depth > 3 then return end
        for _, region in ipairs({ frame:GetRegions() }) do
            if region:GetObjectType() == "FontString" then
                local text = GK.Plain(region:GetText())
                local top = region:GetTop()
                if type(text) == "string" and top then
                    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                    local n = text:match("^%s*(%d+)%s*/%s*%d+%s*$")
                    if n then found[#found + 1] = { top = top, n = tonumber(n) } end
                end
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do scan(child, depth + 1) end
    end
    scan(container, 0)
    if #found ~= 2 then return nil end
    table.sort(found, function(a, b) return a.top > b.top end)
    return found[1].n, found[2].n
end

-- "win", "loss" or "draw", from which side the game says won (0 Horde, 1 Alliance).
local function Result(winner)
    winner = Num(winner)
    if winner == nil and GetBattlefieldWinner then winner = Num(GetBattlefieldWinner()) end
    if winner == nil then return nil end
    if winner ~= 0 and winner ~= 1 then return "draw" end
    return winner == GK.PlayerFactionIndex() and "win" or "loss"
end

local function Save(winner, duration)
    if GK.db.matchSaved or not GK.db.history then return end
    local result = Result(winner)
    if not result then return end
    GK.db.matchSaved = true
    -- If the scoreboard is open on one team's tab, the other team is missing
    -- for now: note it, and fill the rest in when both teams are back.
    local complete = GK.ShowAllScores()
    local record, teams = Scoreboard()
    record.partial = not complete or nil
    record.at = time()
    record.map = GK.Plain((GetInstanceInfo())) or GK.Plain(GetZoneText()) or "Battleground"
    record.result = result
    record.who = GK.FullName("player")
    record.side = GK.PlayerFactionIndex() -- 0 Horde, 1 Alliance
    record.teams = teams
    duration = Num(duration)
    if not duration and GetBattlefieldInstanceRunTime then
        local ms = Num(GetBattlefieldInstanceRunTime())
        duration = ms and ms > 0 and ms / 1000 or nil
    end
    if not duration and startedAt then duration = GetTime() - startedAt end
    record.seconds = duration and math.floor(duration + 0.5) or nil
    if GK.InWSG() then
        local alliance, horde = FlagScore()
        if alliance then
            local mine = GK.PlayerFactionIndex() == 0 and horde or alliance
            local theirs = GK.PlayerFactionIndex() == 0 and alliance or horde
            record.score = mine .. "-" .. theirs
        end
    end
    local list = GK.db.matches
    table.insert(list, 1, record)
    Trim(list)
    GK.Print(string.format("Match recorded: %s, %s. /fc history shows them all.", record.map,
        result == "win" and "|cff4fff4fwin|r" or result == "loss" and "|cffff4f4floss|r" or "draw"))
    History:Update()
end

-- Leaving early ---------------------------------------------------------------

-- The match each character is in is kept in the settings (playing) until it has
-- a winner. If it is still there once they are somewhere else, they left it.
-- Kept over a logout, because logging out of a match is leaving it too.
local function Me() return GK.FullName("player") or "" end

local function StartPlaying()
    GK.db.playing[Me()] = { at = time(), map = GK.Plain((GetInstanceInfo())) or GK.Plain(GetZoneText()) or "Battleground" }
end

local function SaveLeft(login)
    local match = GK.db.playing[Me()]
    GK.db.playing[Me()] = nil
    if not match or not GK.db.history then return end
    -- After a login nobody knows when they left, only when they went in.
    local now = time()
    ---@type WSGForever.Match
    local record = { at = login and match.at or now, map = match.map, result = "left", who = GK.FullName("player"),
        side = GK.PlayerFactionIndex(), seconds = not login and now - match.at or nil }
    local list, at = GK.db.matches, 1
    while list[at] and (list[at].at or 0) > record.at do at = at + 1 end
    table.insert(list, at, record)
    Trim(list)
    GK.Print(string.format("Match recorded: %s, |cffff9933left early|r. /fc history shows them all.", record.map))
    History:Update()
end

-- Import ----------------------------------------------------------------------

-- Copies battlegrounds from Nova Instance Tracker's own history, for matches
-- played before this addon was recording. Returns how many were added.
function History:ImportNova()
    local nova = _G.NITdatabase
    local theirs = type(nova) == "table" and nova.global
    local added = 0
    if type(theirs) ~= "table" then return nil end
    local list = GK.db.matches
    local have = {}
    for _, m in ipairs(list) do
        -- Only finished matches are imported, so one you left is never the same match.
        if m.result ~= "left" then have[#have + 1] = m end
    end
    for _, realm in pairs(theirs) do
        local instances = type(realm) == "table" and realm.instances
        if type(instances) == "table" then
            for _, e in ipairs(instances) do
                if type(e) == "table" and e.type == "bg" and e.winningFaction and e.faction and (e.leftTime or e.enteredTime) then
                    local at = e.leftTime or e.enteredTime
                    -- Nova keeps your own team (not the enemy's) for each match.
                    local mine
                    if type(e.group) == "table" then
                        mine = {}
                        for name, info in pairs(e.group) do
                            mine[#mine + 1] = { tostring(name), type(info) == "table" and info.classEnglish or nil }
                        end
                        table.sort(mine, function(a, b) return a[1] < b[1] end)
                    end
                    local teams = mine and #mine > 0 and { mine = mine, theirs = {} } or nil
                    local dup = false
                    for _, m in ipairs(have) do
                        if m.map == e.instanceName and math.abs((m.at or 0) - at) < 900 then
                            dup = true
                            -- An earlier import didn't bring the team over: add it now.
                            if m.imported and not m.teams then m.teams, m.side = teams, e.faction end
                            break
                        end
                    end
                    if not dup then
                        list[#list + 1] = {
                            teams = teams, side = e.faction,
                            at = at, map = e.instanceName, who = e.playerName, imported = true,
                            result = (e.winningFaction ~= 0 and e.winningFaction ~= 1) and "draw"
                                or (e.winningFaction == e.faction and "win" or "loss"),
                            -- Their times run from zoning in to leaving, so this includes the gate wait.
                            seconds = e.enteredTime and e.leftTime and (e.leftTime - e.enteredTime) or nil,
                            kills = e.kb, hk = e.hk, deaths = e.deaths, honor = e.honor, damage = e.damage, healing = e.healing,
                        }
                        added = added + 1
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return (a.at or 0) > (b.at or 0) end)
    Trim(list)
    return added
end

-- The window ------------------------------------------------------------------

local RESULT_TEXT = { win = "|cff4fff4fWin|r", loss = "|cffff4f4fLoss|r", draw = "|cffffd100Draw|r", left = "|cffff9933Left|r" }

local function Clock(seconds)
    if not seconds then return "" end
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function Cells(m)
    return {
        date("%d %b %H:%M", m.at), m.map or "", RESULT_TEXT[m.result] or "", m.score or "", Clock(m.seconds),
        m.kills or "", m.deaths or "", m.honor or "", m.caps or "", m.returns or "",
    }
end

local function Summary(list)
    if #list == 0 then
        return "No matches recorded " .. (GK.db.historyAll and "" or "on this character ") .. "yet. Finish a battleground and it will show up here."
    end
    local wins, losses, left, honor, kills, deaths = 0, 0, 0, 0, 0, 0
    for _, m in ipairs(list) do
        if m.result == "win" then wins = wins + 1
        elseif m.result == "loss" then losses = losses + 1
        elseif m.result == "left" then left = left + 1 end
        honor, kills, deaths = honor + (m.honor or 0), kills + (m.kills or 0), deaths + (m.deaths or 0)
    end
    local played = wins + losses
    return string.format("%d matches  |cff4fff4f%d won|r  |cffff4f4f%d lost|r  |cffff9933%d left|r  %d%% win rate  %d honor  %d kills, %d deaths",
        #list, wins, losses, left, played > 0 and math.floor(wins / played * 100 + 0.5) or 0, honor, kills, deaths)
end

-- Draws the history inside parent, starting at (x, y). Returns its height.
function History:BuildView(parent, x, y)
    local width = 0
    for _, c in ipairs(COLUMNS) do width = width + c[2] end
    local v = { parent = parent, rows = {} }

    v.summary = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.summary:SetPoint("TOPLEFT", x, y)

    -- At the right of the totals: every character's matches, or only yours.
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, y)
    label:SetText("All characters")
    v.all = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    v.all:SetSize(22, 22)
    v.all:SetPoint("RIGHT", label, "LEFT", -2, 0)
    v.all:SetHitRectInsets(0, -label:GetStringWidth() - 4, 0, 0) -- the label is clickable too

    -- Column titles, then the rows.
    local top = y - 24
    for r = 0, ROWS do
        local row = {}
        local cx = x
        for c, col in ipairs(COLUMNS) do
            local fs = parent:CreateFontString(nil, "OVERLAY", r == 0 and "GameFontNormalSmall" or "GameFontHighlightSmall")
            fs:SetPoint("TOPLEFT", cx, top - r * ROW_H - (r > 0 and 2 or 0))
            fs:SetWidth(col[2] - 6)
            fs:SetJustifyH(col[3])
            fs:SetWordWrap(false)
            if r == 0 then fs:SetText(col[1]) end
            row[c] = fs
            cx = cx + col[2]
        end
        if r > 0 then v.rows[r] = row end
    end
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, top - ROW_H + 3)
    line:SetWidth(width)

    -- Hovering a match shows who was on each team.
    v.hovers = {}
    for r = 1, ROWS do
        local h = CreateFrame("Button", nil, parent) --[[@as WSGForever.HistoryLine]]
        h:SetSize(width, ROW_H)
        h:SetPoint("TOPLEFT", x, top - r * ROW_H + 2)
        local hot = h:CreateTexture(nil, "HIGHLIGHT")
        hot:SetAllPoints()
        hot:SetColorTexture(1, 1, 1, 0.06)
        h:SetScript("OnEnter", function(self) History:ShowTeams(self, self.match) end)
        h:SetScript("OnLeave", GameTooltip_Hide)
        v.hovers[r] = h
    end

    local bottom = top - (ROWS + 1) * ROW_H - 12
    v.page = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    v.page:SetPoint("TOPLEFT", x, bottom - 5)
    local clear = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    clear:SetSize(110, 22)
    clear:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, bottom)
    clear:SetText("Clear history")
    v.clear = clear
    clear:SetScript("OnClick", function()
        -- Ask twice: this can't be undone.
        if clear.armed then
            local list = GK.db.matches
            for i = #list, 1, -1 do
                if IsListed(list[i]) then table.remove(list, i) end
            end
            offset = 0
        end
        clear.armed = not clear.armed
        clear:SetText(not clear.armed and "Clear history" or GK.db.historyAll and "Clear all?" or "Really clear?")
        History:Update()
    end)
    local function Disarm() clear.armed = false clear:SetText("Clear history") end
    parent:HookScript("OnHide", Disarm)
    v.all:SetScript("OnClick", function()
        GK.db.historyAll = not GK.db.historyAll
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        Disarm() -- a yes to clearing one list is not a yes to the other
        offset = 0
        History:Update()
    end)

    -- Only offered when Nova Instance Tracker is installed.
    if type(_G.NITdatabase) == "table" then
        local import = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        import:SetPoint("RIGHT", clear, "LEFT", -8, 0)
        import:SetText("Import from Nova Instance Tracker")
        import:SetSize(math.max(230, import:GetTextWidth() + 24), 22)
        import:SetScript("OnClick", function()
            local added = History:ImportNova()
            GK.Print(added and added > 0 and (added .. " matches imported from Nova Instance Tracker, each under the character who played it.")
                or "Nothing new to import from Nova Instance Tracker.")
            offset = 0
            History:Update()
        end)
    end

    parent:EnableMouseWheel(true)
    parent:SetScript("OnMouseWheel", function(_, delta)
        local last = math.max(0, #Listed() - ROWS)
        offset = math.max(0, math.min(last, offset - delta * 3))
        History:Update()
    end)
    parent:HookScript("OnShow", function() offset = 0 History:Update() end)
    views[#views + 1] = v
    return y - bottom + 30
end

function History:Update()
    local list = Listed()
    for _, v in ipairs(views) do
        if v.parent:IsVisible() then
            v.summary:SetText(Summary(list))
            v.all:SetChecked(GK.db.historyAll)
            for r, row in ipairs(v.rows) do
                local m = list[offset + r]
                local cells = m and Cells(m)
                for c, fs in ipairs(row) do fs:SetText(cells and tostring(cells[c]) or "") end
                v.hovers[r].match = m
                v.hovers[r]:SetShown(m ~= nil)
            end
            if #list > ROWS then
                v.page:SetText(string.format("%d-%d of %d. Scroll for more.", offset + 1, math.min(#list, offset + ROWS), #list))
            else
                v.page:SetText("")
            end
        end
    end
end

-- A tooltip for one match: the final scoreboard, your team first, each
-- name in its class colour with kills, deaths, honorable kills and honor.
local FACTION = { [0] = "Horde", [1] = "Alliance" }
local function Stat(v) return v and tostring(v) or "-" end

function History:ShowTeams(owner, m)
    if not m then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText((m.map or "Battleground") .. "  " .. date("%d %b %H:%M", m.at), 1, 0.82, 0)
    if GK.db.historyAll and m.who then GameTooltip:AddLine("Played by " .. m.who, 1, 1, 1) end
    local teams = m.teams
    if type(teams) ~= "table" then
        GameTooltip:AddLine(m.result == "left" and "You left before it ended." or "The scoreboard was not recorded for this match.", 0.6, 0.6, 0.65)
        GameTooltip:Show()
        return
    end
    local function Team(list, label)
        if #list == 0 then return end
        GameTooltip:AddLine(" ")
        -- Matches brought in from another addon carry names only.
        local hasStats = false
        for _, p in ipairs(list) do if p[3] or p[4] or p[5] or p[6] then hasStats = true end end
        GameTooltip:AddDoubleLine(label .. " (" .. #list .. ")", hasStats and "Kills / Deaths / HK / Honor" or " ", 1, 1, 1, 0.6, 0.6, 0.65)
        for _, p in ipairs(list) do
            local r, g, b = GK.ClassColor(p[2])
            local stats = hasStats and (Stat(p[3]) .. " / " .. Stat(p[4]) .. " / " .. Stat(p[5]) .. " / " .. Stat(p[6])) or " "
            GameTooltip:AddDoubleLine(p[1], stats, r, g, b, 1, 1, 1)
        end
    end
    Team(teams.mine or {}, FACTION[m.side] or "Your team")
    Team(teams.theirs or {}, m.side and FACTION[1 - m.side] or "Enemy team")
    if #(teams.theirs or {}) == 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("The enemy team was not recorded for this match.", 0.6, 0.6, 0.65)
    end
    GameTooltip:Show()
end

-- Opens the settings window on its history tab.
function History:Toggle()
    local o = GK.modules.Options
    if o then o:Toggle("history") end
end

-- Events ----------------------------------------------------------------------

function History:Init()
    GK.db.matches = GK.db.matches or {}
    GK.db.playing = GK.db.playing or {}
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    f:RegisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL")
    pcall(f.RegisterEvent, f, "PVP_MATCH_COMPLETE") -- not every client has this one
    f:SetScript("OnEvent", GK.Safe("Match history", function(_, event, a1, a2)
        if event == "PLAYER_ENTERING_WORLD" then
            -- Any loading screen but a login or a reload is a new match, also
            -- one that goes straight from another battleground.
            local login, reload = GK.Plain(a1), GK.Plain(a2)
            if not (GK.InBattleground() and (login or reload)) then
                GK.db.matchSaved, startedAt = nil, nil
                SaveLeft(login)
                if GK.InBattleground() then StartPlaying() end
            end
        elseif not GK.InBattleground() then
            return
        elseif event == "CHAT_MSG_BG_SYSTEM_NEUTRAL" then
            local msg = GK.Plain(a1)
            if type(msg) == "string" and msg:lower():find("beg[ua]n") then startedAt = startedAt or GetTime() end
        elseif event == "PVP_MATCH_COMPLETE" then
            GK.db.playing[Me()] = nil -- it ended: going now is not leaving early
            -- The scoreboard can lag the result by a moment.
            if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
            C_Timer.After(1.5, function() Save(a1, a2) end)
        elseif event == "UPDATE_BATTLEFIELD_SCORE" then
            if GetBattlefieldWinner and Num(GetBattlefieldWinner()) ~= nil then
                GK.db.playing[Me()] = nil
                Save()
            end
            -- A match saved while one team was hidden: complete it once both show.
            local last = GK.db.matchSaved and GK.db.matches[1]
            if last and last.partial and GK.ShowAllScores() then
                local mine, teams = Scoreboard()
                for k, v in pairs(mine) do last[k] = v end
                last.teams, last.partial = teams, nil
                History:Update()
            end
        end
    end))
end

function History:Refresh()
    self:Update()
end
