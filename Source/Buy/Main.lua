-- Buy Frame Mixin - 3.3.5a compatible

PointBlankSniperBuyFrameMixin = {}

function PointBlankSniperBuyFrameMixin:OnLoad()
    Auctionator.EventBus:Register(self, {
        PointBlankSniper.Events.SnipeSearchStart,
        PointBlankSniper.Events.OpenBuyView
    })
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniperBuyFrameMixin")
    
    self:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
end

function PointBlankSniperBuyFrameMixin:OnEvent(event, ...)
    if event == "AUCTION_ITEM_LIST_UPDATE" then
        if self.pendingSearch and self:IsVisible() then
            self:ProcessSearchResults()
        end
    end
end

function PointBlankSniperBuyFrameMixin:OnHide()
    self.pendingSearch = false
end

function PointBlankSniperBuyFrameMixin:Reset()
    self.info = nil
    self.expectedPrice = 0
    self.expectedItemKey = nil
    self.gotResult = false
    self.resultInfo = nil
    self.pendingSearch = false
    self:UpdateBuyState()
end

function PointBlankSniperBuyFrameMixin:UpdateBuyState()
    if not self.BuyButton then return end
    
    if not self.gotResult then
        self.BuyButton:Disable()
        self.BuyButton:SetText("Searching...")
    else
        if self.resultInfo and self.resultInfo.buyoutAmount 
            and self.resultInfo.buyoutAmount <= self.expectedPrice then
            self.BuyButton:Enable()
            self.BuyButton:SetText("Buy Now - " .. GetMoneyString(self.resultInfo.buyoutAmount))
        else
            self.BuyButton:Disable()
            if self.resultInfo and not self.resultInfo.buyoutAmount then
                self.BuyButton:SetText("Bid Only")
            else
                self.BuyButton:SetText("Sold or Price Changed")
            end
        end
    end
end

function PointBlankSniperBuyFrameMixin:ProcessSearchResults()
    self.pendingSearch = false
    
    local numResults = GetNumAuctionItems("list")
    self.gotResult = true
    self.resultInfo = nil
    
    -- Find the cheapest matching item
    local bestPrice = nil
    local bestIndex = nil
    
    for i = 1, numResults do
        local name, texture, count, quality, canUse, level, levelColHeader, 
            minBid, minIncrement, buyoutPrice, bidAmount, highBidder, 
            owner, saleStatus = GetAuctionItemInfo("list", i)
        
        if buyoutPrice and buyoutPrice > 0 then
            local link = GetAuctionItemLink("list", i)
            local itemID = 0
            if link then
                itemID = tonumber(link:match("item:(%d+)")) or 0
            end
            
            -- Check if this matches our expected item
            if self.expectedItemKey and itemID == self.expectedItemKey.itemID then
                if not bestPrice or buyoutPrice < bestPrice then
                    bestPrice = buyoutPrice
                    bestIndex = i
                    self.resultInfo = {
                        auctionID = i,
                        buyoutAmount = buyoutPrice,
                        bidAmount = bidAmount,
                        quantity = count,
                    }
                end
            end
        end
    end
    
    self:UpdateBuyState()
end

function PointBlankSniperBuyFrameMixin:BuyNow()
    if not self.resultInfo or not self.resultInfo.auctionID then
        return
    end
    
    -- Place bid at buyout price
    PlaceAuctionBid("list", self.resultInfo.auctionID, self.resultInfo.buyoutAmount)
    
    self.BuyButton:Disable()
    self.BuyButton:SetText("Buying...")
    
    -- Reset after a short delay to allow for purchase
    C_Timer.After(1, function()
        if self:IsVisible() then
            self:Reset()
            self:Hide()
            -- Resume scanning
            Auctionator.EventBus:Fire(self, PointBlankSniper.Events.QuickStart)
        end
    end)
end

function PointBlankSniperBuyFrameMixin:ViewAll()
    if not self.expectedItemKey then return end
    
    -- Search in the AH browse tab
    local itemName = GetItemInfo(self.expectedItemKey.itemID)
    if itemName and BrowseName then
        BrowseName:SetText(itemName)
        if AuctionFrameBrowse_Search then
            AuctionFrameBrowse_Search()
        end
    end
end

function PointBlankSniperBuyFrameMixin:NameSearch()
    if not self.expectedItemKey then return end
    
    local itemName = GetItemInfo(self.expectedItemKey.itemID)
    if itemName then
        -- Search in AH
        if BrowseName then
            BrowseName:SetText(itemName)
            if AuctionFrameBrowse_Search then
                AuctionFrameBrowse_Search()
            end
        end
    end
end

function PointBlankSniperBuyFrameMixin:RemoveSearchTerm()
    if not self.rawSearchTermInfo then return end
    
    -- Show confirmation dialog
    StaticPopup_Show("PBS_DELETE_SEARCH_TERM", self.rawSearchTermInfo.searchTerm, nil, {
        listName = self.rawSearchTermInfo.listName,
        searchTerm = self.rawSearchTermInfo.searchTerm,
    })
end

function PointBlankSniperBuyFrameMixin:ReceiveEvent(eventName, ...)
    if eventName == PointBlankSniper.Events.OpenBuyView then
        local details = ...
        
        self:Show()
        self:Reset()
        
        self.expectedPrice = details.price
        self.expectedItemKey = details.itemKey
        self.rawSearchTermInfo = details.rawSearchTermInfo
        
        -- Update search term display
        if self.SearchTerm and details.rawSearchTermInfo then
            self.SearchTerm:SetText("Search: " .. (details.rawSearchTermInfo.searchTerm or ""))
        end
        
        -- Update price display
        if self.Price then
            self.Price:SetText("Price: " .. GetMoneyString(details.price))
        end
        
        -- Get item info and set up icon
        local itemName, itemLink, itemQuality, _, _, _, _, _, _, itemTexture = GetItemInfo(details.itemKey.itemID)
        if self.Icon and self.Icon.Set then
            self.Icon:Set(
                details.itemKey, 
                itemName or "Unknown Item", 
                itemTexture or "Interface\\Icons\\INV_Misc_QuestionMark",
                itemQuality or 1,
                nil
            )
        end
        
        self.info = {
            itemName = itemName,
            isCommodity = false,
        }
        
        -- Search for this item to get current pricing
        if itemName and CanSendAuctionQuery() then
            self.pendingSearch = true
            QueryAuctionItems(itemName, nil, nil, nil, nil, nil, 0, nil, nil)
        else
            -- Retry after a moment
            C_Timer.After(0.5, function()
                if self:IsVisible() and itemName then
                    self.pendingSearch = true
                    QueryAuctionItems(itemName, nil, nil, nil, nil, nil, 0, nil, nil)
                end
            end)
        end
        
    elseif eventName == PointBlankSniper.Events.SnipeSearchStart then
        self:Hide()
    end
end

-- Static popup for delete confirmation
StaticPopupDialogs["PBS_DELETE_SEARCH_TERM"] = {
    text = "Remove '%s' from shopping list?",
    button1 = "Yes",
    button2 = "No",
    OnAccept = function(self, data)
        local list = Auctionator.Shopping.ListManager:GetByName(data.listName)
        if list then
            local index = list:GetIndexForItem(data.searchTerm)
            if index then
                list:DeleteItem(index)
                PointBlankSniper.Utilities.Message("Search term removed")
            end
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}
