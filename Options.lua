---@type string, WSGForever
local _, GK = ...

-- A minimap button and the addon's window, which has three tabs: settings,
-- callouts (CalloutEditor.lua) and match history. The settings page also
-- shows under Options > AddOns.
-- Most of it is also a /fc command; both change the same saved settings.

---@class WSGForever.Options : WSGForever.Module
local Options = {}
GK.RegisterModule("Options", Options)

local ICON = "Interface\\Icons\\INV_Misc_Rune_07"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local PAD, WIDTH = 18, 612 -- the margin, and what is inside it
local NAV_W, NAV_H, ROW_H = 146, 32, 48
local COL_X = NAV_W + 22 -- where a section's settings start
local COL_W = WIDTH - COL_X
local PAGE_W = PAD + WIDTH + PAD
local FOOT_H = 38

-- The sections down the side, each with its settings in the order shown:
-- { setting, name, one line, tooltip, the setting it is a part of }. A part is
-- set in under its setting and dimmed while that is off. A plain string is a
-- heading. extra names what else BuildPage puts under the settings.
local SECTIONS = {
    { name = "Flag carriers", icon = "INV_BannerPVP_02", items = {
        { "carriers", "Carrier health and drop timer", "By the carrier names.",
            "Health next to the carrier names, and a countdown when a flag is dropped." },
        { "flagSpawn", "Flag spawn countdown", "When the flags are back after a capture.",
            "A countdown to the flags spawning again after a capture.", "carriers" },
        { "efcLowAlert", "Enemy carrier low warning", "A red banner under 50% health.",
            "A red banner when the enemy flag carrier is under 50% health." },
        { "raidFlag", "Flag icon on raid frames", "Marks your team's carrier.",
            "Marks your team's carrier in the raid frames." },
        { "fcNames", "Clickable carrier names", "Our own carrier names. Click one to target.",
            "WSGForever's own carrier names. Click one to target the carrier." },
        { "moveBlizzCarriers", "Game's carrier frames beside the flags", "Moves them up by the score.",
            "Moves the game's carrier frames up next to the score. Reload to undo." },
        { "hideBlizzCarriers", "Hide the game's carrier frames", "Carrier health then shows by the flags.",
            "Hides the game's own carrier frames. Carrier health then shows by the flags, and the key bindings still target and ping the carriers. Changes when you are out of combat. Reload to bring them back." },
    } },
    { name = "Enemy frames", icon = "Ability_DualWield", extra = "look", items = {
        { "enemies", "Enemy frames", "The enemy team with class, health and range.",
            "The enemy team with class, health and range. Left click targets, right click focuses, middle click pings. Not shown in Alterac Valley, where the teams are too big for a list." },
        { "enemyNames", "Names", "Each enemy's name on their row.",
            "Shows each enemy's name on their row. Turn it off for bars and class icons only.", "enemies" },
        { "enemyHeader", "Team name and count", "The line above the frames.",
            "The enemy team's name and how many of them are alive, above the enemy frames.", "enemies" },
        { "enemyTargets", "Target counts", "How many of your team are on each enemy.",
            "The number beside each enemy: how many of your team are targeting them.", "enemies" },
    } },
    { name = "Battleground", icon = "Ability_Warrior_BattleShout", items = {
        { "hideInBGs", "Hide in battlegrounds", "Keeps WSGForever's frames off your screen.",
            "Hides the callout bar, carrier health and timers, resurrection timer, enemy frames and raid frame flag icon in battlegrounds. Key bindings still work. Also /fc hide." },
        { "callouts", "Callout bar", "One-click callouts to battleground chat.",
            "One-click location callouts to battleground chat. The Callouts tab chooses which are on the bar and adds your own." },
        { "rezTimer", "Resurrection timer", "Countdown to the next graveyard wave.",
            "Countdown to the next graveyard wave, in every battleground." },
        { "battleMap", "Battlefield map dots", "Teammates as bigger class-coloured dots.",
            "Shows teammates on the battlefield map as bigger dots in their class colours. /fc scale map and /fc scale mapdots change the sizes." },
        { "autoAssist", "Auto assist", "Raid assist for everyone when you lead.",
            "Gives everyone raid assist when you lead a battleground." },
        "Queue",
        { "queueAlert", "Queue pop countdown", "How long is left to enter.",
            "When a battleground queue pops, a countdown of how long is left to enter, red for the last five seconds. Nothing shows while you are only queued." },
        { "queueSound", "Queue pop sound", "A ding, even with sound effects muted.",
            "A ding when a battleground queue pops and again with five seconds left. Played on the master channel, so it is heard with sound effects muted (not with all sound off)." },
    } },
    { name = "Scoreboard", icon = "INV_Misc_Note_01", items = {
        { "scoreClassColors", "Class-coloured names", "Every player's name in their class colour.",
            "Shows every player's name on the scoreboard and the results window in their class colour." },
        { "scoreOwnRow", "Highlight your row", "Your own row in gold.",
            "Shows your own row on the scoreboard and the results window in gold." },
        { "scoreClassCounts", "Class counts", "How many of each class both teams have.",
            "How many of each class are on both teams, at the top of the scoreboard and the results window: Alliance on the left, Horde on the right." },
        { "matchTimer", "Match time", "Time Elapsed at the bottom right.",
            "Puts Time Elapsed back on the scoreboard and the results window, counted from the gates opening." },
    } },
    { name = "General", icon = "INV_Misc_Gear_01", extra = "general", items = {
        { "minimapButton", "Minimap button", "Opens this window.",
            "The minimap button that opens this window. /fc minimap brings it back." },
        { "history", "Record match history", "Every battleground you finish.",
            "Keeps the result, score and your scoreboard line for every battleground you finish, separately for each character. /fc history shows them." },
        --@debug@
        { "combatLog", "Save combat log", "Writes each battleground to a log file.",
            "Turns on the game's combat log when you enter a battleground and off when you leave. The files are in the game's Logs folder." },
        --@end-debug@
    } },
}

local window, minimap
local pages = {} -- every copy of the page: the window's and the game options'
Options.pages = pages

-- The page ---------------------------------------------------------------------

local function Tooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

-- One setting: its name and a line about it, with a switch at the right.
local function MakeSwitch(page, parent, item, x, y)
    local key, name, desc, full, partOf = unpack(item)
    local indent = partOf and 18 or 0
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(COL_W, ROW_H - 4)
    b:SetPoint("TOPLEFT", x, y)
    b.key = key
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.05)
    if partOf then
        local rail = b:CreateTexture(nil, "ARTWORK")
        rail:SetColorTexture(1, 0.82, 0, 0.35)
        rail:SetSize(2, ROW_H - 16)
        rail:SetPoint("LEFT", 12, 0)
    end
    local title = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 8 + indent, -7)
    title:SetText(name)
    local sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetWidth(COL_W - indent - 70)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    sub:SetText(desc)

    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetSize(38, 18)
    edge:SetPoint("RIGHT", -8, 0)
    edge:SetColorTexture(0.26, 0.26, 0.29, 1)
    local track = b:CreateTexture(nil, "BORDER")
    track:SetPoint("TOPLEFT", edge, 1, -1)
    track:SetPoint("BOTTOMRIGHT", edge, -1, 1)
    track:SetColorTexture(0.04, 0.04, 0.05, 1)
    local knob = b:CreateTexture(nil, "ARTWORK")
    knob:SetSize(14, 12)
    function b:Sync()
        local on = GK.db[key] and true or false
        self.on = on
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", edge, on and -3 or 3, 0)
        if on then knob:SetColorTexture(0.78, 0.12, 0.1, 1) else knob:SetColorTexture(0.32, 0.32, 0.36, 1) end
        self:SetAlpha((not partOf or GK.db[partOf]) and 1 or 0.4)
    end
    b:SetScript("OnClick", function()
        GK.db[key] = not GK.db[key]
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        GK.Refresh()
        Options:Sync()
    end)
    Tooltip(b, name, full)
    page.checks[#page.checks + 1] = b
end

-- A dropdown: a box showing the current choice, and a list that opens under
-- it. items() returns { { value, label }, ... }; long lists scroll.
local function MakeDropdown(parent, width, items, current, pick)
    local VISIBLE, H = 12, 20
    local d = CreateFrame("Button", nil, parent, "BackdropTemplate")
    d:SetSize(width, 24)
    d:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    d:SetBackdropColor(0.04, 0.04, 0.05, 1)
    d:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
    d.text = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    d.text:SetPoint("LEFT", 8, 0)
    d.text:SetPoint("RIGHT", -22, 0)
    d.text:SetJustifyH("LEFT")
    d.text:SetWordWrap(false)
    local arrow = d:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    arrow:SetSize(14, 14)
    arrow:SetPoint("RIGHT", -5, -3)
    local hover = d:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.06)

    -- A screen-sized catcher behind the list: a click anywhere else closes it.
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:Hide()
    local list = CreateFrame("Frame", nil, catcher, "BackdropTemplate")
    list:SetFrameLevel(catcher:GetFrameLevel() + 5)
    list:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -2)
    list:SetWidth(width)
    list:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    list:SetBackdropColor(0.07, 0.07, 0.08, 1)
    list:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
    list:EnableMouse(true)
    list.more = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    list.more:SetPoint("BOTTOM", 0, 4)
    list.more:SetText("Scroll for more")
    list.rows = {}
    local offset = 0

    local function Fill()
        local all = items()
        local shown = math.min(VISIBLE, #all)
        local scrolls = #all > VISIBLE
        offset = math.max(0, math.min(#all - shown, offset))
        list:SetHeight(shown * H + 2 + (scrolls and 16 or 0))
        list.more:SetShown(scrolls)
        local now = current()
        for i, row in ipairs(list.rows) do
            local item = all[offset + i]
            if item then
                row.value = item[1]
                row.text:SetText(item[2])
                if item[1] == now then row.text:SetTextColor(1, 0.82, 0) else row.text:SetTextColor(1, 1, 1) end
            end
            row:SetShown(item ~= nil)
        end
    end

    function d:Pick(value)
        catcher:Hide()
        pick(value)
        Options:Sync()
    end
    for i = 1, VISIBLE do
        local row = CreateFrame("Button", nil, list) --[[@as WSGForever.PickLine]]
        row:SetSize(width - 2, H)
        row:SetPoint("TOPLEFT", 1, -1 - (i - 1) * H)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", -8, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        local hot = row:CreateTexture(nil, "HIGHLIGHT")
        hot:SetAllPoints()
        hot:SetColorTexture(1, 0.82, 0, 0.15)
        row:SetScript("OnClick", function(self) d:Pick(self.value) end)
        list.rows[i] = row
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * 3
        Fill()
    end)

    function d:Open()
        if not self:IsVisible() then return end
        -- Start with the current choice in view.
        local now = current()
        offset = 0
        for i, item in ipairs(items()) do
            if item[1] == now then offset = i - 1 - math.floor(VISIBLE / 2) end
        end
        catcher:Show()
        Fill()
    end
    function d:Sync()
        local now, label = current(), nil
        for _, item in ipairs(items()) do
            if item[1] == now then label = item[2] end
        end
        -- A texture from an addon that is no longer installed keeps its name.
        self.text:SetText(label or (tostring(now) .. " (missing)"))
    end
    catcher:SetScript("OnClick", function() catcher:Hide() end)
    d:SetScript("OnClick", function() if catcher:IsShown() then catcher:Hide() else d:Open() end end)
    d:HookScript("OnHide", function() catcher:Hide() end)
    return d
end

local function MakeHeader(parent, text, x, y, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, y - 17)
    line:SetWidth(width)
end

local function MakeButton(parent, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetScript("OnClick", function()
        onClick()
        Options:Sync()
    end)
    return b
end

-- A named dropdown on a line of its own.
local function MakeChoice(parent, label, y, items, current, pick)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", COL_X + 8, y - 6)
    fs:SetText(label)
    local d = MakeDropdown(parent, 240, items, current, pick)
    d:SetPoint("TOPLEFT", COL_X + COL_W - 248, y)
    return d
end

local EXTRAS = {}

function EXTRAS.look(page, parent, y)
    MakeHeader(parent, "Look", COL_X, y - 8, COL_W)
    y = y - 36
    page.styleDrop = MakeChoice(parent, "Style", y, function() return GK.enemyStyles end,
        function() return GK.db.enemyStyle end, GK.SetEnemyStyle)
    page.textureDrop = MakeChoice(parent, "Bar texture", y - 32, GK.EnemyTextures,
        function() return GK.db.enemyTexture or "" end,
        function(name) GK.SetEnemyTexture(name ~= "" and name or nil) end)
    page.fontDrop = MakeChoice(parent, "Font", y - 64, GK.EnemyFonts,
        function() return GK.db.enemyFont or "" end,
        function(name) GK.SetEnemyFont(name ~= "" and name or nil) end)
    Tooltip(page.textureDrop, "Bar texture", "Textures from your other addons (ElvUI and similar) are listed too.")
    Tooltip(page.fontDrop, "Font", "Fonts from your other addons (ElvUI and similar) are listed too.")
    return y - 96
end

function EXTRAS.general(page, parent, y)
    MakeHeader(parent, "Text", COL_X, y - 8, COL_W)
    y = y - 36
    page.textFontDrop = MakeChoice(parent, "Font", y, function() return GK.FontList("Game default") end,
        function() return GK.db.font or "" end,
        function(name) GK.SetTextFont(name ~= "" and name or nil) end)
    Tooltip(page.textFontDrop, "Font", "For all of the addon's text. The enemy frames can have a font of their own.")
    return y - 32
end

local function MakeNavButton(page, holder, i, section)
    local b = CreateFrame("Button", nil, holder)
    b:SetSize(NAV_W, NAV_H)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * (NAV_H + 2))
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(1, 0.82, 0, 0.1)
    b.edge = b:CreateTexture(nil, "ARTWORK")
    b.edge:SetColorTexture(1, 0.82, 0, 1)
    b.edge:SetSize(2, NAV_H)
    b.edge:SetPoint("LEFT")
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.05)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 10, 0)
    b.icon:SetTexture("Interface\\Icons\\" .. section.icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    b.text:SetText(section.name)
    b:SetScript("OnClick", function() page:Select(i) end)
    return b
end

-- Builds the page inside parent, its top left at (x, y) and its row of
-- buttons `foot` above parent's bottom edge. Returns the height it needs.
local function BuildPage(parent, x, y, foot)
    local page = { checks = {}, nav = {}, bodies = {} }
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", x, y)
    holder:SetPoint("BOTTOMLEFT", x, foot)
    holder:SetWidth(WIDTH)
    local divide = holder:CreateTexture(nil, "ARTWORK")
    divide:SetColorTexture(1, 1, 1, 0.08)
    divide:SetWidth(1)
    divide:SetPoint("TOPLEFT", NAV_W + 10, 0)
    divide:SetPoint("BOTTOMLEFT", NAV_W + 10, FOOT_H + 6)

    local lowest = 0
    for i, section in ipairs(SECTIONS) do
        page.nav[i] = MakeNavButton(page, holder, i, section)
        local body = CreateFrame("Frame", nil, holder)
        body:SetAllPoints()
        page.bodies[i] = body
        local cy = 0
        for _, item in ipairs(section.items) do
            if type(item) == "string" then
                MakeHeader(body, item, COL_X, cy - 8, COL_W)
                cy = cy - 32
            else
                MakeSwitch(page, body, item, COL_X, cy)
                cy = cy - ROW_H
            end
        end
        if section.extra then cy = EXTRAS[section.extra](page, body, cy) end
        lowest = math.min(lowest, cy)
    end

    -- The buttons for the frames on screen, under every section.
    local line = holder:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.08)
    line:SetSize(WIDTH, 1)
    line:SetPoint("BOTTOMLEFT", 0, FOOT_H)
    local third = (WIDTH - 16) / 3
    page.move = MakeButton(holder, third, function() GK.SetLocked(not GK.db.locked) end)
    page.move:SetPoint("BOTTOMLEFT")
    Tooltip(page.move, "Move and resize", "Drag the blue boxes to move them. Scroll on one to resize it.")
    page.test = MakeButton(holder, third, function() GK.SetTestMode(not GK.testMode) end)
    page.test:SetPoint("LEFT", page.move, "RIGHT", 8, 0)
    Tooltip(page.test, "Preview", "Shows everything outside a battleground.")
    local reset = MakeButton(holder, third, GK.ResetLayout)
    reset:SetText("Reset positions and sizes")
    reset:SetPoint("LEFT", page.test, "RIGHT", 8, 0)

    function page:Select(which)
        self.section = which
        for i, body in ipairs(self.bodies) do
            local on, nav = i == which, self.nav[i]
            body:SetShown(on)
            nav.back:SetShown(on)
            nav.edge:SetShown(on)
            nav.icon:SetAlpha(on and 1 or 0.6)
            if on then nav.text:SetTextColor(1, 1, 1) else nav.text:SetTextColor(0.6, 0.6, 0.65) end
        end
    end
    page:Select(1)
    pages[#pages + 1] = page
    return -lowest + 12 + FOOT_H
end

function Options:Sync()
    if minimap then minimap:SetShown(GK.db.minimapButton) end
    for _, page in ipairs(pages) do
        for _, c in ipairs(page.checks) do c:Sync() end
        page.styleDrop:Sync()
        page.textureDrop:Sync()
        page.fontDrop:Sync()
        page.textFontDrop:Sync()
        page.move:SetText(GK.db.locked and "Move and resize frames" or "Lock frames")
        page.test:SetText(GK.testMode and "End preview" or "Preview")
    end
end

-- Its own window -----------------------------------------------------------

local function BuildWindow()
    local f = CreateFrame("Frame", "WSGForeverOptions", UIParent, "BackdropTemplate")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true) -- comes to the front when clicked
    f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.06, 0.07, 0.96)
    f:SetBackdropBorderColor(0, 0, 0, 1)
    f:SetPoint("CENTER", 0, 40)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "WSGForeverOptions") -- Escape closes it

    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(1, 1, 1, 0.05)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(34)
    local icon = f:CreateTexture(nil, "OVERLAY")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", PAD, -8)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText("WSGForever")

    -- A plain close button: the game's template one misbehaved here.
    local close = CreateFrame("Button", nil, f)
    close:SetSize(34, 34)
    close:SetPoint("TOPRIGHT", -1, -1)
    local x = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    x:SetPoint("CENTER", 0, 1)
    x:SetText("x")
    local hot = close:CreateTexture(nil, "HIGHLIGHT")
    hot:SetAllPoints()
    hot:SetColorTexture(0.8, 0.15, 0.1, 0.6)
    close:SetScript("OnClick", function() f:Hide() end)

    local version = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("RIGHT", close, "LEFT", -6, 0)
    version:SetText(GK.Version() == "dev" and "development copy" or ("version " .. GK.Version()))

    -- Three tabs, each with its own body below the title bar.
    local body = { settings = CreateFrame("Frame", nil, f), callouts = CreateFrame("Frame", nil, f),
        history = CreateFrame("Frame", nil, f) }
    for _, b in pairs(body) do
        b:SetPoint("TOPLEFT", 0, -35)
        b:SetPoint("BOTTOMRIGHT")
    end
    local settingsHeight = 16 + BuildPage(body.settings, PAD, -16, 34) + 34
    -- A line for the guild, at the foot of the settings tab.
    local credit = body.settings:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    credit:SetPoint("BOTTOM", 0, 10)
    credit:SetText("made with love, by |cff40ff40<bad girls club>|r")
    local historyHeight = GK.modules.History:BuildView(body.history, PAD, -16) + 16
    local calloutsHeight = GK.CalloutEditor:Build(body.callouts, PAD, -16, WIDTH) + 16
    f:SetSize(PAGE_W, 35 + math.max(settingsHeight, calloutsHeight, historyHeight) + 8)

    local tabs = {}
    local function MakeTab(name, label, after)
        local t = CreateFrame("Button", nil, f)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t.text:SetPoint("CENTER")
        t.text:SetText(label)
        t:SetSize(t.text:GetStringWidth() + 24, 34)
        t:SetPoint("LEFT", after, "RIGHT", after == title and 28 or 0, 0)
        t.line = t:CreateTexture(nil, "OVERLAY")
        t.line:SetColorTexture(1, 0.82, 0, 1)
        t.line:SetHeight(2)
        t.line:SetPoint("BOTTOMLEFT", 8, 4)
        t.line:SetPoint("BOTTOMRIGHT", -8, 4)
        t:SetScript("OnClick", function() f.Select(name) end)
        tabs[name] = t
        return t
    end
    MakeTab("history", "Match history", MakeTab("callouts", "Callouts", MakeTab("settings", "Settings", title)))

    function f.Select(name)
        f.tab = name
        for n, b in pairs(body) do b:SetShown(n == name) end
        GK.CalloutEditor:ClosePicker()
        for n, t in pairs(tabs) do
            t.line:SetShown(n == name)
            if n == name then t.text:SetTextColor(1, 1, 1) else t.text:SetTextColor(0.6, 0.6, 0.65) end
        end
        Options:Sync()
        if name == "history" then GK.modules.History:Update() end
        if name == "callouts" then GK.CalloutEditor:Sync() end
    end
    f.Select("settings")
    return f
end

-- Under Options > AddOns ---------------------------------------------------

local category
local function RegisterWithGame()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    panel:Hide()
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -16)
    title:SetText("WSGForever")
    local version = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 2)
    version:SetText(GK.Version() == "dev" and "development copy" or ("version " .. GK.Version()))
    local open = MakeButton(panel, 220, function() Options:Open("callouts") end)
    open:SetPoint("TOPRIGHT", panel, "TOPLEFT", PAD + WIDTH, -14)
    open:SetText("Callouts and match history")
    BuildPage(panel, PAD, -52, 10)
    panel:SetScript("OnShow", function() Options:Sync() end)
    category = Settings.RegisterCanvasLayoutCategory(panel, "WSGForever")
    Settings.RegisterAddOnCategory(category)
end

-- Shows the window on a tab ("settings", "callouts" or "history").
function Options:Open(tab)
    if not window then window = BuildWindow() end
    window:Show()
    window:Raise() -- over the queue countdown, which is on the same layer
    window.Select(tab or "settings")
end

-- Opens on that tab, or closes the window if it is already showing it.
function Options:Toggle(tab)
    tab = tab or "settings"
    if window and window:IsShown() and window.tab == tab then
        window:Hide()
    else
        self:Open(tab)
    end
end

-- Minimap button ------------------------------------------------------------

local function PlaceOnMinimap()
    local angle = math.rad(GK.db.minimapAngle or 205)
    local radius = Minimap:GetWidth() / 2 + 6
    minimap:ClearAllPoints()
    minimap:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    GK.db.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    PlaceOnMinimap()
end

local function BuildMinimapButton()
    local b = CreateFrame("Button", "WSGForeverMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            GK.SetLocked(not GK.db.locked)
            Options:Sync()
        else
            Options:Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("WSGForever")
        GameTooltip:AddLine("Left click: settings", 1, 1, 1)
        GameTooltip:AddLine("Right click: move or lock frames", 1, 1, 1)
        GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

BINDING_NAME_WSGFOREVER_SETTINGS = "Open settings"
BINDING_NAME_WSGFOREVER_HISTORY = "Open match history"

-- A launcher for info bars and minimap-button collectors, when one is installed.
local function RegisterLauncher()
    local stub = _G.LibStub
    local ldb = stub and stub("LibDataBroker-1.1", true)
    if not ldb then return end
    ldb:NewDataObject("WSGForever", {
        type = "launcher", icon = ICON, text = "WSGForever",
        OnClick = function(_, button)
            if button == "RightButton" then Options:Toggle("history") else Options:Toggle("settings") end
        end,
        OnTooltipShow = function(tip)
            tip:AddLine("WSGForever")
            tip:AddLine("Left click: settings", 1, 1, 1)
            tip:AddLine("Right click: match history", 1, 1, 1)
        end,
    })
end

function Options:Init()
    minimap = BuildMinimapButton()
    PlaceOnMinimap()
    pcall(RegisterLauncher)
    local ok, err = pcall(RegisterWithGame)
    if not ok then GK.Print("|cffff4f4fCouldn't add settings to the game options:|r " .. tostring(err)) end
end

function Options:Refresh()
    self:Sync()
    if window and window.tab == "callouts" then GK.CalloutEditor:Sync() end
end
