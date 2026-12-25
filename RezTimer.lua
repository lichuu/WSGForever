---@type string, WSGForever
local _, GK = ...

-- Port of the "BG Rez Timer" WeakAura: when several teammates come back to
-- life at once, a spirit healer wave just happened, so the next one is
-- rezInterval seconds later.

local START_OFFSET = {
    ["Let the battle for Warsong Gulch begin!"] = 5,
    ["The battle for Alterac Valley has begun!"] = 0,
}

---@class WSGForever.RezTimer : WSGForever.Module
local Rez = {}
GK.RegisterModule("RezTimer", Rez)

local nextRez, lastTotal
-- Fewest teammates alive in the last moment, and when that was noted. A wave
-- is a jump up from it; teammates in one wave can pop up a tick or two apart.
local lowAlive, lowAt
local WAVE_WINDOW = 1.5
-- Enemy deaths on the scoreboard, total and at the last wave. The difference
-- is how many enemies will come back at the next wave.
local enemyDeaths, enemyDeathsAtWave = 0, 0

local function CountEnemyDeaths()
    if not GetNumBattlefieldScores then return end
    local mine = GK.PlayerFactionIndex()
    local total = 0
    for i = 1, GetNumBattlefieldScores() do
        local deaths, faction
        if C_PvP and C_PvP.GetScoreInfo then
            local info = C_PvP.GetScoreInfo(i)
            if info then deaths, faction = info.deaths, info.faction end
        end
        deaths, faction = GK.Plain(deaths), GK.Plain(faction)
        if deaths and faction ~= nil and faction ~= mine then total = total + deaths end
    end
    enemyDeaths = total
    if enemyDeathsAtWave > enemyDeaths then enemyDeathsAtWave = enemyDeaths end
end

-- A spirit healer wave just happened.
local function Wave(now)
    nextRez = now + GK.db.rezInterval
    enemyDeathsAtWave = enemyDeaths
end

-- A new battleground starts from nothing. A reload picks up where the timer
-- was: the game's clock keeps running through it.
local function Restart(sameMatch)
    nextRez, lastTotal, lowAlive, lowAt = nil, nil, nil, nil
    enemyDeaths, enemyDeathsAtWave = 0, 0
    local kept, now = GK.db.rezWave, GetTime()
    GK.db.rezWave = nil
    if not (sameMatch and kept) then return end
    -- Anything else is from before the computer restarted, or too old.
    if kept.at - now > GK.db.rezInterval + 10 or now - kept.at > 300 then return end
    nextRez, enemyDeathsAtWave = kept.at, kept.deaths
    while nextRez <= now do nextRez = nextRez + GK.db.rezInterval end
end

local function GroupAlive()
    local alive, total = 0, 0
    local n = GetNumGroupMembers()
    local prefix = IsInRaid() and "raid" or "party"
    local count = IsInRaid() and n or (n - 1)
    for i = 1, count do
        local unit = prefix .. i
        if GK.Plain(UnitExists(unit)) then
            total = total + 1
            local dead = GK.Plain(UnitIsDeadOrGhost(unit))
            if dead == nil then return nil end -- can't read it, give up this tick
            if not dead then alive = alive + 1 end
        end
    end
    if not IsInRaid() then
        total = total + 1
        if not UnitIsDeadOrGhost("player") then alive = alive + 1 end
    end
    return alive, total
end

local function Threshold()
    if GK.InAV() then return GK.db.avRezThreshold end
    return GK.db.wsgRezThreshold
end

-- Spirit healers work the same in every battleground.
local function Active()
    return GK.InBattleground()
end

-- Seconds from a "battle has begun" message to the first wave, or nil if
-- the message isn't one.
local function StartOffset(msg)
    if type(msg) ~= "string" then return nil end
    if START_OFFSET[msg] then return START_OFFSET[msg] end
    local lower = msg:lower()
    if lower:find("battle") and (lower:find("begin!") or lower:find("begun")) then
        return GK.InWSG() and 5 or 0
    end
end

function Rez:Init()
    local f = CreateFrame("Frame", "WSGForeverRezTimer", UIParent)
    f:SetSize(160, 36)
    f:SetFrameStrata("LOW") -- under bags and other windows
    f.text = f:CreateFontString(nil, "OVERLAY")
    GK.SetFont(f.text, 14, "OUTLINE")
    f.text:SetPoint("CENTER")
    GK.MakeMovable(f, "RezTimer", { "TOP", "TOP", 0, -110 })
    self.frame = f

    f:RegisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_LOGOUT") -- a reload counts as one
    f:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    f:SetScript("OnEvent", GK.Safe("RezTimer event", function(_, event, a1, a2)
        if event == "PLAYER_ENTERING_WORLD" then
            Restart(Active() and (GK.Plain(a1) or GK.Plain(a2)))
        elseif event == "PLAYER_LOGOUT" then
            GK.db.rezWave = Active() and nextRez and { at = nextRez, deaths = enemyDeathsAtWave } or nil
        elseif event == "UPDATE_BATTLEFIELD_SCORE" then
            if Active() then CountEnemyDeaths() end
        elseif event == "CHAT_MSG_BG_SYSTEM_NEUTRAL" then
            local offset = Active() and StartOffset(GK.Plain(a1))
            if offset then nextRez = GetTime() + GK.db.rezInterval + offset end
        end
    end))

    local elapsed, lastScoreRequest = 0, 0
    f:SetScript("OnUpdate", GK.Safe("RezTimer", function(self, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        local now = GetTime()

        -- While we're dead the game tells us the exact time to the next wave.
        local exact = GetAreaSpiritHealerTime and GK.Plain(GetAreaSpiritHealerTime())
        if exact and exact > 0 then nextRez = now + exact end

        local alive, total = GroupAlive()
        if alive then
            if total ~= lastTotal or not lowAlive or alive < lowAlive or now - lowAt > WAVE_WINDOW then
                lowAlive, lowAt = alive, now
            elseif alive >= lowAlive + Threshold() then
                Wave(now)
                lowAlive, lowAt = alive, now
            end
            lastTotal = total
        end

        if nextRez then
            if nextRez - now <= 0 then
                Wave(now)
            end
            local left = nextRez - now
            -- Refresh enemy deaths just before the wave so the count is current.
            if left <= 2 and now - lastScoreRequest > 1 and RequestBattlefieldScoreData then
                lastScoreRequest = now
                RequestBattlefieldScoreData()
            end
            local color = left < 5 and "|cffff4f4f" or "|cffffffff"
            -- Scoreboard deaths can be hidden mid-match, so also count the
            -- enemies the enemy frames currently show as dead.
            local ressing = math.max(0, enemyDeaths - enemyDeathsAtWave)
            if GK.DeadEnemyCount then ressing = math.max(ressing, GK.DeadEnemyCount()) end
            self.text:SetText(string.format("Rez: %s%.1f|r\nEnemies ressing: %d", color, left, ressing))
        else
            self.text:SetText("Rez: |cff7f7f7f?|r")
        end
    end))
end

function Rez:Refresh()
    if not self.frame then return end
    self.frame:SetShown(GK.db.rezTimer and (Active() or GK.ShouldShowAll()))
    -- Invisible, not :Hide(): the frame has to keep running to follow the waves.
    self.frame:SetAlpha(GK.Hidden() and 0 or 1)
end
