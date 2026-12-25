---@type string, WSGForever
local _, GK = ...

-- Hides the game's own flag carrier frames (ArenaEnemyMatchFrame1/2) for
-- players who only want ours. Left alone unless that setting is on: they are
-- protected, so the game can move them in combat and an addon can't move
-- them back until it ends.

---@class WSGForever.BlizzCarriers : WSGForever.Module
local Carriers = {}
GK.RegisterModule("BlizzCarriers", Carriers)

local moving = false

local function Container()
    return _G.ArenaEnemyFramesContainer
        or (_G.ArenaEnemyMatchFrame1 and _G.ArenaEnemyMatchFrame1:GetParent())
end

-- Hidden means invisible and parked off the screen, not :Hide(): the frames
-- stay "shown" to the game, which the flag tracking reads to know a carrier
-- slot is filled. Invisible can be set in combat; moving has to wait.
local parked = false
local function Fade(c)
    if GK.db.hideBlizzCarriers then
        c:SetAlpha(0)
    elseif parked then
        parked = false
        c:SetAlpha(1)
    end
end

local function PlaceUnsafe()
    local c = Container()
    if not c then return end
    Fade(c)
    if not GK.db.hideBlizzCarriers or InCombatLockdown() or moving then return end
    moving = true
    parked = true
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", -5000, -5000)
end

local function Place()
    local ok, err = pcall(PlaceUnsafe)
    moving = false
    if not ok and not Carriers.reported then
        Carriers.reported = true
        GK.Print("|cffff4f4fThe game's carrier frames couldn't be hidden:|r " .. tostring(err))
    end
end

local hooked = false
local function Hook()
    local c = Container()
    if hooked or not c or not GK.db.hideBlizzCarriers then return end
    hooked = true
    -- The game's layout puts the frames back on the right; hide them again.
    hooksecurefunc(c, "SetPoint", function()
        if not moving then pcall(Fade, c); C_Timer.After(0, Place) end
    end)
end

function Carriers:Refresh()
    Hook()
    Place()
end

function Carriers:OutOfCombat()
    self:Refresh()
end

function Carriers:Init()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("ARENA_OPPONENT_UPDATE")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", GK.Safe("BlizzCarriers event", function() self:Refresh() end))
end

-- /fc debug: where the game has its frames.
function Carriers:Debug()
    local c = Container()
    GK.Print("carrier frames container: " .. (c and (c:GetName() or "unnamed") or "NOT FOUND"))
    if c then
        local p, rel, rp, x, y = c:GetPoint()
        GK.Print(string.format("  anchored %s to %s %s (%.0f, %.0f), scale %.2f", tostring(p),
            rel and (rel:GetName() or "unnamed") or "nil", tostring(rp), x or 0, y or 0, c:GetScale()))
    end
    GK.Print("hidden: " .. tostring(GK.db.hideBlizzCarriers) .. ", in combat: " .. tostring(InCombatLockdown()))
end
