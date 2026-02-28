# RaidLeader — TBC Classic Raid Assignment Addon

A World of Warcraft TBC Classic (2.5.4) addon that automates raid assignments, announcements, and coordination for raid leaders.

## Current Raid Support
- **Gruul's Lair** — High King Maulgar (council fight) + Gruul the Dragonkiller + all notable trash

## Installation

1. Download or clone this repository into your WoW TBC Classic addons folder:
   ```
   World of Warcraft/_classic_/Interface/AddOns/RaidLeader/
   ```

2. **Required Libraries** — Download and place the following libraries in the `Libs/` folder. Each library should be in its own subfolder matching the names in `Libs/embeds.xml`:

   | Library | Source |
   |---------|--------|
   | LibStub | https://www.curseforge.com/wow/addons/libstub |
   | CallbackHandler-1.0 | (bundled with Ace3) |
   | AceAddon-3.0 | https://www.curseforge.com/wow/addons/ace3 |
   | AceDB-3.0 | (bundled with Ace3) |
   | AceEvent-3.0 | (bundled with Ace3) |
   | AceConsole-3.0 | (bundled with Ace3) |
   | AceHook-3.0 | (bundled with Ace3) |
   | AceTimer-3.0 | (bundled with Ace3) |
   | AceComm-3.0 | (bundled with Ace3) |
   | AceSerializer-3.0 | (bundled with Ace3) |
   | AceGUI-3.0 | (bundled with Ace3) |
   | ChatThrottleLib | https://www.curseforge.com/wow/addons/chatthrottlelib |
   | LibGroupTalents-1.0 | https://www.curseforge.com/wow/addons/libgrouptalents-1-0 |
   | LibDeflate | https://github.com/SafeteeWoW/LibDeflate |
   | LibDataBroker-1.1 | https://www.curseforge.com/wow/addons/libdatabroker-1-1 |
   | LibDBIcon-1.0 | https://www.curseforge.com/wow/addons/libdbicon-1-0 |

3. Reload your UI (`/reload`).

## Slash Commands

| Command | Description |
|---------|-------------|
| `/rl` | Open the main assignment UI |
| `/rl scan` | Force re-scan of raid roster (specs, roles) |
| `/rl boss <id>` | Set active boss (e.g. `highking_maulgar`, `gruul`) |
| `/rl announce` | Announce full assignments + mechanics to raid chat |
| `/rl warn` | Send only raid warnings to RAID_WARNING |
| `/rl sync` | Broadcast current assignments to all addon users |
| `/rl reset` | Reset all manual overrides for the current boss |
| `/rl help` | Show command help |

## Features

### Roster Scanning
- Automatically scans raid on join and roster changes
- Uses **LibGroupTalents-1.0** for TBC Classic spec detection (inspects talent trees)
- Classifies every player: TANK, HEALER, MDPS, RDPS
- Manual `/rl scan` to force re-scan

### Auto-Assignment Engine
- Matches players to boss assignment slots by role, class, and count
- Healer distribution: prefers Paladins for tank healing, Shamans for raid healing
- Interrupt assignment: prefers Rogues > Warriors > Shamans > Mages
- Class-specific slots (e.g. Mage tank for Krosh Firehand)
- All auto-assignments can be manually overridden via the UI

### Assignment UI
- **Minimap button**: Left-click opens UI, right-click opens quick announce menu
- **Encounter dropdown**: Select any boss or trash
- **Assignment panel**: Shows all slots with assigned player names
  - White = auto-assigned, Yellow = manually overridden
  - Click any player name to open a picker with valid candidates
  - "X" button to reset individual overrides
- **Mechanics checklist**: Enable/disable individual warning lines
- **Announce buttons**: Assignments, Kill Order, Mechanics, or All

### Announcements
- All output via `SendChatMessage` to RAID channel
- Critical warnings sent to RAID_WARNING
- Throttled through ChatThrottleLib to prevent disconnects
- Format example for High King Maulgar:

```
[RaidLeader] === High King Maulgar ===
[RaidLeader] KILL ORDER: Blindeye > Olm > Kiggler > Krosh > Maulgar
[RaidLeader] --- TANKS ---
[RaidLeader] Maulgar MT: Thunderbrew | OT: Ironforge
[RaidLeader] Krosh Firehand Mage Tank: Frostbolt (MAGE tank)
[RaidLeader] Blindeye: Stormrage | Olm: Darkspear | Kiggler: Wildhammer
[RaidLeader] --- HEALERS ---
[RaidLeader] Maulgar tanks: Lighthope, Silverhand
[RaidLeader] Mage tank (Krosh): Naaru
[RaidLeader] Raid healing: Earthfury, Nordrassil, Doomhammer
[RaidLeader] --- INTERRUPTS ---
[RaidLeader] Blindeye the Seer (Prayer of Healing): Shadowstep, Earthshatter
[RaidLeader] --- MECHANICS ---
[RaidLeader] [MDPS] MELEE: Move OUT on Maulgar Whirlwind
[RAID WARNING] KILL ORDER: Blindeye > Olm > Kiggler > Krosh > Maulgar (last)
[RAID WARNING] Mage tank on Krosh — DO NOT dispel his shield!
```

### Sync
- Raid leader/assists can broadcast assignments to all addon users
- Non-leader members receive and display assignments silently
- Uses AceComm + AceSerializer + LibDeflate compression

---

## Data Schema — Authoring Raid Packs

RaidLeader's encounter data is **completely decoupled** from the engine. Each raid is a standalone Lua file in `Data/` that populates the global `RaidLeader_Data` table.

### Adding a New Raid Pack

1. Create a new file, e.g. `Data/SerpentshrineCavern.lua`
2. Add it to `RaidLeader.toc` (before the engine files)
3. Populate `RaidLeader_Data["SerpentshrineCavern"]` with the schema below
4. The engine will automatically discover and index all encounters

### Schema Reference

```lua
RaidLeader_Data["YourRaidKey"] = {
    -- Display name for the raid instance
    name = "Your Raid Name",

    -- Sort order in the UI dropdown (lower = first)
    order = 1,

    -- Boss encounters (array, ordered)
    bosses = {
        {
            -- Unique identifier (used in /rl boss <id> and internally)
            id = "unique_boss_id",

            -- Display name
            name = "Boss Display Name",

            -- Kill order (array of target names, displayed left-to-right)
            -- For single-target bosses, just one entry
            killOrder = { "Add1", "Add2", "Boss" },

            -- Assignment definitions
            assignments = {

                -- Tank slots (array)
                tanks = {
                    {
                        -- What this tank is tanking
                        target = "Target Name",

                        -- Role required: always "TANK" unless class-specific
                        role = "TANK",

                        -- Optional: restrict to a specific class (uppercase english)
                        -- e.g. "MAGE" for mage-tanking
                        class = nil,

                        -- How many players needed for this slot
                        count = 1,

                        -- Labels for each sub-slot (array, length = count)
                        -- e.g. { "MT", "OT" } for a 2-tank slot
                        labels = { "Tank" },

                        -- Free-text notes shown in the UI
                        notes = "Strategy notes for this tank assignment.",
                    },
                },

                -- Healer slots (array)
                healers = {
                    {
                        -- What this healer group is healing
                        assignedTo = "Main tank",

                        -- Number of healers, or "remaining" to fill all unassigned
                        count = 2,

                        -- Free-text notes
                        notes = "Healing strategy notes.",
                    },
                },

                -- Interrupt slots (array)
                interrupts = {
                    {
                        -- Target mob to interrupt
                        target = "Target Name",

                        -- Ability to interrupt
                        ability = "Ability Name",

                        -- Class restriction: "any" or uppercase class name
                        class = "any",

                        -- How many interrupters
                        count = 2,

                        -- Free-text notes
                        notes = "Interrupt rotation notes.",
                    },
                },
            },

            -- Mechanic warnings (array)
            -- Each is a role-targeted message shown in the UI checklist
            -- and announced with /rl announce
            mechanics = {
                {
                    -- Target role: "ALL", "TANK", "HEAL", "MDPS", "RDPS"
                    role = "ALL",

                    -- The warning message text
                    message = "Description of the mechanic and what to do.",
                },
            },

            -- Raid warnings (array of strings)
            -- Sent to RAID_WARNING channel (short, punchy reminders)
            raidWarnings = {
                "Short critical reminder for the whole raid",
            },
        },
    },

    -- Trash mob data (array)
    trash = {
        {
            -- Mob name
            name = "Trash Mob Name",

            -- Mechanic warnings (same format as boss mechanics)
            mechanics = {
                {
                    role = "ALL",
                    message = "What to watch for on this trash mob.",
                },
            },
        },
    },
}
```

### Schema Field Reference

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `name` | string | ✅ | Display name for the raid |
| `order` | number | ❌ | Sort order in UI (default: 99) |
| `bosses` | array | ✅ | List of boss encounters |
| `bosses[].id` | string | ✅ | Unique identifier (alphanumeric + underscore) |
| `bosses[].name` | string | ✅ | Display name |
| `bosses[].killOrder` | array | ❌ | Ordered target names |
| `bosses[].assignments.tanks` | array | ❌ | Tank assignment slots |
| `bosses[].assignments.healers` | array | ❌ | Healer assignment slots |
| `bosses[].assignments.interrupts` | array | ❌ | Interrupt assignment slots |
| `bosses[].mechanics` | array | ❌ | Mechanic warning messages |
| `bosses[].raidWarnings` | array | ❌ | Short raid warning strings |
| `trash` | array | ❌ | Trash mob definitions |
| `trash[].name` | string | ✅ | Mob name |
| `trash[].mechanics` | array | ✅ | Mechanic warnings |

### Role Values

| Value | Meaning |
|-------|---------|
| `"TANK"` | Tank role |
| `"HEALER"` | Healer role |
| `"MDPS"` | Melee DPS |
| `"RDPS"` | Ranged DPS |
| `"ALL"` | All raid members |
| `"HEAL"` | Alias for HEALER (used in mechanic messages) |

### Class Values (for `class` fields)

Use the uppercase English class file name:
`WARRIOR`, `PALADIN`, `DRUID`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `HUNTER`, `ROGUE`

---

## Architecture Notes

- **Ace3 Framework**: AceAddon, AceDB (profiles per character), AceGUI, AceComm, AceSerializer, AceEvent, AceTimer, AceConsole
- **LibGroupTalents-1.0**: TBC Classic has no `GetSpecialization()` — this library inspects talent trees via `NotifyInspect`/`GetTalentInfo` to determine dominant tree
- **LibDeflate**: Compresses sync payloads for addon channel communication
- **ChatThrottleLib**: Prevents disconnects from rapid `SendChatMessage` calls
- **LibDataBroker + LibDBIcon**: Minimap button support

### File Structure

```
RaidLeader/
├── RaidLeader.toc          # Addon manifest (Interface: 20504)
├── RaidLeader.lua          # Core: init, scanning, assignment engine, comms
├── RaidLeader_UI.lua       # AceGUI-based assignment editor
├── RaidLeader_Announce.lua # Chat output and throttling
├── Data/
│   └── GruulsLair.lua      # Gruul's Lair encounter data
├── Locale/
│   └── enUS.lua            # English localization strings
├── Libs/
│   ├── embeds.xml          # Library loader
│   └── (library folders)   # Ace3 + supporting libs
└── README.md               # This file
```

### Feral Druid Note

LibGroupTalents reports the dominant talent tree but cannot distinguish bear (tank) from cat (melee DPS) for Feral druids. The engine uses a heuristic (40+ Feral points + MAINTANK raid role = bear), but raid leaders should verify and override Feral druid assignments in the UI.

### Mage Tank Note

For encounters requiring a Mage tank (e.g. Krosh Firehand), the engine picks the first available Mage. Since gear/spec suitability cannot be fully detected via talents alone, **always verify the Mage tank assignment before announcing**.

## License

This addon is provided as-is for the WoW TBC Classic community.
