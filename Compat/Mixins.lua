--[[
    Mixin System Polyfill for WotLK 3.3.5a
    
    Modern WoW uses a mixin system that doesn't exist in 3.3.5a.
    This provides compatible implementations.
]]

-------------------------------------------------------------------------------
-- CreateFromMixins - Creates a new table with mixin methods
-------------------------------------------------------------------------------

if not CreateFromMixins then
    function CreateFromMixins(...)
        local result = {}
        for i = 1, select("#", ...) do
            local mixin = select(i, ...)
            if mixin then
                for k, v in pairs(mixin) do
                    result[k] = v
                end
            end
        end
        return result
    end
end

-------------------------------------------------------------------------------
-- CreateAndInitFromMixin - Creates and initializes a mixin object
-------------------------------------------------------------------------------

if not CreateAndInitFromMixin then
    function CreateAndInitFromMixin(mixin, ...)
        local obj = CreateFromMixins(mixin)
        if obj.Init then
            obj:Init(...)
        end
        return obj
    end
end

-------------------------------------------------------------------------------
-- Mixin - Copies methods from mixins into an existing object
-------------------------------------------------------------------------------

if not Mixin then
    function Mixin(object, ...)
        for i = 1, select("#", ...) do
            local mixin = select(i, ...)
            if mixin then
                for k, v in pairs(mixin) do
                    object[k] = v
                end
            end
        end
        return object
    end
end

-------------------------------------------------------------------------------
-- MixinUtil
-------------------------------------------------------------------------------

if not MixinUtil then
    MixinUtil = {}
    
    function MixinUtil.Mixin(object, ...)
        return Mixin(object, ...)
    end
end

-------------------------------------------------------------------------------
-- Item:CreateFromItemID polyfill
-------------------------------------------------------------------------------

if not Item then
    Item = {}
    
    function Item:CreateFromItemID(itemID)
        local item = {
            itemID = itemID,
            callbacks = {},
        }
        
        function item:ContinueOnItemLoad(callback)
            -- Try to get item info immediately
            local name = GetItemInfo(self.itemID)
            if name then
                callback()
            else
                -- Queue the callback and wait for ITEM_INFO_RECEIVED
                local frame = CreateFrame("Frame")
                frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
                frame:SetScript("OnEvent", function(self, event, id)
                    if id == item.itemID then
                        callback()
                        self:UnregisterAllEvents()
                    end
                end)
                -- Also set a timeout
                C_Timer.After(2, function()
                    frame:UnregisterAllEvents()
                    callback() -- Call anyway after timeout
                end)
            end
        end
        
        function item:GetItemName()
            local name = GetItemInfo(self.itemID)
            return name or "Unknown"
        end
        
        function item:GetItemID()
            return self.itemID
        end
        
        return item
    end
end

-------------------------------------------------------------------------------
-- Frame Mixin Application Helper
-------------------------------------------------------------------------------

-- Helper function to apply a mixin to a frame after creation
function PointBlankSniper.Compat.ApplyMixin(frame, mixin)
    if not frame or not mixin then return frame end
    
    for k, v in pairs(mixin) do
        if type(v) == "function" then
            frame[k] = v
        end
    end
    
    return frame
end

-- Hook into frame creation to support mixin attribute
local originalCreateFrame = CreateFrame
function CreateFrame(frameType, name, parent, template, id)
    local frame = originalCreateFrame(frameType, name, parent, template, id)
    return frame
end

print("PointBlankSniper: Mixin system loaded")
