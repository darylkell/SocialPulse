local _, CP = ...

-- Zero Focus-Steal Mini-Toast Popup with Inline Quick Reply for SocialPulse

local toastFrame
local accentBar, senderText, msgText, openBtn, closeBtn
local replyBox, replyPlaceholder
local activeToastKey = nil
local hideElapsed = 0
local isActive = false
local TOAST_DURATION = 7.5

function CP:ApplyToastTheme()
    if not toastFrame then return end
    local t = self:GetTheme()
    self:ApplyPanelSkin(toastFrame, true)
    accentBar:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
end

function CP:ApplyToastLanguage()
    if not toastFrame then return end
    replyPlaceholder:SetText(self:L("TOAST_REPLY_PLACEHOLDER"))
    if openBtn then openBtn:SetText(self:L("OPEN_BTN")) end
end

function CP:ShowToast(conv, messageText)
    if not toastFrame or not conv then return end
    activeToastKey = conv.key
    local hex = self:GetClassHex(conv.classFile)
    local tag = conv.isBNet and "|cff00B4FF[BNet]|r " or ""
    senderText:SetText(tag .. "|cff" .. hex .. (conv.shortName or conv.name) .. "|r")

    local preview = tostring(messageText or "")
    if #preview > 110 then
        preview = string.sub(preview, 1, 108) .. "…"
    end
    if self.ReplaceRaidIcons then
        preview = self:ReplaceRaidIcons(preview)
    end
    msgText:SetText(preview)

    replyBox:SetText("")
    replyPlaceholder:Show()
    replyBox:Show()

    self:ApplyToastTheme()
    hideElapsed = 0
    isActive = true
    toastFrame:SetAlpha(1)
    toastFrame:Show()
end

function CP:ShowCombatSummaryToast(count, singleKey)
    if not toastFrame then return end
    local conv = singleKey and SocialPulseDB and SocialPulseDB.conversations and SocialPulseDB.conversations[singleKey]
    if conv then
        local msgs = conv.messages or {}
        for i = #msgs, 1, -1 do
            if msgs[i] and msgs[i].dir == "in" and msgs[i].text then
                local text = (count and count > 1) and (string.format("(+%d) ", count - 1) .. msgs[i].text) or msgs[i].text
                self:ShowToast(conv, text)
                return
            end
        end
        activeToastKey = singleKey
        local hex = self:GetClassHex(conv.classFile)
        local tag = conv.isBNet and "|cff00B4FF[BNet]|r " or ""
        senderText:SetText(tag .. "|cff" .. hex .. (conv.shortName or conv.name) .. "|r")
        msgText:SetText(string.format(self:L("COMBAT_SUMMARY"), count or 1))
        replyBox:SetText("")
        replyPlaceholder:Show()
        replyBox:Show()
    else
        activeToastKey = nil
        senderText:SetText("|cff38BDF8" .. self:L("TITLE") .. "|r")
        msgText:SetText(string.format(self:L("COMBAT_SUMMARY"), count or 1))
        replyBox:Hide()
    end

    self:ApplyToastTheme()
    hideElapsed = 0
    isActive = true
    toastFrame:SetAlpha(1)
    toastFrame:Show()
end

function CP:HideToast()
    if not toastFrame then return end
    isActive = false
    toastFrame:Hide()
end

function CP:DismissToastAndMarkRead()
    local k = activeToastKey
    activeToastKey = nil
    self:HideToast()
    if k then
        self:MarkRead(k)
        if self.RefreshUI then self:RefreshUI() end
        if self.RefreshPopouts then self:RefreshPopouts(k) end
    elseif self.MarkAllRead then
        self:MarkAllRead()
    end
end

function CP:InitToast()
    local f = CreateFrame("Frame", "SocialPulseToastFrame", UIParent, "BackdropTemplate")
    f:SetSize(304, 92)
    if SocialPulseDB.toastPos then
        local p = SocialPulseDB.toastPos
        f:SetPoint(p.point or "TOPRIGHT", UIParent, p.relPoint or "TOPRIGHT", p.x or -24, p.y or -224)
    else
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -224)
    end
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relPoint, x, y = selfFrame:GetPoint()
        SocialPulseDB.toastPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:Hide()
    toastFrame = f
    self:RegisterFontRoot(f)

    -- Left pulsing accent strip
    accentBar = f:CreateTexture(nil, "OVERLAY")
    accentBar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    accentBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    accentBar:SetWidth(4)

    senderText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    senderText:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -8)
    senderText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -74, -8)
    senderText:SetJustifyH("LEFT")
    self:TrackFont(senderText, 12)

    closeBtn = self:CreateModernBtn(f, 18, 18, "X", function()
        CP:DismissToastAndMarkRead()
    end)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    closeBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Close & mark read", 0.35, 1.0, 0.55)
        GameTooltip:Show()
    end)
    closeBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    openBtn = self:CreateModernBtn(f, 38, 18, self:L("OPEN_BTN"), function()
        local k = activeToastKey
        CP:HideToast()
        if k and CP.OpenConversationPreferred then
            CP:OpenConversationPreferred(k, true)
        elseif k then
            CP:SelectConversation(k)
            CP:ShowMainWindow(true)
        else
            CP.activeChannel = "whisper"
            CP.activeTab = "unread"
            CP:ShowMainWindow(true)
        end
    end)
    openBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)

    msgText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    msgText:SetPoint("TOPLEFT", senderText, "BOTTOMLEFT", 0, -4)
    msgText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -24)
    msgText:SetHeight(28)
    msgText:SetJustifyH("LEFT")
    msgText:SetJustifyV("TOP")
    msgText:SetWordWrap(true)
    msgText:SetTextColor(0.90, 0.93, 0.98)
    self:TrackFont(msgText, 10)

    -- Click message body to open conversation
    f:SetScript("OnMouseUp", function(_, btn)
        if btn == "LeftButton" then
            local k = activeToastKey
            CP:HideToast()
            if k and CP.OpenConversationPreferred then
                CP:OpenConversationPreferred(k, true)
            elseif k then
                CP:SelectConversation(k)
                CP:ShowMainWindow(true)
            else
                CP.activeChannel = "whisper"
                CP.activeTab = "unread"
                CP:ShowMainWindow(true)
            end
        elseif btn == "RightButton" then
            CP:DismissToastAndMarkRead()
        end
    end)

    -- Inline Quick Reply EditBox (never auto-focuses!)
    replyBox = CreateFrame("EditBox", "SocialPulseToastReplyBox", f, "BackdropTemplate")
    replyBox:SetSize(284, 22)
    replyBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 8)
    self:RegisterThemedInput(replyBox)
    replyBox:SetFontObject("GameFontHighlightSmall")
    replyBox:SetTextInsets(6, 6, 0, 0)
    replyBox:SetAutoFocus(false)
    replyBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
        CP:HideToast()
    end)
    replyBox:SetScript("OnEnterPressed", function(selfBox)
        local txt = selfBox:GetText()
        selfBox:SetText("")
        selfBox:ClearFocus()
        if activeToastKey and txt and txt ~= "" then
            CP:SendMessageTo(activeToastKey, txt)
            CP:MarkRead(activeToastKey)
        end
        CP:HideToast()
    end)
    replyBox:SetScript("OnTextChanged", function(selfBox)
        replyPlaceholder:SetShown((selfBox:GetText() or "") == "")
    end)
    self.toastReplyBox = replyBox

    replyPlaceholder = replyBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    replyPlaceholder:SetPoint("LEFT", replyBox, "LEFT", 6, 0)
    replyPlaceholder:SetTextColor(0.48, 0.54, 0.64)
    self:TrackFont(replyPlaceholder, 9)

    -- Auto-fade timer (pauses on hover or when typing)
    local pulseTime = 0
    f:SetScript("OnUpdate", function(selfFrame, elapsed)
        if not isActive then return end
        pulseTime = pulseTime + elapsed
        local glow = 0.55 + 0.45 * math.sin(pulseTime * 4.5)
        local t = CP:GetTheme()
        accentBar:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], glow)

        if selfFrame:IsMouseOver() or replyBox:HasFocus() then
            hideElapsed = 0
            selfFrame:SetAlpha(1)
            return
        end

        hideElapsed = hideElapsed + elapsed
        if hideElapsed >= TOAST_DURATION then
            local fade = 1 - ((hideElapsed - TOAST_DURATION) / 0.6)
            if fade <= 0 then
                CP:HideToast()
            else
                selfFrame:SetAlpha(fade)
            end
        end
    end)
end
