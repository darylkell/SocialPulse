local _, CP = ...

-- Zero-dependency draggable Minimap button with live unread badge for SocialPulse

local minimapBtn, minimapIcon
local badgeFrame, badgeText

local function UpdateButtonPosition(btn, angle)
    local rad = math.rad(angle or 200)
    local radius = 80
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function CP:UpdateMinimapVisibility()
    if not minimapBtn then return end
    if SocialPulseDB and SocialPulseDB.showMinimap == false then
        minimapBtn:Hide()
    else
        minimapBtn:Show()
    end
end

function CP:UpdateMinimapBadge()
    if not badgeFrame then return end
    local count = self:GetTotalUnread()
    if count > 0 then
        local t = self:GetTheme()
        badgeFrame:SetBackdropColor(t.accent[1], t.accent[2], t.accent[3], 0.96)
        badgeText:SetText(count > 99 and "99+" or tostring(count))
        badgeFrame:Show()
    else
        badgeFrame:Hide()
    end
end

function CP:ApplyMinimapTheme()
    if not minimapIcon then return end
    local t = self:GetTheme()
    minimapIcon:SetTexture(t.iconTex or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga")
end

function CP:InitMinimap()
    if not Minimap then return end

    local btn = CreateFrame("Button", "SocialPulseMinimapButton", Minimap)
    minimapBtn = btn
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    local t = self:GetTheme()
    icon:SetTexture(t.iconTex or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
    minimapIcon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Unread badge pill
    badgeFrame = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    badgeFrame:SetSize(18, 14)
    badgeFrame:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 4, 4)
    badgeFrame:SetFrameLevel(btn:GetFrameLevel() + 2)
    badgeFrame:SetBackdrop(CP.BACKDROP_DARK)
    badgeFrame:SetBackdropBorderColor(0.05, 0.06, 0.08, 0.95)
    badgeText = badgeFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badgeText:SetPoint("CENTER", badgeFrame, "CENTER", 0, 0)
    badgeText:SetTextColor(0.05, 0.06, 0.08)
    CP:TrackFont(badgeText, 9)
    badgeFrame:Hide()

    UpdateButtonPosition(btn, SocialPulseDB.minimapAngle or 200)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn:SetScript("OnUpdate", function(b)
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            SocialPulseDB.minimapAngle = angle
            UpdateButtonPosition(b, angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            if CP.ToggleSettings then CP:ToggleSettings() end
        else
            if CP.ToggleMainWindow then CP:ToggleMainWindow() end
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cff38BDF8SocialPulse|r v" .. CP.Version)
        GameTooltip:AddDoubleLine(CP:L("UNREAD_COUNT") .. ":", tostring(CP:GetTotalUnread()))
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cff00FF00" .. CP:L("LEFT_CLICK") .. ":|r " .. CP:L("TIP_OPEN"))
        GameTooltip:AddLine("|cffFFAA00" .. CP:L("RIGHT_CLICK") .. ":|r " .. CP:L("TIP_SETTINGS"))
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self:UpdateMinimapVisibility()
    self:UpdateMinimapBadge()
end
