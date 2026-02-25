-- Merge Keys - 3.3.5a compatible (no CBOR)

function PointBlankSniper.ItemKeyCache.MergeKeys()
    if not PointBlankSniper.ItemKeyCache.State.newKeys 
        or #PointBlankSniper.ItemKeyCache.State.newKeys.names == 0 then
        return
    end
    
    local keys = CopyTable(PointBlankSniper.ItemKeyCache.State.orderedKeys)
    local nameMap = {}
    
    -- Build map from existing data
    for index, name in ipairs(keys.names) do
        nameMap[name] = keys.itemKeyStrings[index]
    end
    
    -- Add new keys
    for index, keyString in ipairs(PointBlankSniper.ItemKeyCache.State.newKeys.itemKeyStrings) do
        local name = PointBlankSniper.ItemKeyCache.State.newKeys.names[index]:lower()
        if nameMap[name] then
            table.insert(nameMap[name], keyString)
        else
            nameMap[name] = {keyString}
            table.insert(keys.itemKeyStrings, nameMap[name])
            table.insert(keys.names, name)
        end
    end
    
    -- Sort by name
    local indexes = {}
    for i = 1, #keys.names do
        indexes[i] = i
    end
    table.sort(indexes, function(a, b) 
        return keys.names[a] < keys.names[b] 
    end)
    
    -- Build sorted result
    local result = {
        itemKeyStrings = {},
        names = {},
    }
    for j, i in ipairs(indexes) do
        result.itemKeyStrings[j] = keys.itemKeyStrings[i]
        result.names[j] = keys.names[i]
    end
    
    -- Save directly as table (not serialized) for 3.3.5a
    POINT_BLANK_SNIPER_ITEM_CACHE.orderedKeys = result
    
    -- Clear pending new keys
    PointBlankSniper.ItemKeyCache.State.newKeys.names = {}
    PointBlankSniper.ItemKeyCache.State.newKeys.itemKeyStrings = {}
    PointBlankSniper.ItemKeyCache.State.orderedKeys = result
    
    PointBlankSniper.Utilities.Message((POINT_BLANK_SNIPER_L_ITEMS_SYNCED or "Database synced, now has %s items."):format(#result.names))
end
