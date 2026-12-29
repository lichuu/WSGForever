---@meta
-- What the data shared between files looks like, for the wowlua-ls checker
-- (see Tests in the README). The game never loads this file: it is not in the
-- .toc, and the packager leaves it out.

-- Which flag: the Alliance flag is carried by a Horde player, and the other way round.
---@alias WSGForever.Flag "Alliance"|"Horde"
-- A side as the scoreboard numbers it: 0 Horde, 1 Alliance.
---@alias WSGForever.Side 0|1
---@alias WSGForever.BarKey "wsg"|"ab"|"ds"

-- What is known about one flag.
---@class WSGForever.FlagState
---@field holder? string who carries it, if known
---@field unit? string the carrier's unit
---@field droppedAt? number
---@field fromSlot? boolean the unit came from the game's carrier slots
---@field lostAt? number its slot emptied: dropped, unless a capture follows

-- A part of the addon. Core calls these on every module that has them.
---@class WSGForever.Module
---@field Init? fun(self: table)
---@field Refresh? fun(self: table)
---@field OutOfCombat? fun(self: table)

-- GK.modules, by name.
---@class WSGForever.Modules
---@field AutoAssist WSGForever.AutoAssist
---@field BattleMap WSGForever.BattleMap
---@field BlizzCarriers WSGForever.BlizzCarriers
---@field Callouts WSGForever.Callouts
---@field Carriers WSGForever.Carriers
---@field CombatLog WSGForever.CombatLog
---@field Enemies WSGForever.Enemies
---@field History WSGForever.History
---@field MatchTimer WSGForever.MatchTimer
---@field Options WSGForever.Options
---@field Peers WSGForever.Peers
---@field Queue WSGForever.Queue
---@field RaidFlag WSGForever.RaidFlag
---@field RezTimer WSGForever.RezTimer
---@field Scoreboard WSGForever.Scoreboard

-- A saved place on the screen: point, relative point, x, y.
---@class WSGForever.Position
---@field [1] string
---@field [2] string
---@field [3] number
---@field [4] number

-- A frame that has been through GK.MakeMovable.
---@class WSGForever.Mover : Frame
---@field gkKey string its name on screen, and its key in db.positions and db.scales
---@field gkDefault WSGForever.Position
---@field gkHandle WSGForever.MoverHandle
---@field gkDefaultScale? number

---@class WSGForever.MoverHandle : Frame, BackdropTemplate
---@field label FontString

-- One of the game's rows at the top of the screen, with a flag and its count.
---@class WSGForever.FlagWidget : Frame
---@field tooltip? string

-- A line of the match history, and of a list to pick from in the settings.
---@class WSGForever.HistoryLine : Button
---@field match? WSGForever.Match
---@class WSGForever.PickLine : Button
---@field value? string
---@field text FontString

-- A callout as written in Callouts.lua, before it is a button.
---@class WSGForever.CalloutSpec
---@field name string the button's global name, which key bindings use
---@field label string
---@field icon number|string
---@field msg? string the line it sends; none while a custom slot is empty
---@field bind? string its name in the Key Bindings menu
---@field dim? boolean
---@field custom? number which custom slot, for your own callouts

---@class WSGForever.CalloutButton : Button, SecureActionButtonTemplate
---@field msg? string
---@field custom? number
---@field icon Texture
---@field text FontString

---@class WSGForever.CalloutBar : WSGForever.Mover
---@field barKey WSGForever.BarKey
---@field rows WSGForever.CalloutButton[][]
---@field custom WSGForever.CalloutButton[]
---@field ad WSGForever.CalloutButton
---@field all WSGForever.CalloutButton[]

-- A custom callout as saved.
---@class WSGForever.CustomCallout
---@field label string
---@field msg string
---@field icon? number|string

-- A square on a callout bar's board: row, column.
---@class WSGForever.Cell
---@field [1] number
---@field [2] number

-- One player on the scoreboard, with only what the game let us read.
---@class WSGForever.ScoreRow
---@field name string
---@field classToken? string
---@field faction? WSGForever.Side
---@field deaths? number

-- The numbers from one line of the scoreboard; any of them can be missing.
---@class WSGForever.MatchNumbers
---@field kills? number
---@field hk? number
---@field deaths? number
---@field honor? number
---@field damage? number
---@field healing? number
---@field caps? number
---@field returns? number

-- A battleground as saved in db.matches: your numbers and the result. One you
-- left early has no numbers.
---@class WSGForever.Match : WSGForever.MatchNumbers
---@field at number when it ended or you left; when you went in if you logged out of it
---@field map string
---@field result "win"|"loss"|"draw"|"left"
---@field who? string the character who played it
---@field side? WSGForever.Side
---@field score? string yours first, "3-1"
---@field seconds? number
---@field teams? WSGForever.MatchTeams
---@field partial? boolean the other team was missing when it was saved
---@field imported? boolean from Nova Instance Tracker

---@class WSGForever.MatchTeams
---@field mine WSGForever.MatchPlayer[]
---@field theirs WSGForever.MatchPlayer[]

-- Name, class token, kills, deaths, honorable kills, honor, damage, healing.
---@class WSGForever.MatchPlayer
---@field [1] string
---@field [2]? string
---@field [3]? number
---@field [4]? number
---@field [5]? number
---@field [6]? number
---@field [7]? number
---@field [8]? number
