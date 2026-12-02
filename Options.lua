local _, GK = ...

-- A minimap button and the addon's window, which has three tabs: settings,
-- callouts (CalloutEditor.lua) and match history. The settings page also
-- shows under Options > AddOns.
-- Everything on it is also a /fc command; both change the same saved settings.

local Options = {}
GK.RegisterModule("Options", Options)

local ICON = "Interface\\Icons\\INV_Misc_Rune_07"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local COL_W, ROW_H, PAD = 296, 38, 18
local PAGE_W = PAD + COL_W + 20 + COL_W + PAD

-- Settings in the order shown: { setting, name, one line, tooltip }.
local SECTIONS = {
    { "Flag carriers", {
        { "carriers", "Carrier health and drop timer", "Health and a drop countdown by the names.",
            "Health next to the carrier names, and a countdown when a flag is dropped." },
        { "moveBlizzCarriers", "Carrier frames beside the flags", "The game's carrier frames, by the score.",
            "Moves the game's carrier frames up next to the score. Reload to undo." },
        { "hideBlizzCarriers", "Hide the game's carrier frames", "Takes the game's carrier frames off the screen.",
            "Hides the game's own carrier frames. Carrier health then shows by the flags, and the key bindings still target and ping the carriers. Changes when you are out of combat. Reload to bring them back." },
        { "fcNames", "Clickable carrier names", "Our own carrier names. Click to target.",
            "WSGForever's own carrier names. Click one to target the carrier." },
        { "efcLowAlert", "Enemy carrier low warning", "A red banner under 50% health.",
            "A red banner when the enemy flag carrier is under 50% health." },
        { "raidFlag", "Flag icon on raid frames", "Marks your carrier in the raid frames.",
            "Marks your team's carrier in the raid frames." },
    } },
    { "Battleground", {
        { "callouts", "Callout bar", "One-click callouts to battleground chat.",
            "One-click location callouts to battleground chat. The Callouts tab chooses which are on the bar and adds your own." },
        { "enemies", "Enemy frames", "Enemy team with class, health and range.",
            "The enemy team with class, health and range. Left click targets, right click focuses, middle click pings. Not shown in Alterac Valley, where the teams are too big for a list." },
        { "enemyNames", "Enemy names", "Names on the enemy frames.",
            "Shows each enemy's name on their row. Turn it off for bars and class icons only." },
        { "matchTimer", "Scoreboard time", "Time Elapsed on the scoreboard.",
            "Puts Time Elapsed back on the game's scoreboard and on the results window, counted from the gates opening. Works in every battleground." },
        { "queueAlert", "Queue pop countdown", "How long is left to enter when it pops.",
            "When a battleground queue pops, a countdown of how long is left to enter, red for the last five seconds. Nothing shows while you are only queued." },
        { "queueSound", "Queue pop sound", "A ding when it pops, even with sound muted.",
            "A ding when a battleground queue pops and again with five seconds left. Played on the master channel, so it is heard with sound effects muted (not with all sound off)." },
        { "rezTimer", "Resurrection timer", "Countdown to the next graveyard wave.",
            "Countdown to the next graveyard wave, in every battleground." },
        { "autoAssist", "Auto assist", "Raid assist for everyone when you lead.",
            "Gives everyone raid assist when you lead a battleground." },
        { "battleMap", "Battlefield map dots", "Teammates as bigger class-coloured dots.",
            "Shows teammates on the battlefield map as bigger dots in their class colours. /fc scale map and /fc scale mapdots change the sizes." },
        { "history", "Record match history", "Keeps a record of every finished battleground.",
            "Keeps the result, score and your scoreboard line for every battleground you finish. /fc history shows them." },
        { "minimapButton", "Minimap button", "The button that opens this page.",
            "The minimap button that opens this page. /fc minimap brings it back." },
    } },
}

local window, minimap
local pages = {} -- every copy of the page: the window's and the game options'
Options.pages = pages

-- The page ---------------------------------------------------------------------

local function MakeCheck(page, parent, key, name, desc, full)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(COL_W, ROW_H - 4)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetSize(18, 18)
    edge:SetPoint("TOPLEFT", 0, -2)
    edge:SetColorTexture(0.42, 0.42, 0.46, 1)
    local box = b:CreateTexture(nil, "BORDER")
    box:SetPoint("TOPLEFT", edge, 1, -1)
    box:SetPoint("BOTTOMRIGHT", edge, -1, 1)
    box:SetColorTexture(0.04, 0.04, 0.05, 1)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.mark:SetSize(24, 24)
    b.mark:SetPoint("CENTER", edge)
    local title = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", edge, "TOPRIGHT", 9, -1)
    title:SetText(name)
    local sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetWidth(COL_W - 28)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    sub:SetText(desc)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", -4, 2)
    hover:SetPoint("BOTTOMRIGHT", 0, -2)
    hover:SetColorTexture(1, 1, 1, 0.05)
    b:SetScript("OnClick", function()
        GK.db[key] = not GK.db[key]
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        GK.Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(name)
        GameTooltip:AddLine(full or desc, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b.key = key
    page.checks[#page.checks + 1] = b
    return b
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
        local row = CreateFrame("Button", nil, list)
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

-- Builds the page inside parent, starting at (x, y). Returns its height.
local function BuildPage(parent, x, y)
    local page = { checks = {} }
    local top, lowest = y, y
    for col, section in ipairs(SECTIONS) do
        local cx, cy = x + (col - 1) * (COL_W + 20), top
        MakeHeader(parent, section[1], cx, cy, COL_W)
        cy = cy - 28
        for _, item in ipairs(section[2]) do
            MakeCheck(page, parent, item[1], item[2], item[3], item[4]):SetPoint("TOPLEFT", cx, cy)
            cy = cy - ROW_H
        end
        lowest = math.min(lowest, cy)
    end

    y = lowest - 10
    local width = COL_W * 2 + 20
    MakeHeader(parent, "Enemy frames look", x, y, width)
    y = y - 28
    local function Label(text, cx)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", cx, y - 6)
        fs:SetText(text)
    end
    Label("Style", x)
    page.styleDrop = MakeDropdown(parent, COL_W - 84, function() return GK.enemyStyles end,
        function() return GK.db.enemyStyle end, GK.SetEnemyStyle)
    page.styleDrop:SetPoint("TOPLEFT", x + 84, y)
    Label("Bar texture", x + COL_W + 20)
    page.textureDrop = MakeDropdown(parent, COL_W - 84, GK.EnemyTextures,
        function() return GK.db.enemyTexture or "" end,
        function(name) GK.SetEnemyTexture(name ~= "" and name or nil) end)
    page.textureDrop:SetPoint("TOPLEFT", x + COL_W + 20 + 84, y)
    y = y - 32
    Label("Font", x)
    page.fontDrop = MakeDropdown(parent, COL_W - 84, GK.EnemyFonts,
        function() return GK.db.enemyFont or "" end,
        function(name) GK.SetEnemyFont(name ~= "" and name or nil) end)
    page.fontDrop:SetPoint("TOPLEFT", x + 84, y)
    local note = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", x + COL_W + 20, y - 1)
    note:SetWidth(COL_W)
    note:SetJustifyH("LEFT")
    note:SetText("Textures and fonts from your other addons (ElvUI and similar) are listed here.")
    y = y - 42
    MakeHeader(parent, "Layout", x, y, width)
    y = y - 30
    local third = (width - 16) / 3
    page.move = MakeButton(parent, third, function() GK.SetLocked(not GK.db.locked) end)
    page.move:SetPoint("TOPLEFT", x, y)
    page.test = MakeButton(parent, third, function() GK.SetTestMode(not GK.testMode) end)
    page.test:SetPoint("LEFT", page.move, "RIGHT", 8, 0)
    local reset = MakeButton(parent, third, GK.ResetLayout)
    reset:SetText("Reset positions and sizes")
    reset:SetPoint("LEFT", page.test, "RIGHT", 8, 0)
    y = y - 30
    local history = MakeButton(parent, third, function() Options:Open("history") end)
    history:SetText("Match history")
    history:SetPoint("TOPLEFT", x, y)
    local report = MakeButton(parent, third, function() Options:ShowReport() end)
    report:SetText("Report a problem")
    report:SetPoint("LEFT", history, "RIGHT", 8, 0)
    y = y - 32
    local hint = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", x, y)
    hint:SetWidth(width)
    hint:SetJustifyH("LEFT")
    hint:SetText("While moving, drag the blue boxes and scroll on one to resize it. Preview shows everything outside a battleground. Type /fc help for the chat commands.")
    y = y - 30

    pages[#pages + 1] = page
    return top - y
end

function Options:Sync()
    if minimap then minimap:SetShown(GK.db.minimapButton) end
    for _, page in ipairs(pages) do
        for _, c in ipairs(page.checks) do c.mark:SetShown(GK.db[c.key] and true or false) end
        page.styleDrop:Sync()
        page.textureDrop:Sync()
        page.fontDrop:Sync()
        page.move:SetText(GK.db.locked and "Move and resize frames" or "Lock frames")
        page.test:SetText(GK.testMode and "End preview" or "Preview")
    end
end

-- Report a problem -------------------------------------------------------

-- The game gives addons no clipboard and opens no web pages, so the report
-- and the page to post it on each sit in a box to copy from: click the box,
-- Ctrl+C. The boxes can't be edited; typing in one puts its text back.
local ISSUES_URL = "https://github.com/lichuu/WSGForever/issues/new"
local REPORT_W, REPORT_LINES_H = 460, 190
local reportWindow

local function MakeCopyBox(parent, kind)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetAutoFocus(false)
    e:SetFontObject(ChatFontNormal)
    e.fixed = ""
    function e:SetFixed(text)
        self.fixed = text
        self:SetText(text)
        self:SetCursorPosition(0)
    end
    e:SetScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            self:SetText(self.fixed)
            self:HighlightText()
        end
    end)
    e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if kind == "lines" then e:SetMultiLine(true) end
    return e
end

local function MakeWell(parent, width, height)
    local well = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    well:SetSize(width, height)
    well:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    well:SetBackdropColor(0.04, 0.04, 0.05, 1)
    well:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
    return well
end

local function BuildReportWindow()
    local f = CreateFrame("Frame", "WSGForeverReport", UIParent, "BackdropTemplate")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.06, 0.07, 0.98)
    f:SetBackdropBorderColor(0, 0, 0, 1)
    f:SetPoint("CENTER", 0, 40)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "WSGForeverReport") -- Escape closes it

    local inner = REPORT_W - PAD * 2
    local y = -PAD
    local function Line(font, text)
        local fs = f:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("TOPLEFT", PAD, y)
        fs:SetWidth(inner)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end
    Line("GameFontNormalLarge", "Report a problem")
    y = y - 30
    Line("GameFontHighlightSmall", "1. Click in this box and press Ctrl+C to copy your report.")
    y = y - 18

    local well = MakeWell(f, inner, REPORT_LINES_H)
    well:SetPoint("TOPLEFT", PAD, y)
    local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    f.report = MakeCopyBox(scroll, "lines")
    f.report:SetWidth(inner - 36)
    scroll:SetScrollChild(f.report)
    well:EnableMouse(true)
    well:SetScript("OnMouseUp", function() f.report:SetFocus() end)
    y = y - REPORT_LINES_H - 12

    Line("GameFontHighlightSmall",
        "2. Open this page in your web browser, paste the report there and say what went wrong.")
    y = y - 30
    local linkWell = MakeWell(f, inner, 26)
    linkWell:SetPoint("TOPLEFT", PAD, y)
    f.link = MakeCopyBox(linkWell, "line")
    f.link:SetPoint("TOPLEFT", 8, 0)
    f.link:SetPoint("BOTTOMRIGHT", -8, 0)
    y = y - 26 - 12

    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("TOPRIGHT", -PAD, y)
    close:SetText("Close")
    close:SetScript("OnClick", function() f:Hide() end)
    y = y - 24

    f:SetSize(REPORT_W, -y + PAD)
    return f
end

-- Opens the report window with a report taken now.
function Options:ShowReport()
    reportWindow = reportWindow or BuildReportWindow()
    reportWindow.report:SetFixed(GK.ReportText())
    reportWindow.link:SetFixed(ISSUES_URL)
    reportWindow:Show()
    reportWindow:Raise()
end

-- Its own window -----------------------------------------------------------

local function BuildWindow()
    local f = CreateFrame("Frame", "WSGForeverOptions", UIParent, "BackdropTemplate")
    f:SetFrameStrata("DIALOG")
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
    local settingsHeight = BuildPage(body.settings, PAD, -16) + 16 + 10
    -- A line for the guild, at the foot of the settings tab.
    local credit = body.settings:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    credit:SetPoint("BOTTOM", 0, 10)
    credit:SetText("made with love, by |cff40ff40<bad girls club>|r")
    local historyHeight = GK.modules.History:BuildView(body.history, PAD, -16) + 16
    local calloutsHeight = GK.CalloutEditor:Build(body.callouts, PAD, -16, COL_W * 2 + 20) + 16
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
    BuildPage(panel, PAD, -52)
    panel:SetScript("OnShow", function() Options:Sync() end)
    category = Settings.RegisterCanvasLayoutCategory(panel, "WSGForever")
    Settings.RegisterAddOnCategory(category)
end

-- Shows the window on a tab ("settings", "callouts" or "history").
function Options:Open(tab)
    if not window then window = BuildWindow() end
    window:Show()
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
