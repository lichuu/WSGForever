---@type string, WSGForever
local _, GK = ...

-- Records battlegrounds to the game's combat log file (Logs/WoWCombatLog-*.txt),
-- the same as typing /combatlog on the way in and again on the way out.
-- Development copy only: the packager leaves this file and its setting out.

---@class WSGForever.CombatLog : WSGForever.Module
local Log = {}
GK.RegisterModule("CombatLog", Log)

-- The game can refuse to say whether it is already logging, so a log someone
-- started by hand is only left alone when the game does say so. That we
-- started it is saved, so a reload during a match still stops it at the end.
local function Apply()
    if not LoggingCombat then return end
    if GK.db.combatLog and GK.InBattleground() then
        if not GK.db.combatLogStarted then
            local ok, already = pcall(LoggingCombat)
            if ok and GK.Plain(already) == true then return end
            GK.Print("recording this battleground to the combat log.")
        end
        -- Again on every look: another addon may have turned it off.
        GK.db.combatLogStarted = pcall(LoggingCombat, true)
    elseif GK.db.combatLogStarted then
        GK.db.combatLogStarted = nil
        pcall(LoggingCombat, false)
    end
end

function Log:Refresh()
    Apply()
end
