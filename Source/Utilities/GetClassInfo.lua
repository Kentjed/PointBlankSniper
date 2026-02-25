-- GetClassInfo Utility - 3.3.5a compatible

local NAME_TO_INVENTORY_SLOT = {}

-- Build inventory slot lookup
local inventorySlots = {
    ["INVTYPE_HEAD"] = 1,
    ["INVTYPE_NECK"] = 2,
    ["INVTYPE_SHOULDER"] = 3,
    ["INVTYPE_BODY"] = 4,
    ["INVTYPE_CHEST"] = 5,
    ["INVTYPE_WAIST"] = 6,
    ["INVTYPE_LEGS"] = 7,
    ["INVTYPE_FEET"] = 8,
    ["INVTYPE_WRIST"] = 9,
    ["INVTYPE_HAND"] = 10,
    ["INVTYPE_FINGER"] = 11,
    ["INVTYPE_TRINKET"] = 12,
    ["INVTYPE_WEAPON"] = 13,
    ["INVTYPE_SHIELD"] = 14,
    ["INVTYPE_RANGED"] = 15,
    ["INVTYPE_CLOAK"] = 16,
    ["INVTYPE_2HWEAPON"] = 17,
    ["INVTYPE_BAG"] = 18,
    ["INVTYPE_TABARD"] = 19,
    ["INVTYPE_ROBE"] = 20,
    ["INVTYPE_WEAPONMAINHAND"] = 21,
    ["INVTYPE_WEAPONOFFHAND"] = 22,
    ["INVTYPE_HOLDABLE"] = 23,
    ["INVTYPE_AMMO"] = 24,
    ["INVTYPE_THROWN"] = 25,
    ["INVTYPE_RANGEDRIGHT"] = 26,
    ["INVTYPE_RELIC"] = 28,
}

for name, id in pairs(inventorySlots) do
    NAME_TO_INVENTORY_SLOT[name] = id
end

function PointBlankSniper.Utilities.GetClassInfo(itemID, battlePetSpeciesID)
    -- In 3.3.5a, we use GetItemInfo
    local _, _, _, _, _, itemType, itemSubType, _, equipLoc = GetItemInfo(itemID)
    
    -- Map item type string to class ID
    local classID = nil
    local subClassID = nil
    
    -- This is a simplified mapping - WotLK uses strings not IDs
    if itemType == "Weapon" then
        classID = 2
    elseif itemType == "Armor" then
        classID = 4
    elseif itemType == "Consumable" then
        classID = 0
    elseif itemType == "Container" or itemType == "Bag" then
        classID = 1
    elseif itemType == "Trade Goods" then
        classID = 7
    elseif itemType == "Recipe" then
        classID = 9
    elseif itemType == "Quest" then
        classID = 12
    elseif itemType == "Gem" then
        classID = 3
    elseif itemType == "Glyph" then
        classID = 16
    elseif itemType == "Miscellaneous" then
        classID = 15
    end
    
    local inventoryType = equipLoc and NAME_TO_INVENTORY_SLOT[equipLoc]
    
    return {
        classID = classID,
        subClassID = subClassID,
        inventoryType = inventoryType,
    }
end
