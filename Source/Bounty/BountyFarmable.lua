-- BountyFarmable.lua - Find bounty items that are easy to farm (3%+ drop rate)
-- Uses LootDBHijack's ItemLoc API to check drop rates
-- Includes standalone UI window for browsing farmable bounties

PointBlankSniper.Bounty = PointBlankSniper.Bounty or {}

local Bounty = PointBlankSniper.Bounty

Bounty.Farmable = {}
local BountyFarmable = Bounty.Farmable

-- Minimum drop rate threshold (perThousand value)
-- 3% = 30 per thousand
local DEFAULT_MIN_DROP_RATE = 30

-- Source types that are farmable (NPCs, not crafted/vendor/etc)
local FARMABLE_SOURCE_TYPES = {
    [0] = true,   -- NPC
    [1] = true,   -- Object (chests)
    [3] = true,   -- Fishing
    [12] = true,  -- Fishing
    [13] = true,  -- Mining
    [14] = true,  -- Herb
    [15] = true,  -- Skinning
    [16] = true,  -- Pickpocket
}

-- UI Constants
local FRAME_WIDTH = 750
local FRAME_HEIGHT = 480
local ROW_HEIGHT = 32
local MAX_ROWS = 10

-- State
local mainFrame = nil
local farmableList = {}
local scrollOffset = 0
local currentMinDropRate = DEFAULT_MIN_DROP_RATE

-- 3.3.5 compatibility
local function FormatNumber(num)
    if not num then return "0" end
    local formatted = tostring(math.floor(num))
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1,%2')
        if k == 0 then break end
    end
    return formatted
end

-- ============================================================================
-- DATA FUNCTIONS
-- ============================================================================

-- Check if an item has farmable sources with good drop rates
function BountyFarmable:GetFarmableSources(itemId, minDropRate)
    minDropRate = minDropRate or DEFAULT_MIN_DROP_RATE
    
    if not ItemLocGetSourceCount or not ItemLocGetSourceAt then
        return nil, "LootDB API not available"
    end
    
    local sourceCount = ItemLocGetSourceCount(itemId)
    if not sourceCount or sourceCount == 0 then
        return nil, "No sources found"
    end
    
    local farmableSources = {}
    local bestSource = nil
    local bestScore = 0
    
    for i = 1, sourceCount do
        local srcType, objType, objId, chance, perThousand, objName, zoneName, spawnedCount = ItemLocGetSourceAt(itemId, i)
        
        -- Check if this is a farmable source type
        local isFarmable = FARMABLE_SOURCE_TYPES[srcType] or false
        
        if isFarmable and perThousand and perThousand >= minDropRate then
            local sourceData = {
                sourceType = srcType,
                sourceName = objName or "Unknown",
                zone = zoneName or "",
                dropRate = perThousand / 10, -- Convert to percentage
                perThousand = perThousand,
                spawnedCount = spawnedCount or 0,
            }
            
            table.insert(farmableSources, sourceData)
            
            -- Track best source (highest drop rate with spawns)
            local score = perThousand * math.max(spawnedCount or 0, 1)
            if score > bestScore then
                bestScore = score
                bestSource = sourceData
            end
        end
    end
    
    if #farmableSources == 0 then
        return nil, "No farmable sources"
    end
    
    -- Sort by drop rate descending
    table.sort(farmableSources, function(a, b)
        return a.perThousand > b.perThousand
    end)
    
    return farmableSources, bestSource
end

-- Get all farmable bounties sorted by value
function BountyFarmable:GetFarmableBounties(minDropRate)
    minDropRate = minDropRate or DEFAULT_MIN_DROP_RATE
    
    if not Bounty.Watcher or not Bounty.Watcher.GetAllBounties then
        return {}, 0, 0
    end
    
    local bounties = Bounty.Watcher:GetAllBounties()
    if not bounties or not next(bounties) then
        return {}, 0, 0
    end
    
    local farmable = {}
    local checked = 0
    local found = 0
    
    for itemId, bountyGold in pairs(bounties) do
        checked = checked + 1
        
        local itemName, itemLink, quality, _, _, _, _, _, _, texture = GetItemInfo(itemId)
        if itemName then
            local sources, bestSource = self:GetFarmableSources(itemId, minDropRate)
            
            if sources and #sources > 0 then
                found = found + 1
                table.insert(farmable, {
                    itemId = itemId,
                    itemName = itemName,
                    itemLink = itemLink,
                    quality = quality or 1,
                    texture = texture,
                    bountyGold = bountyGold,
                    sources = sources,
                    bestSource = bestSource,
                    bestDropRate = bestSource and bestSource.dropRate or 0,
                    bestZone = bestSource and bestSource.zone or "",
                    bestMob = bestSource and bestSource.sourceName or "",
                })
            end
        end
    end
    
    -- Sort by bounty value (highest first)
    table.sort(farmable, function(a, b)
        return a.bountyGold > b.bountyGold
    end)
    
    return farmable, checked, found
end

-- ============================================================================
-- UI CREATION
-- ============================================================================

function BountyFarmable:CreateUI()
    if mainFrame then return end
    
    mainFrame = CreateFrame("Frame", "BountyFarmableFrame", UIParent)
    mainFrame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
    mainFrame:Hide()
    
    -- Background
    mainFrame.bg = mainFrame:CreateTexture(nil, "BACKGROUND")
    mainFrame.bg:SetAllPoints()
    mainFrame.bg:SetTexture(0, 0, 0, 0.92)
    
    -- Border
    mainFrame.border = CreateFrame("Frame", nil, mainFrame)
    mainFrame.border:SetAllPoints()
    mainFrame.border:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 16,
    })
    mainFrame.border:SetBackdropBorderColor(0.2, 0.8, 0.3, 1)  -- Green border for farmable
    
    -- Title
    mainFrame.title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    mainFrame.title:SetPoint("TOP", 0, -12)
    mainFrame.title:SetText("Farmable Bounties")
    mainFrame.title:SetTextColor(0.3, 1.0, 0.3)
    mainFrame.title:SetFont("Fonts\\FRIZQT__.TTF", 18, "OUTLINE")
    
    -- Subtitle (stats)
    mainFrame.subtitle = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mainFrame.subtitle:SetPoint("TOP", mainFrame.title, "BOTTOM", 0, -4)
    mainFrame.subtitle:SetTextColor(0.7, 0.7, 0.7)
    
    -- Close button
    mainFrame.closeBtn = CreateFrame("Button", nil, mainFrame, "UIPanelCloseButton")
    mainFrame.closeBtn:SetPoint("TOPRIGHT", -5, -5)
    mainFrame.closeBtn:SetScript("OnClick", function() BountyFarmable:Hide() end)
    
    -- Drop rate filter
    local filterLabel = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    filterLabel:SetPoint("TOPLEFT", 15, -45)
    filterLabel:SetText("Min Drop Rate:")
    filterLabel:SetTextColor(0.8, 0.8, 0.8)
    
    -- Drop rate buttons
    local dropRates = {1, 3, 5, 10, 20}
    mainFrame.filterButtons = {}
    local prevBtn = nil
    
    for i, pct in ipairs(dropRates) do
        local btn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
        btn:SetSize(40, 20)
        btn.pct = pct
        
        if prevBtn then
            btn:SetPoint("LEFT", prevBtn, "RIGHT", 5, 0)
        else
            btn:SetPoint("LEFT", filterLabel, "RIGHT", 10, 0)
        end
        
        btn:SetText(pct .. "%")
        btn:SetScript("OnClick", function(self)
            currentMinDropRate = self.pct * 10
            BountyFarmable:RefreshList()
        end)
        
        mainFrame.filterButtons[pct] = btn
        prevBtn = btn
    end
    
    -- Refresh button
    local refreshBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
    refreshBtn:SetSize(70, 20)
    refreshBtn:SetPoint("LEFT", prevBtn, "RIGHT", 20, 0)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetScript("OnClick", function()
        BountyFarmable:RefreshList()
    end)
    
    -- Scan AH button
    local scanBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
    scanBtn:SetSize(100, 22)
    scanBtn:SetPoint("TOPRIGHT", -40, -42)
    scanBtn:SetText("Scan AH")
    scanBtn:SetScript("OnClick", function()
        BountyFarmable:LoadFarmableForScan(currentMinDropRate)
        if PointBlankSniperMainFrame and PointBlankSniperMainFrame.StartButtonClicked then
            PointBlankSniperMainFrame:StartButtonClicked()
        end
        BountyFarmable:Hide()
    end)
    scanBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Scan AH for Farmable Bounties")
        GameTooltip:AddLine("Loads these items into PBS and starts scanning.", 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    scanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    mainFrame.scanBtn = scanBtn
    
    -- Column headers
    local headerY = -75
    
    local headers = {
        {x = 15, width = 250, text = "Item"},
        {x = 270, width = 100, text = "Bounty"},
        {x = 375, width = 70, text = "Drop %"},
        {x = 450, width = 150, text = "Best Source"},
        {x = 605, width = 120, text = "Zone"},
    }
    
    for _, h in ipairs(headers) do
        local label = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", h.x, headerY)
        label:SetWidth(h.width)
        label:SetText(h.text)
        label:SetTextColor(1, 0.82, 0)
        label:SetJustifyH("LEFT")
    end
    
    -- Header line
    local headerLine = mainFrame:CreateTexture(nil, "ARTWORK")
    headerLine:SetPoint("TOPLEFT", 10, headerY - 15)
    headerLine:SetPoint("TOPRIGHT", -30, headerY - 15)
    headerLine:SetHeight(1)
    headerLine:SetTexture(0.3, 0.8, 0.3, 0.5)
    
    -- Result rows
    mainFrame.rows = {}
    for i = 1, MAX_ROWS do
        local row = self:CreateRow(mainFrame, i)
        row:SetPoint("TOPLEFT", 10, headerY - 20 - ((i-1) * ROW_HEIGHT))
        row:SetPoint("RIGHT", -30, 0)
        mainFrame.rows[i] = row
    end
    
    -- Scroll buttons
    local scrollUp = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
    scrollUp:SetSize(25, 20)
    scrollUp:SetPoint("TOPRIGHT", -5, headerY - 20)
    scrollUp:SetText("^")
    scrollUp:SetScript("OnClick", function()
        if scrollOffset > 0 then
            scrollOffset = scrollOffset - 1
            BountyFarmable:UpdateRows()
        end
    end)
    mainFrame.scrollUp = scrollUp
    
    local scrollDown = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
    scrollDown:SetSize(25, 20)
    scrollDown:SetPoint("BOTTOMRIGHT", -5, 60)
    scrollDown:SetText("v")
    scrollDown:SetScript("OnClick", function()
        local maxOffset = math.max(0, #farmableList - MAX_ROWS)
        if scrollOffset < maxOffset then
            scrollOffset = scrollOffset + 1
            BountyFarmable:UpdateRows()
        end
    end)
    mainFrame.scrollDown = scrollDown
    
    -- Mouse wheel
    mainFrame:EnableMouseWheel(true)
    mainFrame:SetScript("OnMouseWheel", function(self, delta)
        local maxOffset = math.max(0, #farmableList - MAX_ROWS)
        scrollOffset = math.max(0, math.min(maxOffset, scrollOffset - delta * 3))
        BountyFarmable:UpdateRows()
    end)
    
    -- Help text
    mainFrame.helpText = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mainFrame.helpText:SetPoint("BOTTOM", 0, 15)
    mainFrame.helpText:SetTextColor(0.5, 0.5, 0.5)
    mainFrame.helpText:SetText("Click item to open in LootDB • Shift+Click to link in chat • Escape to close")
    
    -- Instructions
    mainFrame.instructions = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mainFrame.instructions:SetPoint("BOTTOM", 0, 35)
    mainFrame.instructions:SetTextColor(0.7, 0.7, 0.7)
    
    -- Keyboard
    mainFrame:EnableKeyboard(true)
    mainFrame:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            BountyFarmable:Hide()
        end
    end)
end

function BountyFarmable:CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    
    -- Background
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(0.1, 0.1, 0.1, index % 2 == 0 and 0.4 or 0.2)
    
    -- Highlight
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetTexture(0.2, 0.5, 0.2, 0.3)
    
    -- Icon
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_HEIGHT - 4, ROW_HEIGHT - 4)
    row.icon:SetPoint("LEFT", 5, 0)
    
    -- Item name
    row.itemName = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.itemName:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.itemName:SetWidth(200)
    row.itemName:SetJustifyH("LEFT")
    row.itemName:SetWordWrap(false)
    
    -- Bounty gold
    row.bounty = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.bounty:SetPoint("LEFT", 260, 0)
    row.bounty:SetWidth(100)
    row.bounty:SetJustifyH("RIGHT")
    row.bounty:SetTextColor(1, 0.82, 0)
    
    -- Drop rate
    row.dropRate = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.dropRate:SetPoint("LEFT", 365, 0)
    row.dropRate:SetWidth(70)
    row.dropRate:SetJustifyH("CENTER")
    
    -- Best source (mob name)
    row.source = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.source:SetPoint("LEFT", 440, 0)
    row.source:SetWidth(150)
    row.source:SetJustifyH("LEFT")
    row.source:SetWordWrap(false)
    row.source:SetTextColor(1, 0.5, 0.5)
    
    -- Zone
    row.zone = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.zone:SetPoint("LEFT", 595, 0)
    row.zone:SetWidth(120)
    row.zone:SetJustifyH("LEFT")
    row.zone:SetWordWrap(false)
    row.zone:SetTextColor(0.5, 0.8, 1)
    
    row.data = nil
    
    -- Click handlers
    row:SetScript("OnClick", function(self)
        if self.data then
            if IsShiftKeyDown() and self.data.itemLink then
                -- Shift+Click: Link in chat
                if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
                    ChatFrameEditBox:Insert(self.data.itemLink)
                elseif ChatEdit_GetActiveWindow() then
                    ChatEdit_InsertLink(self.data.itemLink)
                end
            else
                -- Normal click: Open in LootDB
                if LootDBHijack and LootDBHijack.OpenItemByID then
                    LootDBHijack:OpenItemByID(self.data.itemId)
                elseif OpenLootDb then
                    OpenLootDb(self.data.itemId)
                end
            end
        end
    end)
    
    row:SetScript("OnEnter", function(self)
        if self.data then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.data.itemLink then
                GameTooltip:SetHyperlink(self.data.itemLink)
            end
            
            -- Add farm info
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Farm Info:", 0.3, 1, 0.3)
            GameTooltip:AddLine(string.format("Best: %.1f%% from %s", 
                self.data.bestDropRate, self.data.bestMob), 1, 1, 1)
            if self.data.bestZone ~= "" then
                GameTooltip:AddLine("Zone: " .. self.data.bestZone, 0.5, 0.8, 1)
            end
            GameTooltip:AddLine(string.format("Bounty: %sg", FormatNumber(self.data.bountyGold)), 1, 0.82, 0)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to view in LootDB", 0.5, 0.5, 0.5)
            GameTooltip:AddLine("Shift+Click to link in chat", 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end
    end)
    
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    
    return row
end

-- ============================================================================
-- UI UPDATES
-- ============================================================================

function BountyFarmable:RefreshList()
    farmableList, checked, found = self:GetFarmableBounties(currentMinDropRate)
    scrollOffset = 0
    
    -- Update subtitle
    if mainFrame then
        mainFrame.subtitle:SetText(string.format("Found %d farmable out of %d bounties (%.0f%%+ drop rate)",
            found, checked, currentMinDropRate / 10))
        
        -- Update filter button highlights
        for pct, btn in pairs(mainFrame.filterButtons) do
            if pct * 10 == currentMinDropRate then
                btn:SetText("|cff00ff00" .. pct .. "%|r")
            else
                btn:SetText(pct .. "%")
            end
        end
        
        -- Update instructions
        if found > 0 then
            mainFrame.instructions:SetText(string.format("Showing %d items • Scroll to browse", math.min(found, MAX_ROWS)))
        else
            mainFrame.instructions:SetText("No farmable bounties found at this drop rate - try lowering the %")
        end
    end
    
    self:UpdateRows()
end

function BountyFarmable:UpdateRows()
    if not mainFrame or not mainFrame.rows then return end
    
    local QUALITY_COLORS = {
        [0] = {0.6, 0.6, 0.6},
        [1] = {1.0, 1.0, 1.0},
        [2] = {0.12, 1.0, 0.0},
        [3] = {0.0, 0.44, 0.87},
        [4] = {0.64, 0.21, 0.93},
        [5] = {1.0, 0.5, 0.0},
    }
    
    for i = 1, MAX_ROWS do
        local row = mainFrame.rows[i]
        local dataIndex = i + scrollOffset
        local data = farmableList[dataIndex]
        
        if data then
            row.data = data
            
            -- Icon
            row.icon:SetTexture(data.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
            
            -- Item name with quality color
            row.itemName:SetText(data.itemName)
            local color = QUALITY_COLORS[data.quality] or QUALITY_COLORS[1]
            row.itemName:SetTextColor(color[1], color[2], color[3])
            
            -- Bounty
            row.bounty:SetText(FormatNumber(data.bountyGold) .. "g")
            
            -- Drop rate - color based on rate
            local dropPct = data.bestDropRate
            row.dropRate:SetText(string.format("%.1f%%", dropPct))
            if dropPct >= 10 then
                row.dropRate:SetTextColor(0.3, 1, 0.3) -- Green for 10%+
            elseif dropPct >= 5 then
                row.dropRate:SetTextColor(1, 1, 0.3) -- Yellow for 5-10%
            else
                row.dropRate:SetTextColor(1, 0.6, 0.3) -- Orange for <5%
            end
            
            -- Best source
            row.source:SetText(data.bestMob)
            
            -- Zone
            row.zone:SetText(data.bestZone ~= "" and data.bestZone or "-")
            
            row:Show()
        else
            row.data = nil
            row:Hide()
        end
    end
    
    -- Update scroll buttons
    if mainFrame.scrollUp then
        if scrollOffset > 0 then
            mainFrame.scrollUp:Enable()
        else
            mainFrame.scrollUp:Disable()
        end
    end
    
    if mainFrame.scrollDown then
        local maxOffset = math.max(0, #farmableList - MAX_ROWS)
        if scrollOffset < maxOffset then
            mainFrame.scrollDown:Enable()
        else
            mainFrame.scrollDown:Disable()
        end
    end
end

-- ============================================================================
-- SHOW/HIDE
-- ============================================================================

function BountyFarmable:Show()
    self:CreateUI()
    self:RefreshList()
    mainFrame:Show()
end

function BountyFarmable:Hide()
    if mainFrame then
        mainFrame:Hide()
    end
end

function BountyFarmable:Toggle()
    if mainFrame and mainFrame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

-- ============================================================================
-- PBS INTEGRATION
-- ============================================================================

-- Load farmable bounties into PBS search (like ahscan but filtered to farmable)
function BountyFarmable:LoadFarmableForScan(minDropRate, maxItems)
    minDropRate = minDropRate or currentMinDropRate or DEFAULT_MIN_DROP_RATE
    maxItems = maxItems or 50
    
    local tab = PointBlankSniperMainFrame
    if not tab then
        print("|cffff0000[PBS Bounty]|r PBS frame not found! Open the Sniper tab first.")
        return
    end
    
    local farmable = self:GetFarmableBounties(minDropRate)
    
    if #farmable == 0 then
        print("|cffff0000[PBS Bounty]|r No farmable bounties found!")
        return
    end
    
    -- Clear bounty scan state
    if Bounty.Scan then
        Bounty.Scan.bountyMode = true
        wipe(Bounty.Scan.bountyItemIds)
    end
    
    -- Clear current search terms
    tab.searchTerms = {}
    
    -- Add farmable items (unique names only)
    local addedNames = {}
    local added = 0
    
    for i, item in ipairs(farmable) do
        if added >= maxItems then break end
        
        local term = string.lower(item.itemName)
        if not addedNames[term] then
            addedNames[term] = true
            table.insert(tab.searchTerms, term)
            
            -- Add to bounty filter
            if Bounty.Scan then
                Bounty.Scan.bountyItemIds[item.itemId] = item.bountyGold
            end
            
            added = added + 1
        end
    end
    
    -- Save and rebuild
    POINT_BLANK_SNIPER_SEARCH_TERMS = tab.searchTerms
    tab:RebuildShoppingList()
    tab:UpdateSearchTermsDisplay()
    
    print("|cff00ff00[PBS Bounty]|r Loaded " .. added .. " farmable bounty items (" .. (minDropRate/10) .. "%+ drop rate)")
end

-- Print farmable bounties to chat (legacy function)
function BountyFarmable:PrintFarmableBounties(minDropRate, maxResults)
    minDropRate = minDropRate or currentMinDropRate or DEFAULT_MIN_DROP_RATE
    maxResults = maxResults or 20
    
    print(" ")
    print("|cff00ff00========== FARMABLE BOUNTIES (" .. (minDropRate/10) .. "%+ drop) ==========|r")
    
    local farmable = self:GetFarmableBounties(minDropRate)
    
    if #farmable == 0 then
        print("|cff888888  No farmable bounties found.|r")
        return
    end
    
    for i, item in ipairs(farmable) do
        if i > maxResults then
            print(string.format("|cff888888  ... and %d more|r", #farmable - maxResults))
            break
        end
        
        local link = item.itemLink or item.itemName
        print(string.format("%d. %s |cffffd700%sg|r |cff00ff00%.1f%%|r from %s",
            i, link, FormatNumber(item.bountyGold), item.bestDropRate, item.bestMob))
    end
    print(" ")
end

-- ============================================================================
-- SLASH COMMANDS
-- ============================================================================

SLASH_BOUNTYFARMABLE1 = "/farmable"
SLASH_BOUNTYFARMABLE2 = "/bfarm"
SlashCmdList["BOUNTYFARMABLE"] = function(msg)
    BountyFarmable:Toggle()
end

-- Also hook into /pbsbounty
local baseHandler = SlashCmdList["PBSBOUNTY"]
SlashCmdList["PBSBOUNTY"] = function(msg)
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd or msg
    
    if cmd == "farmable" or cmd == "farm" then
        BountyFarmable:Toggle()
    elseif cmd == "farmscan" then
        local arg1, arg2 = rest:match("^(%S+)%s*(%S*)$")
        local minPct = tonumber(arg1) or 3
        local maxItems = tonumber(arg2) or 50
        BountyFarmable:LoadFarmableForScan(minPct * 10, maxItems)
    else
        if baseHandler then
            baseHandler(msg)
        end
        print("  --- Farmable Commands ---")
        print("  /farmable or /bfarm - Open farmable bounties window")
        print("  /pbsbounty farmable - Same as above")
        print("  /pbsbounty farmscan - Load farmable items for AH scan")
    end
end
