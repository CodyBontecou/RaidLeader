-- RaidLeader Localization: enUS (default)
-- All user-facing strings are defined here for localization support.
-- To add a new locale, copy this file, rename to the locale code, and translate values.

RaidLeader_L = RaidLeader_L or {}
local L = RaidLeader_L

-- General
L["ADDON_NAME"] = "RaidLeader"
L["ADDON_LOADED"] = "RaidLeader v%s loaded. Type /rl to open."
L["ADDON_PREFIX"] = "RAIDLEADER"

-- Roles
L["TANK"] = "TANK"
L["HEALER"] = "HEALER"
L["MDPS"] = "Melee DPS"
L["RDPS"] = "Ranged DPS"
L["ALL"] = "ALL"
L["UNKNOWN"] = "Unknown"

-- Scanning
L["SCAN_START"] = "Scanning raid roster..."
L["SCAN_PROGRESS"] = "Scanning... %d/%d"
L["SCAN_COMPLETE"] = "Roster scan complete: %d tanks, %d healers, %d melee DPS, %d ranged DPS."
L["SCAN_NOT_IN_RAID"] = "You are not in a raid group."
L["SCAN_FORCED"] = "Forced roster re-scan initiated."

-- Assignments
L["ASSIGN_GENERATED"] = "Assignments generated for: %s"
L["ASSIGN_OVERRIDE"] = "Override set: %s -> %s"
L["ASSIGN_RESET"] = "All overrides reset for: %s"
L["ASSIGN_NO_BOSS"] = "No boss selected. Use /rl boss <id> to select one."
L["ASSIGN_SLOT_INVALID"] = "Invalid assignment slot: %s"
L["ASSIGN_PLAYER_INVALID"] = "Player not found in roster: %s"

-- UI Labels
L["UI_TITLE"] = "RaidLeader - Assignment Manager"
L["UI_SELECT_ENCOUNTER"] = "Select Encounter"
L["UI_ASSIGNMENTS"] = "Assignments"
L["UI_TANKS"] = "Tanks"
L["UI_HEALERS"] = "Healers"
L["UI_INTERRUPTS"] = "Interrupts"
L["UI_MECHANICS"] = "Mechanics"
L["UI_KILL_ORDER"] = "Kill Order"
L["UI_ANNOUNCE_ASSIGNMENTS"] = "Announce Assignments"
L["UI_ANNOUNCE_KILL_ORDER"] = "Announce Kill Order"
L["UI_ANNOUNCE_MECHANICS"] = "Announce Mechanics"
L["UI_ANNOUNCE_ALL"] = "Announce All"
L["UI_SCAN_ROSTER"] = "Scan Roster"
L["UI_SYNC_RAID"] = "Sync to Raid"
L["UI_RESET_AUTO"] = "Reset to Auto"
L["UI_RESET_ALL"] = "Reset All Overrides"
L["UI_MODIFIED"] = " (modified)"
L["UI_AUTO"] = " (auto)"
L["UI_TRASH_PULLS"] = "Trash Pulls"
L["UI_NO_PLAYER"] = "[Unassigned]"
L["UI_CLICK_TO_ASSIGN"] = "Click to reassign"

-- Announce
L["ANN_HEADER"] = "=== %s ==="
L["ANN_KILL_ORDER"] = "KILL ORDER: %s"
L["ANN_SECTION_TANKS"] = "--- TANKS ---"
L["ANN_SECTION_HEALERS"] = "--- HEALERS ---"
L["ANN_SECTION_INTERRUPTS"] = "--- INTERRUPTS ---"
L["ANN_SECTION_MECHANICS"] = "--- MECHANICS ---"
L["ANN_PREFIX"] = "[RaidLeader]"
L["ANN_NOT_IN_RAID"] = "Cannot announce: not in a raid group."
L["ANN_NOT_LEADER"] = "Cannot announce: you must be raid leader or assistant."

-- Sync
L["SYNC_BROADCAST"] = "Broadcasting assignments to raid..."
L["SYNC_RECEIVED"] = "Received assignment sync from %s."
L["SYNC_APPLIED"] = "Assignments updated from raid leader."
L["SYNC_NOT_LEADER"] = "Only the raid leader or assistants can broadcast assignments."

-- Slash Commands
L["CMD_HELP"] = [[Usage:
  /rl — Open main UI
  /rl scan — Re-scan raid roster
  /rl boss <id> — Select active boss (e.g. highking_maulgar, gruul)
  /rl announce — Announce assignments + mechanics
  /rl warn — Send raid warnings only
  /rl sync — Broadcast assignments to raid
  /rl reset — Reset overrides for current boss
  /rl help — Show this help]]

-- Boss / Data
L["TRASH_PULL"] = "Trash Pull"
L["NO_DATA"] = "No encounter data loaded."
