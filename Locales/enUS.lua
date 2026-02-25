-- English Localization - 3.3.5a compatible
POINT_BLANK_SNIPER_LOCALES = POINT_BLANK_SNIPER_LOCALES or {}

POINT_BLANK_SNIPER_LOCALES.enUS = function()
    local L = {}
    
    L["POINT_BLANK_SNIPER"] = "Point Blank Sniper"
    
    L["TAB"] = "Sniper"
    L["TAB_HEADER"] = "Point Blank Sniper"
    L["START"] = "Start"
    L["STOP"] = "Stop"
    L["SHOPPING_LIST_COLON"] = "Shopping List:"
    L["COMPARISON_PRICE"] = "Comparison Price"
    
    L["SCAN_MODE_TEXT"] = "Scan mode:"
    L["BLANK_MODE_TEXT"] = "Full Scan (slower, all items)"
    L["KEYS_MODE_TEXT"] = "Quick Scan (faster, known items)"
    L["NO_GEAR_MODE_TEXT"] = "Quick Scan - No Gear"
    L["THRESHOLD_MODE_TEXT"] = "Vendor Price Only"
    
    L["PRICE_SOURCE_COLON"] = "Price Source:"
    L["PERCENTAGE_COLON"] = "Max % of Market:"
    L["TSM_DBMARKET"] = "DBMarket - TSM"
    L["TSM_DBRECENT"] = "DBRecent - TSM"
    L["TSM_DBREGIONMARKETAVG"] = "DBRegionMarketAvg - TSM"
    L["TSM_DBREGIONSALEAVG"] = "DBRegionSaleAvg - TSM"
    L["TSM_VENDORSELL"] = "VendorSell - TSM"
    L["AUCTIONEER_MARKET"] = "Market Value - Auctioneer"
    
    L["ITEM_CLASS_COLON"] = "Item Class:"
    
    L["STATUS_MESSAGE"] = "Round %s - Batch %s - Last: %ss"
    L["STATUS_MESSAGE_NO_TIME"] = "Round %s - Batch %s"
    L["STATUS_MESSAGE_STOPPED"] = "Stopped - Round %s - Last: %ss"
    L["STATUS_MESSAGE_STOPPED_NO_TIME"] = "Stopped - Round %s"
    
    L["NOT_STARTING_SCAN_NO_INFO"] = "Cannot start: no item cache available"
    L["ITEMS_RECORDED"] = "Database has %s new items"
    L["ITEMS_SYNCED"] = "Database synced: %s items total"
    
    L["PRICE_COLON_X"] = "Price: %s"
    L["WAITING"] = "Waiting..."
    L["BUY_NOW"] = "Buy Now"
    L["SOLD"] = "Sold"
    L["BUYING"] = "Buying..."
    L["BID_ONLY"] = "Bid Only"
    L["BLIZZARD_BUY_UI"] = "View in AH"
    L["NAME_SEARCH"] = "Search by Name"
    
    L["CONFIG_BASIC_OPTIONS_TEXT"] = "Point Blank Sniper options"
    L["CONFIG_SCAN_BEHAVIOUR"] = "Scan Behaviour"
    L["USE_BLEEP"] = "Play sound on match"
    L["USE_FLASH"] = "Flash taskbar"
    L["CARRY_ON_AFTER_RESULT"] = "Continue after finding match"
    L["HIGHLIGHT_NEW_RESULTS"] = "Highlight new results"
    
    L["CONFIG_UTILITIES"] = "Utilities"
    L["CONFIG_REDUCE_PRICES"] = "Reduce Prices"
    L["CONFIG_REDUCE_PRICES_NO_SOURCE"] = "No price source selected"
    L["CONFIG_REDUCING_ON_X"] = "Reducing on %s with %s"
    L["CONFIG_ADJUSTED_X_TO_X"] = "Adjusted %s to %s"
    
    L["CONFIG_KEYS_SEARCH_HEADING"] = "Item Cache"
    L["CONFIG_KEYS_SEARCH"] = "Build item cache for quick scan"
    L["SHOW_NEW_ITEMS_MESSAGES"] = "Show new items messages"
    
    L["KEYS_SEARCH_DIALOG_TEXT"] = "Item cache needed for quick scan mode"
    L["IS_NEW"] = "New?"
    
    L["REMOVE_SEARCH_TERM"] = "Remove from List"
    L["DELETE_SEARCH_TERM_X"] = "Remove '%s' from shopping list?"
    L["SEARCH_TERM_REMOVED"] = "Search term removed"
    L["SEARCH_TERM_ALREADY_REMOVED"] = "Already removed"
    
    return L
end

-- Load the locale
local locale = GetLocale()
local L = POINT_BLANK_SNIPER_LOCALES[locale] and POINT_BLANK_SNIPER_LOCALES[locale]() or POINT_BLANK_SNIPER_LOCALES.enUS()

-- Set global localization strings
for key, value in pairs(L) do
    _G["POINT_BLANK_SNIPER_L_" .. key] = value
end
