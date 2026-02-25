-- Constants - 3.3.5a compatible

PointBlankSniper.Constants = {
    Market = {
        None = 0,
        -- TSM sources (if TSM is installed)
        TSM_DBMarket = 3,
        TSM_DBRecent = 4,
        TSM_DBRegionMarketAvg = 5,
        TSM_DBRegionSaleAvg = 6,
        TSM_VendorSellPrice = 7,
        -- Auctioneer sources (common in WotLK)
        Auctioneer_Market = 20,
    },
    
    -- Items that should be ignored (vendor versions, etc.)
    VendorBlacklist = {
        38, -- Recruit's Shirt (vendor version)
        45, -- Squire's Shirt (vendor version)
    },
    
    ScanModes = {
        Blank = 1,    -- Full AH scan, filter by name
        Keys = 2,     -- Search by specific item IDs (faster)
        NoGear = 3,   -- Like Keys but skip armor/weapons
        Threshold = 4, -- Only items at vendor price
    },
    
    -- How many new items before we merge the cache
    KeysThreshold = 20000,
}

-- Build the MarketToName lookup table
PointBlankSniper.Constants.MarketToName = {
    [PointBlankSniper.Constants.Market.None] = AUCTIONATOR_L_NONE or "None",
    [PointBlankSniper.Constants.Market.TSM_DBMarket] = "DBMarket - TSM",
    [PointBlankSniper.Constants.Market.TSM_DBRecent] = "DBRecent - TSM",
    [PointBlankSniper.Constants.Market.TSM_DBRegionMarketAvg] = "DBRegionMarketAvg - TSM",
    [PointBlankSniper.Constants.Market.TSM_DBRegionSaleAvg] = "DBRegionSaleAvg - TSM",
    [PointBlankSniper.Constants.Market.TSM_VendorSellPrice] = "VendorSell - TSM",
    [PointBlankSniper.Constants.Market.Auctioneer_Market] = "Market Value - Auctioneer",
}
