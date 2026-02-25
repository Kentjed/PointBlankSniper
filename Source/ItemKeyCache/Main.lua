-- Item Key Cache Main - 3.3.5a compatible

function PointBlankSniper.ItemKeyCache.ClearCache()
    POINT_BLANK_SNIPER_ITEM_CACHE = {
        version = 5, -- Incremented for 3.3.5a format
        orderedKeys = nil, -- Stored directly as table (not serialized)
        updateInProgress = false,
        newKeys = {
            itemKeyStrings = {},
            names = {},
        },
    }
end

-- Store reference to the clean GetItemKeyInfo
PointBlankSniper.ItemKeyCache.CleanGetItemKeyInfo = Auctionator.AH.GetItemKeyInfo

function PointBlankSniper.ItemKeyCache.SetupHooks()
    -- Hook into item info queries to build our cache
    local originalGetItemKeyInfo = Auctionator.AH.GetItemKeyInfo
    
    Auctionator.AH.GetItemKeyInfo = function(itemKey, callback)
        local cache = PointBlankSniper.ItemKeyCache.State.keysSeen
        local allNames = PointBlankSniper.ItemKeyCache.State.orderedKeys.names
        local allKeyStrings = PointBlankSniper.ItemKeyCache.State.orderedKeys.itemKeyStrings
        
        itemKey = PointBlankSniper.Utilities.CleanItemKey(itemKey)
        
        local keyString = Auctionator.Utilities.ItemKeyString(itemKey)
        
        -- Call original first
        originalGetItemKeyInfo(itemKey, function(itemKeyInfo)
            -- Then do our caching
            if not POINT_BLANK_SNIPER_ITEM_CACHE.updateInProgress 
                and not PointBlankSniper.ItemKeyCache.State.NotYetLoaded 
                and cache[keyString] == nil 
                and itemKeyInfo 
                and itemKeyInfo.itemName then
                
                local name = PointBlankSniper.Utilities.CleanSearchString(itemKeyInfo.itemName)
                local index = PointBlankSniper.Utilities.GetStartingIndex(1, #allNames, allNames, name)
                
                if allNames[index] == name and allKeyStrings[index] then
                    table.insert(allKeyStrings[index], keyString)
                end
                
                cache[keyString] = true
                table.insert(PointBlankSniper.ItemKeyCache.State.newKeys.itemKeyStrings, keyString)
                table.insert(PointBlankSniper.ItemKeyCache.State.newKeys.names, itemKeyInfo.itemName)
                
                -- Merge if we have too many pending
                if #PointBlankSniper.ItemKeyCache.State.newKeys.itemKeyStrings > PointBlankSniper.Constants.KeysThreshold then
                    PointBlankSniper.ItemKeyCache.MergeKeys()
                end
            end
            
            -- Call the original callback
            if callback then
                callback(itemKeyInfo)
            end
        end)
    end
end
