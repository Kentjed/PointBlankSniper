--[[
    Auction House API Wrapper for WotLK 3.3.5a
    
    This translates the modern C_AuctionHouse API calls to the 3.3.5a AH API.
    
    3.3.5a AH API:
    - QueryAuctionItems(name, minLevel, maxLevel, invTypeIndex, classIndex, subclassIndex, page, isUsable, qualityIndex, getAll)
    - GetNumAuctionItems("list"|"bidder"|"owner")
    - GetAuctionItemInfo("list"|"bidder"|"owner", index) returns:
        name, texture, count, quality, canUse, level, levelColHeader, minBid, 
        minIncrement, buyoutPrice, bidAmount, highBidder, owner, saleStatus
    - GetAuctionItemLink("list"|"bidder"|"owner", index)
    - PlaceAuctionBid("list", index, bid)
    - CanSendAuctionQuery()
]]

-- Ensure namespaces exist
Auctionator = Auctionator or {}
Auctionator.AH = Auctionator.AH or {}

-------------------------------------------------------------------------------
-- State Management
-------------------------------------------------------------------------------

local AHState = {
    currentQuery = nil,
    queryQueue = {},
    isScanning = false,
    scanResults = {},
    lastQueryTime = 0,
    queryThrottle = 0.3, -- Minimum seconds between queries
    browseResults = {},
    hasFullResults = false,
    currentPage = 0,
    totalPages = 0,
}

PointBlankSniper.AHState = AHState

-------------------------------------------------------------------------------
-- C_AuctionHouse Polyfill
-------------------------------------------------------------------------------

if not C_AuctionHouse then
    C_AuctionHouse = {}
end

-- Check if we can query
function C_AuctionHouse.IsThrottledMessageSystemReady()
    return CanSendAuctionQuery()
end

-- Get browse results (what we've collected)
function C_AuctionHouse.GetBrowseResults()
    return AHState.browseResults
end

-- Check if we have all results
function Auctionator.AH.HasFullBrowseResults()
    return AHState.hasFullResults
end

-- Request more results
function Auctionator.AH.RequestMoreBrowseResults()
    if AHState.currentPage < AHState.totalPages - 1 then
        AHState.currentPage = AHState.currentPage + 1
        Auctionator.AH.ExecuteQuery(AHState.currentQuery, AHState.currentPage)
    end
end

-- Send a browse query (blank search)
function Auctionator.AH.SendBrowseQuery(params)
    AHState.browseResults = {}
    AHState.hasFullResults = false
    AHState.currentPage = 0
    AHState.currentQuery = params
    
    -- Build query parameters for 3.3.5a
    local name = params.searchString or ""
    local minLevel = nil
    local maxLevel = nil
    local invTypeIndex = nil
    local classIndex = nil
    local subclassIndex = nil
    local page = 0
    local isUsable = nil
    local qualityIndex = nil
    
    -- Parse item class filters if present
    if params.itemClassFilters and #params.itemClassFilters > 0 then
        local filter = params.itemClassFilters[1]
        classIndex = filter.classID
        subclassIndex = filter.subClassID
    end
    
    Auctionator.AH.ExecuteQuery({
        name = name,
        minLevel = minLevel,
        maxLevel = maxLevel,
        invTypeIndex = invTypeIndex,
        classIndex = classIndex,
        subclassIndex = subclassIndex,
        isUsable = isUsable,
        qualityIndex = qualityIndex,
    }, page)
end

-- Execute a query with throttling
function Auctionator.AH.ExecuteQuery(params, page)
    if not CanSendAuctionQuery() then
        -- Queue the query
        C_Timer.After(0.5, function()
            Auctionator.AH.ExecuteQuery(params, page)
        end)
        return
    end
    
    local now = GetTime()
    if now - AHState.lastQueryTime < AHState.queryThrottle then
        C_Timer.After(AHState.queryThrottle, function()
            Auctionator.AH.ExecuteQuery(params, page)
        end)
        return
    end
    
    AHState.lastQueryTime = now
    AHState.isScanning = true
    
    -- Execute the actual query
    -- QueryAuctionItems(name, minLevel, maxLevel, invTypeIndex, classIndex, subclassIndex, page, isUsable, qualityIndex)
    QueryAuctionItems(
        params.name or "",
        params.minLevel,
        params.maxLevel,
        params.invTypeIndex,
        params.classIndex,
        params.subclassIndex,
        page or 0,
        params.isUsable,
        params.qualityIndex
    )
end

-- Search by item keys (convert to name-based searches in 3.3.5a)
function C_AuctionHouse.SearchForItemKeys(itemKeys, sorts)
    -- In 3.3.5a we can't search by item key directly
    -- We need to search by name for each unique item
    
    AHState.browseResults = {}
    AHState.hasFullResults = false
    AHState.pendingItemKeys = itemKeys
    AHState.pendingKeyIndex = 1
    
    Auctionator.AH.SearchNextItemKey()
end

function Auctionator.AH.SearchNextItemKey()
    if not AHState.pendingItemKeys or AHState.pendingKeyIndex > #AHState.pendingItemKeys then
        -- All done
        AHState.hasFullResults = true
        -- Fire completion event
        local frame = PointBlankSniper.AHState.eventFrame
        if frame then
            frame:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        end
        return
    end
    
    local itemKey = AHState.pendingItemKeys[AHState.pendingKeyIndex]
    AHState.pendingKeyIndex = AHState.pendingKeyIndex + 1
    
    -- Get item name
    local itemName = GetItemInfo(itemKey.itemID)
    if itemName then
        Auctionator.AH.ExecuteQuery({name = itemName}, 0)
    else
        -- Item not in cache, skip and continue
        C_Timer.After(0.1, function()
            Auctionator.AH.SearchNextItemKey()
        end)
    end
end

-- Send a search query by item key
function Auctionator.AH.SendSearchQueryByItemKey(itemKey, sorts, fullScan)
    local itemName = GetItemInfo(itemKey.itemID)
    if itemName then
        AHState.currentItemKey = itemKey
        Auctionator.AH.ExecuteQuery({name = itemName}, 0)
    end
end

-- Get item key info
function Auctionator.AH.GetItemKeyInfo(itemKey, callback)
    local itemID = itemKey.itemID
    local name, link, quality, itemLevel, _, _, _, _, _, texture = GetItemInfo(itemID)
    
    if name then
        local info = {
            itemName = name,
            iconFileID = texture,
            quality = quality or 1,
            itemLevel = itemLevel or 0,
            isCommodity = false, -- WotLK doesn't have commodities
            battlePetLink = nil,
        }
        callback(info)
    else
        -- Wait for item info
        local frame = CreateFrame("Frame")
        frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        frame:SetScript("OnEvent", function(self, event, id)
            if id == itemID then
                self:UnregisterAllEvents()
                local n, l, q, il, _, _, _, _, _, tex = GetItemInfo(itemID)
                callback({
                    itemName = n or "Unknown",
                    iconFileID = tex,
                    quality = q or 1,
                    itemLevel = il or 0,
                    isCommodity = false,
                    battlePetLink = nil,
                })
            end
        end)
        
        -- Timeout after 2 seconds
        C_Timer.After(2, function()
            frame:UnregisterAllEvents()
            callback({
                itemName = "Unknown",
                iconFileID = "Interface\\Icons\\INV_Misc_QuestionMark",
                quality = 1,
                itemLevel = 0,
                isCommodity = false,
                battlePetLink = nil,
            })
        end)
    end
end

-- Get search result count
function C_AuctionHouse.GetItemSearchResultsQuantity(itemKey)
    return #AHState.itemSearchResults or 0
end

-- Get item search result info
function C_AuctionHouse.GetItemSearchResultInfo(itemKey, index)
    if AHState.itemSearchResults and AHState.itemSearchResults[index] then
        return AHState.itemSearchResults[index]
    end
    return nil
end

-- Commodity functions (not applicable to WotLK but prevent errors)
function C_AuctionHouse.GetCommoditySearchResultsQuantity(itemID)
    return 0
end

function C_AuctionHouse.GetCommoditySearchResultInfo(itemID, index)
    return nil
end

function C_AuctionHouse.StartCommoditiesPurchase(itemID, quantity)
    -- Not applicable to WotLK
end

function C_AuctionHouse.ConfirmCommoditiesPurchase(itemID, quantity)
    -- Not applicable to WotLK
end

function C_AuctionHouse.CancelCommoditiesPurchase()
    -- Not applicable to WotLK
end

-- Place a bid (buy in WotLK terms)
function C_AuctionHouse.PlaceBid(auctionID, amount)
    -- In 3.3.5a, auctionID is the list index
    PlaceAuctionBid("list", auctionID, amount)
end

-------------------------------------------------------------------------------
-- Event Frame to process AH events
-------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

AHState.eventFrame = eventFrame

-- Custom event firing
function eventFrame:FireEvent(eventName, ...)
    -- Fire to all registered listeners
    if eventName == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        Auctionator.EventBus:Fire(nil, "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    elseif eventName == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        Auctionator.EventBus:Fire(nil, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", ...)
    end
end

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "AUCTION_ITEM_LIST_UPDATE" then
        -- Process the auction results
        local numResults, totalCount = GetNumAuctionItems("list")
        
        if numResults > 0 then
            local newResults = {}
            
            for i = 1, numResults do
                local name, texture, count, quality, canUse, level, levelColHeader, 
                    minBid, minIncrement, buyoutPrice, bidAmount, highBidder, 
                    owner, saleStatus = GetAuctionItemInfo("list", i)
                
                if name and buyoutPrice and buyoutPrice > 0 then
                    local link = GetAuctionItemLink("list", i)
                    local itemID = 0
                    local itemLevel = level or 0
                    
                    if link then
                        itemID = tonumber(link:match("item:(%d+)")) or 0
                    end
                    
                    -- Create a result in the format PointBlankSniper expects
                    local result = {
                        itemKey = {
                            itemID = itemID,
                            itemLevel = itemLevel,
                            itemSuffix = 0,
                            battlePetSpeciesID = 0,
                        },
                        minPrice = buyoutPrice,
                        totalQuantity = count or 1,
                        
                        -- Additional info for buying
                        auctionID = i,
                        buyoutAmount = buyoutPrice,
                        bidAmount = bidAmount,
                        
                        -- For display
                        name = name,
                        texture = texture,
                        quality = quality,
                        owner = owner,
                    }
                    
                    table.insert(newResults, result)
                    table.insert(AHState.browseResults, result)
                end
            end
            
            -- Update pagination info
            local totalPages = math.ceil(totalCount / 50) -- 50 results per page
            AHState.totalPages = totalPages
            AHState.hasFullResults = (AHState.currentPage >= totalPages - 1)
            
            -- Fire events
            if #newResults > 0 then
                self:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", newResults)
            end
            
            if AHState.hasFullResults then
                self:FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            end
            
            -- If we're doing a multi-item key search, continue to the next one
            if AHState.pendingItemKeys and AHState.pendingKeyIndex <= #AHState.pendingItemKeys then
                C_Timer.After(0.3, function()
                    Auctionator.AH.SearchNextItemKey()
                end)
            end
        end
        
        AHState.isScanning = false
        
    elseif event == "AUCTION_HOUSE_SHOW" then
        AHState.auctionHouseOpen = true
        
    elseif event == "AUCTION_HOUSE_CLOSED" then
        AHState.auctionHouseOpen = false
        AHState.isScanning = false
    end
end)

-------------------------------------------------------------------------------
-- AuctionHouseUtil polyfill
-------------------------------------------------------------------------------

if not AuctionHouseUtil then
    AuctionHouseUtil = {}
    
    function AuctionHouseUtil.AppendBattlePetVariationLines(tooltip)
        -- Not applicable to WotLK
    end
end

-------------------------------------------------------------------------------
-- AuctionHouseBrowseResultsFrameMixin stub
-------------------------------------------------------------------------------

if not AuctionHouseBrowseResultsFrameMixin then
    AuctionHouseBrowseResultsFrameMixin = {}
    
    function AuctionHouseBrowseResultsFrameMixin.OnBrowseResultSelected(self, result)
        -- Show the item in the AH browse tab
        if AuctionFrameBrowse and result.name then
            -- Search for the item
            BrowseName:SetText(result.name)
            AuctionFrameBrowse_Search()
        end
    end
end

print("PointBlankSniper: Auction House wrapper loaded for 3.3.5a")
