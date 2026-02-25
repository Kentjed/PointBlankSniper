-- Utilities - 3.3.5a compatible
PointBlankSniper.Utilities = PointBlankSniper.Utilities or {}

function PointBlankSniper.Utilities.CleanSearchString(searchString)
    if not searchString then return "" end
    return string.lower(searchString)
end

local VendorBlacklist = PointBlankSniper.Constants.VendorBlacklist

function PointBlankSniper.Utilities.IsBlacklistedID(itemID)
    return tIndexOf(VendorBlacklist, itemID) ~= nil
end

-- Binary search to find starting index in sorted array
local function GetStartingIndex(startPoint, endPoint, array, searchString)
    if startPoint >= endPoint then
        return startPoint
    end
    
    local midPoint = math.floor((startPoint + endPoint) / 2)
    
    local entry = array[midPoint]
    if (midPoint == 1 or array[midPoint - 1] < searchString) and entry >= searchString then
        return midPoint
    elseif entry < searchString then
        return GetStartingIndex(midPoint + 1, endPoint, array, searchString)
    else
        return GetStartingIndex(startPoint, midPoint - 1, array, searchString)
    end
end

PointBlankSniper.Utilities.GetStartingIndex = GetStartingIndex

function PointBlankSniper.Utilities.ConvertList(list)
    if not list then return {} end
    
    local CleanSearchString = PointBlankSniper.Utilities.CleanSearchString
    
    local result = {}
    local items = list:GetAllItems()
    
    for _, entry in ipairs(items) do
        local advancedParams = Auctionator.Search.SplitAdvancedSearch(entry)
        table.insert(result, {
            searchString = CleanSearchString(advancedParams.searchString),
            price = advancedParams.maxPrice,
            minItemLevel = advancedParams.minItemLevel,
            maxItemLevel = advancedParams.maxItemLevel,
            tier = advancedParams.tier,
            isExact = advancedParams.isExact,
            rawSearchTerm = entry,
        })
    end
    return result
end

function PointBlankSniper.Utilities.ItemKeyStringToItemKey(itemKeyString)
    local itemID, itemSuffix, itemLevel, battlePetSpeciesID = itemKeyString:match("(%d+) (%d+) (%d+) (%d+)")
    return {
        itemID = tonumber(itemID) or 0,
        itemLevel = tonumber(itemLevel) or 0,
        itemSuffix = tonumber(itemSuffix) or 0,
        battlePetSpeciesID = tonumber(battlePetSpeciesID) or 0
    }
end

function PointBlankSniper.Utilities.IsGear(itemID)
    local _, _, _, _, _, classID = GetItemInfoInstant and GetItemInfoInstant(itemID) or nil
    if not classID then
        -- Fallback for 3.3.5a which doesn't have GetItemInfoInstant
        local _, _, _, _, _, _, _, _, equipLoc = GetItemInfo(itemID)
        if equipLoc and equipLoc ~= "" then
            return true
        end
        return false
    end
    return classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor
end

function PointBlankSniper.Utilities.CleanItemKey(itemKey)
    -- For WotLK, we don't have pet cages, so just return the key as-is
    return itemKey
end

function PointBlankSniper.Utilities.Message(message)
    local prefix = "|cff19e619Point Blank Sniper:|r "
    DEFAULT_CHAT_FRAME:AddMessage(prefix .. (message or ""))
end
