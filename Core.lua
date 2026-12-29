local ADDON = ...
-- The table every file shares as GK. The checker (see Tests in the README)
-- finds its functions where they are written.
---@class WSGForever
---@field db WSGForever.Settings not there until ADDON_LOADED
---@field modules WSGForever.Modules
local GK = select(2, ...)
_G.WSGForever = GK

GK.modules = {} --[[@as WSGForever.Modules]]
GK.testMode = false

-- The settings and what each starts as. This is also the type of GK.db, along
-- with what is only saved once there is something to save.
---@class WSGForever.Settings
---@field positions table<string, WSGForever.Position> by a frame's name on screen
---@field scales table<string, number>
---@field calloutsOff table<string, boolean>
---@field customCallouts table<WSGForever.BarKey, table<number, WSGForever.CustomCallout>>
---@field calloutGrid table<WSGForever.BarKey, table<string, WSGForever.Cell>>
---@field font? string
---@field enemyFont? string
---@field enemyTexture? string
---@field matches? WSGForever.Match[] newest first; History starts it
---@field matchStart? { at: number, map: string } when the gates opened
---@field gateWait? table<string, number> by map: how long the gates stay shut
---@field dropLog? string[]
---@field matchSaved? boolean the match on screen is already in the history
---@field playing? table<string, { at: number, map: string }> by character: the match they are in, until it ends
---@field rezWave? { at: number, deaths: number } the rez timer, kept over a reload
---@field combatLogStarted? boolean
local defaults = {
    locked = true,
    hideInBGs = false, -- keep our frames off the screen in battlegrounds
    positions = {},
    scales = {},
    callouts = true,
    calloutScale = 1,
    carriers = true,
    fcNames = true, -- our own clickable carrier names, by the flags
    hideBlizzCarriers = false, -- keep Blizzard's carrier frames off the screen

    efcLowAlert = true,
    raidFlag = true,
    flagSpawn = true, -- countdown to the flags spawning after a capture; needs carriers
    rezTimer = true,
    rezInterval = 31.5,
    wsgRezThreshold = 2,
    avRezThreshold = 4,
    autoAssist = true,
    enemies = true,
    enemyScale = 1,
    battleMap = true, -- class-coloured, larger teammate dots on the battlefield map
    history = true, -- keep a record of battlegrounds finished or left
    historyAll = false, -- the history tab lists every character's matches
    --@debug@
    combatLog = false, -- write battlegrounds to the game's combat log file
    --@end-debug@
    matchTimer = true, -- Time Elapsed on the scoreboard
    scoreClassColors = true, -- scoreboard names in class colours
    scoreOwnRow = true, -- your own scoreboard row in gold
    scoreClassCounts = true, -- how many of each class, in the scoreboard's title bar
    queueAlert = true, -- countdown to enter when a battleground queue pops
    queueSound = false, -- ding on a queue pop, heard with sound effects muted
    enemyNames = true, -- names on the enemy frames
    enemyHeader = true, -- faction name and alive count above the enemy frames
    enemyTargets = true, -- how many of us target each enemy, beside their row
    adButton = false, -- a button on the callout bars that tells your team about the addon
    calloutsOff = {}, -- built-in callouts taken off the bars, by button name
    customCallouts = {}, -- your own callouts: [bar][slot] = { label, msg }
    calloutGrid = {}, -- bars arranged by hand: [bar][button name] = { row, column }
    -- font: the font for the addon's text, by name; none is the game's own
    enemyStyle = "flat", -- look of the enemy frames, one of GK.enemyStyles
    minimapButton = true,
    minimapAngle = 205, -- degrees around the minimap
}

-- Forever runs the Midnight API, where some values (enemy health, some names)
-- come back as "secret" values that error on math or comparison.
local issecret = _G.issecretvalue
---@secret-guard v is-secret
---@param v any
---@return boolean
function GK.IsSecret(v)
    return issecret and issecret(v) or false
end

-- Returns v only if it's a normal, readable value.
function GK.Plain(v)
    if v == nil or GK.IsSecret(v) then return nil end
    return v
end

-- The installed version, such as "0.6.0" or "0.6.0-beta1". A copy straight
-- from the repository has a placeholder in its place and reports "dev".
function GK.Version()
    local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local v = get and get(ADDON, "Version")
    if type(v) ~= "string" or v:find("@") then return "dev" end
    return (v:gsub("^v", ""))
end

-- A macro that briefly targets a player by name, does one thing to them, and
-- puts your target back. The target is cleared first and the action only
-- runs if the name was found: otherwise, when they are too far away to
-- target, the action would land on whoever you already had targeted.
function GK.OnNamedTarget(name, action)
    return "/cleartarget\n/targetexact " .. name .. "\n" .. action .. "\n/targetlasttarget"
end

function GK.Print(...)
    print("|cff61f7ffWSGForever|r:", ...)
end

local WSG_IDS = { [489] = true, [2106] = true }
local AV_IDS = { [30] = true, [2197] = true }
local AB_IDS = { [529] = true, [2107] = true }
local DARKSPEAR_ID = 2997

local function InstanceInfo()
    local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    return name, instanceType, instanceID
end

function GK.InBattleground()
    local _, instanceType = InstanceInfo()
    return instanceType == "pvp"
end

function GK.InWSG()
    local name, instanceType, id = InstanceInfo()
    if instanceType ~= "pvp" then return false end
    return WSG_IDS[id] or name == "Warsong Gulch" or GetZoneText() == "Warsong Gulch"
end

function GK.InAB()
    local name, instanceType, id = InstanceInfo()
    if instanceType ~= "pvp" then return false end
    return AB_IDS[id] or name == "Arathi Basin" or GetZoneText() == "Arathi Basin"
end

function GK.InDarkspear()
    local name, instanceType, id = InstanceInfo()
    if instanceType ~= "pvp" then return false end
    return id == DARKSPEAR_ID or name == "Darkspear Islands" or GetZoneText() == "Darkspear Islands"
end

function GK.InAV()
    local name, instanceType, id = InstanceInfo()
    if instanceType ~= "pvp" then return false end
    return AV_IDS[id] or name == "Alterac Valley" or GetZoneText() == "Alterac Valley"
end

function GK.ChatChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

function GK.SendAddon(prefix, msg)
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
    local channel = GK.ChatChannel()
    if not channel then return end
    pcall(C_ChatInfo.SendAddonMessage, prefix, msg, channel)
end

-- Class color hex for a class token like "WARRIOR".
function GK.ClassColor(classToken)
    local c = classToken and RAID_CLASS_COLORS[classToken]
    if c then return c.r, c.g, c.b end
    return 0.5, 0.5, 0.5
end

-- The game's scoreboard has All / Alliance / Horde tabs, and the tab chosen
-- also limits what addons are given: on the Horde tab, the Alliance players
-- are simply missing. We follow which tab is selected, and put it back on
-- "All" when the scoreboard is closed, so the player's view is never yanked.
local scoreFilter, resettingFilter = -1, false
if hooksecurefunc and SetBattlefieldScoreFaction then
    hooksecurefunc("SetBattlefieldScoreFaction", function(faction) scoreFilter = faction end)
end

-- True while the scoreboard only holds one team.
function GK.ScoresFiltered()
    return scoreFilter == 0 or scoreFilter == 1
end

-- Puts the scoreboard back on both teams if it is closed. True if both
-- teams are available afterwards.
function GK.ShowAllScores()
    if not GK.ScoresFiltered() then return true end
    if resettingFilter then return false end
    for _, name in ipairs({ "PVPMatchScoreboard", "PVPMatchResults", "WorldStateScoreFrame" }) do
        local f = _G[name]
        if f and f.IsShown and f:IsShown() then return false end
    end
    resettingFilter = true
    pcall(SetBattlefieldScoreFaction, -1)
    resettingFilter = false
    return not GK.ScoresFiltered()
end

-- Scoreboard rows: { name, classToken, faction, deaths } (faction: 0 = Horde, 1 = Alliance).
---@return WSGForever.ScoreRow[]
function GK.ScoreRows()
    local rows = {}
    local n = GetNumBattlefieldScores and GetNumBattlefieldScores() or 0
    for i = 1, n do
        local name, classToken, faction, deaths
        if C_PvP and C_PvP.GetScoreInfo then
            local info = C_PvP.GetScoreInfo(i)
            if info then name, classToken, faction, deaths = info.name, info.classToken, info.faction, info.deaths end
        end
        name = GK.Plain(name)
        if name then
            rows[#rows + 1] = {
                name = name, classToken = GK.Plain(classToken),
                faction = GK.Plain(faction), deaths = GK.Plain(deaths),
            }
        end
    end
    return rows
end

---@return WSGForever.Side
function GK.PlayerFactionIndex()
    return UnitFactionGroup("player") == "Horde" and 0 or 1
end

-- Unit tokens we can read health from. In PvP, chained tokens like
-- "raid1target" return no health, so only direct tokens are listed.
local scanUnits = { "target", "focus", "mouseover", "softenemy" }
for i = 1, 5 do scanUnits[#scanUnits + 1] = "arena" .. i end
for i = 1, 40 do scanUnits[#scanUnits + 1] = "nameplate" .. i end
for i = 1, 40 do scanUnits[#scanUnits + 1] = "raid" .. i end

-- Forever names are "First Surname": UnitName's second result is the
-- surname, not a realm, and the scoreboard joins them with a space.
local usesSurnames = RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()
local NAME_SEP = "-"
if usesSurnames then
    local consts = Constants and Constants.CharacterNameSeparatorConsts
    NAME_SEP = consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " "
end

local function FullName(unit)
    local name, second = UnitName(unit)
    name, second = GK.Plain(name), GK.Plain(second)
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    if second and second ~= "" then return name .. NAME_SEP .. second end
    return name
end
GK.FullName = FullName

-- Name without a "-Realm" suffix (unchanged on Forever).
function GK.ShortName(name)
    if usesSurnames then return name end
    return name:match("^([^-]+)") or name
end

-- Builds name -> unit token map for every unit we can currently see.
---@return table<string, string>
function GK.VisibleUnits()
    local map = {}
    for _, unit in ipairs(scanUnits) do
        if GK.Plain(UnitExists(unit)) then
            local name = FullName(unit)
            if name and not map[name] then
                map[name] = unit
                local short = GK.ShortName(name)
                if not map[short] then map[short] = unit end
            end
        end
    end
    return map
end

-- Writes a unit's health into a FontString. Forever hides enemy health from
-- addons, but these text calls accept hidden values and the game draws them.
-- mode: "pct" for "42%", "hp" for the health number like "393".
-- Keep this text in its own FontString: once it shows a hidden value, its
-- width can't be read any more.
function GK.SetHealthText(fs, unit, mode)
    pcall(function()
        if mode == "hp" then
            local h = UnitHealth(unit, true)
            if not h then return end
            fs:SetText(AbbreviateNumbers(h))
        else
            if not (UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100) then return end
            local pct = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
            if not pct then return end
            fs:SetFormattedText("%d%%", pct)
        end
    end)
end

-- Sets a StatusBar from a unit's health. Works with hidden values too.
function GK.SetHealthBar(bar, unit)
    local max, cur = UnitHealthMax(unit), UnitHealth(unit, true)
    if not max or not cur then return false end
    bar:SetMinMaxValues(0, max)
    -- Glide to the new value instead of jumping, where the client supports it.
    local smooth = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
    if not (smooth and pcall(bar.SetValue, bar, cur, smooth)) then bar:SetValue(cur) end
    return true
end

-- Sets a StatusBar from a unit's mana/energy/rage.
function GK.SetPowerBar(bar, unit)
    local max, cur = UnitPowerMax(unit), UnitPower(unit)
    if not max or not cur then return end
    bar:SetMinMaxValues(0, max)
    bar:SetValue(cur)
end

-- Wraps a script handler so an error can't flood the game: the first
-- error per handler is printed to chat, later ones are dropped.
function GK.Safe(label, fn)
    local reported = false
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not reported then
            reported = true
            GK.Print("|cffff4f4f" .. label .. " error (shown once):|r " .. tostring(err))
        end
    end
end

-- Movable frames ----------------------------------------------------------

---@type WSGForever.Mover[]
local movers = {}

---@param frame Frame a WSGForever.Mover from here on
---@param key string
---@param defaultPoint WSGForever.Position
function GK.MakeMovable(frame, key, defaultPoint)
    ---@cast frame WSGForever.Mover
    frame.gkKey = key
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame.gkDefault = defaultPoint

    local handle = CreateFrame("Frame", nil, frame, "BackdropTemplate") --[[@as WSGForever.MoverHandle]]
    handle:SetAllPoints()
    handle:SetFrameLevel(frame:GetFrameLevel() + 50)
    handle:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    handle:SetBackdropColor(0.2, 0.6, 1, 0.35)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle.label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    handle.label:SetPoint("CENTER")
    handle.label:SetText(key)
    -- Scroll over the box to resize it, keeping it centred where it is.
    handle:EnableMouseWheel(true)
    handle:SetScript("OnMouseWheel", function(_, delta)
        if InCombatLockdown() then return end
        local old = frame:GetEffectiveScale()
        local cx, cy = frame:GetCenter()
        local scale = math.floor(((GK.db.scales[key] or 1) + delta * 0.05) * 100 + 0.5) / 100
        scale = math.max(0.5, math.min(2, scale))
        GK.db.scales[key] = scale
        GK.ApplyScale(frame)
        if cx then
            local new = frame:GetEffectiveScale()
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * old / new, cy * old / new)
            local p, _, rp, x, y = frame:GetPoint()
            GK.db.positions[key] = { p, rp, x, y }
        end
        handle.label:SetText(string.format("%s %d%%", key, scale * 100))
    end)
    handle:SetScript("OnDragStart", function()
        if not InCombatLockdown() then frame:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local p, _, rp, x, y = frame:GetPoint()
        GK.db.positions[key] = { p, rp, x, y }
    end)
    handle:Hide()
    frame.gkHandle = handle
    movers[#movers + 1] = frame
    GK.ApplyScale(frame)
    GK.RestorePosition(frame)
end

-- Applies the saved size.
---@param frame WSGForever.Mover
function GK.ApplyScale(frame)
    local scale = GK.db.scales[frame.gkKey] or frame.gkDefaultScale or 1
    frame:SetScale(scale)
end

-- Saved size for anything, movable or not (carrier text, raid flag icon).
function GK.Scale(key)
    local scale = GK.db.scales[key]
    if scale then return scale end
    for _, f in ipairs(movers) do
        if f.gkKey == key then return f.gkDefaultScale or 1 end
    end
    return 1
end

---@param frame WSGForever.Mover
function GK.RestorePosition(frame)
    local pos = GK.db.positions[frame.gkKey] or frame.gkDefault
    frame:ClearAllPoints()
    frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

function GK.SetLocked(locked)
    if InCombatLockdown() then GK.Print("Can't do that in combat.") return end
    GK.db.locked = locked
    for _, f in ipairs(movers) do f.gkHandle:SetShown(not locked) end
    GK.Refresh()
end

-- Modules -----------------------------------------------------------------

---@param name string
---@param mod WSGForever.Module
function GK.RegisterModule(name, mod)
    GK.modules[name] = mod
end

-- Ask every module to show or hide itself. Deferred if in combat.
local pendingRefresh = false
function GK.Refresh()
    if InCombatLockdown() then pendingRefresh = true return end
    pendingRefresh = false
    for name, mod in pairs(GK.modules) do
        if mod.Refresh then
            -- One module failing shouldn't stop the others from updating.
            local ok, err = pcall(mod.Refresh, mod)
            if not ok then GK.Print("|cffff4f4f" .. name .. " error:|r " .. tostring(err)) end
        end
    end
end

function GK.ShouldShowAll()
    return GK.testMode or not GK.db.locked
end

-- Whether our frames are to stay off the screen in this battleground. Only
-- what is drawn goes away: flags and rez waves are still followed, so the
-- timers are right when it is turned back on mid-match.
function GK.Hidden()
    return GK.db.hideInBGs and GK.InBattleground() and not GK.ShouldShowAll()
end

-- Fills in what the saved settings lack and brings older ones up to date.
function GK.LoadSettings(db)
    for k, v in pairs(defaults) do
        if db[k] == nil then db[k] = (type(v) == "table") and {} or v end
    end
    -- Older settings kept two sizes separately.
    if db.enemyScale ~= 1 and not db.scales.Enemies then db.scales.Enemies = db.enemyScale end
    if db.calloutScale ~= 1 and not db.scales.Callouts then db.scales.Callouts = db.calloutScale end
    -- The game's carrier frames used to be moved up by the flags. Whoever had
    -- them there gets our own carrier names in that spot instead.
    if db.moveBlizzCarriers and not db.hideBlizzCarriers then db.fcNames = true end
    db.moveBlizzCarriers = nil
    return db
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        WSGForeverDB = GK.LoadSettings(WSGForeverDB or {})
        GK.db = WSGForeverDB --[[@as WSGForever.Settings]]
        for name, mod in pairs(GK.modules) do
            if mod.Init then
                local ok, err = pcall(mod.Init, mod)
                if not ok then GK.Print("|cffff4f4f" .. name .. " failed to start:|r " .. tostring(err)) end
            end
        end
        GK.SetLocked(GK.db.locked)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if GK.FinishPendingLock then GK.FinishPendingLock() end
        if pendingRefresh then GK.Refresh() end
        for name, mod in pairs(GK.modules) do
            if mod.OutOfCombat then
                local ok, err = pcall(mod.OutOfCombat, mod)
                if not ok then GK.Print("|cffff4f4f" .. name .. " error:|r " .. tostring(err)) end
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if GK.db then
            GK.Refresh()
            -- The game can be slow to say which battleground this is; look
            -- again so nothing stays hidden for the whole match.
            C_Timer.After(2, GK.Refresh)
            C_Timer.After(6, GK.Refresh)
        end
    end
end)

-- Slash command -----------------------------------------------------------

-- Per-feature toggles: { command, setting, what it does }. Each one is a
-- checkbox in the settings window now, so they are no longer listed in the
-- help; they still work so existing macros keep working.
local toggleList = {
    { "callouts", "callouts", "EFC location callout buttons" },
    { "carriers", "carriers", "carrier HP and flag drop timer by the flags" },
    { "fcnames", "fcNames", "WSGForever's own clickable carrier names" },
    { "hidefc", "hideBlizzCarriers", "hide Blizzard's carrier frames (reload to undo)" },
    { "lowalert", "efcLowAlert", "red EFC LOW banner under 50% HP" },
    { "fcicon", "raidFlag", "flag icon on your carrier's raid frame" },
    { "rez", "rezTimer", "graveyard rez timer" },
    { "enemies", "enemies", "enemy player frames" },
    { "assist", "autoAssist", "give everyone assist when you lead" },
    { "bgmap", "battleMap", "battlefield map: teammates as larger class-coloured dots" },
    { "record", "history", "record each battleground you finish or leave in the match history" },
    --@debug@
    { "combatlog", "combatLog", "write battlegrounds to the game's combat log file" },
    --@end-debug@
    { "names", "enemyNames", "names on the enemy frames" },
    { "timer", "matchTimer", "Time Elapsed on the scoreboard" },
    { "queue", "queueAlert", "countdown to enter when a battleground queue pops" },
    { "queuesound", "queueSound", "ding when a battleground queue pops" },
}
local toggles = { raidflag = "raidFlag" } -- old name still works
for _, t in ipairs(toggleList) do toggles[t[1]] = t[2] end

-- Everything with a size: { command name, key in db.scales }.
local scaleList = {
    { "callouts", "Callouts" },
    { "abcallouts", "AB callouts" },
    { "dscallouts", "Darkspear callouts" },
    { "queue", "Queue pop" },
    { "enemies", "Enemies" },
    { "rez", "RezTimer" },
    { "lowalert", "EFC low alert" },
    { "carriers", "Carrier text" },
    { "spawn", "Flag spawn" },
    { "fcicon", "Raid flag icon" },
    { "map", "Battle map" },
    { "mapdots", "Map dots" },
}

local function SetScale(args)
    local name, pct = args:match("^(%S+)%s+(%d+)%%?$")
    local key
    for _, s in ipairs(scaleList) do
        if s[1] == name then key = s[2] end
    end
    if not key then
        GK.Print("sizes (/fc scale <name> <percent>, 50-200):")
        for _, s in ipairs(scaleList) do
            print(string.format("  %-9s %d%%", s[1], GK.Scale(s[2]) * 100 + 0.5))
        end
        return
    end
    if InCombatLockdown() then GK.Print("Can't do that in combat.") return end
    local scale = math.max(0.5, math.min(2, tonumber(pct) / 100))
    GK.db.scales[key] = scale
    for _, f in ipairs(movers) do
        if f.gkKey == key then GK.ApplyScale(f) end
    end
    GK.Print(string.format("%s size %d%%", name, scale * 100 + 0.5))
    GK.Refresh()
end

-- What the ad button says to your team. The button itself is in
-- Callouts.lua: the game sends chat on nothing less than a click during a
-- match. /fc ad puts it on the callout bar, or takes it off again.
GK.AD = "WSGForever: flag carrier health, rez timer, enemy frames and one-click callouts for Warsong Gulch, on CurseForge."

function GK.Advertise()
    GK.db.adButton = not GK.db.adButton
    if GK.db.adButton then
        GK.Print("The AD button is on your callout bar: one click tells your team about WSGForever. Take it off on the Callouts tab, or with /fc ad again.")
    else
        GK.Print("The AD button is off your callout bar.")
    end
    if InCombatLockdown() then GK.Print("The bar can't change in combat; it will update when the fight ends.") end
    GK.Refresh()
end

function GK.ToggleHidden()
    GK.db.hideInBGs = not GK.db.hideInBGs
    if GK.db.hideInBGs then
        GK.Print("Hidden in battlegrounds. /fc hide again brings it back.")
    else
        GK.Print("Showing in battlegrounds again.")
    end
    if InCombatLockdown() then GK.Print("The frames can't change in combat; they will when the fight ends.") end
    GK.Refresh()
    local o = GK.modules.Options
    if o then o:Sync() end
end

local function Help()
    GK.Print("commands (everything else is in the settings window):")
    print("  /fc                - open the settings window")
    print("  /fc hide           - hide WSGForever in battlegrounds, or show it again")
    print("  /fc history        - open the match history")
    print("  /fc who            - who in your group has WSGForever, and their version")
    print("  /fc bar            - choose and arrange the callouts on your bars and write your own")
    print("  /fc unlock | lock  - move frames (scroll on them to resize)")
    print("  /fc test           - preview everything outside a battleground")
    print("  /fc reset          - reset frame positions and sizes")
    print("  /fc scale          - list sizes; /fc scale <name> <percent> sets one")
    print("  /fc style <name>   - enemy frame style; /fc style lists them")
    print("  /fc minimap        - show or hide the minimap button")
    print("  /fc debug          - what the carrier tracking can see, for bug reports")
end

-- Ending the preview also locks the frames. Either one keeps everything on
-- screen, so turning off only the preview would seem to do nothing.
local pendingLock = false
function GK.SetTestMode(on)
    GK.testMode = on
    pendingLock = false
    if not on and not GK.db.locked then
        if InCombatLockdown() then
            pendingLock = true
            GK.Print("Preview off. The frames lock when combat ends.")
            GK.Refresh()
        else
            GK.SetLocked(true)
            GK.Print("Preview off, frames locked.")
        end
        return
    end
    GK.Print("Preview " .. (on and "on" or "off"))
    GK.Refresh()
end

function GK.FinishPendingLock()
    if not pendingLock then return end
    pendingLock = false
    if not GK.testMode then GK.SetLocked(true) end
end

-- Puts every frame back where and how big it started.
function GK.ResetLayout()
    if InCombatLockdown() then GK.Print("Can't do that in combat.") return end
    wipe(GK.db.positions)
    wipe(GK.db.scales)
    for _, f in ipairs(movers) do
        GK.ApplyScale(f)
        GK.RestorePosition(f)
        f.gkHandle.label:SetText(f.gkKey)
    end
    GK.Refresh()
end

SLASH_WSGFOREVER1 = "/fc"
SLASH_WSGFOREVER2 = "/wsgforever"
SlashCmdList.WSGFOREVER = function(input)
    local cmd, args = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "unlock" then
        GK.SetLocked(false)
        GK.Print("Unlocked. Drag the blue boxes to move them, scroll on them to resize. /fc lock when done.")
    elseif cmd == "lock" then
        GK.SetLocked(true)
    elseif cmd == "test" then
        GK.SetTestMode(not GK.testMode)
    elseif cmd == "reset" then
        GK.ResetLayout()
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        local o = GK.modules.Options
        if o then o:Toggle() end
    elseif cmd == "style" then
        GK.SetEnemyStyle(args)
        local o = GK.modules.Options
        if o then o:Sync() end
    elseif cmd == "who" then
        local peers = GK.modules.Peers
        if peers then peers:Print() end
    elseif cmd == "history" then
        local h = GK.modules.History
        if h then h:Toggle() end
    elseif cmd == "bar" or cmd == "bars" then
        local o = GK.modules.Options
        if o then o:Toggle("callouts") end
    elseif cmd == "hide" then
        GK.ToggleHidden()
    elseif cmd == "ad" then
        GK.Advertise()
    elseif cmd == "minimap" then
        GK.db.minimapButton = not GK.db.minimapButton
        GK.Print("minimap button " .. (GK.db.minimapButton and "on" or "off"))
        GK.Refresh()
    elseif cmd == "scale" then
        SetScale(args)
    elseif cmd == "debug" then
        for _, name in ipairs({ "BlizzCarriers", "Carriers" }) do
            local m = GK.modules[name]
            if m and m.Debug then m:Debug() end
        end
    elseif toggles[cmd] then
        local key = toggles[cmd]
        GK.db[key] = not GK.db[key]
        GK.Print(cmd .. " " .. (GK.db[key] and "on" or "off"))
        GK.Refresh()
    elseif cmd == "" then
        -- Plain /fc opens the settings window; /fc help lists the commands.
        local o = GK.modules.Options
        if o then o:Open("settings") else Help() end
    else
        Help()
    end
end
