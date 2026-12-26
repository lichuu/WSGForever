---@type string, WSGForever
local _, GK = ...

local ALLY_ICON, HORDE_ICON, MID_ICON, FLAG_ICON = 132486, 132485, 136212, 133217
local BLUE, RED, GOLD, CYAN = "|cff4fa3ff", "|cffff4f4f", "|cffffd100", "|cff61f7ff"

-- Same spots and messages as the "!WSG Callout Bar (Both Factions)" WeakAura.
local SPOTS = {
    { "FR", "Flag Room" }, { "TUN", "Tunnel" }, { "TOT", "TOT (Top of Tunnel)" },
    { "ROOF", "Roof/Banana" }, { "RAMP", "Ramp" }, { "GY", "GY" },
    { "LEAF", "Leaf Hut" }, { "ZERK", "Zerk Hut" }, { "CON", "Connector" },
    { "2ND", "2nd Lvl" },
}

---@type WSGForever.CalloutSpec[][]
local rows = { {}, {}, {} }
for _, s in ipairs(SPOTS) do
    rows[1][#rows[1] + 1] = { label = BLUE .. s[1], icon = ALLY_ICON, msg = "EFC Is Alliance " .. s[2], bind = "Callout: Alliance " .. s[2] }
    rows[2][#rows[2] + 1] = { label = RED .. s[1], icon = HORDE_ICON, msg = "EFC Is Horde " .. s[2], bind = "Callout: Horde " .. s[2] }
end
rows[3] = {
    { label = CYAN .. "MID", icon = MID_ICON, msg = "EFC Is Midfield", bind = "Callout: Midfield" },
    { label = CYAN .. "TREE", icon = MID_ICON, msg = "EFC Is Mid (Tree Stump)", bind = "Callout: Tree Stump" },
    { label = CYAN .. "TOP", icon = MID_ICON, msg = "EFC Is TOPSIDE (Alternating Ramp/GY/TOT)", bind = "Callout: Topside" },
    { label = GOLD .. "PICK", icon = FLAG_ICON, msg = "---PICK UP FLAG---", bind = "Callout: Pick up flag" },
    { label = GOLD .. "CAP", icon = FLAG_ICON, msg = "---CAP---", bind = "Callout: Cap" },
    { label = RED .. "LOW", icon = FLAG_ICON, msg = ">>> EFC LOW - NUKE <<<", bind = "Callout: Enemy carrier low" },
}

-- Arathi Basin: one column per node, each with its own icon (a horse for
-- the Stables, gold for the Gold Mine and so on), and one row per call.
local ICONS = "Interface\\Icons\\"
local AB_NODES = {
    { "ST", "Stables", ICONS .. "Ability_Mount_RidingHorse" },
    { "BS", "Blacksmith", ICONS .. "Trade_BlackSmithing" },
    { "LM", "Lumber Mill", ICONS .. "INV_TradeskillItem_03" },
    { "GM", "Gold Mine", ICONS .. "INV_Ore_Gold_01" },
    { "FARM", "Farm", ICONS .. "INV_Misc_Food_Wheat_01" },
}
-- Darkspear Islands: the four bases as the game names them, the two northern
-- ones first, and a row for the flag in the middle.
local DS_NODES = {
    { "COVE", "Shipwreck Cove", ICONS .. "INV_Misc_Anchor" },
    { "TOW", "Abandoned Tower", ICONS .. "Ability_TownWatch" },
    { "CAMP", "Camp", ICONS .. "Spell_Fire_Fire" },
    { "RUIN", "Ruins", ICONS .. "INV_Misc_StoneTablet_05" },
}
-- { label, colour, message, name in the Key Bindings menu }; %s is the node.
local NODE_CALLS = {
    { "INC", RED, "INC %s", "Incoming" },
    { "BIG", GOLD, "BIG INC %s - 4 or more", "Big incoming" },
    { "SAFE", "|cff5fff6f", "%s SAFE", "Safe" },
    { "HELP", CYAN, "HELP at %s", "Help" },
}
---@return WSGForever.CalloutSpec[][]
local function NodeRows(nodes, bind)
    local set = {}
    for r, call in ipairs(NODE_CALLS) do
        set[r] = {}
        for c, node in ipairs(nodes) do
            set[r][c] = { label = call[2] .. call[1] .. "\n" .. node[1], icon = node[3], dim = true,
                msg = call[3]:format(node[2]), bind = bind .. ": " .. call[4] .. " " .. node[2] }
        end
    end
    return set
end
local abRows = NodeRows(AB_NODES, "AB callout")
local dsRows = NodeRows(DS_NODES, "Darkspear callout")
dsRows[#dsRows + 1] = {
    { label = GOLD .. "GET", icon = FLAG_ICON, msg = "GET THE FLAG - middle", bind = "Darkspear callout: Get the flag" },
    { label = CYAN .. "OURS", icon = FLAG_ICON, msg = "We have the flag - protect our carrier", bind = "Darkspear callout: We have the flag" },
    { label = RED .. "EFC", icon = FLAG_ICON, msg = "Enemy has the flag - kill the carrier", bind = "Darkspear callout: Enemy has the flag" },
    { label = RED .. "LOW", icon = FLAG_ICON, msg = ">>> EFC LOW - NUKE <<<", bind = "Darkspear callout: Enemy carrier low" },
}

-- Every button has a fixed name, row by row (WSGForeverCallout1..26,
-- WSGForeverABCallout1..20 and WSGForeverDSCallout1..20), so it can be bound to a key in the game's Key
-- Bindings menu: see Bindings.xml.
BINDING_HEADER_WSGFOREVER = "WSGForever"
local function NameButtons(set, prefix)
    local n = 0
    for _, row in ipairs(set) do
        for _, spec in ipairs(row) do
            n = n + 1
            spec.name = prefix .. n
            _G["BINDING_NAME_CLICK " .. spec.name .. ":LeftButton"] = spec.bind
        end
    end
end
NameButtons(rows, "WSGForeverCallout")
NameButtons(abRows, "WSGForeverABCallout")
NameButtons(dsRows, "WSGForeverDSCallout")
-- On the bar the Blacksmith sits in the middle column, as it does on the map:
-- Stables, Lumber Mill, Blacksmith, Gold Mine, Farm. The names above keep the
-- older order, so key bindings and callouts taken off the bar are unchanged.
for _, row in ipairs(abRows) do
    row[2], row[3] = row[3], row[2]
end

-- Your own callouts: ten slots a bar, empty until one is written on the
-- Callouts tab of the settings window. The slots are fixed because the Key
-- Bindings menu is: each has a name and a binding whether it is used or not.
local CUSTOM_MAX = 10
local CUSTOM_ICON = ICONS .. "Ability_Warrior_BattleShout"
---@return WSGForever.CalloutSpec[]
local function CustomSpecs(prefix, bind)
    local list = {}
    for i = 1, CUSTOM_MAX do
        list[i] = { name = prefix .. i, label = "", icon = CUSTOM_ICON, dim = true, custom = i }
        _G["BINDING_NAME_CLICK " .. list[i].name .. ":LeftButton"] = bind .. " " .. i
    end
    return list
end
local customSpecs = {
    wsg = CustomSpecs("WSGForeverCustomCallout", "Custom callout"),
    ab = CustomSpecs("WSGForeverABCustomCallout", "AB custom callout"),
    ds = CustomSpecs("WSGForeverDSCustomCallout", "Darkspear custom callout"),
}

-- One more button, off the bars until you put it on from the Callouts tab
-- (or with /fc ad): a line about the addon for your team. It is a callout like the rest, so a click sends it
-- at any point in a match, and it has a key binding of its own.
---@return WSGForever.CalloutSpec
local function AdSpec(name)
    return { name = name, label = GOLD .. "AD", icon = 134420, dim = true, msg = GK.AD }
end
_G["BINDING_NAME_CLICK WSGForeverAdButton:LeftButton"] = "Tell your team about WSGForever"

local SIZE, GAP = 34, 2

---@class WSGForever.Callouts : WSGForever.Module
local Callouts = {}
GK.RegisterModule("Callouts", Callouts)

---@type WSGForever.CalloutButton[]
local buttons = {}

-- Forever blocks addons from sending chat directly, so each button is a
-- secure macro button: clicking it runs "/i <message>" like a player macro.
local function ChatSlash()
    local channel = GK.ChatChannel()
    if channel == "INSTANCE_CHAT" then return "/i " end
    if channel == "RAID" then return "/ra " end
    if channel == "PARTY" then return "/p " end
    return "/s "
end

local function UpdateMacros()
    if InCombatLockdown() then return end
    local slash = ChatSlash()
    for _, b in ipairs(buttons) do
        -- An empty custom slot sends nothing.
        b:SetAttribute("macrotext", b.msg and (slash .. b.msg) or "")
    end
end

---@param parent Frame
---@param spec WSGForever.CalloutSpec
---@return WSGForever.CalloutButton
local function MakeButton(parent, spec)
    local b = CreateFrame("Button", spec.name, parent, "SecureActionButtonTemplate") --[[@as WSGForever.CalloutButton]]
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b.msg, b.custom = spec.msg, spec.custom
    buttons[#buttons + 1] = b

    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetAllPoints()
    b.icon:SetTexture(spec.icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:SetAlpha(0.85)
    -- Detailed icons are darkened a little so the label reads over them.
    if spec.dim then b.icon:SetVertexColor(0.6, 0.6, 0.6) end

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")

    b.text = b:CreateFontString(nil, "OVERLAY")
    GK.SetFont(b.text, 10, "THICKOUTLINE")
    -- The outline makes the game measure the label wider and taller than it
    -- draws, so true centre is 2 right and half a step down (measured in game).
    b.text:SetPoint("CENTER", 2, -0.5)
    b.text:SetText(spec.label)

    b:SetScript("OnEnter", function(self)
        if not self.msg then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.msg, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- Where a bar's buttons sit: a square each, { row, column }, on a board of
-- GRID_ROWS by GRID_COLS. The Callouts tab shows the board and lets callouts
-- be dragged about it.
local GRID_ROWS, GRID_COLS = 7, 12
GK.CALLOUT_GRID_ROWS, GK.CALLOUT_GRID_COLS = GRID_ROWS, GRID_COLS

-- Whether a button is on its bar: a built-in callout unless it was taken
-- off, one of your own once it has a line to send, the ad when turned on.
---@param f WSGForever.CalloutBar
---@param b WSGForever.CalloutButton
local function IsOn(f, b)
    if b == f.ad then return GK.db.adButton and true or false end
    if b.custom then
        local c = GK.db.customCallouts[f.barKey][b.custom]
        return (c and c.msg and c.msg ~= "") and true or false
    end
    return not GK.db.calloutsOff[b:GetName()]
end

-- A bar nobody has arranged lays itself out: built-in callouts that are off
-- are left out and the rest of their row closes up, a row with nothing left
-- goes, your own follow in rows at the bottom, and short rows are centred
-- under the full ones (so a column here can be a half).
---@param f WSGForever.CalloutBar
---@return table<string, WSGForever.Cell>
local function AutoCells(f)
    local lines, cols = {}, 0
    for _, row in ipairs(f.rows) do
        local line = {}
        for _, b in ipairs(row) do
            if IsOn(f, b) then line[#line + 1] = b end
        end
        if #line > 0 then lines[#lines + 1] = line end
        cols = math.max(cols, #line)
    end
    -- Your own, wrapped to the width of the bar (a narrow bar still gets
    -- five across, so ten of them never make a tower).
    local wrap, mine = math.max(cols, 5), 0
    for _, b in ipairs(f.custom) do
        if IsOn(f, b) then
            if mine % wrap == 0 then lines[#lines + 1] = {} end
            mine = mine + 1
            local line = lines[#lines]
            line[#line + 1] = b
            cols = math.max(cols, #line)
        end
    end
    -- The ad button goes at the right-hand end of the last row where that
    -- row has room; otherwise it gets a row of its own.
    local adOn = IsOn(f, f.ad)
    cols = math.max(cols, 1)
    if adOn and not (lines[#lines] and cols - #lines[#lines] >= 2) then lines[#lines + 1] = {} end
    local cells = {}
    for r, line in ipairs(lines) do
        local offset = (cols - #line) / 2
        for c, b in ipairs(line) do cells[b:GetName()] = { r, offset + c } end
    end
    if adOn then cells[f.ad:GetName()] = { math.max(#lines, 1), cols } end
    return cells
end

local function Key(row, col) return row * 100 + col end

-- The square for a callout newly on an arranged bar: the one after the end
-- of the last row, or the start of a new row when that row is as wide as the
-- bar (five across at least).
local function FreeCell(taken)
    local last, lastEnd, left, right = 0, 0, GRID_COLS, 0
    for key in pairs(taken) do
        local row, col = math.floor(key / 100), key % 100
        if row > last then last, lastEnd = row, col elseif row == last then lastEnd = math.max(lastEnd, col) end
        left, right = math.min(left, col), math.max(right, col)
    end
    if last == 0 then return 1, 1 end
    right = math.min(GRID_COLS, math.max(right, left + 4))
    if lastEnd < right then return last, lastEnd + 1 end
    if last < GRID_ROWS then return last + 1, left end
    for row = 1, GRID_ROWS do
        for col = 1, GRID_COLS do
            if not taken[Key(row, col)] then return row, col end
        end
    end
end

-- A bar arranged by hand: each callout stays on the square it was put on,
-- gaps and all. One that leaves the bar gives its square up.
---@param f WSGForever.CalloutBar
---@param grid table<string, WSGForever.Cell>
---@return table<string, WSGForever.Cell>
local function ArrangedCells(f, grid)
    local taken, loose = {}, {}
    for _, b in ipairs(f.all) do
        local name = b:GetName()
        local cell = grid[name]
        local row, col = type(cell) == "table" and tonumber(cell[1]), type(cell) == "table" and tonumber(cell[2])
        if not IsOn(f, b) then
            grid[name] = nil
        elseif row and col and row >= 1 and row <= GRID_ROWS and col >= 1 and col <= GRID_COLS
            and row % 1 == 0 and col % 1 == 0 and not taken[Key(row, col)] then
            taken[Key(row, col)] = true
        else
            loose[#loose + 1] = name
        end
    end
    for _, name in ipairs(loose) do
        local row, col = FreeCell(taken)
        taken[Key(row, col)] = true
        grid[name] = { row, col }
    end
    return grid
end

-- The board as the Callouts tab draws it: whole squares, with a bar that
-- lays itself out centred on it.
---@param f WSGForever.CalloutBar
---@return table<string, WSGForever.Cell>
local function BoardCells(f)
    local grid = GK.db.calloutGrid[f.barKey]
    if grid then return ArrangedCells(f, grid) end
    local cells, cols = AutoCells(f), 0
    for _, cell in pairs(cells) do cols = math.max(cols, cell[2]) end
    local shift = math.floor((GRID_COLS - cols) / 2)
    for _, cell in pairs(cells) do cell[2] = math.floor(cell[2]) + shift end
    return cells
end

-- Puts the buttons where their squares say and sizes the bar to fit them.
-- Bars cannot change in combat. A callout that is off the bar still answers
-- its key binding.
---@param f WSGForever.CalloutBar
local function Layout(f)
    if InCombatLockdown() then return false end
    local custom = GK.db.customCallouts[f.barKey]
    for i, b in ipairs(f.custom) do
        local c = custom[i]
        local on = IsOn(f, b)
        b.msg = on and c.msg or nil
        b.icon:SetTexture(c and c.icon or CUSTOM_ICON)
        b.text:SetText(on and (GOLD .. (c.label ~= "" and c.label or tostring(i))) or "")
    end
    local grid = GK.db.calloutGrid[f.barKey]
    local cells = grid and ArrangedCells(f, grid) or AutoCells(f)
    local top, left, bottom, right
    for _, cell in pairs(cells) do
        top, bottom = math.min(top or cell[1], cell[1]), math.max(bottom or cell[1], cell[1])
        left, right = math.min(left or cell[2], cell[2]), math.max(right or cell[2], cell[2])
    end
    for _, b in ipairs(f.all) do
        local cell = cells[b:GetName()]
        b:SetShown(cell ~= nil)
        if cell then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (cell[2] - left) * (SIZE + GAP), -(cell[1] - top) * (SIZE + GAP))
        end
    end
    -- With everything taken off, one button's worth is left to drag it by.
    f:SetSize(((right or 1) - (left or 1) + 1) * (SIZE + GAP) - GAP, ((bottom or 1) - (top or 1) + 1) * (SIZE + GAP) - GAP)
    return true
end

-- One bar of callout buttons, movable under its own name.
---@type table<WSGForever.BarKey, WSGForever.CalloutBar>
local bars = {}
---@param name string
---@param set WSGForever.CalloutSpec[][]
---@param key string
---@param default WSGForever.Position
---@param barKey WSGForever.BarKey
---@return WSGForever.CalloutBar
local function MakeBar(name, set, key, default, barKey)
    local f = CreateFrame("Frame", name, UIParent) --[[@as WSGForever.CalloutBar]]
    f:SetFrameStrata("LOW")
    f.barKey, f.rows, f.custom = barKey, {}, {}
    for r, row in ipairs(set) do
        f.rows[r] = {}
        for c, spec in ipairs(row) do f.rows[r][c] = MakeButton(f, spec) end
    end
    for i, spec in ipairs(customSpecs[barKey]) do f.custom[i] = MakeButton(f, spec) end
    f.ad = MakeButton(f, AdSpec(name .. "Ad"))
    -- Every button of the bar, in a set order.
    f.all = {}
    for _, row in ipairs(f.rows) do
        for _, b in ipairs(row) do f.all[#f.all + 1] = b end
    end
    for _, b in ipairs(f.custom) do f.all[#f.all + 1] = b end
    f.all[#f.all + 1] = f.ad
    Layout(f)
    GK.MakeMovable(f, key, default)
    bars[barKey] = f
    return f
end

-- The key binding for the ad presses this hidden button, so it works
-- whether or not the button on the bar is turned on.
local function MakeAdBinding()
    local b = CreateFrame("Button", "WSGForeverAdButton", UIParent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b.msg = GK.AD
    buttons[#buttons + 1] = b -- so it follows the same chat channel as the callouts
    b:Hide()
end

function Callouts:Init()
    for barKey in pairs(customSpecs) do
        GK.db.customCallouts[barKey] = GK.db.customCallouts[barKey] or {}
    end
    local f = MakeBar("WSGForeverCallouts", rows, "Callouts", { "CENTER", "CENTER", 460, -230 }, "wsg")
    self.frame = f
    MakeAdBinding()
    -- The bars for other battlegrounds, each with the check for being in it.
    self.others = {
        { frame = MakeBar("WSGForeverABCallouts", abRows, "AB callouts", { "CENTER", "CENTER", 460, -80 }, "ab"), here = GK.InAB },
        { frame = MakeBar("WSGForeverDSCallouts", dsRows, "Darkspear callouts", { "CENTER", "CENTER", 460, -80 }, "ds"), here = GK.InDarkspear },
    }

    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:SetScript("OnEvent", GK.Safe("Callouts event", UpdateMacros))
    UpdateMacros()
end

-- Choosing what is on the bars (the Callouts tab of the settings window) ----

-- Typed text made safe for one line of a macro: no line breaks or colour
-- codes, trimmed, and cut to length without splitting a letter in two.
local function Clean(text, max)
    text = tostring(text or ""):gsub("[%c|]", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if #text > max then
        local cut = max
        while cut > 0 and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do cut = cut - 1 end
        text = text:sub(1, cut):gsub("%s+$", "")
    end
    return text
end

local toldWaiting = false
local function Apply()
    if InCombatLockdown() then
        if not toldWaiting then GK.Print("The bar can't change in combat; it will update when the fight ends.") end
        toldWaiting = true
        return
    end
    for _, f in pairs(bars) do Layout(f) end
    UpdateMacros()
end

-- On or off the bar, for a built-in callout or the ad button. The ad is one
-- setting for every bar.
local function IsAd(name)
    for _, f in pairs(bars) do
        if f.ad:GetName() == name then return true end
    end
    return false
end
local function SetOff(name, off)
    if IsAd(name) then GK.db.adButton = not off else GK.db.calloutsOff[name] = off and true or nil end
end
function GK.CalloutIsOff(name)
    if IsAd(name) then return not GK.db.adButton end
    return GK.db.calloutsOff[name] and true or false
end
function GK.SetCalloutOff(name, off)
    SetOff(name, off)
    Apply()
end

-- The bars as the settings window needs them: "wsg", "ab" and "ds", each with its
-- rows of built-in buttons (f.rows), its ten custom slots (f.custom), the ad
-- button (f.ad) and all of those in one list (f.all).
---@param barKey WSGForever.BarKey
function GK.CalloutBar(barKey) return bars[barKey] end

-- The square each callout on a bar is on, by button name.
---@param barKey WSGForever.BarKey
function GK.CalloutCells(barKey) return BoardCells(bars[barKey]) end
---@param barKey WSGForever.BarKey
function GK.CalloutsArranged(barKey) return GK.db.calloutGrid[barKey] ~= nil end

-- Dragging on the Callouts tab: puts a callout on a square of its bar's
-- board, changing places with whatever is on it. From the first drag the bar
-- stops laying itself out and stays as arranged. A callout dragged on from
-- off the bar is put back on it.
---@param barKey WSGForever.BarKey
---@param name string
---@param row number
---@param col number
function GK.MoveCallout(barKey, name, row, col)
    local f, b = bars[barKey], _G[name]
    if not (b and b:GetParent() == f) then return end
    if row < 1 or row > GRID_ROWS or col < 1 or col > GRID_COLS then return end
    local cells = BoardCells(f)
    local from = cells[name]
    if not from then
        if b.custom then return end -- an empty slot of your own
        SetOff(name, false)
    end
    for other, cell in pairs(cells) do
        if other ~= name and cell[1] == row and cell[2] == col then cells[other] = from end
    end
    cells[name] = { row, col }
    GK.db.calloutGrid[barKey] = cells
    Apply()
end
GK.CALLOUT_LABEL_MAX, GK.CALLOUT_MSG_MAX = 4, 200

-- What is saved in a custom slot: label and message, both "" when empty,
-- and its icon (the stock one until another is picked).
---@param barKey WSGForever.BarKey
---@param i number
function GK.CustomCallout(barKey, i)
    local c = GK.db.customCallouts[barKey][i]
    return c and c.label or "", c and c.msg or "", c and c.icon or CUSTOM_ICON
end
-- A slot with a message is a button on the bar. A label or an icon on its
-- own is kept (the rest may be on its way) but shows nothing.
---@param barKey WSGForever.BarKey
---@param i number
function GK.SetCustomCallout(barKey, i, label, msg)
    label, msg = Clean(label, GK.CALLOUT_LABEL_MAX), Clean(msg, GK.CALLOUT_MSG_MAX)
    local slots = GK.db.customCallouts[barKey]
    local icon = slots[i] and slots[i].icon
    slots[i] = (label ~= "" or msg ~= "" or icon) and { label = label, msg = msg, icon = icon } or nil
    Apply()
end
-- An icon as the game names it: a file number, or a path. A bare name from
-- the game's icon list gets the icons folder put in front of it.
---@param barKey WSGForever.BarKey
---@param i number
function GK.SetCustomCalloutIcon(barKey, i, icon)
    if type(icon) == "string" then
        icon = Clean(icon, 120)
        if icon == "" then icon = nil elseif not icon:find("[\\/]") then icon = ICONS .. icon end
    elseif type(icon) ~= "number" then
        icon = nil
    end
    local slots = GK.db.customCallouts[barKey]
    local c = slots[i] or { label = "", msg = "" }
    c.icon = icon
    slots[i] = (c.label ~= "" or c.msg ~= "" or icon) and c or nil
    Apply()
end
---@param barKey WSGForever.BarKey
---@param i number
function GK.DeleteCustomCallout(barKey, i)
    GK.db.customCallouts[barKey][i] = nil
    Apply()
end

-- Every built-in callout back on the bar, and the bar laying itself out
-- again. Your own are never deleted in bulk: each has its own button on the
-- Callouts tab.
---@param barKey WSGForever.BarKey
function GK.RestoreCallouts(barKey)
    for _, row in ipairs(bars[barKey].rows) do
        for _, b in ipairs(row) do GK.db.calloutsOff[b:GetName()] = nil end
    end
    GK.db.calloutGrid[barKey] = nil
    Apply()
end

function Callouts:OutOfCombat()
    toldWaiting = false
    -- The layout decides what each custom slot says, so it goes first.
    for _, f in pairs(bars) do Layout(f) end
    UpdateMacros()
end

function Callouts:Refresh()
    if not self.frame then return end
    for _, f in pairs(bars) do Layout(f) end
    UpdateMacros()
    -- Each battleground gets its own bar. Outside one, the preview shows the
    -- Warsong bar, plus the others that have their own spot; unlocking shows
    -- them all so they can be dragged away.
    local wsg, elsewhere = GK.InWSG(), false
    for _, bar in ipairs(self.others) do elsewhere = elsewhere or bar.here() end
    local preview = GK.ShouldShowAll()
    local on = GK.db.callouts and not GK.Hidden()
    self.frame:SetShown(on and (wsg or (preview and not elsewhere)) and true or false)
    for _, bar in ipairs(self.others) do
        -- Until it has been dragged somewhere of its own, a bar takes the
        -- Warsong bar's spot (same bottom right corner): only one is needed
        -- at a time, and that spot is already clear on your screen.
        local f = bar.frame
        local own = GK.db.positions[f.gkKey] ~= nil
        if not own then
            f:ClearAllPoints()
            f:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", 0, 0)
        end
        local spare = not wsg and not elsewhere and ((preview and own) or not GK.db.locked)
        f:SetShown(on and (bar.here() or spare) and true or false)
    end
end
