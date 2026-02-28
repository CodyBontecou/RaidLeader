-- ==========================================================================
-- RaidLeader — Core Addon
-- ==========================================================================
-- Handles: initialization, roster scanning, spec detection, assignment
-- engine, data management, slash commands, addon comms.
-- ==========================================================================

local ADDON_NAME = "RaidLeader"
local L = RaidLeader_L

-- Create the Ace3 addon
local RL = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME,
    "AceEvent-3.0",
    "AceConsole-3.0",
    "AceComm-3.0",
    "AceSerializer-3.0",
    "AceTimer-3.0"
)

-- Make globally accessible for other files
RaidLeader = RL

-- Library references
local LGT       = LibStub("LibGroupTalents-1.0", true)
local LibDeflate = LibStub("LibDeflate", true)
local LDB       = LibStub("LibDataBroker-1.1", true)
local LDBIcon   = LibStub("LibDBIcon-1.0", true)
local CTL       = ChatThrottleLib

-- Constants
local COMM_PREFIX = "RAIDLEADER"
local VERSION = "1.0.0"

-- ==========================================================================
-- SPEC -> ROLE MAPPING (TBC Classic)
-- ==========================================================================
local CLASS_SPEC_ROLES = {
    WARRIOR = {
        [1] = "MDPS",   -- Arms
        [2] = "MDPS",   -- Fury
        [3] = "TANK",   -- Protection
    },
    PALADIN = {
        [1] = "HEALER", -- Holy
        [2] = "TANK",   -- Protection
        [3] = "MDPS",   -- Retribution
    },
    DRUID = {
        [1] = "RDPS",   -- Balance
        [2] = "TANK",   -- Feral (default to TANK; cat detection below)
        [3] = "HEALER", -- Restoration
    },
    PRIEST = {
        [1] = "HEALER", -- Discipline
        [2] = "HEALER", -- Holy
        [3] = "RDPS",   -- Shadow
    },
    SHAMAN = {
        [1] = "RDPS",   -- Elemental
        [2] = "MDPS",   -- Enhancement
        [3] = "HEALER", -- Restoration
    },
    MAGE = {
        [1] = "RDPS",   -- Arcane
        [2] = "RDPS",   -- Fire
        [3] = "RDPS",   -- Frost
    },
    WARLOCK = {
        [1] = "RDPS",   -- Affliction
        [2] = "RDPS",   -- Demonology
        [3] = "RDPS",   -- Destruction
    },
    HUNTER = {
        [1] = "RDPS",   -- Beast Mastery
        [2] = "RDPS",   -- Marksmanship
        [3] = "RDPS",   -- Survival
    },
    ROGUE = {
        [1] = "MDPS",   -- Assassination
        [2] = "MDPS",   -- Combat
        [3] = "MDPS",   -- Subtlety
    },
}

-- Interrupt capability ranking by class (higher = more preferred for interrupt assignments)
local INTERRUPT_PRIORITY = {
    WARRIOR = 4,  -- Pummel / Shield Bash
    ROGUE   = 5,  -- Kick (lowest cooldown)
    SHAMAN  = 3,  -- Earth Shock
    MAGE    = 2,  -- Counterspell
    PALADIN = 1,  -- Hammer of Justice (stun, long CD)
}

-- Healer assignment preferences: class -> best role
-- Higher number = more preferred for that assignment type
local HEALER_TANK_PREF = {
    PALADIN = 5,  -- Best single-target tank healer in TBC
    PRIEST  = 3,  -- Discipline/Holy good for tanks
    DRUID   = 2,  -- HoTs decent for tank healing
    SHAMAN  = 1,  -- Chain heal better for raid
}

local HEALER_RAID_PREF = {
    SHAMAN  = 5,  -- Chain Heal king
    DRUID   = 4,  -- HoTs + Tranquility
    PRIEST  = 3,  -- CoH / PoH
    PALADIN = 1,  -- Mostly single-target
}

-- ==========================================================================
-- DATABASE DEFAULTS
-- ==========================================================================
local DB_DEFAULTS = {
    profile = {
        -- Cached raid roster: { [name] = { class, role, spec, level, online } }
        roster = {},
        -- Currently active boss ID
        activeBoss = nil,
        -- Active raid instance key (e.g. "GruulsLair")
        activeRaid = nil,
        -- Manual overrides per boss: { [bossId] = { [slotKey] = playerName } }
        overrides = {},
        -- Generated assignments per boss: { [bossId] = { ... } }
        assignments = {},
        -- Mechanic warning toggles: { [bossId] = { [index] = true/false } }
        mechanicToggles = {},
        -- Minimap icon
        minimap = {
            hide = false,
        },
    },
}

-- ==========================================================================
-- INITIALIZATION
-- ==========================================================================
function RL:OnInitialize()
    -- Setup saved variables
    self.db = LibStub("AceDB-3.0"):New("RaidLeaderDB", DB_DEFAULTS, true)

    -- Register comm prefix
    self:RegisterComm(COMM_PREFIX)

    -- Build encounter lookup table from all loaded data packs
    self:BuildEncounterIndex()

    -- Register slash commands
    self:RegisterChatCommand("rl", "HandleSlashCommand")
    self:RegisterChatCommand("raidleader", "HandleSlashCommand")

    -- Setup minimap button via LDB
    if LDB and LDBIcon then
        local dataObj = LDB:NewDataObject("RaidLeader", {
            type  = "launcher",
            icon  = "Interface\\Icons\\Spell_Nature_WispSplode",
            label = "RaidLeader",
            OnClick = function(_, button)
                if button == "LeftButton" then
                    RL:ToggleUI()
                elseif button == "RightButton" then
                    RL:ShowQuickAnnounceMenu()
                end
            end,
            OnTooltipShow = function(tooltip)
                tooltip:AddLine("RaidLeader", 1, 0.82, 0)
                tooltip:AddLine("Left-click: Open Assignment UI", 1, 1, 1)
                tooltip:AddLine("Right-click: Quick Announce", 1, 1, 1)
            end,
        })
        LDBIcon:Register("RaidLeader", dataObj, self.db.profile.minimap)
    end

    self:Print(string.format(L["ADDON_LOADED"], VERSION))
end

function RL:OnEnable()
    -- Register events
    self:RegisterEvent("RAID_ROSTER_UPDATE", "OnRaidRosterUpdate")
    self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnRaidRosterUpdate")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnPlayerEnteringWorld")

    -- LibGroupTalents callbacks
    if LGT then
        LGT.RegisterCallback(self, "LibGroupTalents_Update", "OnTalentUpdate")
    end
end

function RL:OnDisable()
    if LGT then
        LGT.UnregisterCallback(self, "LibGroupTalents_Update")
    end
end

-- ==========================================================================
-- ENCOUNTER INDEX
-- ==========================================================================
-- Builds a flat lookup: encounterIndex[bossId] = { raidKey, bossData, raidData }
-- Also builds lists for the UI dropdown.
function RL:BuildEncounterIndex()
    self.encounterIndex = {}
    self.raidList = {}       -- { { key = "GruulsLair", name = "Gruul's Lair" }, ... }
    self.bossList = {}       -- { { id = "highking_maulgar", name = "...", raidKey = "..." }, ... }
    self.trashByRaid = {}    -- { ["GruulsLair"] = { ... } }

    if not RaidLeader_Data then return end

    for raidKey, raidData in pairs(RaidLeader_Data) do
        table.insert(self.raidList, { key = raidKey, name = raidData.name, order = raidData.order or 99 })

        if raidData.bosses then
            for _, boss in ipairs(raidData.bosses) do
                self.encounterIndex[boss.id] = {
                    raidKey  = raidKey,
                    boss     = boss,
                    raidData = raidData,
                }
                table.insert(self.bossList, {
                    id      = boss.id,
                    name    = boss.name,
                    raidKey = raidKey,
                })
            end
        end

        if raidData.trash then
            self.trashByRaid[raidKey] = raidData.trash
        end
    end

    -- Sort raids by order
    table.sort(self.raidList, function(a, b) return a.order < b.order end)
end

-- ==========================================================================
-- ROSTER SCANNING
-- ==========================================================================
function RL:OnPlayerEnteringWorld()
    if IsInRaid() then
        self:ScheduleTimer("ScanRoster", 3)
    end
end

function RL:OnRaidRosterUpdate()
    if IsInRaid() then
        self:ScanRoster()
    end
end

function RL:OnTalentUpdate(event, name, unit)
    if not name or not IsInRaid() then return end
    -- Update the specific player's spec/role
    local roster = self.db.profile.roster
    if roster[name] then
        local role = self:DetectRole(name, roster[name].class)
        if role then
            roster[name].role = role
            roster[name].spec = self:GetSpecName(name, roster[name].class)
        end
    end
end

function RL:ScanRoster()
    if not IsInRaid() then
        self:Print(L["SCAN_NOT_IN_RAID"])
        return
    end

    local numMembers = GetNumRaidMembers() or GetNumGroupMembers() or 0
    if numMembers == 0 then return end

    local roster = {}
    local scanCount = 0

    self:Print(L["SCAN_START"])

    for i = 1, numMembers do
        local name, rank, subgroup, level, class, fileName, zone, online, isDead, role, isML = GetRaidRosterInfo(i)
        if name then
            -- Strip realm name if present
            local shortName = name:match("^([^%-]+)") or name
            roster[shortName] = {
                name      = shortName,
                fullName  = name,
                class     = fileName or class,
                classLocal = class,
                level     = level or 70,
                online    = online,
                subgroup  = subgroup,
                rank      = rank,
                raidIndex = i,
                role      = "UNKNOWN",
                spec      = nil,
            }
            scanCount = scanCount + 1
        end
    end

    self.db.profile.roster = roster
    self.scanTotal = scanCount
    self.scanDone = 0

    -- Now trigger talent detection
    if LGT then
        for name, info in pairs(roster) do
            local role = self:DetectRole(name, info.class)
            if role then
                info.role = role
                info.spec = self:GetSpecName(name, info.class)
                self.scanDone = (self.scanDone or 0) + 1
            end
        end
    else
        -- Fallback: use raid role assignments if LibGroupTalents not available
        for name, info in pairs(roster) do
            info.role = self:FallbackRoleDetect(info)
            self.scanDone = (self.scanDone or 0) + 1
        end
    end

    self:PrintScanResults()
end

function RL:DetectRole(name, classFile)
    if not LGT or not classFile then return nil end

    -- LibGroupTalents-1.0 API: GetGUIDTalentSpec or per-tree point counts
    local t1, t2, t3 = LGT:GetTalentTabPoints(name)
    if not t1 then return nil end

    local specMapping = CLASS_SPEC_ROLES[classFile]
    if not specMapping then return nil end

    -- Determine dominant tree (1-indexed)
    local dominantTree = 1
    local maxPoints = t1
    if t2 > maxPoints then dominantTree = 2; maxPoints = t2 end
    if t3 > maxPoints then dominantTree = 3; maxPoints = t3 end

    -- Special case: Feral Druid — distinguish bear (tank) vs cat (melee DPS)
    -- Heuristic: if Feral is dominant and they have points in Thick Hide (Tier 3, Feral tree)
    -- and Survival of the Fittest (deep feral tank talent), classify as TANK.
    -- Otherwise MDPS (cat).
    if classFile == "DRUID" and dominantTree == 2 then
        -- Check for deep feral bear talents via specific talent inspection
        -- Survival of the Fittest is talent 7 in Feral tree (tab 2) at tier 7
        -- In TBC, it's at position ~row 7 in the feral tree
        local isBear = self:CheckDruidBear(name)
        if isBear then
            return "TANK"
        else
            return "MDPS"
        end
    end

    return specMapping[dominantTree] or "UNKNOWN"
end

function RL:CheckDruidBear(name)
    -- Attempt to detect bear form spec via key talents
    -- Survival of the Fittest (Feral tab, tier 7ish in TBC)
    -- We look for Thick Hide + Survival of the Fittest points as tank indicators
    if not LGT then return false end

    -- LGT provides GetTalentTabPoints but not individual talent inspection
    -- Heuristic: if they have >20 points in feral AND <15 points in all other trees,
    -- and they are assigned the MAINTANK/MAINASSIST role, treat as tank
    local t1, t2, t3 = LGT:GetTalentTabPoints(name)
    if not t1 then return false end

    -- Check if they have the raid role set to tank
    local roster = self.db.profile.roster
    if roster[name] then
        local raidIndex = roster[name].raidIndex
        if raidIndex then
            local _, _, _, _, _, _, _, _, _, raidRole = GetRaidRosterInfo(raidIndex)
            if raidRole == "MAINTANK" or raidRole == "MAINASSIST" then
                return true
            end
        end
    end

    -- Deep feral (40+ in feral) with very few resto points is likely bear
    -- Cat builds typically go deep feral too, but we default feral to tank
    -- and let the raid leader override if needed
    if t2 >= 40 then
        return true
    end

    return false
end

function RL:GetSpecName(name, classFile)
    if not LGT then return nil end
    local t1, t2, t3 = LGT:GetTalentTabPoints(name)
    if not t1 then return nil end

    local specNames = {
        WARRIOR = { "Arms", "Fury", "Protection" },
        PALADIN = { "Holy", "Protection", "Retribution" },
        DRUID   = { "Balance", "Feral", "Restoration" },
        PRIEST  = { "Discipline", "Holy", "Shadow" },
        SHAMAN  = { "Elemental", "Enhancement", "Restoration" },
        MAGE    = { "Arcane", "Fire", "Frost" },
        WARLOCK = { "Affliction", "Demonology", "Destruction" },
        HUNTER  = { "Beast Mastery", "Marksmanship", "Survival" },
        ROGUE   = { "Assassination", "Combat", "Subtlety" },
    }

    local names = specNames[classFile]
    if not names then return nil end

    local dom = 1
    local maxP = t1
    if t2 > maxP then dom = 2; maxP = t2 end
    if t3 > maxP then dom = 3; maxP = t3 end

    return names[dom]
end

function RL:FallbackRoleDetect(info)
    -- Fallback without LibGroupTalents: classify purely by class
    local fallback = {
        WARRIOR = "TANK",
        PALADIN = "HEALER",
        DRUID   = "HEALER",
        PRIEST  = "HEALER",
        SHAMAN  = "HEALER",
        MAGE    = "RDPS",
        WARLOCK = "RDPS",
        HUNTER  = "RDPS",
        ROGUE   = "MDPS",
    }
    return fallback[info.class] or "UNKNOWN"
end

function RL:PrintScanResults()
    local roster = self.db.profile.roster
    local tanks, healers, mdps, rdps = 0, 0, 0, 0
    for _, info in pairs(roster) do
        if info.role == "TANK" then tanks = tanks + 1
        elseif info.role == "HEALER" then healers = healers + 1
        elseif info.role == "MDPS" then mdps = mdps + 1
        elseif info.role == "RDPS" then rdps = rdps + 1
        end
    end
    self:Print(string.format(L["SCAN_COMPLETE"], tanks, healers, mdps, rdps))
end

-- ==========================================================================
-- ROSTER QUERIES
-- ==========================================================================
function RL:GetRoster()
    return self.db.profile.roster or {}
end

function RL:GetPlayersByRole(role)
    local result = {}
    for name, info in pairs(self:GetRoster()) do
        if info.role == role then
            table.insert(result, info)
        end
    end
    -- Sort alphabetically
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

function RL:GetPlayersByClass(className)
    local result = {}
    for name, info in pairs(self:GetRoster()) do
        if info.class == className then
            table.insert(result, info)
        end
    end
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

-- ==========================================================================
-- ASSIGNMENT ENGINE
-- ==========================================================================
function RL:GenerateAssignments(bossId)
    local encounter = self.encounterIndex[bossId]
    if not encounter then
        self:Print("Unknown encounter: " .. tostring(bossId))
        return nil
    end

    local boss = encounter.boss
    local roster = self:GetRoster()
    local assignments = {
        bossId = bossId,
        bossName = boss.name,
        tanks = {},
        healers = {},
        interrupts = {},
    }

    -- Track which players are already assigned to avoid double-booking
    local assigned = {}

    -- ---- TANK ASSIGNMENTS ----
    if boss.assignments and boss.assignments.tanks then
        for _, tankSlot in ipairs(boss.assignments.tanks) do
            local slotPlayers = {}
            local count = tankSlot.count or 1
            local overrideKey = "tank_" .. (tankSlot.target or "unknown")

            for c = 1, count do
                local fullKey = overrideKey .. "_" .. c
                local playerName = self:GetOverride(bossId, fullKey)

                if not playerName then
                    -- Auto-assign
                    if tankSlot.class then
                        -- Class-specific tank (e.g. mage tank for Krosh)
                        playerName = self:FindBestPlayer(tankSlot.class, nil, assigned)
                    else
                        playerName = self:FindBestPlayer(nil, "TANK", assigned)
                    end
                end

                if playerName then
                    assigned[playerName] = true
                    table.insert(slotPlayers, playerName)
                else
                    table.insert(slotPlayers, nil)
                end
            end

            table.insert(assignments.tanks, {
                target  = tankSlot.target,
                labels  = tankSlot.labels,
                players = slotPlayers,
                notes   = tankSlot.notes,
                class   = tankSlot.class,
                slotKey = overrideKey,
            })
        end
    end

    -- ---- HEALER ASSIGNMENTS ----
    if boss.assignments and boss.assignments.healers then
        local allHealers = self:GetPlayersByRole("HEALER")
        local remainingHealers = {}
        for _, h in ipairs(allHealers) do
            if not assigned[h.name] then
                table.insert(remainingHealers, h)
            end
        end

        for _, healSlot in ipairs(boss.assignments.healers) do
            local slotPlayers = {}
            local count = healSlot.count
            local isTankHeal = healSlot.assignedTo and (
                healSlot.assignedTo:lower():find("tank") or
                healSlot.assignedTo:lower():find("mt") or
                healSlot.assignedTo:lower():find("ot")
            )
            local overrideKey = "heal_" .. (healSlot.assignedTo or "unknown"):gsub("%s+", "_"):lower()

            if count == "remaining" then
                -- Assign all unassigned healers
                local overPlayers = {}
                for _, h in ipairs(remainingHealers) do
                    if not assigned[h.name] then
                        local overKey = overrideKey .. "_" .. #overPlayers + 1
                        local ovr = self:GetOverride(bossId, overKey)
                        if ovr then
                            table.insert(overPlayers, ovr)
                            assigned[ovr] = true
                        else
                            table.insert(overPlayers, h.name)
                            assigned[h.name] = true
                        end
                    end
                end
                slotPlayers = overPlayers
            else
                count = tonumber(count) or 1
                -- Sort remaining healers by preference
                local sortedHealers = {}
                for _, h in ipairs(remainingHealers) do
                    if not assigned[h.name] then
                        table.insert(sortedHealers, h)
                    end
                end

                if isTankHeal then
                    table.sort(sortedHealers, function(a, b)
                        return (HEALER_TANK_PREF[a.class] or 0) > (HEALER_TANK_PREF[b.class] or 0)
                    end)
                else
                    table.sort(sortedHealers, function(a, b)
                        return (HEALER_RAID_PREF[a.class] or 0) > (HEALER_RAID_PREF[b.class] or 0)
                    end)
                end

                for c = 1, count do
                    local fullKey = overrideKey .. "_" .. c
                    local playerName = self:GetOverride(bossId, fullKey)

                    if not playerName and sortedHealers[1] then
                        playerName = sortedHealers[1].name
                        table.remove(sortedHealers, 1)
                    end

                    if playerName then
                        assigned[playerName] = true
                        table.insert(slotPlayers, playerName)
                    end
                end
            end

            -- Rebuild remaining list
            remainingHealers = {}
            for _, h in ipairs(allHealers) do
                if not assigned[h.name] then
                    table.insert(remainingHealers, h)
                end
            end

            table.insert(assignments.healers, {
                assignedTo = healSlot.assignedTo,
                players    = slotPlayers,
                notes      = healSlot.notes,
                slotKey    = overrideKey,
            })
        end
    end

    -- ---- INTERRUPT ASSIGNMENTS ----
    if boss.assignments and boss.assignments.interrupts then
        for _, intSlot in ipairs(boss.assignments.interrupts) do
            local slotPlayers = {}
            local count = intSlot.count or 1
            local overrideKey = "int_" .. (intSlot.target or "unknown"):gsub("%s+", "_"):lower() .. "_" .. (intSlot.ability or ""):gsub("%s+", "_"):lower()

            -- Gather candidates: anyone with interrupt capability and not yet assigned to interrupts
            local candidates = {}
            for name, info in pairs(self:GetRoster()) do
                if INTERRUPT_PRIORITY[info.class] then
                    table.insert(candidates, info)
                end
            end
            -- Sort by interrupt priority (prefer rogues, warriors, etc.)
            table.sort(candidates, function(a, b)
                return (INTERRUPT_PRIORITY[a.class] or 0) > (INTERRUPT_PRIORITY[b.class] or 0)
            end)

            local intAssigned = {}
            for c = 1, count do
                local fullKey = overrideKey .. "_" .. c
                local playerName = self:GetOverride(bossId, fullKey)

                if not playerName then
                    for _, cand in ipairs(candidates) do
                        if not intAssigned[cand.name] then
                            playerName = cand.name
                            break
                        end
                    end
                end

                if playerName then
                    intAssigned[playerName] = true
                    table.insert(slotPlayers, playerName)
                end
            end

            table.insert(assignments.interrupts, {
                target  = intSlot.target,
                ability = intSlot.ability,
                players = slotPlayers,
                notes   = intSlot.notes,
                slotKey = overrideKey,
            })
        end
    end

    -- Store in DB
    self.db.profile.assignments[bossId] = assignments
    self:Print(string.format(L["ASSIGN_GENERATED"], boss.name))

    return assignments
end

function RL:GetAssignments(bossId)
    return self.db.profile.assignments[bossId]
end

function RL:GetOrGenerateAssignments(bossId)
    local a = self:GetAssignments(bossId)
    if not a then
        a = self:GenerateAssignments(bossId)
    end
    return a
end

-- ==========================================================================
-- OVERRIDES
-- ==========================================================================
function RL:GetOverride(bossId, slotKey)
    local overrides = self.db.profile.overrides[bossId]
    if overrides then
        return overrides[slotKey]
    end
    return nil
end

function RL:SetOverride(bossId, slotKey, playerName)
    if not self.db.profile.overrides[bossId] then
        self.db.profile.overrides[bossId] = {}
    end
    self.db.profile.overrides[bossId][slotKey] = playerName
    self:Print(string.format(L["ASSIGN_OVERRIDE"], slotKey, playerName))
end

function RL:ClearOverride(bossId, slotKey)
    if self.db.profile.overrides[bossId] then
        self.db.profile.overrides[bossId][slotKey] = nil
    end
end

function RL:ResetOverrides(bossId)
    self.db.profile.overrides[bossId] = nil
    -- Also clear cached assignments so they regenerate
    self.db.profile.assignments[bossId] = nil
    self:Print(string.format(L["ASSIGN_RESET"], bossId))
end

function RL:HasOverride(bossId, slotKey)
    local overrides = self.db.profile.overrides[bossId]
    return overrides and overrides[slotKey] ~= nil
end

function RL:OverrideAssignment(slotKey, playerName)
    local bossId = self.db.profile.activeBoss
    if not bossId then
        self:Print(L["ASSIGN_NO_BOSS"])
        return
    end
    self:SetOverride(bossId, slotKey, playerName)
    -- Regenerate assignments with new override
    self:GenerateAssignments(bossId)
end

-- ==========================================================================
-- PLAYER FINDER (for auto-assignment)
-- ==========================================================================
function RL:FindBestPlayer(className, role, excludeSet)
    local roster = self:GetRoster()
    local candidates = {}

    for name, info in pairs(roster) do
        if not excludeSet[name] then
            local match = true
            if className and info.class ~= className then match = false end
            if role and info.role ~= role then match = false end
            if match then
                table.insert(candidates, info)
            end
        end
    end

    if #candidates == 0 then return nil end

    -- Sort by level descending (rough gear proxy), then alphabetical
    table.sort(candidates, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)

    return candidates[1].name
end

-- ==========================================================================
-- MECHANIC TOGGLES
-- ==========================================================================
function RL:GetMechanicToggle(bossId, index)
    local toggles = self.db.profile.mechanicToggles[bossId]
    if toggles and toggles[index] ~= nil then
        return toggles[index]
    end
    return true -- enabled by default
end

function RL:SetMechanicToggle(bossId, index, enabled)
    if not self.db.profile.mechanicToggles[bossId] then
        self.db.profile.mechanicToggles[bossId] = {}
    end
    self.db.profile.mechanicToggles[bossId][index] = enabled
end

-- ==========================================================================
-- ACTIVE BOSS MANAGEMENT
-- ==========================================================================
function RL:SetActiveBoss(bossId)
    if not self.encounterIndex[bossId] then
        self:Print("Unknown boss ID: " .. tostring(bossId))
        return false
    end
    self.db.profile.activeBoss = bossId
    self.db.profile.activeRaid = self.encounterIndex[bossId].raidKey
    self:Print("Active boss set to: " .. self.encounterIndex[bossId].boss.name)
    return true
end

function RL:GetActiveBoss()
    return self.db.profile.activeBoss
end

function RL:GetActiveBossData()
    local bossId = self:GetActiveBoss()
    if not bossId then return nil end
    local enc = self.encounterIndex[bossId]
    if not enc then return nil end
    return enc.boss, enc.raidData, enc.raidKey
end

-- ==========================================================================
-- SLASH COMMAND HANDLER
-- ==========================================================================
function RL:HandleSlashCommand(input)
    input = (input or ""):trim()
    local cmd, rest = input:match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "" then
        self:ToggleUI()
    elseif cmd == "scan" then
        self:Print(L["SCAN_FORCED"])
        self:ScanRoster()
    elseif cmd == "boss" then
        if rest and rest ~= "" then
            self:SetActiveBoss(rest:trim())
        else
            self:Print("Usage: /rl boss <id> (e.g. highking_maulgar, gruul)")
        end
    elseif cmd == "announce" then
        local bossId = self:GetActiveBoss()
        if not bossId then
            self:Print(L["ASSIGN_NO_BOSS"])
            return
        end
        RaidLeader_Announce:AnnounceAll(bossId)
    elseif cmd == "warn" then
        local bossId = self:GetActiveBoss()
        if not bossId then
            self:Print(L["ASSIGN_NO_BOSS"])
            return
        end
        RaidLeader_Announce:AnnounceRaidWarnings(bossId)
    elseif cmd == "sync" then
        self:BroadcastAssignments()
    elseif cmd == "reset" then
        local bossId = self:GetActiveBoss()
        if not bossId then
            self:Print(L["ASSIGN_NO_BOSS"])
            return
        end
        self:ResetOverrides(bossId)
    elseif cmd == "help" then
        self:Print(L["CMD_HELP"])
    else
        self:Print("Unknown command: " .. cmd .. ". Type /rl help for usage.")
    end
end

-- ==========================================================================
-- ADDON COMMUNICATION (SYNC)
-- ==========================================================================
function RL:BroadcastAssignments()
    if not IsInRaid() then
        self:Print(L["ANN_NOT_IN_RAID"])
        return
    end

    -- Check if we're leader or assist
    if not self:IsRaidLeaderOrAssist() then
        self:Print(L["SYNC_NOT_LEADER"])
        return
    end

    local bossId = self:GetActiveBoss()
    if not bossId then
        self:Print(L["ASSIGN_NO_BOSS"])
        return
    end

    local assignments = self:GetOrGenerateAssignments(bossId)
    if not assignments then return end

    local payload = {
        type = "SYNC",
        bossId = bossId,
        assignments = assignments,
        overrides = self.db.profile.overrides[bossId],
        sender = UnitName("player"),
    }

    local serialized = self:Serialize(payload)
    if not serialized then return end

    -- Compress with LibDeflate if available
    local data = serialized
    if LibDeflate then
        local compressed = LibDeflate:CompressDeflate(serialized)
        if compressed then
            data = LibDeflate:EncodeForWoWAddonChannel(compressed)
        end
    end

    self:SendCommMessage(COMM_PREFIX, data, "RAID")
    self:Print(L["SYNC_BROADCAST"])
end

function RL:OnCommReceived(prefix, message, distribution, sender)
    if prefix ~= COMM_PREFIX then return end
    if sender == UnitName("player") then return end

    -- Decompress
    local data = message
    if LibDeflate then
        local decoded = LibDeflate:DecodeForWoWAddonChannel(message)
        if decoded then
            local decompressed = LibDeflate:DecompressDeflate(decoded)
            if decompressed then
                data = decompressed
            end
        end
    end

    local success, payload = self:Deserialize(data)
    if not success or type(payload) ~= "table" then return end

    if payload.type == "SYNC" then
        -- Only apply if we're not leader/assist (members receive silently)
        if not self:IsRaidLeaderOrAssist() then
            if payload.bossId and payload.assignments then
                self.db.profile.assignments[payload.bossId] = payload.assignments
                if payload.overrides then
                    self.db.profile.overrides[payload.bossId] = payload.overrides
                end
                self.db.profile.activeBoss = payload.bossId
                self:Print(string.format(L["SYNC_RECEIVED"], sender))
            end
        end
    end
end

-- ==========================================================================
-- UTILITY
-- ==========================================================================
function RL:IsRaidLeaderOrAssist()
    if not IsInRaid() then return false end
    local numMembers = GetNumRaidMembers() or GetNumGroupMembers() or 0
    for i = 1, numMembers do
        local name, rank = GetRaidRosterInfo(i)
        if name then
            local shortName = name:match("^([^%-]+)") or name
            if shortName == UnitName("player") then
                return rank >= 1 -- 0=member, 1=assist, 2=leader
            end
        end
    end
    return false
end

function RL:IsInRaid()
    return IsInRaid() or (GetNumRaidMembers and GetNumRaidMembers() > 0)
end

function RL:GetBossData(bossId)
    local enc = self.encounterIndex[bossId]
    if enc then return enc.boss end
    return nil
end

function RL:GetTrashData(raidKey)
    return self.trashByRaid[raidKey]
end

function RL:GetClassColor(class)
    local colors = {
        WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
        PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
        DRUID   = { r = 1.00, g = 0.49, b = 0.04 },
        PRIEST  = { r = 1.00, g = 1.00, b = 1.00 },
        SHAMAN  = { r = 0.00, g = 0.44, b = 0.87 },
        MAGE    = { r = 0.25, g = 0.78, b = 0.92 },
        WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
        HUNTER  = { r = 0.67, g = 0.83, b = 0.45 },
        ROGUE   = { r = 1.00, g = 0.96, b = 0.41 },
    }
    return colors[class] or { r = 0.5, g = 0.5, b = 0.5 }
end

function RL:GetClassColorHex(class)
    local c = self:GetClassColor(class)
    return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

function RL:ColoredPlayerName(name)
    local roster = self:GetRoster()
    local info = roster[name]
    if info and info.class then
        return self:GetClassColorHex(info.class) .. name .. "|r"
    end
    return name
end
