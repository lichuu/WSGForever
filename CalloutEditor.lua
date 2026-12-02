local _, GK = ...

-- The Callouts tab of the settings window: choose which callouts are on each
-- bar, and write your own. It only edits saved settings through the calls in
-- Callouts.lua; the bars themselves are built and laid out there.

local FLAT = "Interface\\Buttons\\WHITE8X8"
local SIZE, GAP = 34, 2
local BARS = { { "wsg", "Warsong Gulch" }, { "ab", "Arathi Basin" } }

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

-- A copy of one bar button to click on and off. It shows the real button's
-- icon and label, dimmed when that callout is off the bar.
local function MakeTile(parent, real)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(SIZE, SIZE)
    t.real = real
    t.icon = t:CreateTexture(nil, "BACKGROUND")
    t.icon:SetAllPoints()
    t.icon:SetTexture(real.icon:GetTexture())
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.text = t:CreateFontString(nil, "OVERLAY")
    t.text:SetFont("Fonts\\FRIZQT__.TTF", 10, "THICKOUTLINE")
    t.text:SetPoint("CENTER", 2, -0.5)
    t.text:SetText(real.text:GetText())
    t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    t:SetScript("OnClick", function(self)
        local name = self.real:GetName()
        GK.SetCalloutOff(name, not GK.CalloutIsOff(name))
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        editor:Sync()
        if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end)
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.real.msg, 1, 1, 1, 1, true)
        GameTooltip:AddLine(GK.CalloutIsOff(self.real:GetName()) and "Off the bar. Click to put it back."
            or "On the bar. Click to take it off.", 0.6, 0.6, 0.65)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", GameTooltip_Hide)
    function t:Sync()
        local off = GK.CalloutIsOff(self.real:GetName())
        self.icon:SetDesaturated(off)
        self.icon:SetAlpha(off and 0.25 or 0.85)
        self.icon:SetVertexColor(off and 0.5 or 0.6, off and 0.5 or 0.6, off and 0.5 or 0.6)
        self.text:SetAlpha(off and 0.3 or 1)
    end
    return t
end

-- The grid for one bar, laid out as the full bar is.
local function MakeGrid(parent, barKey, x, y, width)
    local bar = GK.CalloutBar(barKey)
    local g = CreateFrame("Frame", nil, parent)
    g:SetPoint("TOPLEFT", x, y)
    g:SetSize(width, #bar.rows * (SIZE + GAP) - GAP)
    g.tiles = {}
    local widest = 0
    for _, row in ipairs(bar.rows) do widest = math.max(widest, #row) end
    local full = widest * (SIZE + GAP) - GAP
    for r, row in ipairs(bar.rows) do
        -- Centred in the tab, short rows centred under the full ones.
        local offset = (width - full) / 2 + (full - (#row * (SIZE + GAP) - GAP)) / 2
        for c, real in ipairs(row) do
            local t = MakeTile(g, real)
            t:SetPoint("TOPLEFT", offset + (c - 1) * (SIZE + GAP), -(r - 1) * (SIZE + GAP))
            g.tiles[#g.tiles + 1] = t
        end
    end
    return g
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
    -- Only puts built-in callouts back; your own are not touched.
    self.restore = HeaderButton("Put them all back", y, function()
        GK.RestoreCallouts(self.bar)
        self:Sync()
    end)
    y = y - 26
    Text(parent, "GameFontDisableSmall", "Click a callout to take it off the bar, and again to put it back. The rest of the row closes up. A callout that is off the bar still works from its key binding.", x, y, width)
    y = y - 34
    self.grids = {}
    local tallest = 0
    for _, bar in ipairs(BARS) do
        self.grids[bar[1]] = MakeGrid(parent, bar[1], x, y, width)
        tallest = math.max(tallest, self.grids[bar[1]]:GetHeight())
    end
    y = y - tallest - 22

    Header(parent, "Your own callouts", x, y, width)
    y = y - 26
    Text(parent, "GameFontDisableSmall", "A short label for the button and the line it sends to your team; click the icon to choose another. They go in a row at the bottom of the bar, and each can be bound to a key under Key Bindings > WSGForever.", x, y, width)
    y = y - 34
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
    -- The button shows only when a callout is off the bar.
    local anyOff = false
    for key, g in pairs(self.grids) do
        g:SetShown(key == self.bar)
        for _, t in ipairs(g.tiles) do
            t:Sync()
            if key == self.bar and GK.CalloutIsOff(t.real:GetName()) then anyOff = true end
        end
    end
    for _, s in ipairs(self.slots) do s:Sync() end
    self.restore:SetShown(anyOff)
end
