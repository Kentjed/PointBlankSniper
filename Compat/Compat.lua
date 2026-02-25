--[[
    PointBlankSniper Compatibility Layer for WotLK 3.3.5a
    
    This file provides shims and polyfills for modern WoW APIs that don't exist
    in the 3.3.5a client. It must load before any other addon files.
]]

-- Create global namespace
PointBlankSniper = PointBlankSniper or {}
PointBlankSniper.Compat = {}

-------------------------------------------------------------------------------
-- Utility Functions
-------------------------------------------------------------------------------

-- Table deep copy
function PointBlankSniper.Compat.DeepCopy(orig)
    local copy
    if type(orig) == 'table' then
        copy = {}
        for k, v in pairs(orig) do
            copy[PointBlankSniper.Compat.DeepCopy(k)] = PointBlankSniper.Compat.DeepCopy(v)
        end
        setmetatable(copy, PointBlankSniper.Compat.DeepCopy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end

-- Polyfill for CopyTable if it doesn't exist
if not CopyTable then
    CopyTable = PointBlankSniper.Compat.DeepCopy
end

-- Polyfill for tIndexOf if it doesn't exist
if not tIndexOf then
    function tIndexOf(tbl, item)
        for i, v in ipairs(tbl) do
            if v == item then
                return i
            end
        end
        return nil
    end
end

-- Polyfill for wipe
if not wipe then
    function wipe(tbl)
        for k in pairs(tbl) do
            tbl[k] = nil
        end
        return tbl
    end
end

-------------------------------------------------------------------------------
-- C_Timer Polyfill (doesn't exist in 3.3.5a)
-------------------------------------------------------------------------------

if not C_Timer then
    C_Timer = {}
    
    local timerFrame = CreateFrame("Frame")
    local timers = {}
    local timerID = 0
    
    timerFrame:SetScript("OnUpdate", function(self, elapsed)
        local now = GetTime()
        for id, timer in pairs(timers) do
            if now >= timer.endTime then
                timers[id] = nil
                timer.callback()
            end
        end
    end)
    
    function C_Timer.After(seconds, callback)
        timerID = timerID + 1
        timers[timerID] = {
            endTime = GetTime() + seconds,
            callback = callback
        }
        return timerID
    end
    
    function C_Timer.NewTimer(seconds, callback)
        return C_Timer.After(seconds, callback)
    end
    
    function C_Timer.NewTicker(seconds, callback, iterations)
        local count = 0
        local maxIterations = iterations or math.huge
        local tickerID
        
        local function tick()
            count = count + 1
            callback()
            if count < maxIterations then
                tickerID = C_Timer.After(seconds, tick)
            end
        end
        
        tickerID = C_Timer.After(seconds, tick)
        
        return {
            Cancel = function()
                if timers[tickerID] then
                    timers[tickerID] = nil
                end
            end
        }
    end
end

-------------------------------------------------------------------------------
-- C_Item Polyfill
-------------------------------------------------------------------------------

if not C_Item then
    C_Item = {}
    
    function C_Item.DoesItemExistByID(itemID)
        local name = GetItemInfo(itemID)
        return name ~= nil
    end
    
    function C_Item.GetItemInfo(itemID)
        return GetItemInfo(itemID)
    end
end

-------------------------------------------------------------------------------
-- FrameUtil Polyfill
-------------------------------------------------------------------------------

if not FrameUtil then
    FrameUtil = {}
    
    function FrameUtil.RegisterFrameForEvents(frame, events)
        for _, event in ipairs(events) do
            frame:RegisterEvent(event)
        end
    end
    
    function FrameUtil.UnregisterFrameForEvents(frame, events)
        for _, event in ipairs(events) do
            frame:UnregisterEvent(event)
        end
    end
end

-------------------------------------------------------------------------------
-- C_EncodingUtil Polyfill (simple serialization for 3.3.5a)
-------------------------------------------------------------------------------

if not C_EncodingUtil then
    C_EncodingUtil = {}
    
    -- Simple table serialization (not CBOR, but compatible enough)
    local function serialize(val, indent)
        indent = indent or 0
        local t = type(val)
        
        if t == "nil" then
            return "nil"
        elseif t == "boolean" then
            return val and "true" or "false"
        elseif t == "number" then
            return tostring(val)
        elseif t == "string" then
            return string.format("%q", val)
        elseif t == "table" then
            local parts = {}
            table.insert(parts, "{")
            for k, v in pairs(val) do
                local key
                if type(k) == "number" then
                    key = "[" .. k .. "]"
                elseif type(k) == "string" then
                    if k:match("^[%a_][%w_]*$") then
                        key = k
                    else
                        key = "[" .. string.format("%q", k) .. "]"
                    end
                else
                    key = "[" .. serialize(k) .. "]"
                end
                table.insert(parts, key .. "=" .. serialize(v))
            end
            table.insert(parts, "}")
            return table.concat(parts, ",")
        else
            return "nil"
        end
    end
    
    function C_EncodingUtil.SerializeCBOR(data)
        -- Return a serialized string
        return serialize(data)
    end
    
    function C_EncodingUtil.DeserializeCBOR(str)
        -- Deserialize using loadstring
        if not str or str == "" then
            return nil
        end
        local func = loadstring("return " .. str)
        if func then
            return func()
        end
        return nil
    end
end

-------------------------------------------------------------------------------
-- Enum Polyfills
-------------------------------------------------------------------------------

if not Enum then
    Enum = {}
end

Enum.ItemClass = Enum.ItemClass or {
    Consumable = 0,
    Container = 1,
    Weapon = 2,
    Gem = 3,
    Armor = 4,
    Reagent = 5,
    Projectile = 6,
    Tradegoods = 7,
    Recipe = 9,
    Quiver = 11,
    Quest = 12,
    Key = 13,
    Miscellaneous = 15,
    Glyph = 16,
    Battlepet = 17, -- Doesn't exist in WotLK but keep for compatibility
}

Enum.InventoryType = Enum.InventoryType or {
    IndexNonEquipType = 0,
    IndexHeadType = 1,
    IndexNeckType = 2,
    IndexShoulderType = 3,
    IndexBodyType = 4,
    IndexChestType = 5,
    IndexWaistType = 6,
    IndexLegsType = 7,
    IndexFeetType = 8,
    IndexWristType = 9,
    IndexHandType = 10,
    IndexFingerType = 11,
    IndexTrinketType = 12,
    IndexWeaponType = 13,
    IndexShieldType = 14,
    IndexRangedType = 15,
    IndexCloakType = 16,
    Index2HweaponType = 17,
    IndexBagType = 18,
    IndexTabardType = 19,
    IndexRobeType = 20,
    IndexWeaponmainhandType = 21,
    IndexWeaponoffhandType = 22,
    IndexHoldableType = 23,
    IndexAmmoType = 24,
    IndexThrownType = 25,
    IndexRangedrightType = 26,
    IndexRelicType = 28,
}

Enum.AuctionHouseSortOrder = Enum.AuctionHouseSortOrder or {
    Price = 0,
    Name = 1,
    Level = 2,
    Bid = 3,
    Buyout = 4,
    Quality = 5,
    Duration = 6,
    Status = 7,
    Seller = 8,
}

-------------------------------------------------------------------------------
-- GetItemInventorySlotInfo Polyfill
-------------------------------------------------------------------------------

if not GetItemInventorySlotInfo then
    local inventorySlotNames = {
        [0] = "",
        [1] = "INVTYPE_HEAD",
        [2] = "INVTYPE_NECK",
        [3] = "INVTYPE_SHOULDER",
        [4] = "INVTYPE_BODY",
        [5] = "INVTYPE_CHEST",
        [6] = "INVTYPE_WAIST",
        [7] = "INVTYPE_LEGS",
        [8] = "INVTYPE_FEET",
        [9] = "INVTYPE_WRIST",
        [10] = "INVTYPE_HAND",
        [11] = "INVTYPE_FINGER",
        [12] = "INVTYPE_TRINKET",
        [13] = "INVTYPE_WEAPON",
        [14] = "INVTYPE_SHIELD",
        [15] = "INVTYPE_RANGED",
        [16] = "INVTYPE_CLOAK",
        [17] = "INVTYPE_2HWEAPON",
        [18] = "INVTYPE_BAG",
        [19] = "INVTYPE_TABARD",
        [20] = "INVTYPE_ROBE",
        [21] = "INVTYPE_WEAPONMAINHAND",
        [22] = "INVTYPE_WEAPONOFFHAND",
        [23] = "INVTYPE_HOLDABLE",
        [24] = "INVTYPE_AMMO",
        [25] = "INVTYPE_THROWN",
        [26] = "INVTYPE_RANGEDRIGHT",
        [28] = "INVTYPE_RELIC",
    }
    
    function GetItemInventorySlotInfo(slotID)
        return inventorySlotNames[slotID] or ""
    end
end

-------------------------------------------------------------------------------
-- Color Polyfills
-------------------------------------------------------------------------------

if not DIM_GREEN_FONT_COLOR then
    DIM_GREEN_FONT_COLOR = {r = 0.1, g = 0.9, b = 0.1}
end

if not DIM_GREEN_FONT_COLOR.WrapTextInColorCode then
    function DIM_GREEN_FONT_COLOR:WrapTextInColorCode(text)
        return "|cff19e619" .. text .. "|r"
    end
end

-- ITEM_QUALITY_COLORS polyfill
if not ITEM_QUALITY_COLORS then
    ITEM_QUALITY_COLORS = {
        [0] = {r = 0.62, g = 0.62, b = 0.62, hex = "|cff9d9d9d"}, -- Poor
        [1] = {r = 1.00, g = 1.00, b = 1.00, hex = "|cffffffff"}, -- Common
        [2] = {r = 0.12, g = 1.00, b = 0.00, hex = "|cff1eff00"}, -- Uncommon
        [3] = {r = 0.00, g = 0.44, b = 0.87, hex = "|cff0070dd"}, -- Rare
        [4] = {r = 0.64, g = 0.21, b = 0.93, hex = "|cffa335ee"}, -- Epic
        [5] = {r = 1.00, g = 0.50, b = 0.00, hex = "|cffff8000"}, -- Legendary
        [6] = {r = 0.90, g = 0.80, b = 0.50, hex = "|cffe6cc80"}, -- Artifact
        [7] = {r = 0.00, g = 0.80, b = 1.00, hex = "|cff00ccff"}, -- Heirloom
    }
    
    for i, color in pairs(ITEM_QUALITY_COLORS) do
        color.color = {
            WrapTextInColorCode = function(self, text)
                return color.hex .. text .. "|r"
            end
        }
    end
end

-------------------------------------------------------------------------------
-- debugprofilestop Polyfill
-------------------------------------------------------------------------------

if not debugprofilestop then
    local startTime = GetTime() * 1000
    function debugprofilestop()
        return GetTime() * 1000 - startTime
    end
end

-------------------------------------------------------------------------------
-- FlashClientIcon Polyfill (does nothing in 3.3.5a but prevents errors)
-------------------------------------------------------------------------------

if not FlashClientIcon then
    function FlashClientIcon()
        -- Not available in 3.3.5a
    end
end

-------------------------------------------------------------------------------
-- Settings API Polyfill (for config panel)
-------------------------------------------------------------------------------

if not Settings then
    Settings = {}
    
    local categories = {}
    
    function Settings.RegisterCanvasLayoutCategory(frame, name)
        local category = {
            ID = name,
            frame = frame,
        }
        categories[name] = category
        return category
    end
    
    function Settings.RegisterAddOnCategory(category)
        -- Register with the Interface Options
        if InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(category.frame)
        end
    end
    
    function Settings.OpenToCategory(categoryName)
        if InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory(categoryName)
        end
    end
end

-------------------------------------------------------------------------------
-- Item Class API
-------------------------------------------------------------------------------

-- C_TradeSkillUI doesn't exist in 3.3.5a
if not C_TradeSkillUI then
    C_TradeSkillUI = {}
    
    function C_TradeSkillUI.GetItemReagentQualityByItemInfo(itemID)
        -- Quality tiers don't exist in WotLK
        return nil
    end
end

-- C_PetJournal doesn't exist in 3.3.5a
if not C_PetJournal then
    C_PetJournal = {}
    
    function C_PetJournal.GetPetInfoBySpeciesID(speciesID)
        -- Battle pets don't exist in WotLK
        return nil, nil, 1
    end
end

-------------------------------------------------------------------------------
-- Money String Helper
-------------------------------------------------------------------------------

if not GetMoneyString then
    function GetMoneyString(copper, showSign)
        if not copper then return "0" end
        
        local gold = math.floor(copper / 10000)
        local silver = math.floor((copper % 10000) / 100)
        local copperRem = copper % 100
        
        local str = ""
        if gold > 0 then
            str = str .. gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
        end
        if silver > 0 or gold > 0 then
            str = str .. silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
        end
        str = str .. copperRem .. "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"
        
        return str
    end
end

-------------------------------------------------------------------------------
-- DynamicResizeButton polyfill
-------------------------------------------------------------------------------

if not DynamicResizeButton_Resize then
    function DynamicResizeButton_Resize(button)
        if button and button:GetFontString() then
            local text = button:GetFontString()
            local width = text:GetStringWidth() + 40
            button:SetWidth(math.max(width, 80))
        end
    end
end

-------------------------------------------------------------------------------
-- Print helper
-------------------------------------------------------------------------------

PointBlankSniper.Compat.Print = function(msg)
    DEFAULT_CHAT_FRAME:AddMessage(msg)
end

-------------------------------------------------------------------------------
-- Texture SetColorTexture polyfill (3.3.5a uses SetTexture with color)
-------------------------------------------------------------------------------

local textureMetatable = getmetatable(UIParent:CreateTexture()).__index
if textureMetatable and not textureMetatable.SetColorTexture then
    function textureMetatable:SetColorTexture(r, g, b, a)
        self:SetTexture(r, g, b, a)
    end
end

print("PointBlankSniper: Compatibility layer loaded for WotLK 3.3.5a")
