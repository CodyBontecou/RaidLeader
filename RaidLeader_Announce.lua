-- ==========================================================================
-- RaidLeader — Announcement Module
-- ==========================================================================
-- All chat output logic. Uses ChatThrottleLib for throttling.
-- ==========================================================================

local ADDON_NAME = "RaidLeader"
local RL = RaidLeader
local L = RaidLeader_L
local CTL = ChatThrottleLib

-- Create a module namespace
RaidLeader_Announce = {}
local Announce = RaidLeader_Announce

-- Message queue for throttled output
local messageQueue = {}
local isProcessingQueue = false
local THROTTLE_INTERVAL = 0.3 -- seconds between messages

-- ==========================================================================
-- CORE SEND FUNCTIONS
-- ==========================================================================
local function SendRaid(msg)
    if not RL:IsInRaid() then
        RL:Print(msg)
        return
    end
    local prefix = L["ANN_PREFIX"] .. " "
    if CTL then
        CTL:SendChatMessage("NORMAL", ADDON_NAME, prefix .. msg, "RAID")
    else
        SendChatMessage(prefix .. msg, "RAID")
    end
end

local function SendRaidWarning(msg)
    if not RL:IsInRaid() then
        RL:Print("|cffff0000[RW]|r " .. msg)
        return
    end
    if RL:IsRaidLeaderOrAssist() then
        if CTL then
            CTL:SendChatMessage("NORMAL", ADDON_NAME, msg, "RAID_WARNING")
        else
            SendChatMessage(msg, "RAID_WARNING")
        end
    else
        -- Fallback to raid if not leader/assist
        SendRaid(msg)
    end
end

-- Queue a message for throttled sending
local function QueueMessage(msg, isWarning)
    table.insert(messageQueue, { text = msg, warning = isWarning })
end

-- Process the message queue with throttling
local function ProcessQueue()
    if isProcessingQueue then return end
    if #messageQueue == 0 then return end

    isProcessingQueue = true

    local function SendNext()
        if #messageQueue == 0 then
            isProcessingQueue = false
            return
        end

        local entry = table.remove(messageQueue, 1)
        if entry.warning then
            SendRaidWarning(entry.text)
        else
            SendRaid(entry.text)
        end

        if #messageQueue > 0 then
            RL:ScheduleTimer(SendNext, THROTTLE_INTERVAL)
        else
            isProcessingQueue = false
        end
    end

    SendNext()
end

local function FlushAndSend()
    ProcessQueue()
end

-- ==========================================================================
-- ANNOUNCE ALL
-- ==========================================================================
function Announce:AnnounceAll(bossId)
    if not RL:IsInRaid() and not true then -- Allow testing outside raid
        RL:Print(L["ANN_NOT_IN_RAID"])
        return
    end

    local boss = RL:GetBossData(bossId)
    if not boss then
        RL:Print("No boss data for: " .. tostring(bossId))
        return
    end

    local assignments = RL:GetOrGenerateAssignments(bossId)
    if not assignments then return end

    -- Clear any pending messages
    messageQueue = {}

    -- Header
    QueueMessage(string.format(L["ANN_HEADER"], boss.name))

    -- Kill Order
    if boss.killOrder and #boss.killOrder > 0 then
        QueueMessage(string.format(L["ANN_KILL_ORDER"], table.concat(boss.killOrder, " > ")))
    end

    -- Tank Assignments
    self:QueueTankAnnouncements(assignments)

    -- Healer Assignments
    self:QueueHealerAnnouncements(assignments)

    -- Interrupt Assignments
    self:QueueInterruptAnnouncements(assignments)

    -- Mechanics
    self:QueueMechanicAnnouncements(bossId, boss)

    -- Raid Warnings
    if boss.raidWarnings then
        for _, rw in ipairs(boss.raidWarnings) do
            QueueMessage(rw, true)
        end
    end

    FlushAndSend()
end

-- ==========================================================================
-- ANNOUNCE ASSIGNMENTS ONLY
-- ==========================================================================
function Announce:AnnounceAssignments(bossId)
    local boss = RL:GetBossData(bossId)
    if not boss then return end

    local assignments = RL:GetOrGenerateAssignments(bossId)
    if not assignments then return end

    messageQueue = {}

    QueueMessage(string.format(L["ANN_HEADER"], boss.name))

    if boss.killOrder and #boss.killOrder > 0 then
        QueueMessage(string.format(L["ANN_KILL_ORDER"], table.concat(boss.killOrder, " > ")))
    end

    self:QueueTankAnnouncements(assignments)
    self:QueueHealerAnnouncements(assignments)
    self:QueueInterruptAnnouncements(assignments)

    FlushAndSend()
end

-- ==========================================================================
-- ANNOUNCE KILL ORDER ONLY
-- ==========================================================================
function Announce:AnnounceKillOrder(bossId)
    local boss = RL:GetBossData(bossId)
    if not boss then return end

    messageQueue = {}

    if boss.killOrder and #boss.killOrder > 0 then
        QueueMessage(string.format(L["ANN_KILL_ORDER"], table.concat(boss.killOrder, " > ")))
    end

    FlushAndSend()
end

-- ==========================================================================
-- ANNOUNCE MECHANICS ONLY
-- ==========================================================================
function Announce:AnnounceMechanics(bossId)
    local boss = RL:GetBossData(bossId)
    if not boss then return end

    messageQueue = {}

    QueueMessage(L["ANN_SECTION_MECHANICS"])
    self:QueueMechanicAnnouncements(bossId, boss)

    FlushAndSend()
end

-- ==========================================================================
-- ANNOUNCE RAID WARNINGS ONLY
-- ==========================================================================
function Announce:AnnounceRaidWarnings(bossId)
    local boss = RL:GetBossData(bossId)
    if not boss then return end

    messageQueue = {}

    if boss.raidWarnings then
        for _, rw in ipairs(boss.raidWarnings) do
            QueueMessage(rw, true)
        end
    end

    FlushAndSend()
end

-- ==========================================================================
-- ANNOUNCE TRASH MECHANICS
-- ==========================================================================
function Announce:AnnounceTrashMechanics(raidKey)
    local trashData = RL:GetTrashData(raidKey)
    if not trashData then return end

    messageQueue = {}

    QueueMessage("=== TRASH MECHANICS ===")

    for _, trashMob in ipairs(trashData) do
        if trashMob.mechanics then
            for _, mech in ipairs(trashMob.mechanics) do
                QueueMessage("[" .. mech.role .. "] " .. mech.message)
            end
        end
    end

    FlushAndSend()
end

-- ==========================================================================
-- QUEUE HELPERS
-- ==========================================================================
function Announce:QueueTankAnnouncements(assignments)
    if not assignments.tanks or #assignments.tanks == 0 then return end

    QueueMessage(L["ANN_SECTION_TANKS"])

    for _, tankSlot in ipairs(assignments.tanks) do
        local target = tankSlot.target or "Unknown"
        local players = tankSlot.players or {}
        local parts = {}

        if tankSlot.labels then
            for i, label in ipairs(tankSlot.labels) do
                local pName = players[i] or L["UI_NO_PLAYER"]
                table.insert(parts, label .. ": " .. pName)
            end
        else
            for i, pName in ipairs(players) do
                table.insert(parts, pName or L["UI_NO_PLAYER"])
            end
        end

        local line = target .. " " .. table.concat(parts, " | ")

        -- Add class-specific note inline
        if tankSlot.class then
            line = line .. " (" .. tankSlot.class .. " tank)"
        end

        -- Append brief notes if notable
        if tankSlot.notes and tankSlot.notes:find("DO NOT") then
            -- Extract the "DO NOT" part for emphasis
            local doNotPart = tankSlot.notes:match("(DO NOT[^%.]+)")
            if doNotPart then
                line = line .. " — " .. doNotPart
            end
        end

        QueueMessage(line)
    end
end

function Announce:QueueHealerAnnouncements(assignments)
    if not assignments.healers or #assignments.healers == 0 then return end

    QueueMessage(L["ANN_SECTION_HEALERS"])

    for _, healSlot in ipairs(assignments.healers) do
        local assignedTo = healSlot.assignedTo or "Unknown"
        local players = healSlot.players or {}

        if #players > 0 then
            QueueMessage(assignedTo .. ": " .. table.concat(players, ", "))
        else
            QueueMessage(assignedTo .. ": " .. L["UI_NO_PLAYER"])
        end
    end
end

function Announce:QueueInterruptAnnouncements(assignments)
    if not assignments.interrupts or #assignments.interrupts == 0 then return end

    QueueMessage(L["ANN_SECTION_INTERRUPTS"])

    for _, intSlot in ipairs(assignments.interrupts) do
        local target = intSlot.target or "Unknown"
        local ability = intSlot.ability or ""
        local players = intSlot.players or {}

        if #players > 0 then
            QueueMessage(target .. " (" .. ability .. "): " .. table.concat(players, ", "))
        else
            QueueMessage(target .. " (" .. ability .. "): " .. L["UI_NO_PLAYER"])
        end
    end
end

function Announce:QueueMechanicAnnouncements(bossId, boss)
    if not boss.mechanics or #boss.mechanics == 0 then return end

    QueueMessage(L["ANN_SECTION_MECHANICS"])

    for i, mech in ipairs(boss.mechanics) do
        -- Check if this mechanic is toggled on
        if RL:GetMechanicToggle(bossId, i) then
            local rolePrefix = ""
            if mech.role and mech.role ~= "ALL" then
                rolePrefix = "[" .. mech.role .. "] "
            end
            QueueMessage(rolePrefix .. mech.message)
        end
    end
end
