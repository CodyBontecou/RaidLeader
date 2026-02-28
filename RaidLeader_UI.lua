-- ==========================================================================
-- RaidLeader — UI Module
-- ==========================================================================
-- Assignment editor using AceGUI-3.0
-- ==========================================================================

local ADDON_NAME = "RaidLeader"
local RL = RaidLeader
local L = RaidLeader_L
local AceGUI = LibStub("AceGUI-3.0")

-- Module-level state
local mainFrame = nil
local currentBossId = nil

-- ==========================================================================
-- MAIN WINDOW
-- ==========================================================================
function RL:ToggleUI()
    if mainFrame then
        mainFrame:Release()
        mainFrame = nil
        return
    end
    self:ShowUI()
end

function RL:ShowUI()
    if mainFrame then
        mainFrame:Release()
        mainFrame = nil
    end

    mainFrame = AceGUI:Create("Frame")
    mainFrame:SetTitle(L["UI_TITLE"])
    mainFrame:SetStatusText("RaidLeader v" .. "1.0.0")
    mainFrame:SetLayout("Flow")
    mainFrame:SetWidth(700)
    mainFrame:SetHeight(600)
    mainFrame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        mainFrame = nil
    end)

    -- ---- TOP BAR: Encounter Selector + Scan + Sync ----
    local topGroup = AceGUI:Create("InlineGroup")
    topGroup:SetTitle(L["UI_SELECT_ENCOUNTER"])
    topGroup:SetFullWidth(true)
    topGroup:SetLayout("Flow")
    mainFrame:AddChild(topGroup)

    -- Encounter dropdown
    local dropdown = AceGUI:Create("Dropdown")
    dropdown:SetLabel(L["UI_SELECT_ENCOUNTER"])
    dropdown:SetRelativeWidth(0.45)

    local encounterList = {}
    local encounterOrder = {}
    for _, bossInfo in ipairs(RL.bossList) do
        encounterList[bossInfo.id] = bossInfo.name
        table.insert(encounterOrder, bossInfo.id)
    end
    -- Add trash option per raid
    for _, raidInfo in ipairs(RL.raidList) do
        local trashKey = "trash_" .. raidInfo.key
        encounterList[trashKey] = raidInfo.name .. " - " .. L["UI_TRASH_PULLS"]
        table.insert(encounterOrder, trashKey)
    end

    dropdown:SetList(encounterList, encounterOrder)

    -- Set current selection
    local activeBoss = RL:GetActiveBoss()
    if activeBoss then
        dropdown:SetValue(activeBoss)
        currentBossId = activeBoss
    end

    dropdown:SetCallback("OnValueChanged", function(_, _, val)
        currentBossId = val
        if not val:match("^trash_") then
            RL:SetActiveBoss(val)
            RL:GetOrGenerateAssignments(val)
        end
        RL:RefreshAssignmentPanel()
    end)
    topGroup:AddChild(dropdown)

    -- Scan button
    local scanBtn = AceGUI:Create("Button")
    scanBtn:SetText(L["UI_SCAN_ROSTER"])
    scanBtn:SetRelativeWidth(0.25)
    scanBtn:SetCallback("OnClick", function()
        RL:ScanRoster()
        RL:ScheduleTimer(function()
            if currentBossId and not currentBossId:match("^trash_") then
                RL:GenerateAssignments(currentBossId)
                RL:RefreshAssignmentPanel()
            end
        end, 1)
    end)
    topGroup:AddChild(scanBtn)

    -- Sync button
    local syncBtn = AceGUI:Create("Button")
    syncBtn:SetText(L["UI_SYNC_RAID"])
    syncBtn:SetRelativeWidth(0.25)
    syncBtn:SetCallback("OnClick", function()
        RL:BroadcastAssignments()
    end)
    topGroup:AddChild(syncBtn)

    -- ---- SCROLLABLE CONTENT AREA ----
    local scrollContainer = AceGUI:Create("SimpleGroup")
    scrollContainer:SetFullWidth(true)
    scrollContainer:SetFullHeight(true)
    scrollContainer:SetLayout("Fill")
    mainFrame:AddChild(scrollContainer)

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("Flow")
    scrollContainer:AddChild(scroll)

    RL._assignmentScroll = scroll

    -- ---- BOTTOM BAR: Announce Buttons ----
    local bottomGroup = AceGUI:Create("SimpleGroup")
    bottomGroup:SetFullWidth(true)
    bottomGroup:SetLayout("Flow")
    mainFrame:AddChild(bottomGroup)

    local announceAssign = AceGUI:Create("Button")
    announceAssign:SetText(L["UI_ANNOUNCE_ASSIGNMENTS"])
    announceAssign:SetRelativeWidth(0.25)
    announceAssign:SetCallback("OnClick", function()
        if currentBossId and not currentBossId:match("^trash_") then
            RaidLeader_Announce:AnnounceAssignments(currentBossId)
        end
    end)
    bottomGroup:AddChild(announceAssign)

    local announceKO = AceGUI:Create("Button")
    announceKO:SetText(L["UI_ANNOUNCE_KILL_ORDER"])
    announceKO:SetRelativeWidth(0.25)
    announceKO:SetCallback("OnClick", function()
        if currentBossId and not currentBossId:match("^trash_") then
            RaidLeader_Announce:AnnounceKillOrder(currentBossId)
        end
    end)
    bottomGroup:AddChild(announceKO)

    local announceMech = AceGUI:Create("Button")
    announceMech:SetText(L["UI_ANNOUNCE_MECHANICS"])
    announceMech:SetRelativeWidth(0.25)
    announceMech:SetCallback("OnClick", function()
        if currentBossId then
            if currentBossId:match("^trash_") then
                local raidKey = currentBossId:match("^trash_(.+)$")
                RaidLeader_Announce:AnnounceTrashMechanics(raidKey)
            else
                RaidLeader_Announce:AnnounceMechanics(currentBossId)
            end
        end
    end)
    bottomGroup:AddChild(announceMech)

    local announceAll = AceGUI:Create("Button")
    announceAll:SetText(L["UI_ANNOUNCE_ALL"])
    announceAll:SetRelativeWidth(0.25)
    announceAll:SetCallback("OnClick", function()
        if currentBossId and not currentBossId:match("^trash_") then
            RaidLeader_Announce:AnnounceAll(currentBossId)
        end
    end)
    bottomGroup:AddChild(announceAll)

    -- Initial render
    if currentBossId then
        RL:RefreshAssignmentPanel()
    end
end

-- ==========================================================================
-- REFRESH ASSIGNMENT PANEL
-- ==========================================================================
function RL:RefreshAssignmentPanel()
    local scroll = RL._assignmentScroll
    if not scroll then return end
    scroll:ReleaseChildren()

    if not currentBossId then return end

    -- Check if this is a trash selection
    if currentBossId:match("^trash_") then
        local raidKey = currentBossId:match("^trash_(.+)$")
        self:RenderTrashPanel(scroll, raidKey)
        return
    end

    local bossData = self:GetBossData(currentBossId)
    if not bossData then return end

    local assignments = self:GetOrGenerateAssignments(currentBossId)
    if not assignments then return end

    -- ---- KILL ORDER ----
    if bossData.killOrder and #bossData.killOrder > 0 then
        local koGroup = AceGUI:Create("InlineGroup")
        koGroup:SetTitle(L["UI_KILL_ORDER"])
        koGroup:SetFullWidth(true)
        koGroup:SetLayout("Flow")
        scroll:AddChild(koGroup)

        local koText = table.concat(bossData.killOrder, " > ")
        local koLabel = AceGUI:Create("Label")
        koLabel:SetText("|cffffcc00" .. koText .. "|r")
        koLabel:SetFullWidth(true)
        koLabel:SetFontObject(GameFontNormal)
        koGroup:AddChild(koLabel)
    end

    -- ---- TANK ASSIGNMENTS ----
    if assignments.tanks and #assignments.tanks > 0 then
        local tankGroup = AceGUI:Create("InlineGroup")
        tankGroup:SetTitle(L["UI_TANKS"])
        tankGroup:SetFullWidth(true)
        tankGroup:SetLayout("Flow")
        scroll:AddChild(tankGroup)

        for _, tankSlot in ipairs(assignments.tanks) do
            self:RenderAssignmentRow(tankGroup, currentBossId, tankSlot, "tank")
        end
    end

    -- ---- HEALER ASSIGNMENTS ----
    if assignments.healers and #assignments.healers > 0 then
        local healGroup = AceGUI:Create("InlineGroup")
        healGroup:SetTitle(L["UI_HEALERS"])
        healGroup:SetFullWidth(true)
        healGroup:SetLayout("Flow")
        scroll:AddChild(healGroup)

        for _, healSlot in ipairs(assignments.healers) do
            self:RenderHealerRow(healGroup, currentBossId, healSlot)
        end
    end

    -- ---- INTERRUPT ASSIGNMENTS ----
    if assignments.interrupts and #assignments.interrupts > 0 then
        local intGroup = AceGUI:Create("InlineGroup")
        intGroup:SetTitle(L["UI_INTERRUPTS"])
        intGroup:SetFullWidth(true)
        intGroup:SetLayout("Flow")
        scroll:AddChild(intGroup)

        for _, intSlot in ipairs(assignments.interrupts) do
            self:RenderInterruptRow(intGroup, currentBossId, intSlot)
        end
    end

    -- ---- MECHANICS ----
    if bossData.mechanics and #bossData.mechanics > 0 then
        local mechGroup = AceGUI:Create("InlineGroup")
        mechGroup:SetTitle(L["UI_MECHANICS"])
        mechGroup:SetFullWidth(true)
        mechGroup:SetLayout("Flow")
        scroll:AddChild(mechGroup)

        for i, mech in ipairs(bossData.mechanics) do
            local cb = AceGUI:Create("CheckBox")
            local roleColor = self:GetRoleColor(mech.role)
            cb:SetLabel(roleColor .. "[" .. mech.role .. "]|r " .. mech.message)
            cb:SetFullWidth(true)
            cb:SetValue(RL:GetMechanicToggle(currentBossId, i))
            cb:SetCallback("OnValueChanged", function(_, _, val)
                RL:SetMechanicToggle(currentBossId, i, val)
            end)
            mechGroup:AddChild(cb)
        end
    end

    -- ---- RESET BUTTON ----
    local resetBtn = AceGUI:Create("Button")
    resetBtn:SetText(L["UI_RESET_ALL"])
    resetBtn:SetFullWidth(true)
    resetBtn:SetCallback("OnClick", function()
        RL:ResetOverrides(currentBossId)
        RL:GenerateAssignments(currentBossId)
        RL:RefreshAssignmentPanel()
    end)
    scroll:AddChild(resetBtn)
end

-- ==========================================================================
-- RENDER ASSIGNMENT ROWS
-- ==========================================================================
function RL:RenderAssignmentRow(parent, bossId, slotData, slotType)
    local rowGroup = AceGUI:Create("SimpleGroup")
    rowGroup:SetFullWidth(true)
    rowGroup:SetLayout("Flow")
    parent:AddChild(rowGroup)

    -- Target label
    local targetLabel = AceGUI:Create("Label")
    local targetText = slotData.target or "Unknown"
    if slotData.class then
        targetText = targetText .. " (" .. slotData.class .. " tank)"
    end
    targetLabel:SetText("|cff00ff00" .. targetText .. ":|r")
    targetLabel:SetRelativeWidth(0.25)
    rowGroup:AddChild(targetLabel)

    -- Player assignment buttons
    if slotData.players then
        for i, playerName in ipairs(slotData.players) do
            local label = (slotData.labels and slotData.labels[i]) or (slotType .. " " .. i)
            local fullKey = slotData.slotKey .. "_" .. i
            local isOverride = RL:HasOverride(bossId, fullKey)

            local btn = AceGUI:Create("Button")
            local displayName = playerName or L["UI_NO_PLAYER"]
            local colorPrefix = isOverride and "|cffffff00" or "|cffffffff"
            local suffix = isOverride and L["UI_MODIFIED"] or ""
            btn:SetText(label .. ": " .. colorPrefix .. displayName .. "|r" .. suffix)
            btn:SetRelativeWidth(0.30)
            btn:SetCallback("OnClick", function()
                -- Determine valid candidates
                local validRole = "TANK"
                if slotData.class then
                    RL:ShowPlayerPicker(bossId, fullKey, slotData.class, nil)
                else
                    RL:ShowPlayerPicker(bossId, fullKey, nil, validRole)
                end
            end)
            rowGroup:AddChild(btn)

            -- Reset button for this slot
            if isOverride then
                local resetBtn = AceGUI:Create("Button")
                resetBtn:SetText("X")
                resetBtn:SetRelativeWidth(0.08)
                resetBtn:SetCallback("OnClick", function()
                    RL:ClearOverride(bossId, fullKey)
                    RL:GenerateAssignments(bossId)
                    RL:RefreshAssignmentPanel()
                end)
                rowGroup:AddChild(resetBtn)
            end
        end
    end

    -- Notes
    if slotData.notes then
        local notesLabel = AceGUI:Create("Label")
        notesLabel:SetText("|cff888888" .. slotData.notes .. "|r")
        notesLabel:SetFullWidth(true)
        rowGroup:AddChild(notesLabel)
    end
end

function RL:RenderHealerRow(parent, bossId, slotData)
    local rowGroup = AceGUI:Create("SimpleGroup")
    rowGroup:SetFullWidth(true)
    rowGroup:SetLayout("Flow")
    parent:AddChild(rowGroup)

    -- Assignment target label
    local targetLabel = AceGUI:Create("Label")
    targetLabel:SetText("|cff00ff00" .. (slotData.assignedTo or "Unknown") .. ":|r")
    targetLabel:SetRelativeWidth(0.25)
    rowGroup:AddChild(targetLabel)

    -- Player names
    if slotData.players and #slotData.players > 0 then
        for i, playerName in ipairs(slotData.players) do
            local fullKey = slotData.slotKey .. "_" .. i
            local isOverride = RL:HasOverride(bossId, fullKey)

            local btn = AceGUI:Create("Button")
            local displayName = playerName or L["UI_NO_PLAYER"]
            local colorPrefix = isOverride and "|cffffff00" or "|cffffffff"
            local suffix = isOverride and L["UI_MODIFIED"] or ""
            btn:SetText(colorPrefix .. displayName .. "|r" .. suffix)
            btn:SetRelativeWidth(0.22)
            btn:SetCallback("OnClick", function()
                RL:ShowPlayerPicker(bossId, fullKey, nil, "HEALER")
            end)
            rowGroup:AddChild(btn)

            if isOverride then
                local resetBtn = AceGUI:Create("Button")
                resetBtn:SetText("X")
                resetBtn:SetRelativeWidth(0.06)
                resetBtn:SetCallback("OnClick", function()
                    RL:ClearOverride(bossId, fullKey)
                    RL:GenerateAssignments(bossId)
                    RL:RefreshAssignmentPanel()
                end)
                rowGroup:AddChild(resetBtn)
            end
        end
    else
        local emptyLabel = AceGUI:Create("Label")
        emptyLabel:SetText("|cff888888" .. L["UI_NO_PLAYER"] .. "|r")
        emptyLabel:SetRelativeWidth(0.5)
        rowGroup:AddChild(emptyLabel)
    end

    -- Notes
    if slotData.notes then
        local notesLabel = AceGUI:Create("Label")
        notesLabel:SetText("|cff888888" .. slotData.notes .. "|r")
        notesLabel:SetFullWidth(true)
        rowGroup:AddChild(notesLabel)
    end
end

function RL:RenderInterruptRow(parent, bossId, slotData)
    local rowGroup = AceGUI:Create("SimpleGroup")
    rowGroup:SetFullWidth(true)
    rowGroup:SetLayout("Flow")
    parent:AddChild(rowGroup)

    -- Target + ability label
    local targetLabel = AceGUI:Create("Label")
    targetLabel:SetText("|cffffff00" .. (slotData.target or "") .. " - " .. (slotData.ability or "") .. ":|r")
    targetLabel:SetRelativeWidth(0.35)
    rowGroup:AddChild(targetLabel)

    if slotData.players then
        for i, playerName in ipairs(slotData.players) do
            local fullKey = slotData.slotKey .. "_" .. i
            local isOverride = RL:HasOverride(bossId, fullKey)

            local btn = AceGUI:Create("Button")
            local displayName = playerName or L["UI_NO_PLAYER"]
            local colorPrefix = isOverride and "|cffffff00" or "|cffffffff"
            btn:SetText(colorPrefix .. displayName .. "|r")
            btn:SetRelativeWidth(0.22)
            btn:SetCallback("OnClick", function()
                -- Any class with interrupt capability
                RL:ShowPlayerPicker(bossId, fullKey, nil, nil, true)
            end)
            rowGroup:AddChild(btn)

            if isOverride then
                local resetBtn = AceGUI:Create("Button")
                resetBtn:SetText("X")
                resetBtn:SetRelativeWidth(0.06)
                resetBtn:SetCallback("OnClick", function()
                    RL:ClearOverride(bossId, fullKey)
                    RL:GenerateAssignments(bossId)
                    RL:RefreshAssignmentPanel()
                end)
                rowGroup:AddChild(resetBtn)
            end
        end
    end
end

-- ==========================================================================
-- TRASH PANEL
-- ==========================================================================
function RL:RenderTrashPanel(scroll, raidKey)
    local trashData = RL:GetTrashData(raidKey)
    if not trashData then
        local label = AceGUI:Create("Label")
        label:SetText("No trash data available for this raid.")
        label:SetFullWidth(true)
        scroll:AddChild(label)
        return
    end

    for _, trashMob in ipairs(trashData) do
        local group = AceGUI:Create("InlineGroup")
        group:SetTitle(trashMob.name)
        group:SetFullWidth(true)
        group:SetLayout("Flow")
        scroll:AddChild(group)

        if trashMob.mechanics then
            for _, mech in ipairs(trashMob.mechanics) do
                local roleColor = self:GetRoleColor(mech.role)
                local label = AceGUI:Create("Label")
                label:SetText(roleColor .. "[" .. mech.role .. "]|r " .. mech.message)
                label:SetFullWidth(true)
                group:AddChild(label)
            end
        end
    end
end

-- ==========================================================================
-- PLAYER PICKER POPUP
-- ==========================================================================
function RL:ShowPlayerPicker(bossId, slotKey, filterClass, filterRole, filterInterrupt)
    local pickerFrame = AceGUI:Create("Frame")
    pickerFrame:SetTitle("Select Player")
    pickerFrame:SetWidth(250)
    pickerFrame:SetHeight(400)
    pickerFrame:SetLayout("Fill")

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    pickerFrame:AddChild(scroll)

    -- Gather candidates
    local candidates = {}
    local roster = RL:GetRoster()

    for name, info in pairs(roster) do
        local valid = true
        if filterClass and info.class ~= filterClass then valid = false end
        if filterRole and info.role ~= filterRole then valid = false end
        if filterInterrupt then
            local INTERRUPT_PRIORITY = {
                WARRIOR = true, ROGUE = true, SHAMAN = true, MAGE = true, PALADIN = true,
            }
            if not INTERRUPT_PRIORITY[info.class] then valid = false end
        end
        if valid then
            table.insert(candidates, info)
        end
    end

    table.sort(candidates, function(a, b) return a.name < b.name end)

    if #candidates == 0 then
        local label = AceGUI:Create("Label")
        label:SetText("No valid candidates found.")
        label:SetFullWidth(true)
        scroll:AddChild(label)
    else
        for _, info in ipairs(candidates) do
            local btn = AceGUI:Create("InteractiveLabel")
            local colorHex = RL:GetClassColorHex(info.class)
            local roleStr = info.spec and (" (" .. info.spec .. ")") or (" (" .. info.role .. ")")
            btn:SetText(colorHex .. info.name .. "|r" .. roleStr)
            btn:SetFullWidth(true)
            btn:SetHighlight("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            btn:SetCallback("OnClick", function()
                RL:SetOverride(bossId, slotKey, info.name)
                RL:GenerateAssignments(bossId)
                RL:RefreshAssignmentPanel()
                pickerFrame:Release()
            end)
            scroll:AddChild(btn)
        end
    end
end

-- ==========================================================================
-- QUICK ANNOUNCE MENU (right-click minimap)
-- ==========================================================================
function RL:ShowQuickAnnounceMenu()
    local menu = AceGUI:Create("Frame")
    menu:SetTitle("Quick Announce")
    menu:SetWidth(250)
    menu:SetHeight(300)
    menu:SetLayout("List")

    local bossId = RL:GetActiveBoss()
    if not bossId then
        local label = AceGUI:Create("Label")
        label:SetText(L["ASSIGN_NO_BOSS"])
        label:SetFullWidth(true)
        menu:AddChild(label)
        return
    end

    local boss = RL:GetBossData(bossId)
    local headerLabel = AceGUI:Create("Label")
    headerLabel:SetText("|cffffcc00Active: " .. (boss and boss.name or bossId) .. "|r")
    headerLabel:SetFullWidth(true)
    menu:AddChild(headerLabel)

    local btnAll = AceGUI:Create("Button")
    btnAll:SetText(L["UI_ANNOUNCE_ALL"])
    btnAll:SetFullWidth(true)
    btnAll:SetCallback("OnClick", function()
        RaidLeader_Announce:AnnounceAll(bossId)
        menu:Release()
    end)
    menu:AddChild(btnAll)

    local btnAssign = AceGUI:Create("Button")
    btnAssign:SetText(L["UI_ANNOUNCE_ASSIGNMENTS"])
    btnAssign:SetFullWidth(true)
    btnAssign:SetCallback("OnClick", function()
        RaidLeader_Announce:AnnounceAssignments(bossId)
        menu:Release()
    end)
    menu:AddChild(btnAssign)

    local btnKO = AceGUI:Create("Button")
    btnKO:SetText(L["UI_ANNOUNCE_KILL_ORDER"])
    btnKO:SetFullWidth(true)
    btnKO:SetCallback("OnClick", function()
        RaidLeader_Announce:AnnounceKillOrder(bossId)
        menu:Release()
    end)
    menu:AddChild(btnKO)

    local btnMech = AceGUI:Create("Button")
    btnMech:SetText(L["UI_ANNOUNCE_MECHANICS"])
    btnMech:SetFullWidth(true)
    btnMech:SetCallback("OnClick", function()
        RaidLeader_Announce:AnnounceMechanics(bossId)
        menu:Release()
    end)
    menu:AddChild(btnMech)

    local btnWarn = AceGUI:Create("Button")
    btnWarn:SetText("Raid Warnings Only")
    btnWarn:SetFullWidth(true)
    btnWarn:SetCallback("OnClick", function()
        RaidLeader_Announce:AnnounceRaidWarnings(bossId)
        menu:Release()
    end)
    menu:AddChild(btnWarn)
end

-- ==========================================================================
-- UTILITY
-- ==========================================================================
function RL:GetRoleColor(role)
    local colors = {
        TANK   = "|cff00aaff",
        HEALER = "|cff00ff00",
        HEAL   = "|cff00ff00",
        MDPS   = "|cffff4444",
        RDPS   = "|cffff8800",
        ALL    = "|cffffff00",
    }
    return colors[role] or "|cffffffff"
end
