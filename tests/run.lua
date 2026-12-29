-- Scenario tests. From the addon folder: lua5.1 tests/run.lua
-- Each scenario scripts what the game reported in a real match and checks
-- what the addon decides to show.

local dir = arg and arg[1] or "."
package.path = dir .. "/tests/?.lua;" .. package.path
local sim = require("wow")

local failures, count = {}, 0
local current

local function check(ok, what)
    if not ok then failures[#failures + 1] = current .. ": " .. what end
end

local function dropped() return sim.showing("Dropped %- returns in") end

-- The addon reports its own errors in chat instead of raising them.
local function noErrors()
    for _, line in ipairs(sim.printed) do
        if line:lower():find("error") or line:find("failed to start") or line:find("couldn't") then
            check(false, "addon reported: " .. line)
        end
    end
end

local friend = { name = "Cheat", surname = "Jump", side = "friend", inRaid = true }
local friend2 = { name = "Isaac", surname = "Braums", side = "friend", inRaid = true }
local enemy = { name = "Hella", surname = "Slick", side = "enemy" }
local hiddenSide = { name = "Bella", surname = "Lefay", side = "hidden" }

local function say(msg) sim.fire("CHAT_MSG_BG_SYSTEM_NEUTRAL", msg) end

-- The unit a macro line acts on, going through its conditions the way the
-- game does when the button is pressed.
local function aimsAt(line)
    for unit, cond in (line or ""):gmatch("%[@(%w+),?(%a*)%]") do
        local u = sim.units[unit]
        if u and (cond == "" or cond == "exists" or (cond == "harm" and u.side == "enemy")
            or (cond == "help" and u.side == "friend")) then return unit end
    end
end

local function scenario(name, fn)
    current = name
    count = count + 1
    -- time() counts whole seconds: start just past one, so what an earlier scenario
    -- took doesn't move the clocks checked in this one.
    sim.time = math.ceil(sim.time) + 0.1
    -- A clean match: nobody carrying, flags at base.
    sim.setCarrier(1, nil)
    sim.setCarrier(2, nil)
    say("The flags are now placed at their bases.")
    sim.run(1)
    sim.printed = {}
    local ok, err = pcall(fn)
    if not ok then failures[#failures + 1] = name .. ": crashed: " .. tostring(err) end
    noErrors()
end

local GK = sim.load(dir)
current = "loading the addon"
sim.run(8) -- long enough for every module's first updates
noErrors()

scenario("a dropped flag counts down from 12 and then clears", function()
    say("The Alliance Flag was picked up by Cheat Jump!")
    sim.setCarrier(1, friend)
    sim.run(2)
    check(not dropped(), "showed Dropped while the flag was carried")
    sim.setCarrier(1, nil)
    say("The Alliance Flag was dropped by Cheat Jump!")
    sim.run(0.5)
    local text = dropped()
    check(text ~= nil, "no countdown after a real drop")
    check(text and text:find("returns in 12") ~= nil, "countdown did not start at 12, got: " .. tostring(text))
    sim.run(6)
    check(dropped() and dropped():find("returns in 6") ~= nil, "countdown not at 6 after six seconds, got: " .. tostring(dropped()))
    sim.run(7)
    check(not dropped(), "countdown still showing after it ran out")
end)

scenario("a drop seen only through the carrier slots still counts down", function()
    sim.setCarrier(1, friend)
    sim.run(2)
    sim.setCarrier(1, nil)
    sim.run(2)
    check(dropped() ~= nil, "no countdown after the carrier slot emptied")
end)

scenario("a pickup cancels the countdown", function()
    sim.setCarrier(1, friend)
    sim.run(2)
    sim.setCarrier(1, nil)
    say("The Alliance Flag was dropped by Cheat Jump!")
    sim.run(2)
    check(dropped() ~= nil, "no countdown after the drop")
    sim.setCarrier(1, friend2)
    say("The Alliance Flag was picked up by Isaac Braums!")
    sim.run(1)
    check(not dropped(), "countdown kept running after a teammate picked the flag up")
end)

scenario("a hand-off to a carrier whose side is hidden is not a drop", function()
    -- 18 Nov: both flags carried, the new carrier's team unreadable.
    sim.setCarrier(1, enemy)
    sim.setCarrier(2, friend)
    sim.run(2)
    sim.setCarrier(2, nil)
    sim.run(0.4)
    sim.setCarrier(2, hiddenSide)
    for _ = 1, 30 do
        sim.run(0.2)
        check(not dropped(), "showed Dropped with both flags carried")
        if dropped() then break end
    end
end)

scenario("no countdown while both of the game's carrier frames are showing", function()
    -- The slots can read as empty to addons while the game still shows two carriers.
    sim.setCarrier(1, enemy)
    sim.setCarrier(2, friend)
    sim.run(2)
    say("The Alliance Flag was dropped by Cheat Jump!")
    sim.units.arena1, sim.units.arena2 = nil, nil -- hidden from the addon, frames still shown
    sim.run(3)
    check(not dropped(), "showed Dropped while two carrier frames were on screen")
end)

scenario("the enemy carrier keys find the carrier when pressed, so a pickup during combat is not missed", function()
    -- Buttons can't be changed in combat, and the enemy carrier is not
    -- always in the first slot: it was the second in every match recorded.
    local name = WSGForeverFCHorde -- the Horde flag is ours, so its carrier is the enemy
    local function all(unit, when)
        check(aimsAt(WSGForeverBindTargetEFC:GetAttribute("macrotext")) == unit, "target key wrong " .. when)
        check(aimsAt(WSGForeverBindPingEFC:GetAttribute("macrotext")) == unit, "ping key wrong " .. when)
        for i = 1, 3 do
            check(name:GetAttribute("type" .. i) == "macro" and aimsAt(name:GetAttribute("macrotext" .. i)) == unit,
                "click " .. i .. " on the enemy carrier's name wrong " .. when)
        end
    end
    sim.inCombat = true
    sim.setCarrier(2, enemy)
    sim.fire("ARENA_OPPONENT_UPDATE")
    sim.run(1)
    all("arena2", "after a pickup in combat")
    sim.setCarrier(1, friend)
    sim.fire("ARENA_OPPONENT_UPDATE")
    sim.run(1)
    all("arena2", "with our own carrier in the first slot")
    check(name:GetAttribute("macrotext1"):find("^/target %[") and name:GetAttribute("macrotext2"):find("^/focus %[")
        and name:GetAttribute("macrotext3"):find("^/ping %[.* attack$"), "left, right and middle click should target, focus and ping")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    -- Where the conditions can't tell (nobody attackable), the last slot the
    -- enemy carrier was seen in is used, not our own carrier's.
    sim.setCarrier(2, { name = "Hella", surname = "Slick", side = "hidden" })
    sim.run(1)
    all("arena2", "when the carriers' sides can't be read")
    sim.setCarrier(2, nil)
    sim.run(1)
    all(nil, "with only our own carrier out")
end)

scenario("a carrier the game puts on the wrong side for a moment does not take the other's place", function()
    sim.setCarrier(2, enemy)
    sim.run(2)
    check(GK.GetEFC() == "Hella-Slick", "enemy carrier not found: " .. tostring(GK.GetEFC()))
    -- Our carrier picks up and is reported as an enemy; being in our raid says otherwise.
    sim.setCarrier(1, { name = "Cheat", surname = "Jump", side = "enemy", inRaid = true })
    sim.run(1)
    check(GK.GetEFC() == "Hella-Slick", "our own carrier was shown as the enemy's: " .. tostring(GK.GetEFC()))
    check(GK.GetOurFC() == "Cheat-Jump", "our carrier not found: " .. tostring(GK.GetOurFC()))
    -- The other way round: the enemy carrier reported as a friend.
    sim.setCarrier(1, friend)
    sim.setCarrier(2, { name = "Hella", surname = "Slick", side = "friend" })
    sim.run(1)
    check(GK.GetEFC() == "Hella-Slick" and GK.GetOurFC() == "Cheat-Jump", "an enemy carrier reported as a friend swapped the names")
    -- Both on one side and nothing to tell them apart: what was known stands.
    sim.setCarrier(1, { name = "Cheat", surname = "Jump", side = "enemy" })
    sim.setCarrier(2, enemy)
    sim.run(1)
    check(GK.GetEFC() == "Hella-Slick" and GK.GetOurFC() == "Cheat-Jump", "two carriers on one side should change nothing")
    check(not dropped(), "showed Dropped while both flags were carried")
    -- One of ours alone and misreported is still ours.
    sim.setCarrier(2, nil)
    sim.setCarrier(1, { name = "Cheat", surname = "Jump", side = "enemy", inRaid = true })
    sim.run(1)
    check(GK.GetOurFC() == "Cheat-Jump", "a lone carrier from our raid was taken for an enemy")
end)

scenario("a capture starts the spawn timer, not a drop countdown", function()
    sim.setCarrier(1, friend)
    sim.run(2)
    sim.setCarrier(1, nil)
    say("Cheat Jump captured the Alliance flag!")
    sim.run(2)
    check(not dropped(), "showed Dropped after a capture")
    check(sim.showing("Flags spawn in") ~= nil, "no flag spawn countdown after a capture")
    sim.run(13)
    check(not sim.showing("Flags spawn in"), "spawn countdown still showing after 12 seconds")
end)

scenario("a returned flag clears the countdown", function()
    sim.setCarrier(1, friend)
    sim.run(2)
    sim.setCarrier(1, nil)
    say("The Alliance Flag was dropped by Cheat Jump!")
    sim.run(2)
    say("The Alliance Flag was returned to its base by Hella Slick!")
    sim.run(0.5)
    check(not dropped(), "countdown kept running after the flag was returned")
end)

scenario("every command and the settings window run without errors", function()
    local slash = SlashCmdList.WSGFOREVER
    slash("")
    check(sim.showing("Carrier health and drop timer") ~= nil, "plain /fc did not open the settings window")
    check(sim.showing("^version 0%.6%.0$") ~= nil, "version not shown in the window")
    slash("options")
    check(sim.showing("Carrier health and drop timer") == nil, "/fc options did not close the open window")
    sim.printed = {}
    slash("help")
    local help = table.concat(sim.printed, " | ")
    check(help:find("/fc history") and help:find("/fc scale") and help:find("/fc bar") and not help:find("/fc enemies"), "help text wrong: " .. help)
    local before = GK.db.enemies
    slash("enemies")
    check(GK.db.enemies ~= before, "an unlisted feature command stopped working")
    slash("enemies")
    for _, cmd in ipairs({ "help", "test", "test", "unlock", "lock", "scale", "scale map 130", "scale callouts 110",
        "options", "options", "minimap", "minimap", "debug", "reset", "callouts", "callouts", "carriers", "carriers",
        "fcnames", "fcnames", "lowalert", "lowalert", "fcicon", "fcicon", "rez", "rez",
        "enemies", "enemies", "assist", "assist", "bgmap", "bgmap" }) do
        slash(cmd)
        sim.run(0.3)
    end
    for _, line in ipairs(sim.printed) do
        if line:find("attempt to") or line:find("%.lua:%d+") then check(false, "command raised: " .. line) end
    end
    sim.printed = {} -- help text mentions no errors; the check above is the real one
end)

scenario("ending the preview also locks the frames, so nothing is left on screen", function()
    local slash = SlashCmdList.WSGFOREVER
    -- In a city, where the frames only show for the preview or for moving.
    sim.zone, sim.instanceType, sim.instanceID = "Orgrimmar", "none", 1
    sim.fire("ZONE_CHANGED_NEW_AREA")
    check(not WSGForeverCallouts:IsShown(), "the callout bar should be hidden in a city")
    slash("test")
    slash("unlock")
    check(WSGForeverCallouts:IsShown(), "the callout bar should show while previewing")
    sim.printed = {}
    slash("test")
    check(GK.db.locked == true and not GK.testMode, "ending the preview left the frames unlocked")
    check(not WSGForeverCallouts:IsShown() and not WSGForeverEnemies:IsShown(), "frames still showing after the preview ended")
    check(table.concat(sim.printed, " "):find("Preview off, frames locked") ~= nil, "it should say the frames were locked too")
    -- In combat the frames cannot change; they lock when the fight ends.
    slash("test")
    slash("unlock")
    sim.inCombat = true
    slash("test")
    check(GK.db.locked == false, "frames cannot lock in combat")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    check(GK.db.locked == true and not WSGForeverCallouts:IsShown(), "frames did not lock once combat ended")
    -- Turning the preview on leaves the lock alone.
    slash("test")
    check(GK.db.locked == true and GK.testMode, "starting the preview should not unlock")
    slash("test")
    sim.zone, sim.instanceType, sim.instanceID = nil, nil, nil
    sim.fire("ZONE_CHANGED_NEW_AREA")
    sim.printed = {}
end)

scenario("/fc hide takes everything off the screen in battlegrounds, and the timers are right when it comes back", function()
    local slash = SlashCmdList.WSGFOREVER
    local frames = { WSGForeverCallouts, WSGForeverEnemies, WSGForeverFlagSpawn, WSGForeverEFCLow }
    local function all(on, when)
        for _, f in ipairs(frames) do check(f:IsShown() == on, f:GetName() .. " wrong " .. when) end
        check(WSGForeverRezTimer:GetAlpha() == (on and 1 or 0), "rez timer wrong " .. when)
    end
    all(true, "at the start")
    slash("hide")
    all(false, "after /fc hide")
    -- The flags are still followed.
    sim.setCarrier(1, friend)
    sim.run(2)
    sim.setCarrier(1, nil)
    say("The Alliance Flag was dropped by Cheat Jump!")
    sim.run(4)
    check(not dropped(), "the drop countdown shows while hidden")
    slash("hide")
    all(true, "after /fc hide again")
    sim.run(0.5)
    check(dropped() and dropped():find("returns in 8") ~= nil, "countdown wrong after coming back: " .. tostring(dropped()))
    -- In combat it waits for the fight to end.
    sim.inCombat = true
    slash("hide")
    check(WSGForeverCallouts:IsShown(), "frames cannot hide in combat")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    all(false, "once combat ended")
    -- The preview still shows everything.
    slash("test")
    all(true, "in the preview")
    slash("test")
    all(false, "after the preview")
    slash("hide")
    all(true, "at the end")
    sim.printed = {}
end)

-- Match history ----------------------------------------------------------------

local function myRow(extra)
    local row = { name = "Test-Player", classToken = "PRIEST", faction = 0, killingBlows = 4, honorableKills = 21,
        deaths = 3, honorGained = 187, damageDone = 9000, healingDone = 42000,
        stats = { { pvpStatValue = 1 }, { pvpStatValue = 2 } } }
    for k, v in pairs(extra or {}) do row[k] = v end
    return row
end

local function newMatch()
    wipe(GK.db.playing) -- whatever the last scenario was in, it wasn't left early
    sim.instanceType, sim.winner = "none", nil
    sim.fire("PLAYER_ENTERING_WORLD")
    sim.instanceType = "pvp"
    sim.fire("PLAYER_ENTERING_WORLD")
end

scenario("a finished match is recorded once, with your scoreboard line", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { { name = "Someone-Else", classToken = "WARRIOR", faction = 1 }, myRow() }
    sim.winner = 0 -- Horde, the player's side
    sim.fire("PVP_MATCH_COMPLETE", 0, 754)
    sim.run(2)
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    local m = GK.db.matches[1]
    check(#GK.db.matches == 1, "expected 1 record, got " .. #GK.db.matches)
    check(m and m.result == "win", "result should be a win, got " .. tostring(m and m.result))
    check(m and m.kills == 4 and m.deaths == 3 and m.honor == 187, "scoreboard numbers not stored")
    check(m and m.caps == 1 and m.returns == 2, "captures and returns not stored")
    check(m and m.seconds == 754, "match length not stored, got " .. tostring(m and m.seconds))
    check(m and m.map == "Warsong Gulch", "battleground name not stored")
    sim.printed = {}
end)

scenario("the next match is a new record, and a loss reads as a loss", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow() }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE") -- clients without the match-complete event
    newMatch()
    sim.scores = { myRow({ killingBlows = 0 }) }
    sim.winner = 1
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#GK.db.matches == 2, "expected 2 records, got " .. #GK.db.matches)
    check(GK.db.matches[1].result == "loss" and GK.db.matches[2].result == "win", "newest should be the loss")
    sim.printed = {}
end)

scenario("going straight from one battleground into the next records both", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow() }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    sim.winner, sim.zone, sim.instanceID = nil, "Arathi Basin", 529
    sim.fire("PLAYER_ENTERING_WORLD", false, false)
    sim.winner = 1
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    sim.zone, sim.instanceID = nil, nil
    check(#GK.db.matches == 2, "expected 2 records, got " .. #GK.db.matches)
    check(GK.db.matches[1].map == "Arathi Basin", "the newest should be Arathi Basin")
    newMatch()
    sim.printed = {}
end)

scenario("a battleground left before it ends is counted, one that ended is not", function()
    wipe(GK.db.matches)
    local list = GK.db.matches
    local function load(where, login, reload)
        sim.instanceType = where
        sim.fire("PLAYER_ENTERING_WORLD", login or false, reload or false)
    end
    newMatch()
    load("pvp", false, true)
    check(#list == 0, "a reload counted as leaving")
    load("pvp", true, false)
    check(#list == 0, "logging back into the match counted as leaving")
    sim.run(60)
    load("none")
    check(#list == 1 and list[1].result == "left" and list[1].map == "Warsong Gulch" and list[1].who == "Test-Player",
        "leaving was not recorded")
    load("none")
    check(#list == 1, "the next loading screen counted it again")
    -- logged out inside, back in the world
    newMatch()
    load("none", true, false)
    check(#list == 2 and list[1].result == "left" and list[1].seconds == nil, "logging out of a match was not counted")
    -- straight into another battleground
    newMatch()
    load("pvp")
    check(#list == 3, "leaving for another battleground was not counted")
    -- finished, then left, also before the result is saved
    sim.scores = { myRow() }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    load("none")
    check(#list == 4 and list[1].result == "win", "a finished match counted as left")
    newMatch()
    sim.winner = 0
    sim.fire("PVP_MATCH_COMPLETE", 0, 754)
    load("none")
    check(#list == 4, "leaving on the results screen counted as leaving early")
    sim.run(2)
    wipe(list)
    -- the totals: a match you left is not part of the win rate
    list[1] = { at = 300, map = "Warsong Gulch", result = "left", who = "Test-Player" }
    list[2] = { at = 200, map = "Warsong Gulch", result = "win", who = "Test-Player" }
    list[3] = { at = 100, map = "Warsong Gulch", result = "left", who = "Other-Player" }
    SlashCmdList.WSGFOREVER("history")
    check(sim.showing("2 matches") and sim.showing("1 left") and sim.showing("100%% win rate"), "totals wrong with a match left")
    SlashCmdList.WSGFOREVER("history")
    -- nothing with recording off
    wipe(list)
    GK.db.history = false
    newMatch()
    load("none")
    GK.db.history = true
    load("none")
    check(#list == 0, "recorded leaving with recording turned off")
    newMatch()
    sim.scores, sim.printed = {}, {}
end)

scenario("numbers the game hides are left blank, not a crash", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow({ killingBlows = sim.SECRET, honorGained = sim.SECRET, stats = sim.SECRET }) }
    sim.winner = 1
    sim.fire("PVP_MATCH_COMPLETE", 1, sim.SECRET)
    sim.run(2)
    local m = GK.db.matches[1]
    check(m ~= nil, "no record saved")
    check(m and m.kills == nil and m.honor == nil and m.deaths == 3, "hidden values should be blank, readable ones kept")
    sim.printed = {}
end)

scenario("nothing is recorded while a match is still running, or with recording off", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow() }
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#GK.db.matches == 0, "recorded a match with no winner yet")
    GK.db.history = false
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#GK.db.matches == 0, "recorded with recording turned off")
    GK.db.history = true
end)

scenario("the history tab opens, shows the totals, and switches with the settings tab", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow() }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    sim.printed = {}
    SlashCmdList.WSGFOREVER("history")
    check(sim.showing("1 matches") ~= nil and sim.showing("1 won") ~= nil, "summary line missing")
    check(sim.showing("Warsong Gulch") ~= nil, "match row missing")
    check(sim.showing("Carrier health and drop timer") == nil, "settings tab still showing behind the history tab")
    check(sim.showing("bad girls club") == nil, "the guild line belongs on the settings tab only")
    -- the settings tab hides the history, and /fc history again closes the window
    SlashCmdList.WSGFOREVER("options")
    check(sim.showing("1 won") == nil and sim.showing("Carrier health and drop timer") ~= nil, "switching to the settings tab failed")
    check(sim.showing("made with love, by .*<bad girls club>") ~= nil, "the guild line is missing from the settings tab")
    SlashCmdList.WSGFOREVER("history")
    SlashCmdList.WSGFOREVER("history")
    check(sim.showing("1 won") == nil and sim.showing("Carrier health and drop timer") == nil, "window did not close")
    sim.instanceType, sim.winner, sim.scores = "pvp", nil, {}
end)

scenario("the history, its totals and Clear history are for the character you are on", function()
    wipe(GK.db.matches)
    local list = GK.db.matches
    list[1] = { at = 400, map = "Warsong Gulch", result = "loss", who = "Other-Player", honor = 50 }
    list[2] = { at = 300, map = "Warsong Gulch", result = "win", who = "Test-Player", honor = 10 }
    list[3] = { at = 200, map = "Warsong Gulch", result = "loss", who = "Other-Player", honor = 50 }
    sim.instanceType = "none"
    SlashCmdList.WSGFOREVER("history")
    check(sim.showing("1 matches") and sim.showing("1 won") and sim.showing("0 lost") and sim.showing("100%% win rate")
        and sim.showing("10 honor"), "totals include another character's matches")
    local views = GK.modules.History.views
    local v = views[#views]
    check(v.hovers[1].match == list[2] and not v.hovers[2]:IsShown(), "another character's matches are in the list")
    -- "All characters" lists and counts everyone's, and the tooltip says whose
    check(sim.showing("All characters") ~= nil, "the All characters box is missing")
    local tick = v.all:GetScript("OnClick")
    v.clear:GetScript("OnClick")(v.clear)
    tick(v.all)
    check(not v.clear.armed, "ticking the box should take back a half-given yes to clearing")
    check(sim.showing("3 matches") and sim.showing("1 won") and sim.showing("2 lost") and v.hovers[1].match == list[1]
        and v.hovers[3]:IsShown(), "All characters should list everyone's matches")
    v.hovers[1]:GetScript("OnEnter")(v.hovers[1])
    check(table.concat(sim.tip, " / "):find("Played by Other%-Player") ~= nil, "the tooltip should say who played")
    tick(v.all)
    check(sim.showing("1 matches") ~= nil and GK.db.historyAll == false, "unticking should go back to your own")
    -- clearing asks twice, and leaves the other character's matches alone
    for _ = 1, 2 do v.clear:GetScript("OnClick")(v.clear) end
    check(#list == 2 and list[1].who == "Other-Player" and list[2].who == "Other-Player", "clearing should only drop your own matches")
    check(sim.showing("No matches recorded on this character yet") ~= nil, "empty list message missing")
    -- with everyone listed, it clears everyone's
    tick(v.all)
    for _ = 1, 2 do v.clear:GetScript("OnClick")(v.clear) end
    check(#list == 0 and sim.showing("No matches recorded yet") ~= nil, "clearing with All characters ticked should clear them all")
    tick(v.all)
    SlashCmdList.WSGFOREVER("history")
    -- the limit is per character: a full list on one keeps the other's older match
    wipe(list)
    for i = 1, 300 do list[i] = { at = 1000 - i, map = "Warsong Gulch", result = "win", who = "Test-Player" } end
    list[301] = { at = 1, map = "Warsong Gulch", result = "win", who = "Other-Player" }
    newMatch()
    sim.scores = { myRow() }
    sim.winner = 1
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#list == 301 and list[1].result == "loss" and list[300].at == 701 and list[301].who == "Other-Player",
        "the limit should drop your own oldest match, not another character's")
    wipe(list)
    sim.printed = {}
    sim.instanceType, sim.winner, sim.scores = "pvp", nil, {}
end)

scenario("queue pop: nothing while queued, a countdown when it pops, sound only if turned on", function()
    sim.instanceType, sim.zone = "none", "Orgrimmar"
    sim.fire("PLAYER_ENTERING_WORLD")
    sim.sounds = {}
    sim.queue[1] = { "queued", "Warsong Gulch" }
    sim.run(0.5)
    check(not WSGForeverQueue:IsShown() and #sim.sounds == 0, "nothing should show or sound while just queued")
    PVPReadyDialog = CreateFrame("Frame") -- the game's own pop window, open
    sim.queue[1] = { "confirm", "Warsong Gulch", 85 }
    sim.run(0.5)
    check(WSGForeverQueue:IsShown() and sim.showing("is ready: |cff4fff4f1:25|r$") ~= nil, "countdown to enter wrong")
    local _, anchor = WSGForeverQueue:GetPoint()
    check(WSGForeverQueue.anchoredTo == PVPReadyDialog, "countdown should sit under the game's pop window")
    PVPReadyDialog = nil
    check(#sim.sounds == 0, "the pop sound is off by default")
    sim.queue[1] = nil
    sim.run(0.5)
    check(not WSGForeverQueue:IsShown(), "countdown should clear")
    -- with the sound on: one ding on the pop, three more at five seconds, once
    GK.db.queueSound = true
    sim.queue[1] = { "confirm", "Warsong Gulch", 85 }
    sim.fire("UPDATE_BATTLEFIELD_STATUS")
    sim.fire("UPDATE_BATTLEFIELD_STATUS")
    check(#sim.sounds == 1 and sim.sounds[1].channel == "Master", "expected one ding on the master channel, got " .. #sim.sounds)
    sim.queue[1][3] = 4.2
    sim.run(2)
    check(#sim.sounds == 4 and sim.showing("|cffff4f4f0:05|r$") ~= nil, "expected three warning dings and a red countdown, got " .. #sim.sounds)
    sim.run(2)
    check(#sim.sounds == 4, "the warning should play only once")
    GK.db.queueSound = false
    sim.queue[1] = nil
    sim.run(0.5)
    sim.instanceType, sim.zone = "pvp", nil
    sim.fire("PLAYER_ENTERING_WORLD")
    sim.printed = {}
end)

-- The time on the scoreboard's Time Elapsed tab: whole minutes as it stands,
-- or to the second as it reads with the mouse over it.
local function timeTabs(script)
    for _, name in ipairs({ "WSGForeverPVPMatchScoreboardTime", "WSGForeverPVPMatchResultsTime" }) do
        local tab = _G[name]
        if tab and tab:IsVisible() and tab.scripts[script] then tab.scripts[script](tab) end
    end
end
local function minutes()
    local line = sim.showing("Time Elapsed")
    return line and line:match("^Time Elapsed: (.+)$")
end
local function clock()
    timeTabs("OnEnter")
    local value = minutes()
    timeTabs("OnLeave")
    return value
end

scenario("the match time counts from the gates opening", function()
    GK.db.gateWait = nil
    PVPMatchScoreboard = CreateFrame("Frame", "PVPMatchScoreboard")
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    newMatch()
    sim.runTimeMs = 30000 -- half a minute in, still behind the gates
    sim.run(1)
    check(clock() == "0:00", "timer should read 0:00 behind the gates")
    sim.runTimeMs = 120000
    say("Let the battle for Warsong Gulch begin!")
    sim.runTimeMs = 600000 -- whatever the game's own count says from here on
    sim.run(65.5)
    check(clock() == "1:05", "timer should count from the gates opening")
    -- a reload mid-match keeps the start
    sim.fire("PLAYER_ENTERING_WORLD")
    sim.run(1)
    check(clock() == "1:06", "timer lost its start on a reload")
    -- joining a match already under way: the game's count less the measured wait
    newMatch()
    sim.runTimeMs = 420000
    sim.run(1)
    check(clock() == "5:00", "a late join should take the gate wait off the game's count")
    -- the game's own countdown also sets the start, ahead of time; the chat line then changes nothing
    newMatch()
    sim.runTimeMs = 90000
    sim.fire("START_TIMER", 1, 30, 120)
    sim.run(10)
    check(clock() == "0:00", "timer should wait out the game's countdown")
    sim.run(20)
    say("Let the battle for Warsong Gulch begin!")
    sim.run(40.5)
    check(clock() == "0:40", "timer should start when the game's countdown ends, got " .. tostring(clock()))
    newMatch()
    sim.runTimeMs = 420000
    -- the Preparation buff coming off is a start signal too
    newMatch()
    sim.runTimeMs = 120000 -- the same two-minute wait as measured above
    C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return sim.preparing and id == 44521 and { spellId = id } or nil end }
    sim.preparing = true
    sim.run(5)
    check(clock() == "0:00", "timer should read 0:00 while Preparation is up")
    sim.preparing = false
    sim.run(20.5)
    check(clock() == "0:20", "timer should start when Preparation comes off, got " .. tostring(clock()))
    C_UnitAuras = nil
    newMatch()
    sim.runTimeMs = 420000
    -- where the game reports the match's own duration, that wins: zero while waiting, exact on a late join
    C_PvP.GetActiveMatchState = function() return sim.matchState end
    C_PvP.GetActiveMatchDuration = function() return sim.matchSeconds end
    sim.matchState, sim.matchSeconds = 2, 0
    sim.run(1)
    check(clock() == "0:00", "timer should read 0:00 while the game says the match is waiting to start")
    sim.matchState, sim.matchSeconds = 3, 95
    sim.run(1)
    check(clock() == "1:35", "timer should show the game's own match duration")
    sim.matchSeconds = sim.SECRET -- hidden from addons: fall back to our own signals
    sim.run(1)
    check(clock() == "5:00", "a hidden duration should fall back, got " .. tostring(clock()))
    C_PvP.GetActiveMatchState, C_PvP.GetActiveMatchDuration = nil, nil
    -- a long match shows hours
    sim.runTimeMs = 3845000
    sim.run(1)
    check(clock() == "1:02:05", "timer should show hours past sixty minutes")
    -- no count from the game at all: time since zoning in
    sim.runTimeMs = nil
    newMatch()
    sim.run(65.5)
    check(clock() == "1:05", "without the game's count it should time from zoning in")
    PVPMatchScoreboard:Hide()
    PVPMatchScoreboard = nil
    GK.db.gateWait = nil
    sim.printed = {}
end)

scenario("the scoreboard gets its Time Elapsed line back, and it stops when the match ends", function()
    GK.db.gateWait = nil
    wipe(GK.db.matches)
    newMatch()
    sim.runTimeMs = 120000
    say("Let the battle for Warsong Gulch begin!")
    sim.runTimeMs = nil
    -- the game loads its scoreboard the first time it is opened
    check(sim.showing("Time Elapsed") == nil, "a Time Elapsed line with no scoreboard")
    PVPMatchScoreboard = CreateFrame("Frame", "PVPMatchScoreboard")
    PVPMatchResults = CreateFrame("Frame", "PVPMatchResults")
    PVPMatchResults:Hide()
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    sim.run(65.5)
    check(sim.showing("^Time Elapsed: 1 Min$") ~= nil, "scoreboard should read 1 Min, got " .. tostring(sim.showing("Time Elapsed")))
    -- the mouse over it: to the second, still counting, and back to minutes when it leaves; the tab never changes size
    local tabFrame = WSGForeverPVPMatchScoreboardTime
    local width = tabFrame:GetWidth()
    timeTabs("OnEnter")
    check(minutes() == "1:05", "under the mouse it should read 1:05, got " .. tostring(minutes()))
    check(tabFrame:GetWidth() == width, "the tab changed size under the mouse")
    sim.run(1)
    check(minutes() == "1:06", "under the mouse it should keep counting, got " .. tostring(minutes()))
    timeTabs("OnLeave")
    check(minutes() == "1 Min", "it should go back to minutes when the mouse leaves, got " .. tostring(minutes()))
    -- closing the scoreboard under the mouse: back to minutes the next time it opens
    timeTabs("OnEnter")
    tabFrame.scripts.OnHide(tabFrame)
    check(minutes() == "1 Min", "it stayed on seconds after closing under the mouse, got " .. tostring(minutes()))
    -- ten minutes in, with one more digit: still the same size
    GK.db.matchStart.at = GK.db.matchStart.at - 600
    sim.run(1)
    check(minutes() == "11 Min", "expected 11 Min, got " .. tostring(minutes()))
    check(tabFrame:GetWidth() == width, "the tab changed size going into double digits")
    GK.db.matchStart.at = GK.db.matchStart.at + 600
    sim.run(1)
    -- loading again, or another event, does not add a second line
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    sim.fire("PLAYER_ENTERING_WORLD")
    local lines = 0
    for _, t in ipairs(sim.texts()) do if t:find("Time Elapsed") then lines = lines + 1 end end
    check(lines == 1, "expected one Time Elapsed line, found " .. lines)
    -- closed: nothing on screen
    PVPMatchScoreboard:Hide()
    check(sim.showing("Time Elapsed") == nil, "the line outlived the scoreboard")
    -- the match ends and the results window opens: the time stands still
    sim.run(54)
    sim.winner = 1
    PVPMatchResults:Show()
    sim.run(1)
    local ended = clock()
    check(minutes() == "2 Min" and ended ~= nil and ended:find("^2:0%d$") ~= nil, "results window should show the match length, got " .. tostring(ended))
    sim.run(40)
    check(clock() == ended, "the time kept running after the match ended")
    -- turned off, the line goes
    SlashCmdList.WSGFOREVER("timer")
    sim.run(1)
    check(sim.showing("Time Elapsed") == nil, "the line stayed after being turned off")
    SlashCmdList.WSGFOREVER("timer")
    sim.run(1)
    check(clock() == ended, "the line did not come back when turned on again")
    -- the next match starts from nothing
    sim.winner = nil
    newMatch()
    sim.run(1)
    check(minutes() == "0 Min" and (clock() or ""):find("^0:0%d$") ~= nil, "a new match should start its own count, got " .. tostring(clock()))
    PVPMatchResults:Hide()
    PVPMatchScoreboard, PVPMatchResults = nil, nil
    wipe(GK.db.matches)
    GK.db.gateWait = nil
    sim.printed = {}
end)

scenario("the Time Elapsed tab borrows the looks of the scoreboard's own tabs, or falls back to a plain plate", function()
    -- A tab built the way the game builds them: three pieces, the middle one pinned between the ends.
    local function piece(atlas, points)
        return { GetObjectType = function() return "Texture" end, GetAtlas = function() return atlas end,
            GetSize = function() return 35, 36 end, GetNumPoints = function() return #points end,
            GetPoint = function(_, i) return unpack(points[i]) end }
    end
    local function board(name, tab)
        local b = CreateFrame("Frame", name)
        b.Tab3 = tab
        return b
    end
    local function body(b) return _G["WSGForever" .. b.name .. "Time"] end
    local function atlases(b)
        local found = {}
        for _, r in ipairs(body(b).regions) do
            if r.kind == "Texture" and r.shown and r.atlas then found[r.atlas] = r end
        end
        return found
    end
    newMatch()
    local tab = CreateFrame("Frame")
    tab.Left = piece("tab-left", { { "TOPLEFT", tab, "TOPLEFT", -3, 0 } })
    tab.Right = piece("tab-right", { { "TOPRIGHT", tab, "TOPRIGHT", 7, 0 } })
    tab.Middle = piece("tab-center", { { "TOPLEFT", tab.Left, "TOPRIGHT", 0, 0 }, { "TOPRIGHT", tab.Right, "TOPLEFT", 0, 0 } })
    PVPMatchScoreboard = board("PVPMatchScoreboard", tab)
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    sim.run(1)
    local art = atlases(PVPMatchScoreboard)
    check(art["tab-left"] and art["tab-right"] and art["tab-center"], "the three pieces of the tab were not copied")
    check(art["tab-left"] and art["tab-left"].anchoredTo == body(PVPMatchScoreboard), "the end piece should be pinned to our own frame")
    check(art["tab-center"] and art["tab-center"].anchoredTo == art["tab-right"], "the middle piece should be pinned between our own end pieces")
    check(sim.showing("Time Elapsed") ~= nil, "no time on the copied tab")
    PVPMatchScoreboard:Hide()
    -- a tab built some other way: nothing half-drawn, the plain plate instead, and no error
    local odd = CreateFrame("Frame")
    odd.Left = piece("tab-left", { { "TOPLEFT", odd, "TOPLEFT", -3, 0 } })
    PVPMatchScoreboard = board("PVPMatchScoreboard", odd)
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    sim.run(1)
    check(next(atlases(PVPMatchScoreboard)) == nil, "pieces of a tab we could not copy were left showing")
    check(sim.showing("Time Elapsed") ~= nil, "no time on the plain plate")
    PVPMatchScoreboard:Hide()
    PVPMatchScoreboard = nil
    sim.printed = {}
end)

scenario("the scoreboard's team tabs don't empty the enemy list or cut a team from the history", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow(), { name = "Amy Ally", classToken = "PRIEST", faction = 1, killingBlows = 2 },
        { name = "Zed Ally", classToken = "WARRIOR", faction = 1, killingBlows = 1 } }
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(WSGForeverEnemy1:IsShown() and WSGForeverEnemy2:IsShown(), "enemy rows missing to begin with")
    -- the player clicks the Horde tab and closes the scoreboard: we put it back on All
    SetBattlefieldScoreFaction(0)
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(sim.scoreFilter == -1 and WSGForeverEnemy1:IsShown() and WSGForeverEnemy2:IsShown(), "enemy rows lost after the Horde tab")
    -- with the scoreboard still open their tab is left alone, and the list is kept as it was
    PVPMatchScoreboard = CreateFrame("Frame")
    SetBattlefieldScoreFaction(0)
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(sim.scoreFilter == 0, "changed the player's tab while they were looking at it")
    check(WSGForeverEnemy1:IsShown() and WSGForeverEnemy2:IsShown(), "enemy rows lost while the scoreboard was open")
    -- the match ends like that: saved now, and completed when both teams are back
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    local m = GK.db.matches[1]
    check(m and m.partial and m.kills == 4, "match should be saved as incomplete with your own line")
    PVPMatchScoreboard:Hide()
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(not m.partial and m.teams and #m.teams.theirs == 2 and #m.teams.mine == 1, "match not completed once both teams were back")
    PVPMatchScoreboard = nil
    sim.printed = {}
    sim.instanceType, sim.winner, sim.scores = "pvp", nil, {}
end)

scenario("the scoreboard shows names in class colours, your row in gold and both teams' class counts", function()
    -- The game's own row code, which paints everything by team each time.
    local function region() return { SetVertexColor = function(self, ...) self.color = { ... } end } end
    PVPCellNameMixin = { Populate = function(cell) cell.text:SetVertexColor("team") end }
    PVPRowMixin = { Populate = function(row) for _, t in pairs(row.Backgrounds) do t:SetVertexColor("team") end end }
    PVPMatchScoreboard = CreateFrame("Frame", "PVPMatchScoreboard")
    CLASS_ICON_TCOORDS.PRIEST, CLASS_ICON_TCOORDS.WARRIOR = { 0, 1, 0, 1 }, { 0, 1, 0, 1 }
    newMatch()
    sim.fire("ADDON_LOADED", "Blizzard_PVPMatch")
    sim.fire("ADDON_LOADED", "Another_AddOn") -- must not hook twice or add a second set
    -- As in a running match: the numbers and the GUID are hidden, who and what class is not.
    local function row(name, classToken, faction)
        return { name = name, classToken = classToken, faction = faction, guid = sim.SECRET,
            killingBlows = sim.SECRET, deaths = sim.SECRET, damageDone = sim.SECRET, healingDone = sim.SECRET }
    end
    local function draw(data)
        local cell, line = { text = region() }, { Backgrounds = { region(), region(), region() } }
        PVPCellNameMixin.Populate(cell, data, 1)
        PVPRowMixin.Populate(line, data, 1)
        return cell.text.color, line.Backgrounds[1].color, line.Backgrounds[3].color
    end
    local me, ally = row("Test-Player", "WARRIOR", 0), row("Amy Ally", "PRIEST", 1)
    local name, left, middle = draw(me)
    check(name[1] == 0.78 and name[2] == 0.61, "your name should be in your class colour")
    check(left[2] == 0.82 and middle[2] == 0.82, "your whole row should be gold")
    name, left = draw(ally)
    check(name[1] == 1 and name[3] == 1, "an enemy's name should be in their class colour")
    check(left[1] == "team", "another player's row should be left alone")
    check(draw(row("Odd One", sim.SECRET, 1))[1] == "team", "a hidden class should leave the name as it was")
    GK.db.scoreClassColors, GK.db.scoreOwnRow = false, false
    name, left = draw(me)
    check(name[1] == "team" and left[1] == "team", "turned off, the game's own colours should stay")
    GK.db.scoreClassColors, GK.db.scoreOwnRow = true, true

    local function counts(side)
        local f, out = _G["WSGForeverPVPMatchScoreboard" .. side], {}
        if not f:IsVisible() then return "hidden" end
        for _, slot in ipairs(f.slots) do if slot.text:IsShown() then out[#out + 1] = slot.text:GetText() end end
        return table.concat(out, " ")
    end
    check(counts("Alliance") == "hidden" and counts("Horde") == "hidden", "counts before anyone is listed")
    sim.scores = { me, ally, row("Bob Ally", "PRIEST", 1), row("Zed Ally", "WARRIOR", 1) }
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(counts("Alliance") == "1 2", "expected 1 warrior and 2 priests, got " .. counts("Alliance"))
    check(counts("Horde") == "1", "expected 1 warrior, got " .. counts("Horde"))
    -- On the Horde tab the Alliance is not listed: its counts stay, the Horde's still change.
    SetBattlefieldScoreFaction(0)
    sim.scores[#sim.scores + 1] = row("New Horde", "PRIEST", 0)
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(counts("Alliance") == "1 2" and counts("Horde") == "1 1", "counts wrong on one team's tab: " .. counts("Alliance") .. " / " .. counts("Horde"))
    SetBattlefieldScoreFaction(-1)
    -- A class that left the match goes.
    sim.scores = { me, ally }
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(counts("Alliance") == "1" and counts("Horde") == "1", "someone who left is still counted")
    GK.db.scoreClassCounts = false
    GK.Refresh()
    check(counts("Alliance") == "hidden", "counts stayed after being turned off")
    GK.db.scoreClassCounts = true
    GK.Refresh()
    check(counts("Alliance") == "1", "counts did not come back")
    -- The next match starts from nothing.
    sim.scores = {}
    newMatch()
    check(counts("Alliance") == "hidden", "last match's counts carried over")
    PVPMatchScoreboard:Hide()
    PVPMatchScoreboard, PVPCellNameMixin, PVPRowMixin = nil, nil, nil
    CLASS_ICON_TCOORDS.PRIEST, CLASS_ICON_TCOORDS.WARRIOR = nil, nil
    sim.printed = {}
end)

scenario("hovering a match shows its final scoreboard", function()
    wipe(GK.db.matches)
    newMatch()
    sim.scores = { myRow(),
        { name = "Amy Ally", classToken = "PRIEST", faction = 1, killingBlows = 0, deaths = 5, honorableKills = 3, honorGained = 40 },
        { name = "Abe Horde", classToken = "WARRIOR", faction = 0 },
        { name = "Zed Ally", classToken = "WARRIOR", faction = 1, killingBlows = 9, deaths = 2, honorableKills = 30, honorGained = 250 } }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    local m = GK.db.matches[1]
    check(m.teams and #m.teams.mine == 2 and #m.teams.theirs == 2 and m.side == 0, "teams not recorded")
    check(m.teams.theirs[1][1] == "Zed Ally" and m.teams.theirs[1][2] == "WARRIOR" and m.damage == 9000 and m.healing == 42000,
        "class or damage not read from the scoreboard")
    sim.printed = {}
    SlashCmdList.WSGFOREVER("history")
    local views = GK.modules.History.views
    local hover = views[#views].hovers[1]
    check(hover:IsShown() and not views[#views].hovers[2]:IsShown(), "hover areas should only cover rows with a match")
    hover:GetScript("OnEnter")(hover)
    local tip = table.concat(sim.tip, " / ")
    check(tip:find("Horde %(2%) | Kills / Deaths / HK / Honor") and tip:find("Alliance %(2%)"), "tooltip headings wrong: " .. tip)
    -- most kills first, with the numbers; a player with no readable numbers shows dashes
    check(tip:find("Test%-Player | 4 / 3 / 21 / 187 / Abe Horde | %- / %- / %- / %-"), "your team wrong: " .. tip)
    check(tip:find("Zed Ally | 9 / 2 / 30 / 250 / Amy Ally | 0 / 5 / 3 / 40"), "enemy team wrong: " .. tip)
    m.teams = nil
    hover:GetScript("OnEnter")(hover)
    check(table.concat(sim.tip, " / "):find("not recorded") ~= nil, "a match without a scoreboard should say so")
    SlashCmdList.WSGFOREVER("history")
    sim.instanceType, sim.winner, sim.scores = "pvp", nil, {}
end)

scenario("battlegrounds import from Nova Instance Tracker once, dungeons are skipped", function()
    wipe(GK.db.matches)
    -- The shape Nova Instance Tracker saves, taken from a real file.
    NITdatabase = { global = { PvP = { instances = {
        { type = "party", instanceName = "Wailing Caverns", playerName = "Tear Gas", enteredTime = 5000, leftTime = 7000 },
        { type = "bg", instanceName = "Warsong Gulch", playerName = "Tear Gas", enteredTime = 3000, leftTime = 3554,
            winningFaction = 0, faction = 0, kb = 3, hk = 25, deaths = 0, honor = 267, damage = 4730, healing = 0 },
        { type = "bg", instanceName = "Warsong Gulch", playerName = "Tear Gas", enteredTime = 1000, leftTime = 2380,
            winningFaction = 1, faction = 0, kb = 1, hk = 9, deaths = 4, honor = 222, damage = 100, healing = 9000 },
    } } }, profileKeys = {} }
    local added = GK.modules.History:ImportNova()
    check(added == 2, "expected 2 imported, got " .. tostring(added))
    local newest, oldest = GK.db.matches[1], GK.db.matches[2]
    check(newest and newest.result == "win" and newest.kills == 3 and newest.honor == 267 and newest.seconds == 554, "newest match wrong")
    check(oldest and oldest.result == "loss" and oldest.deaths == 4, "older match wrong")
    check(GK.modules.History:ImportNova() == 0, "importing twice added duplicates")
    -- your own team comes over from Nova, including onto matches imported before teams existed
    NITdatabase.global.PvP.instances[2].group = { Tear = { classEnglish = "PRIEST" }, Khan = { classEnglish = "WARRIOR" } }
    newest.teams = nil
    GK.modules.History:ImportNova()
    check(newest.teams and #newest.teams.mine == 2 and newest.teams.mine[1][1] == "Khan" and newest.side == 0, "team not filled in from Nova")
    NITdatabase = nil
    check(GK.modules.History:ImportNova() == nil, "import without Nova should report nothing to read")
end)

scenario("enemy frame styles resize the rows, wait for combat to end, and reject unknown names", function()
    local slash = SlashCmdList.WSGFOREVER
    slash("style compact")
    check(GK.db.enemyStyle == "compact" and WSGForeverEnemy1:GetHeight() == 17, "compact style not applied")
    sim.inCombat = true
    slash("style flat")
    check(WSGForeverEnemy1:GetHeight() == 17, "rows were resized during combat")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    check(WSGForeverEnemy1:GetHeight() == 24 and WSGForeverEnemies:GetWidth() == 24 + 1 + 164, "style not applied after combat")
    slash("names")
    check(GK.db.enemyNames == false and not WSGForeverEnemy1.name:IsShown(), "names did not hide")
    slash("names")
    check(GK.db.enemyNames == true and WSGForeverEnemy1.name:IsShown(), "names did not come back")
    slash("style nonsense")
    check(GK.db.enemyStyle == "flat", "an unknown style name changed the setting")
    slash("test") -- with sample enemies on screen
    for _, s in ipairs(GK.enemyStyles) do
        slash("style " .. s[1])
        sim.run(0.5)
    end
    slash("style flat")
    slash("test")
end)

scenario("the flag spawn countdown, enemy header and target counts can each be turned off", function()
    local page = GK.modules.Options.pages[1]
    local function click(key)
        for _, c in ipairs(page.checks) do
            if c.key == key then c:GetScript("OnClick")(c) return end
        end
        check(false, "no checkbox for " .. key)
    end
    GK.SetTestMode(true)
    sim.run(1)
    local f, row = WSGForeverEnemies, WSGForeverEnemy1
    local function all(on, when)
        check(WSGForeverFlagSpawn:IsShown() == on, "flag spawn countdown wrong " .. when)
        check(f.title:IsShown() == on and f.count:IsShown() == on and f.line:IsShown() == on, "enemy header wrong " .. when)
        check(row.targets:IsShown() == on, "target count wrong " .. when)
    end
    all(true, "by default")
    click("flagSpawn"); click("enemyHeader"); click("enemyTargets")
    sim.run(1)
    all(false, "when turned off")
    check(f:IsShown() and row:IsShown() and row.name:IsShown(), "turning parts off hid the enemy frames")
    check(WSGForeverEnemies:GetHeight() > 0 and GK.db.carriers, "turning the countdown off touched carrier health")
    click("flagSpawn"); click("enemyHeader"); click("enemyTargets")
    sim.run(1)
    all(true, "when turned back on")
    GK.SetTestMode(false)
end)

scenario("every setting has one switch, and each section of the page shows only its own", function()
    SlashCmdList.WSGFOREVER("")
    local page = GK.modules.Options.pages[#GK.modules.Options.pages]
    local seen, visible = {}, 0
    for i in ipairs(page.bodies) do
        page:Select(i)
        for _, c in ipairs(page.checks) do
            if c:IsVisible() then
                check(not seen[c.key], c.key .. " is in two sections")
                seen[c.key] = true
                visible = visible + 1
            end
        end
    end
    check(visible == #page.checks, "some switches are in no section")
    -- Not on this page: adButton is on the Callouts tab, historyAll on the history tab.
    for key, value in pairs(GK.db) do
        if type(value) == "boolean" and key ~= "locked" and key ~= "adButton" and key ~= "historyAll" and key ~= "combatLogStarted" and key ~= "matchSaved" then
            check(seen[key], "no switch for " .. key)
        end
    end
    -- Parts of a setting dim while it is off, and the switch follows the setting.
    local function switch(key)
        for _, c in ipairs(page.checks) do if c.key == key then return c end end
    end
    check(switch("enemyNames"):GetAlpha() == 1 and switch("enemies").on, "enemy frame switches should be on")
    switch("enemies"):GetScript("OnClick")()
    check(not switch("enemies").on and switch("enemyNames"):GetAlpha() < 1, "a part should dim while its setting is off")
    switch("enemies"):GetScript("OnClick")()
    check(switch("enemies").on and switch("enemyNames"):GetAlpha() == 1, "a part should light up again")
    page:Select(1)
    SlashCmdList.WSGFOREVER("")
end)

scenario("the style dropdown lists every style, and picking a style or texture applies it", function()
    local slash = SlashCmdList.WSGFOREVER
    slash("")
    local page = GK.modules.Options.pages[#GK.modules.Options.pages] -- the window's copy
    page:Select(2)
    check(sim.showing("^Flat$") ~= nil, "the dropdown does not show the current style")
    check(sim.showing("^Dark compact$") == nil, "the list is open before it was clicked")
    page.styleDrop:Open()
    for _, s in ipairs(GK.enemyStyles) do
        check(sim.showing("^" .. s[2] .. "$") ~= nil, "style missing from the list: " .. s[2])
    end
    page.styleDrop:Pick("large")
    check(GK.db.enemyStyle == "large" and WSGForeverEnemy1:GetHeight() == 30, "picking Large did not apply it")
    check(sim.showing("^Large$") ~= nil and sim.showing("^Dark compact$") == nil, "the list stayed open, or the box shows the wrong style")
    page.styleDrop:Pick("minimal")
    check(WSGForeverEnemies:GetWidth() == 180, "the no-icon style should be only as wide as its bar")
    page.textureDrop:Open()
    check(sim.showing("^Style default$") ~= nil and sim.showing("^Blizzard$") ~= nil, "texture list wrong")
    page.textureDrop:Pick("Blizzard")
    check(GK.db.enemyTexture == "Blizzard", "texture not saved")
    page.textureDrop:Pick("")
    check(GK.db.enemyTexture == nil, "Style default should clear the texture choice")
    -- media shared by other addons shows in the lists; ElvUI's own media drives the ElvUI style
    LibStub = function() return {
        List = function(_, kind) return kind == "font" and { "Expressway", "PT Sans Narrow" } or { "ElvUI Norm" } end,
        Fetch = function(_, kind, name) return "Interface\\AddOns\\Shared\\" .. kind .. "\\" .. name end,
    } end
    page.fontDrop:Open()
    check(sim.showing("^Expressway$") ~= nil, "shared fonts missing from the font list")
    page.fontDrop:Pick("Expressway")
    check(GK.db.enemyFont == "Expressway", "font not saved")
    page.textureDrop:Open()
    check(sim.showing("^ElvUI Norm$") ~= nil, "shared textures missing from the texture list")
    page.textureDrop:Pick("")
    page.fontDrop:Pick("")
    check(GK.db.enemyFont == nil, "Style default should clear the font choice")
    -- With a suite running, its unit frame settings are read; shapes as in ElvUI 15 and EllesmereUI (Nov 2026).
    slash("test")
    ElvUI = { { media = { normTex = "Interface\\AddOns\\ElvUI\\Norm", normFont = "Interface\\AddOns\\ElvUI\\Font.ttf" },
        db = { unitframe = { statusbar = "ElvUI Norm", font = "Expressway", fontSize = 10, fontOutline = "MONOCHROMEOUTLINE",
            colors = { healthclass = false, health = { r = 0.31, g = 0.31, b = 0.31 } } } } } }
    slash("style elvui")
    check(GK.db.enemyStyle == "elvui" and WSGForeverEnemy1:GetHeight() == 22, "ElvUI style not applied")
    EllesmereUI = { GetFontPath = function() return "Interface\\AddOns\\EllesmereUI\\Expressway.TTF" end,
        GetFontOutlineFlag = function() return "OUTLINE, SLUG" end,
        GetClassColor = function(token) return { r = 0.5, g = 0.5, b = 0.5 } end }
    slash("style ellesmere")
    check(GK.db.enemyStyle == "ellesmere", "EllesmereUI style not applied")
    -- A suite laid out differently from what we expect must not break anything.
    ElvUI = { { db = "unexpected", media = 5 } }
    EllesmereUI = { GetFontPath = function() error("changed") end, GetClassColor = function() error("changed") end }
    slash("style elvui")
    slash("style ellesmere")
    ElvUI, EllesmereUI, LibStub = nil, nil, nil
    slash("style elvui") -- and both are fine with neither suite installed
    slash("style ellesmere")
    slash("test")
    slash("style flat")
    slash("options")
end)

scenario("Arathi Basin shows its own callout bar, and Warsong Gulch its own", function()
    check(WSGForeverCallouts:IsShown() and not WSGForeverABCallouts:IsShown(), "Warsong Gulch should show only its own bar")
    sim.zone, sim.instanceID = "Arathi Basin", 529
    sim.fire("PLAYER_ENTERING_WORLD")
    check(WSGForeverABCallouts:IsShown() and not WSGForeverCallouts:IsShown(), "Arathi Basin should show only its own bar")
    check(WSGForeverABCallout1:GetAttribute("macrotext") == "/i INC Stables", "first AB callout wrong: " .. tostring(WSGForeverABCallout1:GetAttribute("macrotext")))
    check(WSGForeverABCallout20.msg == "HELP at Farm" and WSGForeverABCallout13.msg == "Lumber Mill SAFE", "AB callouts out of order")
    -- The Blacksmith is the middle column on the bar; its button keeps its name, so key bindings stay put.
    local abRow = GK.CalloutBar("ab").rows[1]
    check(abRow[3].name == "WSGForeverABCallout2" and abRow[3].msg == "INC Blacksmith" and abRow[2].msg == "INC Lumber Mill",
        "the Blacksmith should be the middle column")
    sim.zone, sim.instanceID = nil, nil
    sim.fire("PLAYER_ENTERING_WORLD")
    check(WSGForeverCallouts:IsShown() and not WSGForeverABCallouts:IsShown(), "back in Warsong Gulch the bars did not switch")
end)

scenario("Darkspear Islands shows its own callout bar and nothing else", function()
    local function shown()
        return (WSGForeverCallouts:IsShown() and "W" or "") .. (WSGForeverABCallouts:IsShown() and "A" or "") .. (WSGForeverDSCallouts:IsShown() and "D" or "")
    end
    check(shown() == "W", "Warsong Gulch shows " .. shown())
    sim.zone, sim.instanceID = "Arathi Basin", 529
    sim.fire("PLAYER_ENTERING_WORLD")
    check(shown() == "A", "Arathi Basin shows " .. shown())
    -- By its number: other languages have another name for it.
    sim.zone, sim.instanceID = "Islas Lanza Negra", 2997
    sim.fire("PLAYER_ENTERING_WORLD")
    check(shown() == "D", "Darkspear Islands shows " .. shown())
    -- Unlocking in there must not bring up the other bars.
    GK.db.locked = false
    GK.Refresh()
    check(not WSGForeverABCallouts:IsShown() and not WSGForeverCallouts:IsShown(), "unlocked in Darkspear Islands shows " .. shown())
    GK.db.locked = true
    GK.Refresh()
    local want = { [1] = "INC Shipwreck Cove", [6] = "BIG INC Abandoned Tower - 4 or more", [11] = "Camp SAFE", [16] = "HELP at Ruins", [17] = "GET THE FLAG - middle", [20] = ">>> EFC LOW - NUKE <<<" }
    for i, msg in pairs(want) do
        local got = _G["WSGForeverDSCallout" .. i]:GetAttribute("macrotext")
        check(got == "/i " .. msg, "Darkspear callout " .. i .. " sends " .. tostring(got))
    end
    GK.SetCustomCallout("ds", 1, "GO", "all go Ruins")
    check(WSGForeverDSCustomCallout1:IsShown() and WSGForeverDSCustomCallout1:GetAttribute("macrotext") == "/i all go Ruins", "your own Darkspear callout is not on the bar")
    GK.DeleteCustomCallout("ds", 1)
    sim.zone, sim.instanceID = nil, nil
    sim.fire("PLAYER_ENTERING_WORLD")
    check(shown() == "W", "back in Warsong Gulch shows " .. shown())
end)

-- Choosing what is on the bars ------------------------------------------------------

local function rowsTall(n) return n * 36 - 2 end
local function deleteMine(bar) for i = 1, 10 do GK.DeleteCustomCallout(bar, i) end end

scenario("callouts can be taken off a bar, which closes up, and still answer their key bindings", function()
    local ab, wsg = WSGForeverABCallouts, WSGForeverCallouts
    check(ab:GetHeight() == rowsTall(4) and wsg:GetHeight() == rowsTall(3), "bars should start at their full size")
    -- Only INC and SAFE on the Arathi bar: the BIG and HELP rows go.
    for i = 6, 10 do GK.SetCalloutOff("WSGForeverABCallout" .. i, true) end
    for i = 16, 20 do GK.SetCalloutOff("WSGForeverABCallout" .. i, true) end
    check(ab:GetHeight() == rowsTall(2), "the Arathi bar should be two rows, is " .. ab:GetHeight())
    check(not WSGForeverABCallout6:IsShown() and WSGForeverABCallout11:IsShown(), "wrong buttons hidden")
    check(WSGForeverABCallout6:GetAttribute("macrotext") == "/i BIG INC Stables - 4 or more", "a hidden callout lost its key binding macro")
    -- One button off a row: the row stays, a button narrower.
    GK.SetCalloutOff("WSGForeverCallout26", true)
    check(wsg:GetHeight() == rowsTall(3) and wsg:GetWidth() == 10 * 36 - 2, "taking one button off should not resize the Warsong bar")
    -- Everything off: something is still left to drag the bar by.
    for i = 1, 26 do GK.SetCalloutOff("WSGForeverCallout" .. i, true) end
    check(wsg:GetHeight() == rowsTall(1) and wsg:GetWidth() == 34, "an empty bar should be one button in size")
    -- The ad button still finds a place on a bar that changed shape.
    SlashCmdList.WSGFOREVER("ad")
    check(WSGForeverABCalloutsAd:IsShown() and ab:GetHeight() == rowsTall(3), "the ad button should take a row of its own on the short Arathi bar")
    SlashCmdList.WSGFOREVER("ad")
    GK.RestoreCallouts("wsg")
    GK.RestoreCallouts("ab")
    check(ab:GetHeight() == rowsTall(4) and wsg:GetHeight() == rowsTall(3) and WSGForeverCallout26:IsShown(), "reset did not put the bars back")
    check(next(GK.db.calloutsOff) == nil, "reset left callouts marked off")
    sim.printed = {}
end)

scenario("your own callouts go on the bar with a label and send their line", function()
    local wsg, b = WSGForeverCallouts, WSGForeverCustomCallout1
    check(not b:IsShown() and b:GetAttribute("macrotext") == "", "an empty custom slot should be hidden and send nothing")
    GK.SetCustomCallout("wsg", 1, "HEAL", "need heals on FC")
    check(b:IsShown() and b:GetAttribute("macrotext") == "/i need heals on FC", "custom callout wrong: " .. tostring(b:GetAttribute("macrotext")))
    check(b.text:GetText():find("HEAL") ~= nil and wsg:GetHeight() == rowsTall(4), "custom callout should add a labelled row")
    -- A label alone is kept for the settings window but shows nothing.
    GK.SetCustomCallout("wsg", 2, "X", "")
    check(not WSGForeverCustomCallout2:IsShown() and GK.CustomCallout("wsg", 2) == "X", "a half-written callout should be kept and hidden")
    -- No label: the slot number stands in.
    GK.SetCustomCallout("wsg", 3, "", "go mid")
    check(WSGForeverCustomCallout3.text:GetText():find("3") ~= nil, "a callout with no label should show its number")
    -- Typed text cannot break out of its one chat line, or run on for ever.
    GK.SetCustomCallout("wsg", 4, "TOOLONG", "  one\n/cast Hearthstone |cffff0000red  ")
    local label, msg = GK.CustomCallout("wsg", 4)
    check(label == "TOOL" and msg == "one /cast Hearthstone  cffff0000red", "text not cleaned: [" .. label .. "] [" .. msg .. "]")
    GK.SetCustomCallout("wsg", 5, "", string.rep("a", 199) .. "\195\169\195\169")
    local _, long = GK.CustomCallout("wsg", 5)
    check(#long == 199, "a long line should be cut before a split letter, is " .. #long)
    -- Each can carry its own icon; without one it has the stock icon.
    local stock = b.icon:GetTexture()
    GK.SetCustomCalloutIcon("wsg", 1, 132333)
    check(b.icon:GetTexture() == 132333 and select(3, GK.CustomCallout("wsg", 1)) == 132333, "a picked icon should show on the button")
    check(WSGForeverCustomCallout3.icon:GetTexture() == stock and stock ~= nil, "a callout with no icon picked should keep the stock one")
    GK.SetCustomCallout("wsg", 1, "HEAL", "need heals now")
    check(b.icon:GetTexture() == 132333, "retyping the line must not lose the icon")
    GK.SetCustomCalloutIcon("wsg", 6, "INV_Misc_QuestionMark")
    check(select(3, GK.CustomCallout("wsg", 6)) == "Interface\\Icons\\INV_Misc_QuestionMark" and not WSGForeverCustomCallout6:IsShown(),
        "an icon picked first should be kept, under the icons folder, without showing a button")
    GK.SetCustomCallout("wsg", 6, "", "")
    check(select(3, GK.CustomCallout("wsg", 6)) ~= stock, "leaving empty boxes must not drop an icon already picked")
    GK.DeleteCustomCallout("wsg", 6)
    check(select(3, GK.CustomCallout("wsg", 6)) == stock and GK.db.customCallouts.wsg[6] == nil, "deleting a callout should drop its icon too")
    -- Ten on the five-wide Arathi bar wrap into two rows.
    for i = 1, 10 do GK.SetCustomCallout("ab", i, "C" .. i, "custom " .. i) end
    check(WSGForeverABCallouts:GetHeight() == rowsTall(6) and WSGForeverABCallouts:GetWidth() == 5 * 36 - 2, "ten custom callouts should wrap on the Arathi bar")
    check(WSGForeverABCustomCallout10:GetAttribute("macrotext") == "/i custom 10", "last Arathi custom callout wrong")
    -- In combat nothing moves; it catches up afterwards, with one notice.
    sim.inCombat = true
    sim.printed = {}
    GK.DeleteCustomCallout("wsg", 1)
    GK.SetCalloutOff("WSGForeverCallout1", true)
    check(b:IsShown() and WSGForeverCallout1:IsShown(), "the bar changed during combat")
    local notices = 0
    for _, line in ipairs(sim.printed) do if line:find("when the fight ends") then notices = notices + 1 end end
    check(notices == 1, "expected one notice about combat, got " .. notices)
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    check(not b:IsShown() and not WSGForeverCallout1:IsShown() and b:GetAttribute("macrotext") == "", "the bar did not catch up after combat")
    -- Putting the built-in callouts back leaves your own alone.
    GK.RestoreCallouts("wsg")
    check(WSGForeverCallout1:IsShown() and WSGForeverCustomCallout3:IsShown() and GK.CustomCallout("wsg", 4) == "TOOL", "putting callouts back must not delete your own")
    deleteMine("wsg")
    deleteMine("ab")
    check(wsg:GetHeight() == rowsTall(3) and WSGForeverABCallouts:GetHeight() == rowsTall(4), "the bars did not go back to full size")
    sim.printed = {}
end)

scenario("callouts can be dragged to any square, and the bar then stays as arranged", function()
    local wsg, ed = WSGForeverCallouts, GK.CalloutEditor
    local mid, cap, mine = WSGForeverCallout21, WSGForeverCallout25, WSGForeverCustomCallout1
    -- MID, PICK and CAP on the third row and one callout of your own, which
    -- starts a fourth row while the bar lays itself out.
    for _, i in ipairs({ 22, 23, 26 }) do GK.SetCalloutOff("WSGForeverCallout" .. i, true) end
    GK.SetCustomCallout("wsg", 1, "EFC?", "where is the EFC?")
    check(wsg:GetHeight() == rowsTall(4) and mid.pointX == 3.5 * 36 and not GK.CalloutsArranged("wsg"),
        "an untouched bar should lay itself out as before")
    local cells = GK.CalloutCells("wsg")
    check(cells.WSGForeverCallout1[1] == 1 and cells.WSGForeverCallout1[2] == 2 and cells.WSGForeverCallout25[1] == 3
        and cells.WSGForeverCallout25[2] == 7 and cells.WSGForeverCustomCallout1[1] == 4, "the board does not show the bar as it is")
    check(cells.WSGForeverCallout22 == nil, "a callout off the bar should have no square")
    -- Drag it up beside CAP: three rows again, and it sits right of CAP.
    GK.MoveCallout("wsg", "WSGForeverCustomCallout1", 3, 8)
    check(GK.CalloutsArranged("wsg") and wsg:GetHeight() == rowsTall(3) and wsg:GetWidth() == 10 * 36 - 2, "the bar did not take the dragged shape")
    check(mine.pointX == cap.pointX + 36 and mine.pointY == cap.pointY and WSGForeverCallout1.pointX == 0, "the dragged callout is not beside CAP")
    -- Dropped on a callout, the two change places.
    GK.MoveCallout("wsg", "WSGForeverCustomCallout1", 3, 5)
    cells = GK.CalloutCells("wsg")
    check(cells.WSGForeverCallout21[2] == 8 and cells.WSGForeverCustomCallout1[2] == 5, "dropping on a callout should swap the two")
    -- Taking one off an arranged bar leaves its square empty, and putting
    -- it back on adds it after the last callout of the last row.
    GK.SetCalloutOff("WSGForeverCallout24", true)
    check(GK.CalloutCells("wsg").WSGForeverCallout24 == nil and cap.pointX == 5 * 36, "taking a callout off an arranged bar should leave a gap")
    GK.SetCalloutOff("WSGForeverCallout24", false)
    cells = GK.CalloutCells("wsg")
    check(cells.WSGForeverCallout24[1] == 3 and cells.WSGForeverCallout24[2] == 9, "a callout put back should follow the last one")
    -- So does a new one of your own; a full row starts the next.
    GK.SetCustomCallout("wsg", 2, "B", "second")
    GK.SetCustomCallout("wsg", 3, "C", "third")
    GK.SetCustomCallout("wsg", 4, "D", "fourth")
    cells = GK.CalloutCells("wsg")
    check(cells.WSGForeverCustomCallout3[1] == 3 and cells.WSGForeverCustomCallout3[2] == 11 and cells.WSGForeverCustomCallout4[1] == 4
        and cells.WSGForeverCustomCallout4[2] == 2, "new callouts should fill the last row and then start another")
    -- A square far from the rest: the bar grows to reach it.
    GK.MoveCallout("wsg", "WSGForeverCustomCallout4", 7, 12)
    check(wsg:GetHeight() == rowsTall(7) and wsg:GetWidth() == 11 * 36 - 2, "the bar should stretch to a far square")
    GK.MoveCallout("wsg", "WSGForeverCustomCallout4", 8, 1)
    check(GK.CalloutCells("wsg").WSGForeverCustomCallout4[1] == 7, "a drop off the board should change nothing")
    GK.DeleteCustomCallout("wsg", 4)
    -- On the Callouts tab: drag a tile from the tray to a square, a tile to
    -- another square, and a tile to the tray.
    SlashCmdList.WSGFOREVER("bar")
    local board, realCursor = ed.grids.wsg, GetCursorPosition
    local function tile(name)
        for _, t in ipairs(board.tiles) do if t.name == name then return t end end
    end
    local function drag(t, x, y)
        t.scripts.OnDragStart(t)
        GetCursorPosition = function() return 400 + x, 520 - y end
        board.scripts.OnUpdate(board, 0.1)
        t.scripts.OnDragStop(t)
        GetCursorPosition = realCursor
    end
    local function square(row, col) return (col - 0.5) * 36, (row - 0.5) * 36 end
    check(tile("WSGForeverCallout22"):IsShown() and tile("WSGForeverCallout22").pointX > 12 * 36 and not tile("WSGForeverCustomCallout5"):IsShown(),
        "a callout off the bar should wait in the tray, and an empty slot of your own nowhere")
    drag(tile("WSGForeverCallout22"), square(4, 2))
    check(not GK.CalloutIsOff("WSGForeverCallout22") and WSGForeverCallout22:IsShown() and wsg:GetHeight() == rowsTall(4), "dragging from the tray did not put the callout on the bar")
    drag(tile("WSGForeverCallout22"), square(4, 3))
    check(GK.CalloutCells("wsg").WSGForeverCallout22[2] == 3 and tile("WSGForeverCallout22").pointX == 2 * 36 and board.scripts.OnUpdate == nil,
        "dragging a tile did not move the callout")
    drag(tile("WSGForeverCallout22"), 12 * 36 + 40, 30)
    check(GK.CalloutIsOff("WSGForeverCallout22") and wsg:GetHeight() == rowsTall(3), "dragging to the tray did not take the callout off")
    drag(tile("WSGForeverCustomCallout1"), 12 * 36 + 40, 30)
    check(mine:IsShown(), "one of your own cannot be dragged off the bar")
    -- The ad button waits in the tray until it is put on; no command needed.
    local adTile = tile("WSGForeverCalloutsAd")
    check(adTile:IsShown() and adTile.pointX > 12 * 36 and not WSGForeverCalloutsAd:IsShown(), "the ad button should wait in the tray")
    adTile.scripts.OnClick(adTile)
    check(GK.db.adButton and WSGForeverCalloutsAd:IsShown() and WSGForeverABCalloutsAd:IsShown(), "clicking the ad tile did not put it on the bars")
    drag(adTile, square(1, 1))
    check(GK.CalloutCells("wsg").WSGForeverCalloutsAd[2] == 1 and WSGForeverCalloutsAd.pointX == 0, "the ad button did not move to its square")
    drag(adTile, 12 * 36 + 40, 30)
    check(not GK.db.adButton and not WSGForeverCalloutsAd:IsShown(), "dragging the ad to the tray did not take it off")
    drag(adTile, square(4, 5))
    check(GK.db.adButton and GK.CalloutCells("wsg").WSGForeverCalloutsAd[1] == 4, "dragging the ad from the tray did not put it on")
    adTile.scripts.OnClick(adTile)
    check(not GK.db.adButton, "clicking the ad tile again did not take it off")
    drag(tile("WSGForeverCallout1"), -50, 30)
    check(GK.CalloutCells("wsg").WSGForeverCallout1[2] == 2, "a drop outside the board should change nothing")
    -- In combat the arrangement is saved and the bar catches up after.
    sim.inCombat = true
    GK.MoveCallout("wsg", "WSGForeverCallout1", 4, 2)
    check(WSGForeverCallout1.pointY == 0, "the bar moved a button during combat")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    check(WSGForeverCallout1.pointY == -3 * 36, "the bar did not catch up after combat")
    sim.printed = {}
    -- Reset: everything back, and the bar lays itself out again.
    check(ed.restore:IsShown(), "an arranged bar should offer the reset")
    ed.restore.scripts.OnClick(ed.restore)
    check(not GK.CalloutsArranged("wsg") and next(GK.db.calloutsOff) == nil and wsg:GetHeight() == rowsTall(4) and mine.pointX == 3.5 * 36,
        "reset did not hand the bar back to its own layout")
    for i = 1, 3 do GK.DeleteCustomCallout("wsg", i) end
    ed:Sync()
    check(not ed.restore:IsShown() and wsg:GetHeight() == rowsTall(3), "the bar did not go back to full size")
    SlashCmdList.WSGFOREVER("bar")
end)

scenario("the Callouts tab takes callouts off, saves what is typed, and never deletes your own in bulk", function()
    local slash, ed = SlashCmdList.WSGFOREVER, GK.CalloutEditor
    slash("bar")
    check(sim.showing("Your own callouts") ~= nil, "/fc bar did not open the Callouts tab")
    check(ed.grids.wsg:IsShown() and not ed.grids.ab:IsShown(), "it should start on the Warsong bar")
    check(#ed.grids.wsg.tiles == 37 and #ed.grids.ab.tiles == 31 and #ed.slots == 10, "the tab is missing buttons or slots")
    -- Click a tile: off the bar. Again: back on.
    local tile = ed.grids.wsg.tiles[1]
    tile.scripts.OnClick(tile)
    check(GK.CalloutIsOff("WSGForeverCallout1") and not WSGForeverCallout1:IsShown(), "clicking a tile did not take the callout off")
    tile.scripts.OnEnter(tile)
    check(sim.tip[1] == "EFC Is Alliance Flag Room" and sim.tip[2]:find("put it back") ~= nil, "tile tooltip wrong")
    tile.scripts.OnClick(tile)
    check(not GK.CalloutIsOff("WSGForeverCallout1") and WSGForeverCallout1:IsShown(), "clicking again did not put it back")
    -- Type a callout into the first slot of the Arathi bar.
    ed.picks.ab.scripts.OnClick(ed.picks.ab)
    check(ed.grids.ab:IsShown() and not ed.grids.wsg:IsShown(), "picking Arathi Basin did not switch the grid")
    local s = ed.slots[1]
    s.label:SetText("GO")
    s.label.scripts.OnEditFocusLost(s.label) -- tabbing on to the message
    check(GK.CustomCallout("ab", 1) == "GO" and not WSGForeverABCustomCallout1:IsShown(), "a label alone should be saved, not shown")
    s.msg:SetText("all go Blacksmith")
    s.msg.scripts.OnEditFocusLost(s.msg)
    check(WSGForeverABCustomCallout1:IsShown() and WSGForeverABCustomCallout1:GetAttribute("macrotext") == "/i all go Blacksmith", "typed callout not on the bar")
    check(s.clear:IsShown() and s.label:GetText() == "GO", "the slot should show what was saved")
    -- Escape drops what was typed since.
    s.msg:SetText("something else")
    s.msg.scripts.OnEscapePressed(s.msg)
    s.msg.scripts.OnEditFocusLost(s.msg)
    check(s.msg:GetText() == "all go Blacksmith", "Escape should put back the saved line")
    -- The other bar has its own slots.
    ed.picks.wsg.scripts.OnClick(ed.picks.wsg)
    check(s.msg:GetText() == "" and not s.clear:IsShown(), "the Warsong slots should be empty")
    ed.picks.ab.scripts.OnClick(ed.picks.ab)
    check(s.msg:GetText() == "all go Blacksmith", "the Arathi slot was lost switching bars")
    -- The icon button shows the callout's icon; with no picker to borrow
    -- (as here) a click says so and changes nothing.
    GK.SetCustomCalloutIcon("ab", 1, 134420)
    s:Sync()
    check(s.icon.tex:GetTexture() == 134420, "the slot should show the callout's icon")
    sim.printed = {}
    s.icon.scripts.OnClick(s.icon)
    check(table.concat(sim.printed, " "):find("no icon picker") ~= nil and select(3, GK.CustomCallout("ab", 1)) == 134420, "without the game's picker the icon button should only say so")
    sim.printed = {}
    -- The x empties a slot.
    s.clear.scripts.OnClick(s.clear)
    check(not WSGForeverABCustomCallout1:IsShown() and s.label:GetText() == "" and not s.clear:IsShown(), "x did not empty the slot")
    -- The reset button shows only when a callout is off this bar, and
    -- never deletes one of your own: those go one at a time, by their x.
    ed:Sync()
    check(not ed.restore:IsShown(), "with nothing off the bar the button should not show")
    GK.SetCalloutOff("WSGForeverCallout2", true)
    GK.SetCalloutOff("WSGForeverABCallout2", true)
    GK.SetCustomCallout("ab", 2, "A", "b")
    ed:Sync()
    check(ed.restore:IsShown(), "the button should show on the changed Arathi bar")
    ed.restore.scripts.OnClick(ed.restore)
    check(not GK.CalloutIsOff("WSGForeverABCallout2") and GK.CustomCallout("ab", 2) == "A" and WSGForeverABCustomCallout2:IsShown(), "putting callouts back deleted a custom one")
    check(GK.CalloutIsOff("WSGForeverCallout2") and not ed.restore:IsShown(), "putting callouts back touched the other bar, or the button stayed")
    ed.slots[2].clear.scripts.OnClick(ed.slots[2].clear)
    check(GK.CustomCallout("ab", 2) == "", "the second slot's x did not delete it")
    GK.RestoreCallouts("wsg")
    ed.picks.wsg.scripts.OnClick(ed.picks.wsg)
    slash("bar")
    check(sim.showing("Your own callouts") == nil, "/fc bar did not close the open tab")
    sim.printed = {}
end)

-- Key bindings and the group version check ------------------------------------------

scenario("every key binding presses a button that exists and has a name in the menu", function()
    local f = assert(io.open(dir .. "/Bindings.xml")); local xml = f:read("*a"); f:close()
    local clicks, n = 0, 0
    for name in xml:gmatch('<Binding name="([^"]+)"') do
        n = n + 1
        check(_G["BINDING_NAME_" .. name] ~= nil, "no menu label for binding " .. name)
        local button = name:match("^CLICK (%S+):LeftButton$")
        if button then
            clicks = clicks + 1
            check(_G[button] ~= nil, "binding presses a button that does not exist: " .. button)
        end
    end
    check(n == 102 and clicks == 100, "expected 102 bindings with 100 button presses, got " .. n .. " and " .. clicks)
    check(BINDING_HEADER_WSGFOREVER == "WSGForever", "bindings header missing")
    check(WSGForeverCallout1.msg == "EFC Is Alliance Flag Room" and WSGForeverCallout26.msg:find("LOW") ~= nil, "callout buttons out of order")
    -- the carrier keys point at the carrier slot once someone is carrying
    sim.setCarrier(1, enemy)
    sim.run(1)
    local ping, target = WSGForeverBindPingEFC:GetAttribute("macrotext"), WSGForeverBindTargetEFC:GetAttribute("macrotext")
    check(ping:find("^/ping %[") and ping:find(" attack$") and aimsAt(ping) == "arena1", "ping key not aimed at the enemy carrier: " .. ping)
    check(WSGForeverBindTargetEFC:GetAttribute("type") == "macro" and target:find("^/target %[") and aimsAt(target) == "arena1",
        "target key not aimed at the enemy carrier: " .. target)
    sim.setCarrier(2, friend)
    sim.run(1)
    ping = WSGForeverBindPingFC:GetAttribute("macrotext")
    check(ping:find("^/ping %[") and ping:find(" assist$") and aimsAt(ping) == "arena2", "ping key not aimed at our carrier: " .. ping)
end)

scenario("/fc ad puts a button on the callout bars that sends the line on your click, and takes it off again", function()
    local sentChat = false
    local oldSend, oldInfoSend = SendChatMessage, C_ChatInfo.SendChatMessage
    SendChatMessage = function() sentChat = true end
    C_ChatInfo.SendChatMessage = SendChatMessage
    local ad, abAd = WSGForeverCalloutsAd, WSGForeverABCalloutsAd
    check(ad ~= nil and abAd ~= nil, "each bar should have its own ad button")
    check(not GK.db.adButton and not ad:IsShown() and not abAd:IsShown(), "the ad button must be off until asked for")
    local plain, abPlain = WSGForeverCallouts:GetHeight(), WSGForeverABCallouts:GetHeight()
    SlashCmdList.WSGFOREVER("ad")
    check(GK.db.adButton and ad:IsShown() and abAd:IsShown(), "/fc ad did not put the button on the bars")
    local line = ad:GetAttribute("macrotext") or ""
    check(ad:GetAttribute("type") == "macro" and line:find("^/[ipsra]+ WSGForever: ") ~= nil, "the button should send the line to the group, got " .. line)
    check(line:find("CurseForge") ~= nil, "the line should say where to get it")
    check(#line <= 255, "the line is too long for one chat message: " .. #line)
    check(abAd:GetAttribute("macrotext") == line, "both bars should send the same line")
    -- the Warsong bar has room in its last row; the Arathi bar gets one more row
    check(WSGForeverCallouts:GetHeight() == plain, "the Warsong bar should not change size")
    check(WSGForeverABCallouts:GetHeight() > abPlain, "the Arathi bar should grow a row for the button")
    -- the key binding has its own hidden button with the same line, on or off
    check(not WSGForeverAdButton:IsShown() and WSGForeverAdButton:GetAttribute("macrotext") == line, "the key binding's button is wrong")
    -- in combat the bar is left alone, and catches up when the fight ends
    sim.inCombat = true
    sim.printed = {}
    SlashCmdList.WSGFOREVER("ad")
    check(not GK.db.adButton and ad:IsShown(), "the bar changed during combat")
    check(table.concat(sim.printed, " "):find("when the fight ends") ~= nil, "in combat it should say the bar updates afterwards")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    check(not ad:IsShown() and not abAd:IsShown(), "the button stayed after being turned off")
    check(WSGForeverABCallouts:GetHeight() == abPlain, "the Arathi bar did not shrink back")
    check(WSGForeverAdButton:GetAttribute("macrotext") == line, "the key binding should still work with the bar button off")
    check(not sentChat, "the addon must not send chat by itself")
    SendChatMessage, C_ChatInfo.SendChatMessage = oldSend, oldInfoSend
    sim.printed = {}
end)

scenario("no enemy frames in Alterac Valley, where a list of fifteen would mislead", function()
    newMatch()
    sim.scores = { myRow(), { name = "Amy Ally", classToken = "PRIEST", faction = 1 } }
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(WSGForeverEnemies:IsShown(), "enemy frames should show in Warsong Gulch")
    sim.zone, sim.instanceID = "Alterac Valley", 30
    sim.fire("PLAYER_ENTERING_WORLD")
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(not WSGForeverEnemies:IsShown(), "enemy frames should not show in Alterac Valley")
    sim.zone, sim.instanceID = "Arathi Basin", 529
    sim.fire("PLAYER_ENTERING_WORLD")
    check(WSGForeverEnemies:IsShown(), "enemy frames should show in Arathi Basin")
    sim.zone, sim.instanceID = nil, nil
    sim.fire("PLAYER_ENTERING_WORLD")
    check(WSGForeverEnemies:IsShown(), "enemy frames did not come back in Warsong Gulch")
    sim.scores = {}
    sim.printed = {}
end)

scenario("the group version check hears others, ignores itself, and mentions a newer version once", function()
    local peers = GK.modules.Peers
    check(peers.Newer("0.7.0", "0.6.0") and peers.Newer("v0.6.1", "0.6.0") and peers.Newer("0.6.0", "0.6.0-beta1"), "newer versions not recognised")
    check(not peers.Newer("0.6.0", "0.6.0") and not peers.Newer("0.5.9", "0.6.0") and not peers.Newer("0.6.0-beta1", "0.6.0")
        and not peers.Newer("dev", "0.6.0") and not peers.Newer("0.7.0", "dev"), "older, equal or unreadable versions counted as newer")
    sim.sent = {}
    sim.fire("GROUP_ROSTER_UPDATE")
    sim.run(40)
    sim.fire("GROUP_ROSTER_UPDATE")
    local mine = 0
    for _, m in ipairs(sim.sent) do if m.prefix == "WSGForeverV" and m.msg == "0.6.0" then mine = mine + 1 end end
    check(mine >= 1, "never announced its own version")
    sim.printed = {}
    sim.fire("CHAT_MSG_ADDON", "WSGForeverV", "0.6.0", "INSTANCE_CHAT", "Cheat Jump")
    sim.fire("CHAT_MSG_ADDON", "WSGForeverV", "0.7.0", "INSTANCE_CHAT", "Isaac Braums")
    sim.fire("CHAT_MSG_ADDON", "WSGForeverV", "0.8.0", "INSTANCE_CHAT", "Hella Slick")
    sim.fire("CHAT_MSG_ADDON", "WSGForeverV", "9.9.9", "INSTANCE_CHAT", "Test-Player") -- our own message coming back
    sim.fire("CHAT_MSG_ADDON", "SomeOtherAddon", "0.9.0", "INSTANCE_CHAT", "Nobody")
    local notices = 0
    for _, line in ipairs(sim.printed) do if line:find("newer WSGForever") then notices = notices + 1 end end
    check(notices == 1, "expected one newer-version notice, got " .. notices)
    check(peers:Summary():find("^3 other players") ~= nil, "summary wrong: " .. peers:Summary())
    sim.printed = {}
    SlashCmdList.WSGFOREVER("who")
    local listed = table.concat(sim.printed, " | ")
    check(listed:find("Hella Slick  0.8.0") and listed:find("You have version 0.6.0"), "who list wrong: " .. listed)
    sim.printed = {}
end)

scenario("a teammate who picks the flag up during combat can be clicked, not the one before", function()
    local name = WSGForeverFCAlliance -- the enemy's flag, so its carrier is ours
    sim.setCarrier(1, friend)
    sim.run(1)
    sim.setCarrier(1, nil)
    sim.run(1)
    sim.inCombat = true
    sim.fire("PLAYER_REGEN_DISABLED")
    sim.setCarrier(2, friend2)
    sim.fire("ARENA_OPPONENT_UPDATE")
    sim.run(1)
    check(name.text:GetText():find("Isaac"), "the new carrier's name is not showing")
    check(name:GetWidth() >= 100, "no room to click the name: " .. name:GetWidth() .. " wide")
    local lines = {}
    for line in name:GetAttribute("macrotext"):gmatch("[^\n]+") do lines[#lines + 1] = line end
    check(lines[#lines]:find("^/target %[") and aimsAt(lines[#lines]) == "arena2", "a click should end on the new carrier: " .. lines[#lines])
    check(aimsAt(name:GetAttribute("macrotext3")) == "arena2", "a middle click should ping the new carrier")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
end)

scenario("the game's carrier frames are left where the game puts them, and our names show by the flags", function()
    local c = ArenaEnemyFramesContainer
    check(GK.db.fcNames == true and GK.db.hideBlizzCarriers == false, "our carrier names should be on by default, and the game's frames not hidden")
    for _, combat in ipairs({ false, true }) do
        sim.inCombat = combat
        c:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -100, -200)
        sim.setCarrier(1, { name = "Cheat", surname = "Jump", side = "friend", inRaid = true, health = 80 })
        sim.fire("ARENA_OPPONENT_UPDATE")
        sim.fire("UPDATE_UI_WIDGET")
        sim.run(2)
        check(c.pointX == -100 and c:GetAlpha() == 1, "the game's frames were moved")
        check(sim.showing("Cheat") ~= nil and sim.showing("^80%%$") ~= nil, "our carrier name and health are not showing")
        sim.setCarrier(1, nil)
        sim.run(2)
    end
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
end)

scenario("settings from when the game's carrier frames were moved up get our names in their place", function()
    local function load(move, hide, names)
        local db = GK.LoadSettings({ moveBlizzCarriers = move, hideBlizzCarriers = hide, fcNames = names })
        check(db.moveBlizzCarriers == nil, "the old setting should be gone")
        return db
    end
    check(load(true, false, false).fcNames == true, "the old defaults would leave nothing by the flags")
    check(load(true, true, false).fcNames == false, "names turned off with the game's frames hidden should stay off")
    check(load(false, false, false).fcNames == false, "names left off with the frames not moved should stay off")
    local db = load(false, true, true)
    check(db.fcNames == true and db.hideBlizzCarriers == true, "a setup with our names only should not change")
end)

scenario("the game's carrier frames can be hidden: off screen and invisible, and they stay that way", function()
    local slash = SlashCmdList.WSGFOREVER
    local c = ArenaEnemyFramesContainer
    check(GK.db.hideBlizzCarriers == false, "hiding should be off by default")
    sim.setCarrier(1, "arena1")
    slash("hidefc")
    sim.run(0.3)
    check(GK.db.hideBlizzCarriers == true, "/fc hidefc did not turn hiding on")
    check(c:GetAlpha() == 0 and c.pointX == -5000, "the carrier frames are still on screen")
    -- Still shown as far as the game goes: the flag tracking counts on it.
    check(ArenaEnemyMatchFrame1:IsVisible(), "hiding must not hide the frames from the flag tracking")
    -- The game puts them back when a flag changes hands; they go away again.
    c:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -100, -200)
    sim.run(0.3)
    check(c.pointX == -5000, "the frames came back after the game laid them out again")
    -- In combat they cannot move, but they stay invisible.
    sim.inCombat = true
    c:SetAlpha(1)
    c:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -100, -200)
    check(c:GetAlpha() == 0, "the frames flashed back in combat")
    sim.inCombat = false
    sim.fire("PLAYER_REGEN_ENABLED")
    sim.run(0.3)
    check(c.pointX == -5000, "the frames were not parked again after combat")
    slash("hidefc")
    sim.run(0.3)
    check(c:GetAlpha() == 1, "turning hiding off left the frames invisible")
    c:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -100, -200)
    sim.run(0.3)
    check(c.pointX == -100, "with hiding off the frames should stay where the game puts them")
    sim.setCarrier(1, nil)
    sim.printed = {}
end)

-- Every font the addon has put on its text, by file.
local function fontsInUse()
    local used = {}
    for _, f in ipairs(sim.frames) do
        for _, r in ipairs(f.regions) do
            if r.font and f ~= WSGForeverFontCheck then used[r.font] = (used[r.font] or 0) + 1 end
        end
    end
    return used
end

scenario("text is drawn in the client's own font until another is picked", function()
    local default, pick = "Fonts\\GAMEDEFAULT.TTF", "Fonts\\ARIALN.TTF"
    local used = fontsInUse()
    check(used[default] and next(used) == default and next(used, default) == nil, "some text is not in the game's own font")
    local page = GK.modules.Options.pages[1]
    WSGForeverQueue.regions[1]:SetText("kept")
    page.textFontDrop:Pick("Arial Narrow")
    used = fontsInUse()
    check(GK.db.font == "Arial Narrow" and used[pick] and not used[default], "a picked font did not reach all the text")
    check(WSGForeverQueue.regions[1]:GetText() == "kept" and WSGForeverQueue.regions[1].fontSize == 16, "changing the font lost text or its size")
    -- The enemy frames can still have a font of their own.
    page.fontDrop:Pick("Morpheus")
    check(WSGForeverEnemy1.children[1].regions[3].font == "Fonts\\MORPHEUS.TTF" and WSGForeverQueue.regions[1].font == pick, "the enemy frames should keep their own font")
    page.fontDrop:Pick("")
    -- A font from an addon that is gone: back to the game's own.
    GK.SetTextFont("Not Installed")
    check(fontsInUse()[default] and not fontsInUse()[pick], "a missing font should fall back to the game's own")
    -- A font an addon lists but whose file is gone, which the game throws on.
    local stub = LibStub
    LibStub = function()
        return { List = function() return { "Broken" } end, Fetch = function() return "Interface\\AddOns\\MISSING.ttf" end }
    end
    GK.SetTextFont("Broken")
    GK.db.enemyFont = "Broken"
    GK.modules.Enemies:ApplyStyle()
    used = fontsInUse()
    check(used[default] and next(used) == default and next(used, default) == nil, "a broken font file should fall back to the game's own")
    GK.db.enemyFont, LibStub = nil, stub
    page.textFontDrop:Pick("")
    check(GK.db.font == nil, "Game default should clear the choice")
    WSGForeverQueue.regions[1]:SetText(nil)
end)

scenario("the combat log runs for battlegrounds only, when turned on, and survives a reload", function()
    local calls, answer = {}, nil
    LoggingCombat = function(on)
        if on == nil then
            if answer == nil then error("not allowed") end -- what Forever does
            return answer
        end
        calls[#calls + 1] = on
    end
    local function go(kind)
        sim.instanceType = kind
        sim.zone, sim.instanceID = kind == "none" and "Orgrimmar" or nil, kind == "none" and 1 or nil
        calls = {}
        sim.fire("PLAYER_ENTERING_WORLD")
        sim.run(7)
    end
    GK.db.combatLog = false
    go("none"); go("pvp")
    check(#calls == 0, "logged with the setting off")
    go("none")
    GK.db.combatLog = true
    go("none")
    check(#calls == 0, "touched the log in a city")
    go("pvp")
    check(calls[1] == true and calls[#calls] == true, "not logging in a battleground")
    check(GK.db.combatLogStarted == true, "a reload would forget to stop the log")
    go("none")
    check(#calls == 1 and calls[1] == false, "leaving did not stop the log exactly once")
    go("pvp")
    GK.db.combatLog = false
    calls = {}
    GK.Refresh()
    check(calls[1] == false, "turning the setting off mid-match left it running")
    go("none")
    GK.db.combatLog, answer = true, true
    go("pvp"); go("none")
    check(#calls == 0, "stopped a log started by hand")
    GK.db.combatLog, LoggingCombat = false, nil
    go("pvp")
    sim.instanceType, sim.zone, sim.instanceID = "pvp", nil, nil
end)

scenario("a long name is shortened by whole letters in any alphabet", function()
    local real = GK.ScoreRows
    local row = WSGForeverEnemy1
    local name
    for _, r in ipairs(row.children[1].regions) do
        if r.kind == "FontString" then name = name or r end
    end
    -- Too wide for the row unless shortened.
    name.GetUnboundedStringWidth = function(self) return (self.text or ""):find("%.$") and 50 or 500 end
    for _, case in ipairs({ { "张三丰 李四", "张三丰 李." }, { "Tear Gas", "Tear G." }, { "Жанна Шторм", "Жанна Ш." } }) do
        GK.ScoreRows = function() return { { name = case[1], classToken = "MAGE", faction = 1 - GK.PlayerFactionIndex(), deaths = 0 } } end
        sim.fire("UPDATE_BATTLEFIELD_SCORE")
        check(name:GetText() == case[2], case[1] .. " was shortened to " .. tostring(name:GetText()))
    end
    name.GetUnboundedStringWidth = nil
    GK.ScoreRows = real
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
end)

scenario("the flag rows are found on a client in another language", function()
    local old = UIWidgetTopCenterContainerFrame
    local function rows(allianceTip, hordeTip)
        local c = CreateFrame("Frame", "UIWidgetTopCenterContainerFrame")
        local made = {}
        -- Listed bottom row first, with a row that is no capture count.
        for i, r in ipairs({ { hordeTip, 400, "0/3" }, { "x", 440, "24:10" }, { allianceTip, 420, "|cffffffff1/3|r" } }) do
            made[i] = CreateFrame("Frame", nil, c)
            made[i].tooltip, made[i].top = r[1], r[2]
            made[i]:CreateFontString():SetText(r[3])
        end
        sim.fire("UPDATE_UI_WIDGET")
        return made[3], made[1]
    end
    for _, tips in ipairs({ { "Horde flag captures", "Alliance flag captures" }, { "夺取部落旗帜", "夺取联盟旗帜" } }) do
        local alliance, horde = rows(tips[1], tips[2])
        check(WSGForeverFCAlliance.anchoredTo == alliance and WSGForeverFCHorde.anchoredTo == horde, "flag rows not found with tooltip " .. tips[1])
    end
    UIWidgetTopCenterContainerFrame = old
    sim.fire("UPDATE_UI_WIDGET")
end)

-- Rez timer ---------------------------------------------------------------------

local function rezLeft()
    local text = WSGForeverRezTimer.text:GetText() or ""
    return tonumber((text:gsub("|c%x%x%x%x%x%x%x%x", ""):match("Rez: ([%d%.]+)")))
end
local function near(a, b) return a and math.abs(a - b) < 0.5 end
-- What a ghost next to the spirit healer is told, for one look.
local function nextWaveIn(seconds)
    GetAreaSpiritHealerTime = function() return seconds end
    sim.run(0.1)
    GetAreaSpiritHealerTime = nil
end

scenario("the rez timer starts over in the next battleground", function()
    newMatch()
    nextWaveIn(20)
    sim.run(1)
    check(near(rezLeft(), 19), "timer not running, shows " .. tostring(rezLeft()))
    sim.fire("PLAYER_ENTERING_WORLD", false, false)
    sim.run(1)
    check(rezLeft() == nil, "still counting from the last battleground: " .. tostring(rezLeft()))
end)

-- Last, because what comes after it runs in a fresh copy of the addon.
scenario("a reload keeps the rez timer and doesn't save a finished match again", function()
    wipe(GK.db.matches)
    newMatch()
    nextWaveIn(20)
    sim.run(1)
    GK = sim.load(dir, true)
    sim.run(2)
    check(near(rezLeft(), 17), "the rez timer should read 17 after the reload, shows " .. tostring(rezLeft()))
    -- A reload that takes longer than the wave carries on with the one after.
    sim.fire("PLAYER_LOGOUT")
    sim.time = sim.time + 20
    sim.fire("PLAYER_ENTERING_WORLD", false, true)
    sim.run(0.2)
    check(near(rezLeft(), 17 + GK.db.rezInterval - 20), "wrong wave after a slow reload: " .. tostring(rezLeft()))
    sim.scores = { myRow() }
    sim.winner = 0
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    GK = sim.load(dir, true)
    sim.run(2)
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#GK.db.matches == 1, "expected 1 record, got " .. #GK.db.matches)
    newMatch()
    sim.winner = 1
    sim.fire("UPDATE_BATTLEFIELD_SCORE")
    check(#GK.db.matches == 2, "the match after it was not recorded")
    sim.printed = {}
end)

-- Release pages show RELEASE_NOTES.md, which must be the newest version's notes.
current = "release notes"
count = count + 1
do
    local want = assert(loadfile(dir .. "/tests/release_notes.lua"))("check", dir)
    local f = io.open(dir .. "/RELEASE_NOTES.md")
    local have = f and f:read("*a")
    if f then f:close() end
    check(have == want, "RELEASE_NOTES.md is out of date: run lua5.1 tests/release_notes.lua")
end

if #failures > 0 then
    sim.realPrint(#failures .. " failure(s) in " .. count .. " scenarios:")
    for _, f in ipairs(failures) do sim.realPrint("  FAIL " .. f) end
    os.exit(1)
end
sim.realPrint("ok: " .. count .. " scenarios passed")
