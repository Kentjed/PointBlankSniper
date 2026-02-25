-- BountyScan.lua - Loads bounty items into PBS search list
-- Uses PBS native scanning, but filters results to exact bounty itemIds

PointBlankSniper.Bounty = PointBlankSniper.Bounty or {}

local Bounty = PointBlankSniper.Bounty

Bounty.Scan = Bounty.Scan or {}
local BountyScan = Bounty.Scan

-- Track which itemIds are actually bountied (for filtering results)
BountyScan.bountyItemIds = {}
BountyScan.bountyMode = false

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

-- Check if an itemId has a bounty
function BountyScan:HasBounty(itemId)
    return self.bountyItemIds[itemId] ~= nil
end

-- Get bounty amount for itemId (in gold)
function BountyScan:GetBountyGold(itemId)
    return self.bountyItemIds[itemId]
end

-- Load bounty items into PBS search list and start scanning
function BountyScan:StartScan(maxItems)
    local tab = PointBlankSniperMainFrame
    if not tab then
        print("|cffff0000[PBS Bounty]|r PBS frame not found! Open the Sniper tab first.")
        return
    end
    
    if not AuctionFrame or not AuctionFrame:IsVisible() then
        print("|cffff0000[PBS Bounty]|r You must be at the Auction House!")
        return
    end
    
    -- Get all bounties from watcher
    local bounties = Bounty.Watcher:GetAllBounties()
    if not bounties or not next(bounties) then
        print("|cffff0000[PBS Bounty]|r No bounties found! Try /pbsbounty check first.")
        return
    end
    
    -- Clear and rebuild bounty itemId lookup
    wipe(self.bountyItemIds)
    
    -- Build list of bounty items sorted by value
    local bountyList = {}
    for itemId, bountyGold in pairs(bounties) do
        local itemName = GetItemInfo(itemId)
        if itemName then
            table.insert(bountyList, {
                itemId = itemId,
                itemName = itemName,
                bountyGold = bountyGold,
            })
            -- Store in lookup table
            self.bountyItemIds[itemId] = bountyGold
        end
    end
    
    -- Sort by bounty value (highest first)
    table.sort(bountyList, function(a, b)
        return a.bountyGold > b.bountyGold
    end)
    
    -- Limit if specified
    if maxItems and maxItems > 0 and #bountyList > maxItems then
        -- Rebuild lookup with only limited items
        wipe(self.bountyItemIds)
        local limited = {}
        for i = 1, maxItems do
            limited[i] = bountyList[i]
            self.bountyItemIds[bountyList[i].itemId] = bountyList[i].bountyGold
        end
        bountyList = limited
    end
    
    -- Clear current search terms
    tab.searchTerms = {}
    
    -- Add bounty item names to search list (use unique names to avoid duplicates)
    local addedNames = {}
    local added = 0
    for _, item in ipairs(bountyList) do
        local term = string.lower(item.itemName)
        if not addedNames[term] then
            addedNames[term] = true
            table.insert(tab.searchTerms, term)
            added = added + 1
        end
    end
    
    -- Enable bounty filtering mode
    self.bountyMode = true
    
    -- Save and rebuild
    POINT_BLANK_SNIPER_SEARCH_TERMS = tab.searchTerms
    tab:RebuildShoppingList()
    tab:UpdateSearchTermsDisplay()
    
    print("|cff00ff00[PBS Bounty]|r Loaded " .. added .. " unique bounty item names (" .. self:CountBountyIds() .. " itemIds)")
    print("|cff00ff00[PBS Bounty]|r Filtering enabled - only exact bounty itemIds will show!")
    
    -- Clear results and start scan
    tab.results = {}
    tab:UpdateResultsList()
    tab:StartButtonClicked()
end

function BountyScan:CountBountyIds()
    local count = 0
    for _ in pairs(self.bountyItemIds) do count = count + 1 end
    return count
end

-- Disable bounty filtering (for normal PBS scans)
function BountyScan:DisableBountyMode()
    self.bountyMode = false
    wipe(self.bountyItemIds)
    print("|cff00ff00[PBS Bounty]|r Bounty filter DISABLED - normal scanning mode restored!")
    print("|cff00ff00[PBS Bounty]|r You can now use PBS normally or click Clear All to reset search terms.")
end

-- Quick load just the top N bounties without starting scan
function BountyScan:LoadBounties(maxItems)
    local tab = PointBlankSniperMainFrame
    if not tab then
        print("|cffff0000[PBS Bounty]|r PBS frame not found! Open the Sniper tab first.")
        return
    end
    
    local bounties = Bounty.Watcher:GetAllBounties()
    if not bounties or not next(bounties) then
        print("|cffff0000[PBS Bounty]|r No bounties found!")
        return
    end
    
    wipe(self.bountyItemIds)
    
    -- Build list sorted by value
    local bountyList = {}
    for itemId, bountyGold in pairs(bounties) do
        local itemName = GetItemInfo(itemId)
        if itemName then
            table.insert(bountyList, {
                itemId = itemId,
                itemName = itemName,
                bountyGold = bountyGold,
            })
            self.bountyItemIds[itemId] = bountyGold
        end
    end
    
    table.sort(bountyList, function(a, b)
        return a.bountyGold > b.bountyGold
    end)
    
    -- Limit
    maxItems = maxItems or 50
    if #bountyList > maxItems then
        wipe(self.bountyItemIds)
        for i = 1, maxItems do
            self.bountyItemIds[bountyList[i].itemId] = bountyList[i].bountyGold
        end
    end
    
    -- Clear and add unique names
    tab.searchTerms = {}
    local addedNames = {}
    local added = 0
    for i, item in ipairs(bountyList) do
        if i > maxItems then break end
        local term = string.lower(item.itemName)
        if not addedNames[term] then
            addedNames[term] = true
            table.insert(tab.searchTerms, term)
            added = added + 1
        end
    end
    
    self.bountyMode = true
    
    POINT_BLANK_SNIPER_SEARCH_TERMS = tab.searchTerms
    tab:RebuildShoppingList()
    tab:UpdateSearchTermsDisplay()
    
    print("|cff00ff00[PBS Bounty]|r Loaded top " .. added .. " bounty items. Click Start Scan when ready!")
    print("|cff00ff00[PBS Bounty]|r Bounty filter ENABLED - only exact itemIds will show.")
end

-- Slash commands
local baseHandler = SlashCmdList["PBSBOUNTY"]
SlashCmdList["PBSBOUNTY"] = function(msg)
    local cmd, arg = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd or msg
    
    if cmd == "ahscan" then
        local maxItems = tonumber(arg)
        BountyScan:StartScan(maxItems)
    elseif cmd == "load" then
        local maxItems = tonumber(arg) or 50
        BountyScan:LoadBounties(maxItems)
    elseif cmd == "nofilter" then
        BountyScan:DisableBountyMode()
    else
        if baseHandler then
            baseHandler(msg)
        end
        print("  --- AH Scan Commands ---")
        print("  /pbsbounty ahscan - Load ALL bounties and start scanning")
        print("  /pbsbounty ahscan 20 - Load top 20 bounties and scan")
        print("  /pbsbounty load 50 - Load top 50 bounties (no auto-scan)")
        print("  /pbsbounty nofilter - Disable bounty itemId filter")
    end
end

-- ============================================================================
-- HOOK INTO PBS RESULTS TO FILTER BY EXACT BOUNTY ITEMID
-- ============================================================================

-- We need to filter the results that PBS shows to only include exact bounty itemIds
-- Hook the ReceiveEvent function on the tab frame

local function HookPBSResults()
    local tab = PointBlankSniperMainFrame
    if not tab or tab._bountyHooked then return end
    
    -- Store original ReceiveEvent
    local originalReceiveEvent = tab.ReceiveEvent
    
    tab.ReceiveEvent = function(self, eventName, ...)
        -- ONLY filter if bounty mode is ACTIVELY enabled
        if BountyScan.bountyMode == true and 
           (eventName == PointBlankSniper.Events.SnipeSearchNewResults or
            eventName == PointBlankSniper.Events.SnipeSearchComplete) then
            
            local results = ...
            if results and type(results) == "table" then
                local filtered = {}
                for _, result in ipairs(results) do
                    local itemId = result.itemKey and result.itemKey.itemID
                    if itemId and BountyScan:HasBounty(itemId) then
                        -- Add bounty info to the result
                        result.bountyGold = BountyScan:GetBountyGold(itemId)
                        result.bountyCopper = result.bountyGold * 10000
                        result.profit = result.bountyCopper - (result.minPrice or 0)
                        result.profitGold = math.floor(result.profit / 10000)
                        table.insert(filtered, result)
                    end
                end
                
                -- Call original with filtered results
                return originalReceiveEvent(self, eventName, filtered)
            end
        end
        
        -- Pass through unmodified (bountyMode is false or nil)
        return originalReceiveEvent(self, eventName, ...)
    end
    
    tab._bountyHooked = true
    print("|cff00ff00[PBS Bounty]|r Result filter hooked!")
end

-- Hook when AH opens
local hookFrame = CreateFrame("Frame")
hookFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
hookFrame:SetScript("OnEvent", function(self, event)
    -- Delay slightly to ensure PBS frame is created
    local delayFrame = CreateFrame("Frame")
    delayFrame.elapsed = 0
    delayFrame:SetScript("OnUpdate", function(df, elapsed)
        df.elapsed = df.elapsed + elapsed
        if df.elapsed >= 0.5 then
            df:SetScript("OnUpdate", nil)
            HookPBSResults()
        end
    end)
end)

-- Also try to hook immediately if AH is already open
if AuctionFrame and AuctionFrame:IsVisible() then
    local delayFrame = CreateFrame("Frame")
    delayFrame.elapsed = 0
    delayFrame:SetScript("OnUpdate", function(df, elapsed)
        df.elapsed = df.elapsed + elapsed
        if df.elapsed >= 0.5 then
            df:SetScript("OnUpdate", nil)
            HookPBSResults()
        end
    end)
end
