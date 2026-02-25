-- Key Cache Scanner - 3.3.5a compatible
-- This searches for specific items by name (one at a time)

local ITEMS_PER_SEARCH = 1 -- In WotLK we search one item at a time

PointBlankSniperListScannerKeyCacheMixin = {}

function PointBlankSniperListScannerKeyCacheMixin:OnLoad()
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniperListScannerKeyCacheMixin")
    self.results = {}
    
    -- Register for AH events
    self:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
end

function PointBlankSniperListScannerKeyCacheMixin:OnEvent(event, ...)
    if event == "AUCTION_ITEM_LIST_UPDATE" then
        if self.isScanning then
            self:ProcessResults()
        end
    end
end

function PointBlankSniperListScannerKeyCacheMixin:GotAnyTerms()
    return self.keysToSearchFor ~= nil and #self.keysToSearchFor > 0
end

function PointBlankSniperListScannerKeyCacheMixin:OnHide()
    self:Stop()
end

function PointBlankSniperListScannerKeyCacheMixin:SetPriceCheck(priceCheck)
    self.priceCheck = priceCheck
end

function PointBlankSniperListScannerKeyCacheMixin:SetCategories(categoryString)
    self.filters = Auctionator.Search.GetItemClassCategories(categoryString)
end

function PointBlankSniperListScannerKeyCacheMixin:SetList(listName)
    self.listName = listName
    
    if not PointBlankSniper.ItemKeyCache.State.orderedKeys 
        or #PointBlankSniper.ItemKeyCache.State.orderedKeys.names == 0 then
        PointBlankSniper.Utilities.Message(POINT_BLANK_SNIPER_L_NOT_STARTING_SCAN_NO_INFO or "Not starting scan - no item info available")
        self.keysToSearchFor = {}
        return
    end
    
    local searchTerms = PointBlankSniper.Utilities.ConvertList(Auctionator.Shopping.ListManager:GetByName(listName))
    local keysToSearchFor, keysToPrice, keysToRaw = PointBlankSniper.Scan.GetItemKeys(searchTerms)
    
    self.keysToSearchFor = {}
    self.keysToPrice = keysToPrice or {}
    self.keysToRaw = keysToRaw or {}
    
    for _, itemKey in ipairs(keysToSearchFor or {}) do
        local check = true
        
        -- Apply category filters
        if self.filters and #self.filters > 0 then
            local gotOne = false
            local classInfo = PointBlankSniper.Utilities.GetClassInfo(itemKey.itemID, itemKey.battlePetSpeciesID or 0)
            for _, f in ipairs(self.filters) do
                if f.classID == classInfo.classID 
                    and (not f.subClassID or f.subClassID == classInfo.subClassID) then
                    gotOne = true
                    break
                end
            end
            check = check and gotOne
        end
        
        -- Apply key filter if set
        check = check and (not self.keyFilter or self.keyFilter(itemKey))
        
        if check then
            table.insert(self.keysToSearchFor, itemKey)
        end
    end
end

function PointBlankSniperListScannerKeyCacheMixin:SetKeyFilter(func)
    self.keyFilter = func
end

function PointBlankSniperListScannerKeyCacheMixin:Start()
    if not self:GotAnyTerms() then
        return
    end
    
    self.results = {}
    self.keyStartingIndex = 1
    self.cancelled = false
    self.isScanning = true
    
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchStart)
    
    self:DoNextSearch()
end

function PointBlankSniperListScannerKeyCacheMixin:DoNextSearch()
    if self.cancelled then
        return
    end
    
    if self.keyStartingIndex > #self.keysToSearchFor then
        -- All done
        self.isScanning = false
        Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchComplete, self.results)
        return
    end
    
    if not CanSendAuctionQuery() then
        C_Timer.After(0.5, function()
            self:DoNextSearch()
        end)
        return
    end
    
    local itemKey = self.keysToSearchFor[self.keyStartingIndex]
    self.currentSearchKey = itemKey
    
    -- Get item name for search
    local itemName = GetItemInfo(itemKey.itemID)
    if itemName then
        QueryAuctionItems(itemName, nil, nil, nil, nil, nil, 0, nil, nil)
    else
        -- Item not cached, skip it
        self.keyStartingIndex = self.keyStartingIndex + 1
        C_Timer.After(0.1, function()
            self:DoNextSearch()
        end)
    end
end

function PointBlankSniperListScannerKeyCacheMixin:ProcessResults()
    if self.cancelled then
        return
    end
    
    local numResults = GetNumAuctionItems("list")
    
    for i = 1, numResults do
        local name, texture, count, quality, canUse, level, levelColHeader, 
            minBid, minIncrement, buyoutPrice, bidAmount, highBidder, 
            owner, saleStatus = GetAuctionItemInfo("list", i)
        
        if name and buyoutPrice and buyoutPrice > 0 then
            local link = GetAuctionItemLink("list", i)
            local itemID = 0
            
            if link then
                itemID = tonumber(link:match("item:(%d+)")) or 0
            end
            
            -- Check if this matches our current search item
            if self.currentSearchKey and itemID == self.currentSearchKey.itemID then
                local keyString = Auctionator.Utilities.ItemKeyString(self.currentSearchKey)
                local price = self.keysToPrice[keyString]
                
                local check = true
                
                if price == nil then
                    check = check and self.priceCheck:CheckResult(buyoutPrice, self.currentSearchKey)
                else
                    check = check and buyoutPrice <= price
                end
                
                if check then
                    local result = {
                        itemKey = {
                            itemID = itemID,
                            itemLevel = level or 0,
                            itemSuffix = 0,
                            battlePetSpeciesID = 0,
                        },
                        minPrice = buyoutPrice,
                        totalQuantity = count or 1,
                        comparisonPrice = price,
                        rawSearchTermInfo = {
                            searchTerm = self.keysToRaw[keyString], 
                            listName = self.listName
                        },
                        auctionID = i,
                        buyoutAmount = buyoutPrice,
                        name = name,
                        texture = texture,
                        quality = quality,
                    }
                    table.insert(self.results, result)
                end
            end
        end
    end
    
    -- Move to next item
    self.keyStartingIndex = self.keyStartingIndex + 1
    
    if self.keyStartingIndex > #self.keysToSearchFor then
        self.isScanning = false
        Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchComplete, self.results)
    else
        Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchNewResults, self.results)
        C_Timer.After(0.3, function()
            self:DoNextSearch()
        end)
    end
end

function PointBlankSniperListScannerKeyCacheMixin:Stop()
    self.cancelled = true
    self.isScanning = false
    Auctionator.EventBus:Fire(self, PointBlankSniper.Events.SnipeSearchAbort, self.results)
end
