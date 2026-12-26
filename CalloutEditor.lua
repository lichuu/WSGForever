---@type string, WSGForever
local _, GK = ...

-- The Callouts tab of the settings window: choose which callouts are on each
-- bar and where, and write your own. It only edits saved settings through
-- the calls in Callouts.lua; the bars themselves are built and laid out there.

local FLAT = "Interface\\Buttons\\WHITE8X8"
local SIZE, GAP = 34, 2
local BARS = { { "wsg", "Warsong Gulch" }, { "ab", "Arathi Basin" }, { "ds", "Darkspear Islands" } }

local editor = { bar = "wsg" }
GK.CalloutEditor = editor

local function Text(parent, font, text, x, y, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    fs:SetText(text)
    return fs
end

local function Header(parent, text, x, y, width)
    Text(parent, "GameFontNormal", text, x, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, y - 17)
    line:SetWidth(width)
end

-- The board for one bar: a square for every place a callout can go, and to
-- its right a tray for what is off the bar: built-in callouts taken off it,
-- and the ad button until it is put on. It is
-- drawn a little smaller than the bar itself so the tab stays a sane height.
local ROWS, COLS, TRAY_COLS = GK.CALLOUT_GRID_ROWS, GK.CALLOUT_GRID_COLS, 8
local STEP, BOARD_SCALE = SIZE + GAP, 0.8
local TRAY_X, TRAY_Y = COLS * STEP + 24, 20

-- Where the mouse is on a board: the square (which may be off the grid) and
-- the distance from the board's top left corner.
local function UnderCursor(board)
    local x, y = GetCursorPosition()
    local scale = board:GetEffectiveScale()
    x, y = x / scale - board:GetLeft(), board:GetTop() - y / scale
    return math.floor(y / STEP) + 1, math.floor(x / STEP) + 1, x, y
end

local function OnGrid(row, col) return row >= 1 and row <= ROWS and col >= 1 and col <= COLS end

-- A copy of one bar button. Drag it to another square to move the callout
-- there; click a built-in one, or the ad, to take it off the bar or put it
-- back. Your own leave the bar by being deleted.
local function MakeTile(board, real)
    local t = CreateFrame("Button", nil, board)
    t:SetSize(SIZE, SIZE)
    t.real, t.name = real, real:GetName()
    t.builtIn = not real.custom and real ~= board.bar.ad
    t.canLeave = not real.custom
    t.icon = t:CreateTexture(nil, "BACKGROUND")
    t.icon:SetAllPoints()
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.text = t:CreateFontString(nil, "OVERLAY")
    GK.SetFont(t.text, 10, "THICKOUTLINE")
    t.text:SetPoint("CENTER", 2, -0.5)
    t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    t:RegisterForDrag("LeftButton")
    t:SetScript("OnDragStart", function(self) board:Pick(self) end)
    t:SetScript("OnDragStop", function() board:Drop() end)
    t:SetScript("OnClick", function(self)
        if not self.canLeave then return end
        GK.SetCalloutOff(self.name, not GK.CalloutIsOff(self.name))
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        editor:SyncBoard()
    end)
    t:SetScript("OnEnter", function(self)
        if board.held then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.real.msg or "", 1, 1, 1, 1, true)
        GameTooltip:AddLine(not self.canLeave and "Drag to move."
            or not GK.CalloutIsOff(self.name) and "Drag to move. Click to take it off."
            or self.builtIn and "Off the bar. Click to put it back."
            or "Off the bar. Click to put it on.", 0.6, 0.6, 0.65)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", GameTooltip_Hide)
    -- cell: its square on the board; tray: its place among those off the bar.
    function t:Sync(cell, tray)
        self.icon:SetTexture(self.real.icon:GetTexture())
        self.text:SetText(self.real.text:GetText())
        self.icon:SetDesaturated(not cell)
        self.icon:SetAlpha(cell and 0.85 or 0.45)
        local grey = cell and 0.6 or 0.5
        self.icon:SetVertexColor(grey, grey, grey)
        self.text:SetAlpha(cell and 1 or 0.6)
        self:ClearAllPoints()
        if cell then
            self:SetPoint("TOPLEFT", (cell[2] - 1) * STEP, -(cell[1] - 1) * STEP)
        elseif tray then
            self:SetPoint("TOPLEFT", TRAY_X + ((tray - 1) % TRAY_COLS) * STEP, -TRAY_Y - math.floor((tray - 1) / TRAY_COLS) * STEP)
        end
        self:SetShown((cell or tray) and true or false)
    end
    return t
end

local function MakeBoard(parent, barKey, x, y, width)
    local board = CreateFrame("Frame", nil, parent)
    board.bar = GK.CalloutBar(barKey)
    board:SetScale(BOARD_SCALE)
    board:SetPoint("TOPLEFT", x / BOARD_SCALE, y / BOARD_SCALE)
    board:SetSize(width / BOARD_SCALE, ROWS * STEP - GAP)
    for row = 1, ROWS do
        for col = 1, COLS do
            local square = board:CreateTexture(nil, "BACKGROUND")
            square:SetSize(SIZE, SIZE)
            square:SetPoint("TOPLEFT", (col - 1) * STEP, -(row - 1) * STEP)
            square:SetColorTexture(1, 1, 1, 0.05)
        end
    end
    local label = board:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    label:SetPoint("TOPLEFT", TRAY_X, 0)
    label:SetText("Off the bar")
    board.tiles = {}
    for i, real in ipairs(board.bar.all) do board.tiles[i] = MakeTile(board, real) end

    -- What is being dragged follows the mouse, and the square it would land
    -- on lights up.
    board.target = board:CreateTexture(nil, "BORDER")
    board.target:SetSize(SIZE, SIZE)
    board.target:SetColorTexture(1, 0.82, 0, 0.35)
    board.target:Hide()
    board.ghost = CreateFrame("Frame", nil, board)
    board.ghost:SetSize(SIZE, SIZE)
    board.ghost:SetFrameStrata("TOOLTIP")
    board.ghost.icon = board.ghost:CreateTexture(nil, "BACKGROUND")
    board.ghost.icon:SetAllPoints()
    board.ghost.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    board.ghost.text = board.ghost:CreateFontString(nil, "OVERLAY")
    GK.SetFont(board.ghost.text, 10, "THICKOUTLINE")
    board.ghost.text:SetPoint("CENTER", 2, -0.5)
    board.ghost:Hide()

    local function Follow()
        local row, col, px, py = UnderCursor(board)
        board.ghost:ClearAllPoints()
        board.ghost:SetPoint("CENTER", board, "TOPLEFT", px, -py)
        board.target:SetShown(OnGrid(row, col))
        board.target:ClearAllPoints()
        board.target:SetPoint("TOPLEFT", (col - 1) * STEP, -(row - 1) * STEP)
    end
    function board:Pick(tile)
        self.held = tile
        GameTooltip_Hide()
        tile:SetAlpha(0.3)
        self.ghost.icon:SetTexture(tile.icon:GetTexture())
        self.ghost.text:SetText(tile.text:GetText())
        self.ghost:Show()
        self:SetScript("OnUpdate", Follow)
        Follow()
    end
    -- Let go over a square: the callout goes there. Over the tray: a
    -- built-in callout comes off the bar. Anywhere else, or if the tab is
    -- closed mid-drag (cancel): nothing changes.
    function board:Drop(cancel)
        local tile = self.held
        if not tile then return end
        self.held = nil
        self:SetScript("OnUpdate", nil)
        self.ghost:Hide()
        self.target:Hide()
        tile:SetAlpha(1)
        if cancel then return end
        local row, col, px = UnderCursor(self)
        if OnGrid(row, col) then
            GK.MoveCallout(barKey, tile.name, row, col)
        elseif tile.canLeave and row >= 1 and row <= ROWS and px >= TRAY_X - 12 and px <= self:GetWidth() then
            GK.SetCalloutOff(tile.name, true)
        end
        editor:SyncBoard()
    end
    board:SetScript("OnHide", function(self) self:Drop(true) end)

    -- Returns how many built-in callouts are off the bar.
    function board:Sync()
        local cells, tray, off = GK.CalloutCells(barKey), 0, 0
        for _, t in ipairs(self.tiles) do
            local waiting = not cells[t.name] and t.canLeave
            if waiting then tray = tray + 1 end
            if waiting and t.builtIn then off = off + 1 end
            t:Sync(cells[t.name], waiting and tray or nil)
        end
        return off
    end
    return board
end

local function MakeBox(parent, width, maxBytes)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(width, 22)
    e:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    e:SetBackdropColor(0.04, 0.04, 0.05, 1)
    e:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
    e:SetFontObject("GameFontHighlightSmall")
    e:SetTextInsets(6, 6, 0, 0)
    e:SetAutoFocus(false)
    e:SetMaxBytes(maxBytes + 1)
    e:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(1, 0.82, 0, 1) end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

-- Choosing an icon: the game's own picker, the one the macro window uses,
-- with its search box and its grid of every icon. Its name box holds the
-- callout's label. Built on first use; if this client does not have the
-- picker, the icon buttons say so and the stock icon stays.
local picker
local Picker = {}
function Picker:OnShow()
    IconSelectorPopupFrameTemplateMixin.OnShow(self)
    self.iconDataProvider = CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.None)
    self:SetIconFilter(IconSelectorPopupFrameIconFilterTypes.All)
    self.IconSelector:SetSelectedCallback(function(_, icon)
        self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(icon)
    end)
    self:Update()
end
function Picker:OnHide()
    IconSelectorPopupFrameTemplateMixin.OnHide(self)
    if self.iconDataProvider then self.iconDataProvider:Release() end
    self.iconDataProvider = nil
end
function Picker:Update()
    local label, _, icon = GK.CustomCallout(self.barKey, self.slot)
    local box = self.BorderBox.IconSelectorEditBox
    box:SetMaxLetters(GK.CALLOUT_LABEL_MAX)
    box:SetText(label ~= "" and label or tostring(self.slot))
    box:HighlightText()
    self.BorderBox.EditBoxHeaderText:SetText("Label (up to " .. GK.CALLOUT_LABEL_MAX .. " letters)")
    self.IconSelector:SetSelectedIndex(self:GetIndexOfIcon(icon))
    self.BorderBox.SelectedIconArea.SelectedIconButton:SetIconTexture(icon)
    self.IconSelector:SetSelectionsDataProvider(function(index) return self:GetIconByIndex(index) end,
        function() return self:GetNumIcons() end)
    self.IconSelector:ScrollToSelectedIndex()
    self:SetSelectedIconText()
end
function Picker:OkayButton_OnClick()
    local icon = self.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture()
    local label = self.BorderBox.IconSelectorEditBox:GetText()
    local barKey, slot = self.barKey, self.slot
    IconSelectorPopupFrameTemplateMixin.OkayButton_OnClick(self)
    local _, msg = GK.CustomCallout(barKey, slot)
    GK.SetCustomCallout(barKey, slot, label, msg)
    GK.SetCustomCalloutIcon(barKey, slot, icon)
    editor:Sync()
end

local function OpenPicker(barKey, slot)
    if not (IconSelectorPopupFrameTemplateMixin and IconDataProviderMixin and IconDataProviderExtraType
        and IconSelectorPopupFrameIconFilterTypes) then
        GK.Print("This game client has no icon picker to borrow, so callouts keep the stock icon.")
        return
    end
    if not picker then
        picker = CreateFrame("Frame", "WSGForeverIconPicker", UIParent, "IconSelectorPopupFrameTemplate")
        picker:Hide()
        for k, v in pairs(Picker) do picker[k] = v end
        -- The template took its show and hide handlers when the frame was
        -- made, before ours were on it.
        picker:SetScript("OnShow", picker.OnShow)
        picker:SetScript("OnHide", picker.OnHide)
        picker:SetFrameStrata("FULLSCREEN_DIALOG")
    end
    picker:Hide() -- so a second icon button reopens it on its own slot
    picker.barKey, picker.slot = barKey, slot
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", editor.parent, "TOPRIGHT", 6, 35)
    picker:Show()
end
function editor:ClosePicker()
    if picker then picker:Hide() end
end

-- One custom callout: its slot number, its icon, a short label, the line it
-- sends, and a button that deletes it. What is typed is saved when a box is
-- left.
local function MakeSlot(parent, i, x, y)
    local s = { i = i }
    local n = Text(parent, "GameFontDisableSmall", tostring(i), x - 6, y - 5)
    n:SetWidth(22)
    n:SetJustifyH("RIGHT")
    -- The icon, as it will look on the bar. Click it to choose another.
    s.icon = CreateFrame("Button", nil, parent, "BackdropTemplate")
    s.icon:SetSize(22, 22)
    s.icon:SetPoint("TOPLEFT", x + 20, y)
    s.icon:SetBackdrop({ edgeFile = FLAT, edgeSize = 1 })
    s.icon:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
    s.icon.tex = s.icon:CreateTexture(nil, "ARTWORK")
    s.icon.tex:SetPoint("TOPLEFT", 1, -1)
    s.icon.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    s.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    s.icon:SetScript("OnClick", function()
        s.label:ClearFocus()
        s.msg:ClearFocus()
        local ok, err = pcall(OpenPicker, editor.bar, s.i)
        if not ok then GK.Print("|cffff4f4fThe icon picker did not open:|r " .. tostring(err)) end
    end)
    s.icon:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Choose an icon")
        GameTooltip:Show()
    end)
    s.icon:SetScript("OnLeave", GameTooltip_Hide)
    s.label = MakeBox(parent, 46, GK.CALLOUT_LABEL_MAX)
    s.label:SetPoint("LEFT", s.icon, "RIGHT", 4, 0)
    s.msg = MakeBox(parent, 174, GK.CALLOUT_MSG_MAX)
    s.msg:SetPoint("LEFT", s.label, "RIGHT", 6, 0)
    -- Deletes this one callout: the game's red "pass" circle, shown only on
    -- a slot with something in it.
    s.clear = CreateFrame("Button", nil, parent)
    s.clear:SetSize(18, 18)
    s.clear:SetPoint("LEFT", s.msg, "RIGHT", 4, 0)
    s.clear:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    s.clear:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight", "ADD")
    s.clear:SetPushedTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Down")
    s.clear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Delete this callout")
        GameTooltip:Show()
    end)
    s.clear:SetScript("OnLeave", GameTooltip_Hide)

    function s:Sync()
        local label, msg, icon = GK.CustomCallout(editor.bar, self.i)
        if not self.label:HasFocus() then self.label:SetText(label) end
        if not self.msg:HasFocus() then self.msg:SetText(msg) end
        local used = GK.db.customCallouts[editor.bar][self.i] ~= nil
        self.icon.tex:SetTexture(icon)
        self.icon.tex:SetDesaturated(not used)
        self.icon.tex:SetAlpha(used and 1 or 0.35)
        self.clear:SetShown(used)
    end
    local function Save()
        GK.SetCustomCallout(editor.bar, s.i, s.label:GetText(), s.msg:GetText())
    end
    for _, box in ipairs({ s.label, s.msg }) do
        box:SetScript("OnEditFocusLost", function(self)
            self:SetBackdropBorderColor(0.42, 0.42, 0.46, 1)
            if self.dropped then self.dropped = nil else Save() end
            s:Sync()
            editor:SyncBoard()
        end)
        -- Escape puts back what was saved.
        box:SetScript("OnEscapePressed", function(self)
            self.dropped = true
            self:ClearFocus()
        end)
    end
    s.label:SetScript("OnTabPressed", function() s.msg:SetFocus() end)
    s.msg:SetScript("OnTabPressed", function()
        local nextSlot = editor.slots[s.i + 1] or editor.slots[1]
        nextSlot.label:SetFocus()
    end)
    s.clear:SetScript("OnClick", function()
        s.label:ClearFocus()
        s.msg:ClearFocus()
        editor:ClosePicker()
        GK.DeleteCustomCallout(editor.bar, s.i)
        s:Sync()
        editor:SyncBoard()
    end)
    return s
end

-- Builds the tab inside parent, starting at (x, y). Returns its height.
function editor:Build(parent, x, y, width)
    local top = y
    self.parent = parent

    -- Which bar is being edited.
    self.picks = {}
    local px = x
    for _, bar in ipairs(BARS) do
        local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
        b:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText(bar[2])
        b:SetSize(b.text:GetStringWidth() + 28, 24)
        b:SetPoint("TOPLEFT", px, y)
        px = px + b:GetWidth() + 6
        b:SetScript("OnClick", function()
            for _, s in ipairs(self.slots) do
                s.label:ClearFocus()
                s.msg:ClearFocus()
            end
            self:ClosePicker()
            self.bar = bar[1]
            self:Sync()
        end)
        self.picks[bar[1]] = b
    end
    -- A button at the right-hand end of a section's heading.
    local function HeaderButton(text, atY, onClick)
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetSize(150, 20)
        b:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, atY + 5)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        return b
    end
    y = y - 40

    Header(parent, "On the bar", x, y, width)
    -- Puts the built-in callouts back and lets the bar lay itself out
    -- again; your own are not touched.
    self.restore = HeaderButton("Reset this bar", y, function()
        GK.RestoreCallouts(self.bar)
        self:Sync()
    end)
    y = y - 26
    local how = Text(parent, "GameFontDisableSmall", "Drag a callout to move it. Click one to take it off the bar or put it back; off the bar it still works from its key binding.", x, y, width)
    y = y - GK.TextRoom(how, 22, 10)
    self.grids = {}
    for _, bar in ipairs(BARS) do
        self.grids[bar[1]] = MakeBoard(parent, bar[1], x, y, width)
    end
    y = y - (ROWS * STEP - GAP) * BOARD_SCALE - 22

    Header(parent, "Your own callouts", x, y, width)
    y = y - 26
    local own = Text(parent, "GameFontDisableSmall", "A short label for the button and the line it sends to your team; click the icon to choose another. Each can be bound to a key under Key Bindings > WSGForever.", x, y, width)
    y = y - GK.TextRoom(own, 34, 10)
    local half = (width + 20) / 2
    for col = 0, 1 do
        Text(parent, "GameFontDisableSmall", "Label", x + col * half + 46, y)
        Text(parent, "GameFontDisableSmall", "Message", x + col * half + 98, y)
    end
    y = y - 16
    self.slots = {}
    for i = 1, 10 do
        local col, row = (i > 5) and 1 or 0, (i - 1) % 5
        self.slots[i] = MakeSlot(parent, i, x + col * half, y - row * 28)
    end
    y = y - 5 * 28 - 6
    Text(parent, "GameFontDisableSmall", "Preview on the Settings tab shows the bars themselves outside a battleground.", x, y, width)
    y = y - 18

    self:Sync()
    return top - y
end

function editor:Sync()
    if not self.slots then return end
    for key, b in pairs(self.picks) do
        local on = key == self.bar
        b:SetBackdropColor(on and 0.16 or 0.04, on and 0.14 or 0.04, on and 0.06 or 0.05, 1)
        if on then b:SetBackdropBorderColor(1, 0.82, 0, 1) else b:SetBackdropBorderColor(0.42, 0.42, 0.46, 1) end
        if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(0.6, 0.6, 0.65) end
    end
    self:SyncBoard()
    for _, s in ipairs(self.slots) do s:Sync() end
end

-- The board of the bar being edited, and its reset button, which shows only
-- on a bar that has been changed.
function editor:SyncBoard()
    if not self.slots then return end
    for key, board in pairs(self.grids) do
        board:SetShown(key == self.bar)
        if key == self.bar then self.restore:SetShown(board:Sync() > 0 or GK.CalloutsArranged(key)) end
    end
end
