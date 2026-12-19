local _, CP = ...

-- Ultra-Compact Draggable Floating Unread Widget for SocialPulse
-- Idle (0 unread): tiny 28x28 icon button (zero clutter).
-- Unread (> 0): dynamically expands to fit sender name + unread badge with a subtle theme border pulse.

local widgetFrame
local orbRing, orbFill
local iconTex, labelText, badgeFrame, badgeText, clearBtn
local tipFrame, tipRows, tipFooter
local isDragging = false
local pulseTimer = 0
local MAX_TIP_ROWS = 5
local expandLeft = false

local function IsWidgetOnRightHalf(f)
    if not f then return false end
    local cx = f:GetCenter()
    local sw = (UIParent and UIParent:GetWidth()) or 1920
    if cx then
        return cx > (sw * 0.5)
    end
    local p = SocialPulseDB and SocialPulseDB.widgetPos
    if p and p.point and string.find(p.point, "RIGHT") then
        return true
    end
    return false
end

local function LockWidgetAnchor(f, saveToDB)
    if not f then return end
    local left, right = f:GetLeft(), f:GetRight()
    local cx, cy = f:GetCenter()
    if not left or not right or not cx or not cy then return end

    local sw = (UIParent and UIParent:GetWidth()) or 1920
    expandLeft = (cx > (sw * 0.5))

    f:ClearAllPoints()
    if expandLeft then
        f:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", right, cy)
        if saveToDB and SocialPulseDB then
            SocialPulseDB.widgetPos = { point = "RIGHT", relPoint = "BOTTOMLEFT", x = right, y = cy }
        end
    else
        f:SetPoint("LEFT", UIParent, "BOTTOMLEFT", left, cy)
        if saveToDB and SocialPulseDB then
            SocialPulseDB.widgetPos = { point = "LEFT", relPoint = "BOTTOMLEFT", x = left, y = cy }
        end
    end
end

function CP:UpdateWidgetVisibility()
    if not widgetFrame then return end
    if SocialPulseDB and SocialPulseDB.showWidget == false then
        widgetFrame:Hide()
    else
        widgetFrame:Show()
    end
end

function CP:ApplyWidgetTheme()
    if not widgetFrame then return end
    local t = self:GetTheme()
    if tipFrame then
        self:ApplyCardSkin(tipFrame, t.bg[1] * 1.25, t.bg[2] * 1.25, t.bg[3] * 1.25, 0.95, t.accent[1], t.accent[2], t.accent[3], 0.72)
    end
    self:UpdateWidget()
end

function CP:GetUnreadSummary()
    if not SocialPulseDB or not SocialPulseDB.conversations then return nil, 0 end
    local best = nil
    local senderCount = 0
    for _, conv in pairs(SocialPulseDB.conversations) do
        if not conv.muted and (conv.unread or 0) > 0 then
            if (not self.ShouldNotifyConversation) or self:ShouldNotifyConversation(conv) then
                senderCount = senderCount + 1
                if not best or (conv.lastTime or 0) > (best.lastTime or 0) then
                    best = conv
                end
            end
        end
    end
    return best, senderCount
end

function CP:GetLatestUnreadConversation()
    local best = self:GetUnreadSummary()
    return best
end

function CP:UpdateWidget()
    if not widgetFrame then return end
    local count = self:GetTotalUnread()
    local t = self:GetTheme()

    -- Keep icon anchored cleanly to its screen side so expanding/collapsing never shifts the icon!
    if widgetFrame:GetLeft() and widgetFrame:GetCenter() and not isDragging then
        local pt = widgetFrame:GetPoint()
        if pt ~= "LEFT" and pt ~= "RIGHT" then
            LockWidgetAnchor(widgetFrame, true)
        else
            expandLeft = (pt == "RIGHT")
        end
    else
        expandLeft = IsWidgetOnRightHalf(widgetFrame)
    end

    if count > 0 then
        local latest, senderCount = self:GetUnreadSummary()
        local display = self:L("UNREAD_COUNT")
        if latest and (latest.shortName or latest.name) then
            local extra = (senderCount > 1) and (" |cff" .. (t.accentHex or "EED082") .. "+" .. tostring(senderCount - 1) .. "|r") or ""
            display = "|cffF1F5F9" .. (latest.shortName or latest.name) .. "|r" .. extra
        end

        labelText:SetText(display)
        labelText:Show()

        local countStr = count > 99 and "99+" or tostring(count)
        badgeText:SetText(countStr)
        local badgeW = math.max(18, math.floor((badgeText:GetStringWidth() or 10) + 10))
        badgeFrame:SetSize(badgeW, 18)
        self:ApplyCardSkin(badgeFrame, t.accent[1], t.accent[2], t.accent[3], 0.94, 0, 0, 0, 0)
        badgeFrame:Show()

        -- 24x24 icon at 4px inset -> center at 16px from edge (exact same center as idle 32x32 icon!)
        iconTex:SetTexture(t.iconTex or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga")
        iconTex:SetSize(24, 24)
        iconTex:SetVertexColor(1, 1, 1, 1)
        iconTex:ClearAllPoints()
        labelText:ClearAllPoints()
        badgeFrame:ClearAllPoints()
        if clearBtn then clearBtn:ClearAllPoints() end

        if expandLeft then
            iconTex:SetPoint("RIGHT", widgetFrame, "RIGHT", -4, 0)
            labelText:SetPoint("RIGHT", iconTex, "LEFT", -6, 0)
            labelText:SetJustifyH("RIGHT")
            if clearBtn then
                clearBtn:SetPoint("LEFT", widgetFrame, "LEFT", 5, 0)
                clearBtn:Show()
                badgeFrame:SetPoint("LEFT", clearBtn, "RIGHT", 4, 0)
            else
                badgeFrame:SetPoint("LEFT", widgetFrame, "LEFT", 6, 0)
            end
        else
            iconTex:SetPoint("LEFT", widgetFrame, "LEFT", 4, 0)
            labelText:SetPoint("LEFT", iconTex, "RIGHT", 6, 0)
            labelText:SetJustifyH("LEFT")
            if clearBtn then
                clearBtn:SetPoint("RIGHT", widgetFrame, "RIGHT", -5, 0)
                clearBtn:Show()
                badgeFrame:SetPoint("RIGHT", clearBtn, "LEFT", -4, 0)
            else
                badgeFrame:SetPoint("RIGHT", widgetFrame, "RIGHT", -6, 0)
            end
        end

        local textW = math.min(130, math.ceil(labelText:GetStringWidth() or 40))
        labelText:SetWidth(textW + 2)
        local extraClearW = clearBtn and 20 or 0
        local totalW = 4 + 24 + 6 + textW + 8 + badgeW + extraClearW + 6
        widgetFrame:SetSize(totalW, 34)
        if orbRing then orbRing:Hide() end
        if orbFill then orbFill:Hide() end
        if widgetFrame._cpPillFill then widgetFrame._cpPillFill:Hide() end
        if widgetFrame._cpPillBorder then widgetFrame._cpPillBorder:Hide() end
        if widgetFrame._cpCardFill then widgetFrame._cpCardFill:Show() end
        if widgetFrame._cpCardBorder then widgetFrame._cpCardBorder:Hide() end
        -- Borderless sleek smoked glass backing (zero pinched border lines!)
        self:ApplyCardSkin(widgetFrame, t.bg[1] * 1.10, t.bg[2] * 1.10, t.bg[3] * 1.10, 0.84, 0, 0, 0, 0)
        widgetFrame:SetAlpha(1.0)
    else
        -- Idle: crisp 32x32 custom SocialPulse 3D bubble directly (slightly translucent!)
        labelText:SetText("")
        labelText:Hide()
        badgeFrame:Hide()
        if clearBtn then clearBtn:Hide() end
        if widgetFrame._cpPillFill then widgetFrame._cpPillFill:Hide() end
        if widgetFrame._cpPillBorder then widgetFrame._cpPillBorder:Hide() end
        if widgetFrame._cpCardFill then widgetFrame._cpCardFill:Hide() end
        if widgetFrame._cpCardBorder then widgetFrame._cpCardBorder:Hide() end
        if orbRing then orbRing:Hide() end
        if orbFill then orbFill:Hide() end
        widgetFrame:SetSize(32, 32)
        iconTex:SetTexture(t.iconTex or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga")
        iconTex:SetSize(32, 32)
        iconTex:SetVertexColor(1, 1, 1, 1)
        iconTex:ClearAllPoints()
        iconTex:SetPoint("CENTER", widgetFrame, "CENTER", 0, 0)
        widgetFrame:SetAlpha(widgetFrame:IsMouseOver() and 1.0 or 0.78)
    end
end

function CP:InitWidget()
    local f = CreateFrame("Button", "SocialPulseWidgetFrame", UIParent, "BackdropTemplate")
    f:SetSize(26, 26)
    if SocialPulseDB.widgetPos then
        local p = SocialPulseDB.widgetPos
        f:SetPoint(p.point or "TOP", UIParent, p.relPoint or "TOP", p.x or 44, p.y or -120)
    else
        f:SetPoint("TOP", UIParent, "TOP", 44, -120)
    end
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:RegisterForDrag("LeftButton")
    widgetFrame = f
    self:RegisterFontRoot(f)

    -- Smooth anti-aliased circular orb layers for idle state (zero 9-slice distortion)
    orbRing = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    orbRing:SetAllPoints(f)
    orbRing:SetTexture(self.TEX.CIRCLE_DOT)

    orbFill = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    orbFill:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5, -1.5)
    orbFill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5, 1.5)
    orbFill:SetTexture(self.TEX.CIRCLE_DOT)

    -- SocialPulse wave icon (clean transparent vector-style TGA, tinted to theme accent)
    iconTex = f:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(19, 19)
    iconTex:SetPoint("CENTER", f, "CENTER", 0, 0)
    iconTex:SetTexture(self.TEX.LOGO_PULSE)

    -- Dynamic sender / unread label (only shown when unread > 0)
    labelText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelText:SetPoint("LEFT", iconTex, "RIGHT", 6, 0)
    labelText:SetJustifyH("LEFT")
    labelText:SetWordWrap(false)
    self:TrackFont(labelText, 11)
    labelText:Hide()

    -- Unread pill badge (only shown when unread > 0)
    badgeFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
    badgeFrame:SetSize(18, 16)
    badgeFrame:SetPoint("RIGHT", f, "RIGHT", -5, 0)
    badgeFrame:SetBackdrop(CP.BACKDROP_DARK)
    badgeFrame:SetBackdropBorderColor(0.05, 0.06, 0.09, 0.65)
    badgeText = badgeFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badgeText:SetPoint("CENTER", badgeFrame, "CENTER", 0, 0)
    badgeText:SetTextColor(0.05, 0.06, 0.09)
    self:TrackFont(badgeText, 10)
    badgeFrame:Hide()

    -- One-click dismiss button on expanded unread pill
    clearBtn = CreateFrame("Button", nil, f)
    clearBtn:SetSize(16, 16)
    clearBtn.bg = clearBtn:CreateTexture(nil, "BACKGROUND")
    clearBtn.bg:SetAllPoints()
    clearBtn.bg:SetTexture(self.TEX.CIRCLE_DOT)
    clearBtn.bg:SetVertexColor(0.28, 0.34, 0.44, 0.85)
    clearBtn.txt = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    clearBtn.txt:SetPoint("CENTER", 0, 0)
    clearBtn.txt:SetText("X")
    clearBtn.txt:SetTextColor(0.92, 0.95, 0.99)
    self:TrackFont(clearBtn.txt, 8)
    clearBtn:SetScript("OnEnter", function(selfBtn)
        selfBtn.bg:SetVertexColor(0.86, 0.22, 0.26, 0.98)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Clear unread notifications", 1, 0.85, 0.85)
        GameTooltip:Show()
    end)
    clearBtn:SetScript("OnLeave", function(selfBtn)
        selfBtn.bg:SetVertexColor(0.28, 0.34, 0.44, 0.85)
        GameTooltip:Hide()
    end)
    clearBtn:SetScript("OnClick", function()
        if tipFrame then tipFrame:Hide() end
        if CP.MarkAllRead then CP:MarkAllRead() end
    end)
    clearBtn:Hide()

    f:SetScript("OnDragStart", function(selfFrame)
        isDragging = true
        selfFrame:StartMoving()
    end)

    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        LockWidgetAnchor(selfFrame, true)
        CP:UpdateWidget()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function() isDragging = false end)
        else
            isDragging = false
        end
    end)

    f:SetScript("OnClick", function(_, mouseButton)
        if isDragging then return end
        if mouseButton == "RightButton" then
            if IsShiftKeyDown() then
                if tipFrame then tipFrame:Hide() end
                if CP.MarkAllRead then CP:MarkAllRead() end
                return
            end
            if CP.ToggleSettings then CP:ToggleSettings() end
            return
        end
        local latest, senderCount = CP:GetUnreadSummary()
        if latest and (not CP.mainFrame or not CP.mainFrame:IsShown()) then
            if senderCount <= 1 and CP.OpenConversationPreferred then
                CP:OpenConversationPreferred(latest.key, true)
            else
                CP.activeTab = "unread"
                CP:SelectConversation(latest.key)
                CP:ShowMainWindow(true)
            end
        else
            CP:ToggleMainWindow()
        end
    end)

    -- Custom sleek Roboto tooltip (theme-matched, zero clutter)
    tipFrame = CreateFrame("Frame", "SocialPulseWidgetTip", UIParent, "BackdropTemplate")
    tipFrame:SetFrameStrata("TOOLTIP")
    tipFrame:SetClampedToScreen(true)
    tipFrame:SetBackdrop(CP.BACKDROP_DARK)
    tipFrame:Hide()
    self:RegisterFontRoot(tipFrame)

    tipRows = {}
    for i = 1, MAX_TIP_ROWS do
        local fs = tipFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", tipFrame, "TOPLEFT", 9, -7 - (i - 1) * 15)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        self:TrackFont(fs, 10)
        fs:Hide()
        tipRows[i] = fs
    end

    tipFooter = tipFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tipFooter:SetJustifyH("LEFT")
    tipFooter:SetTextColor(0.55, 0.62, 0.72)
    self:TrackFont(tipFooter, 9)

    f:SetScript("OnEnter", function(selfFrame)
        selfFrame:SetAlpha(1.0)
        CP:ApplySmartFonts()
        local t = CP:GetTheme()
        CP:ApplyCardSkin(tipFrame, t.bg[1] * 1.25, t.bg[2] * 1.25, t.bg[3] * 1.25, 0.95, t.accent[1], t.accent[2], t.accent[3], 0.72)

        local unreadList = {}
        for _, conv in pairs(SocialPulseDB.conversations or {}) do
            if not conv.muted and (conv.unread or 0) > 0 then
                if (not CP.ShouldNotifyConversation) or CP:ShouldNotifyConversation(conv) then
                    table.insert(unreadList, conv)
                end
            end
        end
        table.sort(unreadList, function(a, b) return (a.lastTime or 0) > (b.lastTime or 0) end)

        for i = 1, MAX_TIP_ROWS do
            tipRows[i]:Hide()
        end

        local lineCount = 0
        local maxW = 0
        if #unreadList > 0 then
            for i = 1, math.min(MAX_TIP_ROWS, #unreadList) do
                local c = unreadList[i]
                local hex = CP:GetClassHex(c.classFile)
                local lastMsg = c.messages[#c.messages]
                local preview = lastMsg and lastMsg.text or ""
                if #preview > 28 then preview = string.sub(preview, 1, 27) .. "…" end
                local line = "|cff" .. hex .. (c.shortName or c.name) .. "|r |cff94A3B8(" .. tostring(c.unread) .. ")|r  |cffE2E8F0" .. preview .. "|r"
                tipRows[i]:SetText(line)
                tipRows[i]:Show()
                maxW = math.max(maxW, tipRows[i]:GetStringWidth() or 0)
                lineCount = i
            end
        else
            tipRows[1]:SetText("|cff94A3B8" .. CP:L("WIDGET_NO_UNREAD") .. "|r")
            tipRows[1]:Show()
            maxW = math.max(maxW, tipRows[1]:GetStringWidth() or 0)
            lineCount = 1
        end

        local footerTxt = CP:L("LEFT_CLICK") .. ": " .. CP:L("OPEN_BTN") .. "  •  " .. CP:L("RIGHT_CLICK") .. ": " .. CP:L("SETTINGS")
        if #unreadList > 0 then
            footerTxt = footerTxt .. "  •  Shift+Right / X: Clear"
        end
        tipFooter:SetText(footerTxt)
        tipFooter:ClearAllPoints()
        tipFooter:SetPoint("TOPLEFT", tipFrame, "TOPLEFT", 9, -7 - lineCount * 15 - 3)
        maxW = math.max(maxW, tipFooter:GetStringWidth() or 0)

        local totalW = math.max(146, math.ceil(maxW) + 20)
        local totalH = 10 + lineCount * 15 + 4 + 13 + 9
        tipFrame:SetSize(totalW, totalH)
        tipFrame:ClearAllPoints()
        if expandLeft then
            tipFrame:SetPoint("TOPRIGHT", selfFrame, "BOTTOMRIGHT", 0, -6)
        else
            tipFrame:SetPoint("TOPLEFT", selfFrame, "BOTTOMLEFT", 0, -6)
        end
        tipFrame:Show()
    end)

    f:SetScript("OnLeave", function(selfFrame)
        tipFrame:Hide()
        if CP:GetTotalUnread() == 0 then
            selfFrame:SetAlpha(0.78)
        end
    end)

    -- Subtle pulse animation only when unread messages are waiting
    f:SetScript("OnUpdate", function(_, elapsed)
        local count = CP:GetTotalUnread()
        if count <= 0 then return end
        pulseTimer = pulseTimer + elapsed
        local glow = 0.72 + 0.28 * math.abs(math.sin(pulseTimer * 2.8))
        if badgeFrame and badgeFrame._cpCardFill then
            local t = CP:GetTheme()
            badgeFrame._cpCardFill:SetSkinColor(t.accent[1], t.accent[2], t.accent[3], glow)
        end
    end)

    self:ApplyWidgetTheme()
    self:UpdateWidgetVisibility()
end
