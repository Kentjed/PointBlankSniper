-- Price Check Get - 3.3.5a compatible

function PointBlankSniper.PriceCheck.Get()
    local market = PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.PRICE_SOURCE)
    local percentage = PointBlankSniper.Config.Get(PointBlankSniper.Config.Options.PERCENTAGE)
    
    -- TSM support (for WotLK TSM versions)
    if TSM_API then
        if market == PointBlankSniper.Constants.Market.TSM_DBMarket then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.TSMMixin, 'dbmarket', percentage)
        elseif market == PointBlankSniper.Constants.Market.TSM_DBRecent then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.TSMMixin, 'dbrecent', percentage)
        elseif market == PointBlankSniper.Constants.Market.TSM_DBRegionMarketAvg then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.TSMMixin, 'dbregionmarketavg', percentage)
        elseif market == PointBlankSniper.Constants.Market.TSM_DBRegionSaleAvg then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.TSMMixin, 'dbregionsaleavg', percentage)
        elseif market == PointBlankSniper.Constants.Market.TSM_VendorSellPrice then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.TSMMixin, 'vendorsell', percentage)
        end
    end
    
    -- Auctioneer support (common in WotLK)
    if AucAdvanced and AucAdvanced.API then
        if market == PointBlankSniper.Constants.Market.Auctioneer_Market then
            return CreateAndInitFromMixin(PointBlankSniper.PriceCheck.AuctioneerMixin, 'market', percentage)
        end
    end
    
    -- Default: no price checking, accept all
    return CreateFromMixins(PointBlankSniper.PriceCheck.NoneMixin)
end

function PointBlankSniper.PriceCheck.IsAvailable(marketDataType)
    -- TSM support
    if TSM_API then
        if marketDataType == PointBlankSniper.Constants.Market.TSM_DBMarket then
            return true
        elseif marketDataType == PointBlankSniper.Constants.Market.TSM_DBRecent then
            return true
        elseif marketDataType == PointBlankSniper.Constants.Market.TSM_DBRegionMarketAvg then
            return true
        elseif marketDataType == PointBlankSniper.Constants.Market.TSM_DBRegionSaleAvg then
            return true
        elseif marketDataType == PointBlankSniper.Constants.Market.TSM_VendorSellPrice then
            return true
        end
    end
    
    -- Auctioneer support
    if AucAdvanced and AucAdvanced.API then
        if marketDataType == PointBlankSniper.Constants.Market.Auctioneer_Market then
            return true
        end
    end
    
    -- None is always available
    if marketDataType == PointBlankSniper.Constants.Market.None then
        return true
    end
    
    return false
end
