---@type string, WSGForever
local _, GK = ...

-- The font the addon's own text is drawn in: the player's pick, else the
-- game's standard font, which has the letters of the client's language.

local GAME_FONT = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Fonts that come with the game, named as LibSharedMedia names them. They
-- only have western letters, so other clients are not offered them.
local GAME_FONTS = {
    { "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Morpheus", "Fonts\\MORPHEUS.TTF" },
    { "Skurri", "Fonts\\SKURRI.TTF" },
}
local OTHER_LETTERS = { zhCN = true, zhTW = true, koKR = true, ruRU = true }
if GetLocale and OTHER_LETTERS[GetLocale()] then GAME_FONTS = {} end

function GK.SharedMedia()
    local stub = _G.LibStub
    return stub and stub("LibSharedMedia-3.0", true)
end

-- The game throws an error for a font file that isn't there.
local probe
local function Usable(file)
    if not probe then
        local holder = CreateFrame("Frame", "WSGForeverFontCheck")
        holder:Hide()
        probe = holder:CreateFontString()
    end
    return (pcall(probe.SetFont, probe, file, 12, ""))
end

-- The file for a font by name, or nil when no running addon has it.
function GK.FontFile(name)
    if not name then return nil end
    for _, f in ipairs(GAME_FONTS) do
        if f[1] == name then return f[2] end
    end
    local media = GK.SharedMedia()
    local file = media and media:Fetch("font", name, true)
    return file and Usable(file) and file or nil
end

-- Names for a font picker; "" is the default, shown as given.
function GK.FontList(default)
    local list, have = { { "", default } }, {}
    for _, f in ipairs(GAME_FONTS) do
        list[#list + 1] = { f[1], f[1] }
        have[f[1]] = true
    end
    local media = GK.SharedMedia()
    if media then
        for _, name in ipairs(media:List("font")) do
            if not have[name] then list[#list + 1] = { name, name } end
        end
    end
    return list
end

function GK.Font()
    return GK.FontFile(GK.db and GK.db.font) or GAME_FONT
end

-- Text drawn in the addon's font, so a new pick reaches all of it.
local texts = setmetatable({}, { __mode = "k" })
function GK.SetFont(fs, size, flags)
    texts[fs] = { size, flags }
    fs:SetFont(GK.Font(), size, flags)
end

-- The room to leave for a wrapped text and the gap under it. Other languages'
-- fonts are wider and taller, so the same words can take more lines.
function GK.TextRoom(fs, least, gap)
    return math.max(least, math.ceil(fs:GetStringHeight()) + gap)
end

local function Redraw()
    for fs, t in pairs(texts) do
        fs:SetFont(GK.Font(), t[1], t[2])
        -- Text set before a font has loaded stays blank, so write it again.
        -- It can be a hidden value, which may be passed on but not read.
        pcall(function()
            local text = fs:GetText()
            fs:SetText("")
            fs:SetText(text)
        end)
    end
end

-- A font the game hasn't used before loads a moment after it is asked for.
-- Returns false when the enemy frames have to wait for combat to end.
local function Apply()
    Redraw()
    C_Timer.After(0.3, Redraw)
    C_Timer.After(1.5, Redraw)
    return GK.modules.Enemies:ApplyStyle()
end

-- name: one from GK.FontList(), or nil for the game's own font.
function GK.SetTextFont(name)
    GK.db.font = name
    if Apply() == false then GK.Print("The enemy frames change when combat ends.") end
end

-- The addon a picked font comes from may load after this one.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    if GK.db.font or GK.db.enemyFont then Apply() end
end)
