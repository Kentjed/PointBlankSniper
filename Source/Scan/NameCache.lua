-- Key-based Scanner for 3.3.5a with Synastria Forge support
-- Rapidly cycles through search terms, querying each directly

PointBlankSniperListScannerNameCacheMixin = {}

-- Forge level constants
local FORGE_NONE = 0
local FORGE_TITAN = 1
local FORGE_WAR = 2
local FORGE_LIGHT = 3

-- Check forge level from item link (Synastria-specific)
local function GetForgeLevel(itemLink)
    if not itemLink then return FORGE_NONE end
    
    -- Try native function first
    if GetItemLinkTitanforge then
        return GetItemLinkTitanforge(itemLink) or FORGE_NONE
    end
    
    -- Fallback: parse propertySeed from link
    local propertySeed = tonumber(itemLink:match('item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:]*)')) or 0
    
    if bit.band(propertySeed, bit.lshift(1, 14)) > 0 then
        return FORGE_LIGHT
    elseif bit.band(propertySeed, bit.lshift(1, 13)) > 0 then
        return FORGE_WAR
    elseif bit.band(propertySeed, bit.lshift(1, 12)) > 0 then
        return FORGE_TITAN
    end
    
    return FORGE_NONE
end

local function GetForgeName(level)
    if level == FORGE_TITAN then return "Titanforged"
    elseif level == FORGE_WAR then return "Warforged"
    elseif level == FORGE_LIGHT then return "Lightforged"
    else return nil end
end

-- Hidden tooltip for scanning item properties
local scanTooltip = CreateFrame("GameTooltip", "PBSScanTooltip", nil, "GameTooltipTemplate")
scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")

-- Check if item is Mythic (Synastria-specific) by scanning tooltip
local function IsMythicItem(itemLink)
    if not itemLink then return false end
    
    -- Try native function first if available
    if GetItemLinkMythic then
        return GetItemLinkMythic(itemLink) or false
    end
    
    -- Scan tooltip for "Mythic" text
    scanTooltip:ClearLines()
    scanTooltip:SetHyperlink(itemLink)
    
    for i = 1, scanTooltip:NumLines() do
        local line = _G["PBSScanTooltipTextLeft" .. i]
        if line then
            local text = line:GetText()
            if text and text == "Mythic" then
                return true
            end
        end
    end
    
    return false
end

function PointBlankSniperListScannerNameCacheMixin:OnLoad()
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniperListScannerNameCacheMixin")
    self.results = {}
end

function PointBlankSniperListScannerNameCacheMixin:OnEvent(event, ...)
    if event == "AUCTION_ITEM_LIST_UPDATE" then
        if self.isScanning and self.waitingForQuery then
            self.waitingForQuery = false
            self:ProcessResults()
        end
    end
end

function PointBlankSniperListScannerNameCacheMixin:SetForgeFilter(forgeFilter)
    self.forgeFilter = forgeFilter or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetUsableFilter(usable)
    self.filterUsable = usable or false
end

function PointBlankSniperListScannerNameCacheMixin:SetMaxGoldFilter(maxGold)
    self.filterMaxGold = maxGold or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetArmorTypeFilter(armorType)
    self.filterArmorType = armorType or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetRarityFilter(rarity)
    self.filterRarity = rarity or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetMinLevelFilter(minLevel)
    self.filterMinLevel = minLevel or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetMaxLevelFilter(maxLevel)
    self.filterMaxLevel = maxLevel or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetMinItemLevelFilter(minItemLevel)
    self.filterMinItemLevel = minItemLevel or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetMaxItemLevelFilter(maxItemLevel)
    self.filterMaxItemLevel = maxItemLevel or 0
end

function PointBlankSniperListScannerNameCacheMixin:SetMythicFilter(mythic)
    self.filterMythic = mythic or false
end

function PointBlankSniperListScannerNameCacheMixin:SetBuyoutOnlyFilter(buyoutOnly)
    self.filterBuyoutOnly = buyoutOnly or false
end

function PointBlankSniperListScannerNameCacheMixin:SetPriceCheck(priceCheck)
    self.priceCheck = priceCheck
end

function PointBlankSniperListScannerNameCacheMixin:SetCategories(categoryString)
    self.filters = Auctionator.Search.GetItemClassCategories(categoryString)
end

function PointBlankSniperListScannerNameCacheMixin:SetList(listName)
    self.listName = listName
    local list = Auctionator.Shopping.ListManager:GetByName(listName)
    if list then
        self.searchFor = PointBlankSniper.Utilities.ConvertList(list)
    else
        self.searchFor = {}
    end
end

function PointBlankSniperListScannerNameCacheMixin:SetThresholdCheck(thresholdCheck)
    self.thresholdCheck = thresholdCheck
end

function PointBlankSniperListScannerNameCacheMixin:GotAnyTerms()
    -- Always return true - allow scanning with just filters and no search terms
    return true
end

function PointBlankSniperListScannerNameCacheMixin:Start(preserveResults)
    self:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
    
    -- Only clear results if not preserving
    if not preserveResults then
        self.results = {}
    end
    self.cancelled = false
    self.isScanning = true
    self.currentTermIndex = 1
    self.currentPage = 0
    self.waitingForQuery = false
    self.scanRound = (self.scanRound or 0) + 1
    
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchStart)
    self:QueryNextTerm()
end

function PointBlankSniperListScannerNameCacheMixin:QueryNextTerm()
    if self.cancelled then return end
    
    -- If no search terms, do a full scan (with any active filters)
    local hasSearchTerms = self.searchFor and #self.searchFor > 0
    
    if not hasSearchTerms then
        -- Filter-only scan (forge, rarity, armor type, etc.) - just one pass through all pages
        if self.currentTermIndex > 1 then
            self.isScanning = false
            Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchComplete, self.results)
            return
        end
        self.currentTermIndex = 1
        self.currentPage = 0
        self:DoQuery()
        return
    end
    
    if self.currentTermIndex > #self.searchFor then
        self.currentTermIndex = 1
        self.currentPage = 0
        self.isScanning = false
        Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchComplete, self.results)
        return
    end
    
    self.currentPage = 0
    self:DoQuery()
end

function PointBlankSniperListScannerNameCacheMixin:DoQuery()
    if self.cancelled then return end
    
    if not CanSendAuctionQuery() then
        C_Timer.After(0.05, function()
            if not self.cancelled then
                self:DoQuery()
            end
        end)
        return
    end
    
    local search = self.searchFor[self.currentTermIndex]
    local searchText = search and search.searchString or ""
    
    -- If forge filter is active and no search terms, scan all
    if self.forgeFilter and self.forgeFilter > 0 and (not search or searchText == "") then
        searchText = ""
    end
    
    -- QueryAuctionItems(name, minLevel, maxLevel, invTypeIndex, classIndex, subclassIndex, page, isUsable, qualityIndex, getAll)
    local isUsable = self.filterUsable or nil
    local qualityIndex = (self.filterRarity and self.filterRarity > 0) and self.filterRarity or nil
    local minLevel = (self.filterMinLevel and self.filterMinLevel > 0) and self.filterMinLevel or nil
    local maxLevel = (self.filterMaxLevel and self.filterMaxLevel > 0) and self.filterMaxLevel or nil
    
    -- Armor type: classIndex=2 (Armor), subclassIndex=2-5 (Cloth/Leather/Mail/Plate)
    -- GetAuctionItemClasses() returns: 1=Weapon, 2=Armor, 3=Container, ...
    -- GetAuctionItemSubClasses(2) returns: 1=Misc, 2=Cloth, 3=Leather, 4=Mail, 5=Plate
    local classIndex = nil
    local subclassIndex = nil
    if self.filterArmorType and self.filterArmorType > 0 then
        classIndex = 2 -- Armor class
        subclassIndex = self.filterArmorType + 1 -- 1=Cloth->2, 2=Leather->3, 3=Mail->4, 4=Plate->5
    end
    
    self.waitingForQuery = true
    QueryAuctionItems(searchText, minLevel, maxLevel, nil, classIndex, subclassIndex, self.currentPage, isUsable, qualityIndex)
end

function PointBlankSniperListScannerNameCacheMixin:ProcessResults()
    if self.cancelled then return end
    
    local search = self.searchFor[self.currentTermIndex]
    local numBatchAuctions, totalAuctions = GetNumAuctionItems("list")
    local totalPages = math.ceil(totalAuctions / 50)
    
    local searchString = search and search.searchString or ""
    
    -- Forge filter from dropdown (0=None, 1=Titan, 2=War, 3=Light, 4=Any)
    local forgeFilterActive = self.forgeFilter and self.forgeFilter > 0
    
    for i = 1, numBatchAuctions do
        local name, texture, count, quality, canUse, level,
            minBid, minIncrement, buyoutPrice, bidAmount, highBidder, owner = GetAuctionItemInfo("list", i)
        
        if name then
            local link = GetAuctionItemLink("list", i)
            local itemID = link and tonumber(link:match("item:(%d+)")) or 0
            
            local priceToUse = buyoutPrice or 0
            if priceToUse == 0 then
                priceToUse = minBid or 0
            end
            
            -- Check buyout only filter - skip if no buyout and filter is active
            local passesBuyoutFilter = true
            if self.filterBuyoutOnly and (not buyoutPrice or buyoutPrice == 0) then
                passesBuyoutFilter = false
            end
            
            if priceToUse > 0 and passesBuyoutFilter then
                -- Check max gold filter first (client-side)
                local maxGoldCopper = (self.filterMaxGold or 0) * 10000 -- Convert gold to copper
                local passesGoldFilter = (maxGoldCopper == 0) or (priceToUse <= maxGoldCopper)
                
                if passesGoldFilter then
                    -- Check item level filter (client-side)
                    local passesItemLevelFilter = true
                    if (self.filterMinItemLevel and self.filterMinItemLevel > 0) or (self.filterMaxItemLevel and self.filterMaxItemLevel > 0) then
                        local itemLevel = nil
                        
                        -- Try to get item level from GetItemInfo using item ID
                        if itemID and itemID > 0 then
                            local info = {GetItemInfo(itemID)}
                            if info[4] then
                                itemLevel = info[4]
                            end
                        end
                        
                        -- Fallback: try link if ID didn't work
                        if not itemLevel and link then
                            local info = {GetItemInfo(link)}
                            if info[4] then
                                itemLevel = info[4]
                            end
                        end
                        
                        if itemLevel and itemLevel > 0 then
                            if self.filterMinItemLevel and self.filterMinItemLevel > 0 and itemLevel < self.filterMinItemLevel then
                                passesItemLevelFilter = false
                            end
                            if self.filterMaxItemLevel and self.filterMaxItemLevel > 0 and itemLevel > self.filterMaxItemLevel then
                                passesItemLevelFilter = false
                            end
                        end
                        -- If itemLevel is nil or 0, we can't filter, so let it pass
                    end
                    
                    if passesItemLevelFilter then
                        local nameLower = string.lower(name)
                        local forgeLevel = GetForgeLevel(link)
                        local matches = false
                        
                        -- Check forge filter first
                        local passesForgeFilter = true
                        if forgeFilterActive then
                            if self.forgeFilter == 4 then
                                -- Any forged
                                passesForgeFilter = (forgeLevel > 0)
                            else
                                -- Specific forge level
                                passesForgeFilter = (forgeLevel == self.forgeFilter)
                            end
                        end
                        
                        -- Check mythic filter (Synastria-specific)
                        local passesMythicFilter = true
                        if self.filterMythic then
                            passesMythicFilter = IsMythicItem(link)
                        end
                        
                        if passesForgeFilter and passesMythicFilter then
                            -- Name-based search (partial match) or no search term
                            if searchString == "" then
                                matches = true -- No name filter, just forge filter
                            else
                                matches = string.find(nameLower, searchString, 1, true) ~= nil
                            end
                        end
                        
                        if matches then
                            local check = true
                            
                            -- Price check (only if we have a search term with price)
                            if search and search.price then
                                check = check and priceToUse <= search.price
                            elseif self.priceCheck and self.priceCheck.CheckResult and buyoutPrice and buyoutPrice > 0 then
                                check = check and self.priceCheck:CheckResult(buyoutPrice, {itemID = itemID})
                            end
                            
                            -- Exact match (only if we have a search term)
                            if search and search.isExact then
                                check = check and (searchString == nameLower)
                            end
                            
                            -- Blacklist
                            check = check and not PointBlankSniper.Utilities.IsBlacklistedID(itemID)
                            
                            if check then
                                -- Avoid duplicates
                                local isDupe = false
                                for _, r in ipairs(self.results) do
                                    if r.name == name and r.minPrice == priceToUse and r.owner == owner then
                                        isDupe = true
                                        break
                                    end
                                end
                                
                                if not isDupe then
                                    local displayName = name
                                    local forgeName = GetForgeName(forgeLevel)
                                    if forgeName then
                                        displayName = name .. " |cff00ff00[" .. forgeName .. "]|r"
                                    end
                                    
                                    table.insert(self.results, {
                                        itemKey = {itemID = itemID, itemLevel = level or 0, itemSuffix = 0, battlePetSpeciesID = 0},
                                        minPrice = priceToUse,
                                        buyoutPrice = buyoutPrice or 0,
                                        totalQuantity = count or 1,
                                        auctionID = i,
                                        name = name,
                                        displayName = displayName,
                                        itemLink = link,
                                        texture = texture,
                                        quality = quality or 1,
                                        owner = owner or "",
                                        forgeLevel = forgeLevel,
                                        comparisonPrice = search and search.price or nil,
                                        rawSearchTermInfo = search and {searchTerm = search.rawSearchTerm, listName = self.listName} or nil,
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    
    -- Fire progress with page info
    local hasSearchTerms = self.searchFor and #self.searchFor > 0
    local progressInfo = {
        currentPage = self.currentPage + 1,
        totalPages = totalPages,
        currentTerm = self.currentTermIndex,
        totalTerms = hasSearchTerms and #self.searchFor or 1,
        scanRound = self.scanRound or 1,
        resultCount = #self.results,
    }
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchProgress, progressInfo)
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchNewResults, self.results)
    
    -- Determine if we need more pages
    local needMorePages = false
    if not hasSearchTerms then
        -- Filter-only scan (no search terms): must scan all pages
        needMorePages = (self.currentPage < totalPages - 1)
    elseif self.currentPage < totalPages - 1 then
        -- Has search terms: scan all pages for this term
        needMorePages = true
    end
    
    if needMorePages then
        self.currentPage = self.currentPage + 1
        C_Timer.After(0.05, function()
            if not self.cancelled then
                self:DoQuery()
            end
        end)
    else
        -- Move to next term (or finish if forge-only)
        self.currentTermIndex = self.currentTermIndex + 1
        C_Timer.After(0.05, function()
            if not self.cancelled then
                self:QueryNextTerm()
            end
        end)
    end
end

function PointBlankSniperListScannerNameCacheMixin:Stop()
    self.cancelled = true
    self.isScanning = false
    self.waitingForQuery = false
    if self.eventFrame then
        self.eventFrame:UnregisterAllEvents()
    end
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchAbort, self.results)
end

function PointBlankSniperListScannerNameCacheMixin:RegisterEvent(event)
    if not self.eventFrame then
        self.eventFrame = CreateFrame("Frame")
        self.eventFrame.owner = self
        self.eventFrame:SetScript("OnEvent", function(frame, event, ...)
            if frame.owner and frame.owner.OnEvent then
                frame.owner:OnEvent(event, ...)
            end
        end)
    end
    self.eventFrame:RegisterEvent(event)
end

function PointBlankSniperListScannerNameCacheMixin:UnregisterEvent(event)
    if self.eventFrame then
        self.eventFrame:UnregisterEvent(event)
    end
end
