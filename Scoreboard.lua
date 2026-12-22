---@type string, WSGForever
local _, GK = ...

-- Additions to the game's scoreboard and results window: names in class
-- colours, your own row in gold, and how many of each class both teams have.
-- During a match the game hides the numbers on the board from addons, but
-- not a player's name, team or class, and that is all this reads.

---@class WSGForever.Scoreboard : WSGForever.Module
local Scoreboard = {}
GK.RegisterModule("Scoreboard", Scoreboard)

local BOARDS = { "PVPMatchScoreboard", "PVPMatchResults" }
local ICONS = "Interface\\WorldStateFrame\\Icons-Classes" -- the ones the board itself uses
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local HORDE, ALLIANCE = 0, 1
local COLORS = { [HORDE] = { 1, 0.42, 0.36 }, [ALLIANCE] = { 0.45, 0.72, 1 } }
local ICON, GAP = 14, 5 -- a class icon, and the space after its number

-- Rows -----------------------------------------------------------------------

local function IsMe(name)
    name = GK.Plain(name)
    return name ~= nil and (name == GK.FullName("player") or name == GK.Plain((UnitName("player"))))
end

-- Both run after the game has filled in a row, which it does again on every
-- update, so turning a setting off needs nothing undone. They only colour
-- what is there: nothing is stored on the game's own frames.
local function ColorName(cell, rowData)
    if not GK.db.scoreClassColors then return end
    local classToken = GK.Plain(rowData.classToken)
    if not (classToken and RAID_CLASS_COLORS[classToken]) then return end
    cell.text:SetVertexColor(GK.ClassColor(classToken))
end

local function MarkOwnRow(row, rowData)
    if not (GK.db.scoreOwnRow and IsMe(rowData.name)) then return end
    for _, texture in pairs(row.Backgrounds) do texture:SetVertexColor(1, 0.82, 0) end
end

-- Rows copy these functions when they are made, which is the first time the
-- board has anyone to list, so this has to be in place before then.
local hooked = false
local function HookRows()
    if hooked or not (PVPCellNameMixin and PVPRowMixin and hooksecurefunc) then return end
    hooked = true
    hooksecurefunc(PVPCellNameMixin, "Populate", GK.Safe("Scoreboard names", ColorName))
    hooksecurefunc(PVPRowMixin, "Populate", GK.Safe("Scoreboard row", MarkOwnRow))
end

-- Class counts ----------------------------------------------------------------

local counts = {} -- [faction] = { [class token] = how many }
local SAMPLE = {
    [ALLIANCE] = { WARRIOR = 2, PALADIN = 2, HUNTER = 1, ROGUE = 1, PRIEST = 1, MAGE = 1, DRUID = 2 },
    [HORDE] = { WARRIOR = 2, HUNTER = 2, ROGUE = 1, PRIEST = 2, SHAMAN = 1, WARLOCK = 1, DRUID = 1 },
}

-- On one team's tab the board leaves the other team out, so a team with
-- nobody listed keeps the counts it had.
local function Count()
    local new = {}
    for _, row in ipairs(GK.ScoreRows()) do
        local classToken = row.classToken or (GK.EnemyClass and GK.EnemyClass(row.name))
        if row.faction and classToken then
            local team = new[row.faction] or {}
            new[row.faction] = team
            team[classToken] = (team[classToken] or 0) + 1
        end
    end
    for faction, team in pairs(new) do counts[faction] = team end
end

-- One team's counts in the board's title bar: Alliance from the left edge,
-- Horde up to the close button. The map's name is between them.
local function MakeTeam(board, name, faction)
    local f = CreateFrame("Frame", "WSGForever" .. name .. (faction == HORDE and "Horde" or "Alliance"), board)
    f:SetFrameLevel(510) -- over the title bar's art, level with its text
    f:SetSize(1, 20)
    if faction == HORDE then f:SetPoint("TOPRIGHT", -30, -1) else f:SetPoint("TOPLEFT", 12, -1) end
    f.slots = {}
    for i in ipairs(CLASSES) do
        local icon = f:CreateTexture(nil, "OVERLAY")
        icon:SetSize(ICON, ICON)
        icon:SetTexture(ICONS)
        local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        text:SetTextColor(unpack(COLORS[faction]))
        f.slots[i] = { icon = icon, text = text }
    end

    function f:Update()
        local team = GK.InBattleground() and counts[faction] or GK.ShouldShowAll() and SAMPLE[faction]
        self:SetShown(GK.db.scoreClassCounts and team and true or false)
        if not self:IsShown() then return end
        local x, used = 0, 0
        for _, classToken in ipairs(CLASSES) do
            local n, coords = team[classToken], CLASS_ICON_TCOORDS[classToken]
            if n and coords then
                used = used + 1
                local slot = self.slots[used]
                slot.icon:SetTexCoord(unpack(coords))
                slot.icon:SetPoint("LEFT", x, 0)
                slot.text:SetText(n)
                x = x + ICON + 2 + slot.text:GetStringWidth() + GAP
            end
        end
        for i, slot in ipairs(self.slots) do
            slot.icon:SetShown(i <= used)
            slot.text:SetShown(i <= used)
        end
        self:SetWidth(math.max(1, x - GAP))
    end
    return f
end

local teams = {} -- [board] = its two teams' counts
local function AttachToBoards()
    for _, name in ipairs(BOARDS) do
        local board = _G[name]
        if board and not teams[board] then
            teams[board] = { MakeTeam(board, name, ALLIANCE), MakeTeam(board, name, HORDE) }
        end
    end
end

local function Update()
    for _, pair in pairs(teams) do
        for _, team in ipairs(pair) do team:Update() end
    end
end

function Scoreboard:Init()
    HookRows()
    AttachToBoards()
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("ADDON_LOADED") -- the scoreboard may be loaded later than we are
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    frame:SetScript("OnEvent", GK.Safe("Scoreboard event", function(_, event)
        if event == "ADDON_LOADED" then
            HookRows()
            AttachToBoards()
        elseif event == "PLAYER_ENTERING_WORLD" then
            wipe(counts)
        elseif GK.InBattleground() then
            Count()
        end
        Update()
    end))
end

function Scoreboard:Refresh()
    AttachToBoards()
    Update()
end
