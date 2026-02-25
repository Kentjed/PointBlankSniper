PointBlankSniperItemIconMixin = {}

function PointBlankSniperItemIconMixin:Set(itemKey, itemName, iconTexture, quality, battlePetLink)
  self.itemKey = itemKey
  self.battlePetLink = battlePetLink
  self.Icon:SetTexture(iconTexture)

  -- Handle quality colors safely for 3.3.5a
  local qualityColors = ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
  if qualityColors then
    self.IconBorder:SetVertexColor(
      qualityColors.r or 1,
      qualityColors.g or 1,
      qualityColors.b or 1,
      1
    )
  end
  
  -- Color the item name
  local coloredName = itemName
  if qualityColors and qualityColors.hex then
    coloredName = qualityColors.hex .. itemName .. "|r"
  end
  self.ItemNameText:SetText(coloredName)
end

function PointBlankSniperItemIconMixin:OnEnter()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if self.itemKey ~= nil and self.itemKey.itemID then
    -- 3.3.5a uses SetHyperlink, not SetItemKey
    local itemLink = select(2, GetItemInfo(self.itemKey.itemID))
    if itemLink then
      GameTooltip:SetHyperlink(itemLink)
    else
      -- Fallback: just show the item by ID
      GameTooltip:SetHyperlink("item:" .. self.itemKey.itemID)
    end
    GameTooltip:Show()
  end
end

function PointBlankSniperItemIconMixin:OnLeave()
  GameTooltip:Hide()
end

