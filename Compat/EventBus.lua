--[[
    EventBus System for WotLK 3.3.5a
    
    PointBlankSniper uses Auctionator's EventBus system. Since we're removing
    the Auctionator dependency, we need our own implementation.
]]

-- Create Auctionator namespace if it doesn't exist
Auctionator = Auctionator or {}
Auctionator.Debug = Auctionator.Debug or {}
Auctionator.Constants = Auctionator.Constants or {}
Auctionator.Utilities = Auctionator.Utilities or {}
Auctionator.Search = Auctionator.Search or {}
Auctionator.Shopping = Auctionator.Shopping or {}
Auctionator.AH = Auctionator.AH or {}
Auctionator.Components = Auctionator.Components or {}

-------------------------------------------------------------------------------
-- Debug System
-------------------------------------------------------------------------------

Auctionator.Debug.Message = function(...)
    if POINT_BLANK_SNIPER_CONFIG and POINT_BLANK_SNIPER_CONFIG.debug then
        print("PBS Debug:", ...)
    end
end

-------------------------------------------------------------------------------
-- EventBus Implementation
-------------------------------------------------------------------------------

local EventBus = {
    listeners = {},
    sources = {},
}

function EventBus:Register(listener, events)
    for _, event in ipairs(events) do
        self.listeners[event] = self.listeners[event] or {}
        table.insert(self.listeners[event], listener)
    end
    return self
end

function EventBus:Unregister(listener, events)
    for _, event in ipairs(events) do
        if self.listeners[event] then
            for i = #self.listeners[event], 1, -1 do
                if self.listeners[event][i] == listener then
                    table.remove(self.listeners[event], i)
                end
            end
        end
    end
    return self
end

function EventBus:RegisterSource(source, name)
    self.sources[source] = name
    return self
end

function EventBus:UnregisterSource(source)
    self.sources[source] = nil
    return self
end

function EventBus:Fire(source, event, ...)
    if self.listeners[event] then
        for _, listener in ipairs(self.listeners[event]) do
            if listener.ReceiveEvent then
                listener:ReceiveEvent(event, ...)
            end
        end
    end
    return self
end

Auctionator.EventBus = EventBus

-------------------------------------------------------------------------------
-- Localization Stub
-------------------------------------------------------------------------------

AUCTIONATOR_L_NONE = "None"
AUCTIONATOR_L_UNDERCUT_YES = "Yes"
AUCTIONATOR_L_UNDERCUT_NO = "No"
AUCTIONATOR_L_RESULTS_PRICE_COLUMN = "Price"
AUCTIONATOR_L_RESULTS_NAME_COLUMN = "Name"
AUCTIONATOR_L_CONFIG_BASIC_OPTIONS_CATEGORY = "Basic Options"

-------------------------------------------------------------------------------
-- Utilities
-------------------------------------------------------------------------------

function Auctionator.Utilities.ItemKeyString(itemKey)
    if not itemKey then return "" end
    local battlePetSpeciesID = itemKey.battlePetSpeciesID or 0
    local itemSuffix = itemKey.itemSuffix or 0
    local itemLevel = itemKey.itemLevel or 0
    return string.format("%d %d %d %d", itemKey.itemID or 0, itemSuffix, itemLevel, battlePetSpeciesID)
end

-------------------------------------------------------------------------------
-- Constants
-------------------------------------------------------------------------------

Auctionator.Constants.ShoppingSorts = {
    {sortOrder = 0, reverseSort = false},
}

Auctionator.Constants.PET_CAGE_ID = 82800

-------------------------------------------------------------------------------
-- Search Utilities
-------------------------------------------------------------------------------

function Auctionator.Search.SplitAdvancedSearch(searchString)
    local result = {
        searchString = searchString,
        isExact = false,
        maxPrice = nil,
        minItemLevel = nil,
        maxItemLevel = nil,
        quantity = nil,
        tier = nil,
    }
    
    if not searchString then return result end
    
    local parts = {strsplit("/", searchString)}
    result.searchString = parts[1] or searchString
    
    for i = 2, #parts do
        local part = parts[i]
        if part == "exact" then
            result.isExact = true
        elseif part:match("^%d+g") or part:match("^%d+s") or part:match("^%d+c") or part:match("^%d+$") then
            result.maxPrice = PointBlankSniper.Compat.ParseMoneyString(part)
        elseif part:match("^%d+%-%d+$") then
            local min, max = part:match("^(%d+)%-(%d+)$")
            result.minItemLevel = tonumber(min)
            result.maxItemLevel = tonumber(max)
        elseif part:match("^x%d+$") then
            result.quantity = tonumber(part:match("^x(%d+)$"))
        end
    end
    
    return result
end

function Auctionator.Search.GetItemClassCategories(categoryString)
    if not categoryString or categoryString == "" then
        return nil
    end
    return nil
end

-------------------------------------------------------------------------------
-- Money String Parsing
-------------------------------------------------------------------------------

PointBlankSniper.Compat = PointBlankSniper.Compat or {}

function PointBlankSniper.Compat.ParseMoneyString(str)
    if not str then return 0 end
    
    local gold = tonumber(str:match("(%d+)g")) or 0
    local silver = tonumber(str:match("(%d+)s")) or 0
    local copper = tonumber(str:match("(%d+)c")) or tonumber(str:match("^(%d+)$")) or 0
    
    return gold * 10000 + silver * 100 + copper
end

function PointBlankSniper.Compat.FormatMoneyString(copper)
    if not copper or copper == 0 then return "0c" end
    
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local copperRem = copper % 100
    
    local result = ""
    if gold > 0 then result = result .. gold .. "g" end
    if silver > 0 then result = result .. silver .. "s" end
    if copperRem > 0 or result == "" then result = result .. copperRem .. "c" end
    
    return result
end

-------------------------------------------------------------------------------
-- Shopping List Object
-------------------------------------------------------------------------------

local function CreateShoppingList(name)
    local list = {
        name = name,
        items = {},
    }
    
    function list:GetName()
        return self.name
    end
    
    function list:GetAllItems()
        return self.items
    end
    
    function list:GetItemCount()
        return #self.items
    end
    
    function list:AddItem(item)
        table.insert(self.items, item)
    end
    
    function list:InsertItem(item)
        table.insert(self.items, item)
    end
    
    function list:DeleteItem(index)
        table.remove(self.items, index)
    end
    
    function list:ClearItems()
        self.items = {}
    end
    
    function list:GetIndexForItem(item)
        for i, v in ipairs(self.items) do
            if v == item then
                return i
            end
        end
        return nil
    end
    
    function list:AlterItem(index, newItem)
        self.items[index] = newItem
    end
    
    return list
end

-------------------------------------------------------------------------------
-- Shopping List Manager
-------------------------------------------------------------------------------

local ShoppingListManager = {
    lists = {},
}

function ShoppingListManager:GetCount()
    return #self.lists
end

function ShoppingListManager:GetByIndex(index)
    return self.lists[index]
end

function ShoppingListManager:GetByName(name)
    for _, list in ipairs(self.lists) do
        if list:GetName() == name then
            return list
        end
    end
    return nil
end

function ShoppingListManager:GetIndexForName(name)
    for i, list in ipairs(self.lists) do
        if list:GetName() == name then
            return i
        end
    end
    return nil
end

function ShoppingListManager:CreateList(name)
    local list = CreateShoppingList(name)
    table.insert(self.lists, list)
    return list
end

function ShoppingListManager:DeleteList(name)
    for i, list in ipairs(self.lists) do
        if list:GetName() == name then
            table.remove(self.lists, i)
            return true
        end
    end
    return false
end

function ShoppingListManager:LoadFromSaved()
    self.lists = {}
    
    if POINT_BLANK_SNIPER_SHOPPING_LISTS then
        for _, savedList in ipairs(POINT_BLANK_SNIPER_SHOPPING_LISTS) do
            local list = self:CreateList(savedList.name)
            for _, item in ipairs(savedList.items or {}) do
                list:AddItem(item)
            end
        end
    end
end

function ShoppingListManager:SaveToSaved()
    POINT_BLANK_SNIPER_SHOPPING_LISTS = {}
    for _, list in ipairs(self.lists) do
        table.insert(POINT_BLANK_SNIPER_SHOPPING_LISTS, {
            name = list:GetName(),
            items = list:GetAllItems(),
        })
    end
end

Auctionator.Shopping.ListManager = ShoppingListManager

-------------------------------------------------------------------------------
-- Component stubs
-------------------------------------------------------------------------------

function Auctionator.Components.ReportEnterPressed()
end

-------------------------------------------------------------------------------
-- Tabs Registration System
-------------------------------------------------------------------------------

Auctionator.Tabs = Auctionator.Tabs or {}

local registeredTabs = {}

function Auctionator.Tabs.Register(tabInfo)
    table.insert(registeredTabs, tabInfo)
end

function Auctionator.Tabs.GetRegistered()
    return registeredTabs
end

print("PointBlankSniper: EventBus loaded")
