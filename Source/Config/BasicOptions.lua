-- Basic Options Config Frame - 3.3.5a compatible
PointBlankSniperConfigBasicOptionsFrameMixin = {}

function PointBlankSniperConfigBasicOptionsFrameMixin:OnLoad()
    Auctionator.Debug.Message("PointBlankSniperConfigBasicOptionsFrameMixin:OnLoad()")
    
    self.name = POINT_BLANK_SNIPER_L_POINT_BLANK_SNIPER or "Point Blank Sniper"
    self.setup = false
    
    -- 3.3.5a InterfaceOptions registration
    self.okay = function() self:Save() end
    self.cancel = function() self:Cancel() end
    self.default = function() end
    
    -- Register with Interface Options if available
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(self)
    end
    
    Auctionator.EventBus:RegisterSource(self, "PointBlankSniperBasicOptions")
end

function PointBlankSniperConfigBasicOptionsFrameMixin:OnShow()
    Auctionator.Debug.Message("PointBlankSniperConfigBasicOptionsFrameMixin:OnShow()")
    
    self.setup = true
    
    -- Set checkbox states from config
    if self.UseBleep and self.UseBleep.SetChecked then
        self.UseBleep:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.USE_BLEEP))
    end
    if self.UseFlash and self.UseFlash.SetChecked then
        self.UseFlash:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.USE_FLASH))
    end
    if self.CarryOnAfterResult and self.CarryOnAfterResult.SetChecked then
        self.CarryOnAfterResult:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.CARRY_ON_AFTER_RESULT))
    end
    if self.HighlightNewResults and self.HighlightNewResults.SetChecked then
        self.HighlightNewResults:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.HIGHLIGHT_NEW_RESULTS))
    end
    if self.ShowNewItemsMessages and self.ShowNewItemsMessages.SetChecked then
        self.ShowNewItemsMessages:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.SHOW_NEW_ITEMS_MESSAGES))
    end
    if self.KeysSearch and self.KeysSearch.SetChecked then
        self.KeysSearch:SetChecked(PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.KEYS_SEARCH))
    end
    
    -- Initialize list dropdown
    if self.ListName and self.ListName.InitAgain then
        local listNames = {}
        for i = 1, Auctionator.Shopping.ListManager:GetCount() do
            table.insert(listNames, Auctionator.Shopping.ListManager:GetByIndex(i):GetName())
        end
        self.ListName:InitAgain(listNames, listNames)
    end
end

function PointBlankSniperConfigBasicOptionsFrameMixin:ReducePrices()
    local listName = self.ListName and self.ListName.GetValue and self.ListName:GetValue()
    if not listName then return end
    
    local priceSource = PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.PRICE_SOURCE)
    local sourceName = PointBlankSniper.Constants.MarketToName[priceSource] or "Unknown"
    
    PointBlankSniper.Utilities.Message((POINT_BLANK_SNIPER_L_CONFIG_REDUCING_ON_X or "Reducing on %s with source %s"):format(listName, sourceName))
    
    if not PointBlankSniper.PriceCheck.IsAvailable(priceSource) then
        PointBlankSniper.Utilities.Message(POINT_BLANK_SNIPER_L_REDUCE_PRICES_NO_SOURCE or "No price source available")
        return
    end
    
    -- Price reduction logic
    local list = Auctionator.Shopping.ListManager:GetByName(listName)
    if not list then return end
    
    local priceCheck = PointBlankSniper.PriceCheck.Get()
    
    for index, search in ipairs(PointBlankSniper.Utilities.ConvertList(list)) do
        if not search.minItemLevel and not search.maxItemLevel then
            local keys = PointBlankSniper.Scan.GetItemKeys({search})
            local itemIDSeen
            local mismatch = false
            for _, itemKey in ipairs(keys) do
                itemIDSeen = itemIDSeen or itemKey.itemID
                if itemKey.itemID ~= itemIDSeen then
                    mismatch = true
                end
            end
            if itemIDSeen and not mismatch and search.price and priceCheck.GetValueUsed then
                local realSearch = Auctionator.Search.SplitAdvancedSearch(search.rawSearchTerm)
                local cmp = priceCheck:GetValueUsed(keys[1])
                if cmp then
                    realSearch.maxPrice = math.min(cmp, realSearch.maxPrice)
                    list:AlterItem(index, Auctionator.Search.ReconstituteAdvancedSearch(realSearch))
                    PointBlankSniper.Utilities.Message((POINT_BLANK_SNIPER_L_CONFIG_ADJUSTED_X_TO_X or "Adjusted %s to %s"):format(
                        Auctionator.Search.PrettifySearchString(search.rawSearchTerm), 
                        GetMoneyString(realSearch.maxPrice)
                    ))
                end
            end
        end
    end
end

function PointBlankSniperConfigBasicOptionsFrameMixin:Save()
    Auctionator.Debug.Message("PointBlankSniperConfigBasicOptionsFrameMixin:Save()")
    
    if self.UseBleep and self.UseBleep.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.USE_BLEEP, self.UseBleep:GetChecked())
    end
    if self.UseFlash and self.UseFlash.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.USE_FLASH, self.UseFlash:GetChecked())
    end
    if self.CarryOnAfterResult and self.CarryOnAfterResult.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.CARRY_ON_AFTER_RESULT, self.CarryOnAfterResult:GetChecked())
    end
    if self.HighlightNewResults and self.HighlightNewResults.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.HIGHLIGHT_NEW_RESULTS, self.HighlightNewResults:GetChecked())
    end
    if self.ShowNewItemsMessages and self.ShowNewItemsMessages.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.SHOW_NEW_ITEMS_MESSAGES, self.ShowNewItemsMessages:GetChecked())
    end
    if self.KeysSearch and self.KeysSearch.GetChecked then
        PointBlankSniper.Config.Set(PointBlankSniper.Config.Options.KEYS_SEARCH, self.KeysSearch:GetChecked())
    end
end

function PointBlankSniperConfigBasicOptionsFrameMixin:Cancel()
    Auctionator.Debug.Message("PointBlankSniperConfigBasicOptionsFrameMixin:Cancel()")
end
