local _, CP = ...

-- Modern Popup Chat UI for SocialPulse
-- Supports 10 Pulse themes, 20 live languages, smart folders, live player context, drafts, and item links.

local ROBOTO_FONT = "Interface\\AddOns\\SocialPulse\\Fonts\\Roboto-Regular.ttf"
local CJK_FONTS = {
    koKR = "Fonts\\2002.TTF",
    zhCN = "Fonts\\ARKai_T.ttf",
    zhTW = "Fonts\\bLEI00D.TTF",
    jaJP = "Fonts\\bLEI00D.TTF",
}
local trackedFonts = {}
local robotoMissing = false
local fontRoots = {}
local themedButtons = {}
local themedInputs = {}
local ui = {
    tabButtons = {},
    channelTabButtons = {},
    convRows = {},
    convScrollOffset = 0,
    MAX_CONV_ROWS = 7,
    MAX_CONV_POOL = 18,
    msgPinnedToBottom = true,
    bubblePool = {},
    historyDraft = "",
    isNavigatingHistory = false,
    popoutFrames = {},
    popoutsHiddenForCombat = {},
}

local robotoFontObj = CreateFont("SocialPulseRobotoFont")
robotoFontObj:CopyFontObject("GameFontHighlightSmall")
do
    local ok = pcall(robotoFontObj.SetFont, robotoFontObj, ROBOTO_FONT, 11, "")
    if not ok then
        robotoMissing = true
    end
end

local BACKDROP_DARK = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local BACKDROP_CLASSIC = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

CP.BACKDROP_DARK = BACKDROP_DARK
CP.BACKDROP_CLASSIC = BACKDROP_CLASSIC

function CP:GetTargetFont()
    local lang = (SocialPulseDB and SocialPulseDB.language) or "enUS"
    local targetFont = CJK_FONTS[lang]
    if not targetFont and not robotoMissing then
        targetFont = ROBOTO_FONT
    end
    return targetFont
end

function CP:TrackFont(fs, size, flags, chatRole)
    if not fs then return end
    local item = { fs = fs, size = size or 11, flags = flags or "", chatRole = chatRole }
    table.insert(trackedFonts, item)
    local targetFont = self:GetTargetFont()
    if targetFont then
        local effSize = item.size
        if chatRole == "body" and self.GetChatFontSize then
            effSize = self:GetChatFontSize()
        elseif chatRole == "meta" and self.GetChatFontSize then
            effSize = math.max(8, self:GetChatFontSize() - 2)
        end
        pcall(fs.SetFont, fs, targetFont, effSize, item.flags)
    end
end

function CP:RegisterFontRoot(frame)
    if not frame then return end
    for _, existing in ipairs(fontRoots) do
        if existing == frame then return end
    end
    table.insert(fontRoots, frame)
end

local function ApplyFontToTree(frame, targetFont, seen)
    if not frame or seen[frame] then return end
    seen[frame] = true

    if frame.GetRegions then
        local regions = { frame:GetRegions() }
        for _, r in ipairs(regions) do
            if r and r.GetObjectType and r:GetObjectType() == "FontString" then
                if not r._cpOrigSize then
                    local origFont, origSize, origFlags = r:GetFont()
                    r._cpOrigFont = origFont
                    r._cpOrigSize = origSize or 11
                    r._cpOrigFlags = origFlags or ""
                end
                if targetFont then
                    local ok = pcall(r.SetFont, r, targetFont, r._cpOrigSize, r._cpOrigFlags)
                    if not ok then
                        r:SetFontObject("ChatFontNormal")
                    end
                elseif r._cpOrigFont then
                    pcall(r.SetFont, r, r._cpOrigFont, r._cpOrigSize, r._cpOrigFlags)
                end
            end
        end
    end

    if frame.GetChildren then
        local children = { frame:GetChildren() }
        for _, child in ipairs(children) do
            if child and child.GetObjectType and child:GetObjectType() == "EditBox" then
                if not child._cpOrigSize then
                    local origFont, origSize, origFlags = child:GetFont()
                    child._cpOrigFont = origFont
                    child._cpOrigSize = origSize or 11
                    child._cpOrigFlags = origFlags or ""
                end
                if targetFont then
                    local ok = pcall(child.SetFont, child, targetFont, child._cpOrigSize, child._cpOrigFlags)
                    if not ok then
                        child:SetFontObject("ChatFontNormal")
                    end
                elseif child._cpOrigFont then
                    pcall(child.SetFont, child, child._cpOrigFont, child._cpOrigSize, child._cpOrigFlags)
                end
            end
            ApplyFontToTree(child, targetFont, seen)
        end
    end
end

function CP:ApplySmartFonts()
    local targetFont = self:GetTargetFont()
    local chatBodySize = self.GetChatFontSize and self:GetChatFontSize() or 11
    local chatMetaSize = math.max(8, chatBodySize - 2)

    local seen = {}
    for _, root in ipairs(fontRoots) do
        ApplyFontToTree(root, targetFont, seen)
    end

    for _, item in ipairs(trackedFonts) do
        local effSize = item.size or 11
        if item.chatRole == "body" then
            effSize = chatBodySize
        elseif item.chatRole == "meta" then
            effSize = chatMetaSize
        end
        if targetFont then
            local ok = pcall(item.fs.SetFont, item.fs, targetFont, effSize, item.flags or "")
            if not ok then
                item.fs:SetFontObject("ChatFontNormal")
            end
        else
            item.fs:SetFontObject("ChatFontNormal")
        end
    end

    if ui.inputBox and targetFont then
        pcall(ui.inputBox.SetFont, ui.inputBox, targetFont, math.min(16, chatBodySize), "")
    end
end

function CP:ApplyFrameTheme(frame, isSub)
    if not frame then return end
    self:ApplyPanelSkin(frame, isSub)
end

function CP:RegisterThemedInput(box)
    if not box then return end
    table.insert(themedInputs, box)
    self:StyleThemedInput(box)
end

function CP:StyleThemedInput(box)
    if not box then return end
    local t = self:GetTheme()
    local ba = t.borderless and 0 or 0.24
    self:ApplyPillInputSkin(box, t.surface[1] * 1.45, t.surface[2] * 1.45, t.surface[3] * 1.45, 0.82, 0.82, 0.90, 1.00, ba)
end

function CP:StyleButton(btn, isHover)
    if not btn then return end
    local t = self:GetTheme()
    local bOff = t.borderless and true or false
    if btn._cpSemantic == "accept" then
        if isHover then
            self:ApplyPillButtonSkin(btn, 0.15, 0.72, 0.38, 0.98, 0.55, 1.00, 0.72, bOff and 0 or 0.90)
        else
            self:ApplyPillButtonSkin(btn, 0.11, 0.56, 0.30, 0.95, 0.36, 0.88, 0.55, bOff and 0 or 0.72)
        end
        if btn.label then btn.label:SetTextColor(1, 1, 1) end
    elseif btn._cpSemantic == "danger" then
        if isHover then
            self:ApplyPillButtonSkin(btn, 0.82, 0.22, 0.26, 0.98, 1.00, 0.62, 0.65, bOff and 0 or 0.90)
        else
            self:ApplyPillButtonSkin(btn, 0.64, 0.16, 0.20, 0.95, 0.95, 0.42, 0.45, bOff and 0 or 0.72)
        end
        if btn.label then btn.label:SetTextColor(1, 1, 1) end
    elseif isHover then
        self:ApplyPillButtonSkin(btn, t.btnHover[1] * 1.25, t.btnHover[2] * 1.25, t.btnHover[3] * 1.25, 0.95, t.accent[1], t.accent[2], t.accent[3], bOff and 0 or 0.85)
        if btn.label then btn.label:SetTextColor(1, 1, 1) end
    elseif btn._cpPrimary then
        self:ApplyPillButtonSkin(btn, t.accent[1], t.accent[2], t.accent[3], 0.98, 1, 1, 1, bOff and 0 or 0.55)
        if btn.label then btn.label:SetTextColor(0.04, 0.08, 0.12) end
    elseif btn._cpActive then
        self:ApplyPillButtonSkin(btn, t.accent[1], t.accent[2], t.accent[3], 0.95, 1, 1, 1, bOff and 0 or 0.50)
        if btn.label then btn.label:SetTextColor(0.06, 0.08, 0.12) end
    elseif btn._cpArrowIcon then
        self:ApplyPillButtonSkin(btn, t.bg[1] * 1.15, t.bg[2] * 1.15, t.bg[3] * 1.15, 0.86, t.accent[1], t.accent[2], t.accent[3], bOff and 0 or 0.55)
    else
        self:ApplyPillButtonSkin(btn, t.btnBg[1] * 1.15, t.btnBg[2] * 1.15, t.btnBg[3] * 1.15, 0.72, 0.85, 0.92, 1.00, bOff and 0 or 0.24)
        if btn.label then btn.label:SetTextColor(0.90, 0.94, 0.98) end
    end
    if btn._cpArrowIcon then
        if isHover then
            btn._cpArrowIcon:SetVertexColor(1, 1, 1, 1)
        else
            btn._cpArrowIcon:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.96)
        end
    end
end

function CP:CreateModernBtn(parent, width, height, text, onClick, template)
    local btn = CreateFrame("Button", nil, parent, template)
    btn:SetSize(width or 60, height or 20)

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.label:SetText(text or "")
    btn.label:SetTextColor(0.92, 0.95, 0.99)
    self:TrackFont(btn.label, 11)

    function btn:SetText(t)
        self.label:SetText(t or "")
    end

    btn:SetScript("OnEnter", function(selfBtn)
        CP:StyleButton(selfBtn, true)
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        CP:StyleButton(selfBtn, false)
    end)

    if onClick and not template then
        btn:SetScript("OnClick", onClick)
    end

    table.insert(themedButtons, btn)
    self:StyleButton(btn, false)
    return btn
end

local function AttachBtnTip(btn, titleOrFn, descOrFn)
    if not btn then return end
    btn:HookScript("OnEnter", function(selfBtn)
        local title = type(titleOrFn) == "function" and titleOrFn(selfBtn) or titleOrFn
        local desc = type(descOrFn) == "function" and descOrFn(selfBtn) or descOrFn
        if not title and not desc then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        if title then GameTooltip:SetText(title, 1, 1, 1) end
        if desc then GameTooltip:AddLine(desc, 0.78, 0.84, 0.92, true) end
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- UI references stored in `ui` table (keeps Lua 5.1 upvalues well below 60)

local function IsInCombatLock()
    return InCombatLockdown and InCombatLockdown()
end

local function ApplyScrollBottomIcon(btn)
    if not btn then return end
    btn:SetText("")
    btn._cpPrimary = false
    btn:SetSize(26, 26)
    local ico = btn:CreateTexture(nil, "OVERLAY")
    ico:SetSize(16, 16)
    ico:SetPoint("CENTER", btn, "CENTER", 0, -1)
    ico:SetTexture(CP.TEX.ICON_SCROLL_DOWN)
    local t = CP:GetTheme()
    ico:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.96)
    btn._cpArrowIcon = ico
    CP:StyleButton(btn, false)
end

local function UpdateScrollbarThumb(sb, viewH, contentH)
    if not sb or not sb._cpThumb then return end
    local trackH = sb:GetHeight() or viewH or 120
    if trackH <= 8 then return end
    local ratio = (contentH and contentH > 0) and math.min(1, (viewH or trackH) / contentH) or 1
    local thumbH = math.max(22, math.min(math.floor(trackH - 4), math.floor(trackH * ratio)))
    sb._cpThumb:SetHeight(thumbH)
end

local function UpdateCharCounterDisplay(text, countText, countWrap, maxLimit)
    if not countText then return end
    local s = tostring(text or "")
    local len = #s
    maxLimit = maxLimit or 255
    if len == 0 then
        countText:SetText("")
        if countWrap then countWrap._cpParts = 1 end
        return
    end
    if len > maxLimit then
        local chunks = CP:SplitLongMessage(s, maxLimit)
        local parts = #chunks
        countText:SetText(string.format("|cff38BDF8%d (%d)|r", len, parts))
        if countWrap then countWrap._cpParts = parts end
    elseif len >= (maxLimit - 35) then
        countText:SetText(string.format("|cffFBBF24%d/%d|r", len, maxLimit))
        if countWrap then countWrap._cpParts = 1 end
    else
        countText:SetText(string.format("|cff7A869A%d/%d|r", len, maxLimit))
        if countWrap then countWrap._cpParts = 1 end
    end
end

local function FormatMessageTime(ts)
    if not ts then return "" end
    local today = date("%Y-%m-%d")
    local d = date("%Y-%m-%d", ts)
    if d == today then
        return date("%H:%M", ts)
    end
    local yesterday = date("%Y-%m-%d", time() - 86400)
    if d == yesterday then
        return CP:L("YESTERDAY") .. " " .. date("%H:%M", ts)
    end
    return date("%d.%m %H:%M", ts)
end

local function FormatSidebarTime(ts)
    if not ts then return "" end
    local today = date("%Y-%m-%d")
    local d = date("%Y-%m-%d", ts)
    if d == today then
        return date("%H:%M", ts)
    end
    local yesterday = date("%Y-%m-%d", time() - 86400)
    if d == yesterday then
        return CP:L("YESTERDAY")
    end
    return date("%d.%m", ts)
end

local function FormatDayLabel(ts)
    if not ts then return "" end
    local today = date("%Y-%m-%d")
    local d = date("%Y-%m-%d", ts)
    if d == today then return CP:L("TODAY") end
    local yesterday = date("%Y-%m-%d", time() - 86400)
    if d == yesterday then return CP:L("YESTERDAY") end
    return d
end

local function EnsurePromptModal()
    if ui.promptFrame then return ui.promptFrame end
    local f = CreateFrame("Frame", "SocialPulsePromptFrame", UIParent, "BackdropTemplate")
    f:SetSize(290, 112)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulsePromptFrame")

    ui.promptTitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ui.promptTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    ui.promptTitle:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -12)
    ui.promptTitle:SetJustifyH("LEFT")
    CP:TrackFont(ui.promptTitle, 12)

    local box = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    box:SetSize(262, 26)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -38)
    box:SetBackdrop(BACKDROP_DARK)
    box:SetBackdropColor(0.08, 0.09, 0.13, 0.96)
    box:SetBackdropBorderColor(0.35, 0.40, 0.50, 0.85)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(8, 8, 0, 0)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() f:Hide() end)
    box:SetScript("OnEnterPressed", function(selfBox)
        local txt = selfBox:GetText()
        f:Hide()
        if ui.promptCallback then ui.promptCallback(txt) end
    end)
    ui.promptInput = box

    ui.promptSaveBtn = CP:CreateModernBtn(f, 90, 24, CP:L("SAVE"), function()
        local txt = ui.promptInput:GetText()
        f:Hide()
        if ui.promptCallback then ui.promptCallback(txt) end
    end)
    ui.promptSaveBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)

    ui.promptCancelBtn = CP:CreateModernBtn(f, 80, 24, CP:L("CANCEL"), function()
        f:Hide()
    end)
    ui.promptCancelBtn:SetPoint("RIGHT", ui.promptSaveBtn, "LEFT", -8, 0)

    ui.promptFrame = f
    CP:RegisterFontRoot(f)
    CP:ApplyFrameTheme(f, true)
    CP:ApplySmartFonts()
    return f
end

function CP:ShowPrompt(title, defaultText, saveLabel, callback)
    local f = EnsurePromptModal()
    CP:ApplyFrameTheme(f, true)
    ui.promptTitle:SetText(title or "")
    ui.promptSaveBtn:SetText(saveLabel or self:L("SAVE"))
    ui.promptCancelBtn:SetText(self:L("CANCEL"))
    ui.promptInput:SetText(defaultText or "")
    ui.promptCallback = callback
    f:Show()
    ui.promptInput:SetFocus()
    ui.promptInput:HighlightText()
end

function CP:ShowCopyPopup(text, customTitle, isLarge)
    if not ui.copyFrame then
        local f = CreateFrame("Frame", "SocialPulseCopyFrame", UIParent, "BackdropTemplate")
        f:SetSize(440, 260)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()
        table.insert(UISpecialFrames, "SocialPulseCopyFrame")

        ui.copyTitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        ui.copyTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
        CP:TrackFont(ui.copyTitle, 11)

        local closeC = CP:CreateModernBtn(f, 22, 22, "X", function() f:Hide() end)
        closeC:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)

        local scroll = CreateFrame("ScrollFrame", "SocialPulseCopyScroll", f)
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -36)
        scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 14)
        scroll:EnableMouseWheel(true)
        ui.copyScroll = scroll

        local sb = CreateFrame("Slider", "SocialPulseCopyScrollBar", f)
        sb:SetOrientation("VERTICAL")
        sb:SetWidth(6)
        sb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, -2)
        sb:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 4, 2)
        sb:SetMinMaxValues(0, 0)
        sb:SetValue(0)
        sb:SetValueStep(1)

        local cTrack = sb:CreateTexture(nil, "BACKGROUND")
        cTrack:SetAllPoints(sb)
        cTrack:SetColorTexture(0.85, 0.92, 1.00, 0.18)

        local cThumb = sb:CreateTexture(nil, "OVERLAY")
        cThumb:SetSize(6, 36)
        cThumb:SetTexture(CP.TEX.CAPSULE_FILL)
        cThumb:SetVertexColor(0.93, 0.80, 0.48, 0.92)
        sb:SetThumbTexture(cThumb)
        sb._cpThumb = cThumb
        sb:Hide()
        ui.copyScrollBar = sb

        local jumpBtn = CP:CreateModernBtn(f, 24, 24, "", function()
            local maxS = math.max(0, ui.copyScroll:GetVerticalScrollRange() or 0)
            ui.copyScroll:SetVerticalScroll(maxS)
            if ui.copyScrollBar then ui.copyScrollBar:SetValue(maxS) end
            ui.copyScrollBottomBtn:Hide()
        end)
        jumpBtn._cpPrimary = true
        ApplyScrollBottomIcon(jumpBtn)
        jumpBtn:SetFrameLevel(scroll:GetFrameLevel() + 12)
        jumpBtn:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -8, 8)
        jumpBtn:HookScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(CP:L("TIP_SCROLL_BOTTOM"), 1, 1, 1)
            GameTooltip:Show()
        end)
        jumpBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
        jumpBtn:Hide()
        ui.copyScrollBottomBtn = jumpBtn

        local function SyncCopyScroll(yRange)
            local maxS = math.max(0, yRange or (scroll:GetVerticalScrollRange() or 0))
            local cur = math.max(0, math.min(maxS, scroll:GetVerticalScroll() or 0))
            local viewH = scroll:GetHeight() or 200
            sb:SetMinMaxValues(0, maxS)
            sb:SetValue(cur)
            UpdateScrollbarThumb(sb, viewH, viewH + maxS)
            sb:SetShown(maxS > 2)
            jumpBtn:SetShown(maxS > 24 and (maxS - cur) > 20)
        end
        ui.syncCopyScroll = SyncCopyScroll

        scroll:SetScript("OnMouseWheel", function(selfScroll, delta)
            local maxS = math.max(0, selfScroll:GetVerticalScrollRange() or 0)
            local cur = selfScroll:GetVerticalScroll() or 0
            local nxt = math.max(0, math.min(maxS, cur - delta * 34))
            selfScroll:SetVerticalScroll(nxt)
            SyncCopyScroll(maxS)
        end)
        scroll:SetScript("OnScrollRangeChanged", function(_, _, yRange)
            SyncCopyScroll(yRange)
        end)
        sb:SetScript("OnValueChanged", function(_, value)
            if ui.copyScroll then
                ui.copyScroll:SetVerticalScroll(value)
                local maxS = math.max(0, ui.copyScroll:GetVerticalScrollRange() or 0)
                jumpBtn:SetShown(maxS > 24 and (maxS - value) > 20)
            end
        end)

        local box = CreateFrame("EditBox", nil, scroll)
        box:SetWidth(400)
        box:SetFontObject("GameFontHighlightSmall")
        box:SetMultiLine(true)
        box:SetTextInsets(8, 8, 6, 6)
        box:SetAutoFocus(false)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(box)
        ui.copyBox = box

        ui.copyFrame = f
        CP:RegisterFontRoot(f)
    end

    local w = isLarge and 460 or 380
    local h = isLarge and 280 or 120
    ui.copyFrame:SetSize(w, h)
    ui.copyBox:SetWidth(w - 44)

    local t = self:GetTheme()
    CP:ApplyFrameTheme(ui.copyFrame, true)
    CP:ApplyCardSkin(ui.copyScroll, t.surface[1] * 1.25, t.surface[2] * 1.25, t.surface[3] * 1.25, 0.92, t.accent[1], t.accent[2], t.accent[3], 0.35)
    if ui.copyScrollBar and ui.copyScrollBar._cpThumb then
        ui.copyScrollBar._cpThumb:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.92)
    end
    ui.copyTitle:SetText((customTitle or self:L("COPY_TITLE")) .. " — " .. self:L("MSG_COPIED"))
    ui.copyBox:SetText(text or "")
    ui.copyScroll:SetVerticalScroll(0)
    ui.copyFrame:Show()
    if ui.syncCopyScroll then
        ui.syncCopyScroll()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.02, function()
                if ui.copyFrame and ui.copyFrame:IsShown() and ui.syncCopyScroll then
                    ui.syncCopyScroll()
                end
            end)
        end
    end
    ui.copyBox:SetFocus()
    ui.copyBox:HighlightText()
    CP:ApplySmartFonts()
end

local function HidePlayerMenu()
    if ui.playerMenu then ui.playerMenu:Hide() end
    if ui.playerMenuCatcher then ui.playerMenuCatcher:Hide() end
end

function CP:ShowPlayerMenu(targetName, displayName, hideWhisper)
    if not targetName or targetName == "" then return end
    if not ui.playerMenu then
        ui.playerMenuCatcher = CreateFrame("Button", nil, UIParent)
        ui.playerMenuCatcher:SetAllPoints(UIParent)
        ui.playerMenuCatcher:SetFrameStrata("DIALOG")
        ui.playerMenuCatcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        ui.playerMenuCatcher:SetScript("OnClick", HidePlayerMenu)
        ui.playerMenuCatcher:Hide()

        local m = CreateFrame("Frame", "SocialPulsePlayerMenu", UIParent, "BackdropTemplate")
        m:SetSize(156, 152)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        m:Hide()
        table.insert(UISpecialFrames, "SocialPulsePlayerMenu")

        ui.playerMenuTitle = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ui.playerMenuTitle:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
        ui.playerMenuTitle:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, -8)
        ui.playerMenuTitle:SetJustifyH("LEFT")
        CP:TrackFont(ui.playerMenuTitle, 10)

        ui.playerMenuBtnWhisper = CP:CreateModernBtn(m, 136, 20, CP:L("MENU_WHISPER"), function()
            local tgt = ui.playerMenuTarget
            HidePlayerMenu()
            if tgt then CP:StartNewConversation(tgt) end
        end)
        ui.playerMenuBtnWhisper:SetPoint("TOP", m, "TOP", 0, -26)

        ui.playerMenuBtnInvite = CP:CreateModernBtn(m, 136, 20, CP:L("INVITE"), function()
            local tgt = ui.playerMenuTarget
            HidePlayerMenu()
            if tgt then CP:InvitePlayerByName(tgt) end
        end)
        ui.playerMenuBtnInvite:SetPoint("TOP", ui.playerMenuBtnWhisper, "BOTTOM", 0, -4)

        ui.playerMenuBtnWho = CP:CreateModernBtn(m, 136, 20, CP:L("WHO"), function()
            local tgt = ui.playerMenuTarget
            HidePlayerMenu()
            if tgt then CP:WhoPlayerByName(tgt) end
        end)
        ui.playerMenuBtnWho:SetPoint("TOP", ui.playerMenuBtnInvite, "BOTTOM", 0, -4)

        ui.playerMenuBtnTrade = CP:CreateModernBtn(m, 136, 20, CP:L("TRADE"), function()
            local tgt = ui.playerMenuTarget
            HidePlayerMenu()
            if tgt then CP:TradePlayerByName(tgt) end
        end)
        ui.playerMenuBtnTrade:SetPoint("TOP", ui.playerMenuBtnWho, "BOTTOM", 0, -4)

        ui.playerMenuBtnCopy = CP:CreateModernBtn(m, 136, 20, CP:L("MENU_COPY_NAME"), function()
            local tgt = ui.playerMenuTarget
            HidePlayerMenu()
            if tgt then CP:ShowCopyPopup(tgt, CP:L("MENU_COPY_NAME")) end
        end)
        ui.playerMenuBtnCopy:SetPoint("TOP", ui.playerMenuBtnTrade, "BOTTOM", 0, -4)

        ui.playerMenu = m
        CP:RegisterFontRoot(m)
    end

    ui.playerMenuTarget = targetName
    CP:ApplyFrameTheme(ui.playerMenu, true)
    ui.playerMenuTitle:SetText("|cffF8FAFC" .. (displayName or targetName) .. "|r")
    ui.playerMenuBtnWhisper:SetText(self:L("MENU_WHISPER"))
    ui.playerMenuBtnInvite:SetText(self:L("INVITE"))
    ui.playerMenuBtnWho:SetText(self:L("WHO"))
    ui.playerMenuBtnTrade:SetText(self:L("TRADE"))
    ui.playerMenuBtnCopy:SetText(self:L("MENU_COPY_NAME"))

    ui.playerMenuBtnInvite:ClearAllPoints()
    if hideWhisper then
        ui.playerMenuBtnWhisper:Hide()
        ui.playerMenuBtnInvite:SetPoint("TOP", ui.playerMenu, "TOP", 0, -26)
        ui.playerMenu:SetSize(156, 128)
    else
        ui.playerMenuBtnWhisper:Show()
        ui.playerMenuBtnInvite:SetPoint("TOP", ui.playerMenuBtnWhisper, "BOTTOM", 0, -4)
        ui.playerMenu:SetSize(156, 152)
    end

    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    ui.playerMenu:ClearAllPoints()
    ui.playerMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (cx / scale) + 4, (cy / scale) - 4)
    ui.playerMenuCatcher:Show()
    ui.playerMenu:Show()
    CP:ApplySmartFonts()
end

function CP:ShowWhoPopup(info)
    if not info then return end
    if not ui.whoFrame then
        local f = CreateFrame("Frame", "SocialPulseWhoFrame", UIParent, "BackdropTemplate")
        f:SetSize(300, 148)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()
        table.insert(UISpecialFrames, "SocialPulseWhoFrame")

        local closeW = CP:CreateModernBtn(f, 22, 22, "X", function() f:Hide() end)
        closeW:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)

        ui.whoBtnRunWho = CP:CreateModernBtn(f, 52, 20, "/who", function()
            if ui.whoTargetName and CP.QueryServerWho then
                CP:QueryServerWho(ui.whoTargetName)
            end
        end)
        ui.whoBtnRunWho:SetPoint("RIGHT", closeW, "LEFT", -6, 0)
        ui.whoBtnRunWho:Hide()

        ui.whoAvatar = CP:CreateClassAvatar(f, 38)
        ui.whoAvatar:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -14)

        ui.whoName = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ui.whoName:SetPoint("TOPLEFT", ui.whoAvatar, "TOPRIGHT", 10, -1)
        ui.whoName:SetPoint("TOPRIGHT", ui.whoBtnRunWho, "LEFT", -6, 0)
        ui.whoName:SetJustifyH("LEFT")
        CP:TrackFont(ui.whoName, 13)

        ui.whoSub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ui.whoSub:SetPoint("TOPLEFT", ui.whoName, "BOTTOMLEFT", 0, -3)
        ui.whoSub:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -32)
        ui.whoSub:SetJustifyH("LEFT")
        ui.whoSub:SetTextColor(0.80, 0.86, 0.94)
        CP:TrackFont(ui.whoSub, 10)

        ui.whoDetails = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ui.whoDetails:SetPoint("TOPLEFT", ui.whoAvatar, "BOTTOMLEFT", 0, -10)
        ui.whoDetails:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -62)
        ui.whoDetails:SetJustifyH("LEFT")
        ui.whoDetails:SetWordWrap(true)
        ui.whoDetails:SetTextColor(0.88, 0.92, 0.96)
        CP:TrackFont(ui.whoDetails, 10)

        ui.whoBtnWhisper = CP:CreateModernBtn(f, 128, 22, CP:L("MENU_WHISPER"), function()
            local tgt = ui.whoTargetName
            f:Hide()
            if tgt then CP:StartNewConversation(tgt) end
        end)
        ui.whoBtnWhisper._cpPrimary = true
        ui.whoBtnWhisper:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)

        ui.whoBtnInvite = CP:CreateModernBtn(f, 128, 22, CP:L("INVITE"), function()
            local tgt = ui.whoTargetName
            f:Hide()
            if tgt then CP:InvitePlayerByName(tgt) end
        end)
        ui.whoBtnInvite:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)

        ui.whoFrame = f
        CP:RegisterFontRoot(f)
    end

    ui.whoTargetName = info.fullName or info.name
    CP:ApplyFrameTheme(ui.whoFrame, true)
    ui.whoAvatar:SetClass(info.classFile, info.online)

    local hex = self:GetClassHex(info.classFile)
    ui.whoName:SetText("|cff" .. hex .. (info.name or info.fullName or "?") .. "|r")

    if info.searching then
        ui.whoSub:SetText("|cff94A3B8" .. self:L("WHO_SEARCHING") .. "|r")
        ui.whoDetails:SetText("")
    elseif info.notFound then
        ui.whoSub:SetText("|cff94A3B8" .. self:L("WHO_NOT_FOUND") .. "|r")
        ui.whoDetails:SetText("")
    else
        local subParts = {}
        if info.level and info.level > 0 then
            table.insert(subParts, "Lv " .. tostring(info.level))
        end
        if info.race and info.race ~= "" then
            table.insert(subParts, info.race)
        end
        if info.classStr and info.classStr ~= "" then
            table.insert(subParts, "|cff" .. hex .. info.classStr .. "|r")
        end
        if info.online == true then
            table.insert(subParts, "|cff22C55E" .. self:L("ONLINE") .. "|r")
        elseif info.online == false then
            table.insert(subParts, "|cff94A3B8" .. self:L("OFFLINE") .. "|r")
        end
        ui.whoSub:SetText(table.concat(subParts, "  •  "))

        local detailLines = {}
        if info.guild and info.guild ~= "" then
            local gLine = "|cff40FF40<" .. info.guild .. ">|r"
            if info.rank and info.rank ~= "" then
                gLine = gLine .. "  |cff94A3B8(" .. info.rank .. ")|r"
            end
            table.insert(detailLines, gLine)
        end
        if info.zone and info.zone ~= "" then
            table.insert(detailLines, "|cff94A3B8" .. self:L("WHO_ZONE") .. ":|r " .. info.zone)
        end
        if info.note and info.note ~= "" then
            table.insert(detailLines, "|cffFFD700" .. self:L("NOTE") .. ":|r " .. info.note)
        end
        ui.whoDetails:SetText(table.concat(detailLines, "\n"))
    end

    if ui.whoBtnRunWho then
        local shortName = self:StripRealm(ui.whoTargetName or info.name or "")
        if info.canRunWho and shortName ~= "" then
            ui.whoBtnRunWho:Show()
        else
            ui.whoBtnRunWho:Hide()
        end
    end

    ui.whoBtnWhisper:SetText(self:L("MENU_WHISPER"))
    ui.whoBtnInvite:SetText(self:L("INVITE"))
    CP:StyleButton(ui.whoBtnWhisper, false)
    CP:StyleButton(ui.whoBtnInvite, false)
    ui.whoFrame:Show()
    CP:ApplySmartFonts()
end

-- Create or reuse a clean boxless message row (Model 2: Discord/IRC Compact Feed)
local function AcquireBubble(idx)
    local b = ui.bubblePool[idx]
    if b then return b end

    b = CreateFrame("Button", nil, ui.msgContent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetHyperlinksEnabled(true)

    b.rowBg = b:CreateTexture(nil, "BACKGROUND")
    b.rowBg:SetAllPoints(b)
    b.rowBg:SetColorTexture(1, 1, 1, 0)

    b.rowAccent = b:CreateTexture(nil, "ARTWORK")
    b.rowAccent:SetWidth(2)
    b.rowAccent:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -1)
    b.rowAccent:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 1)
    b.rowAccent:Hide()

    b.meta = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.meta:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -1)
    b.meta:SetPoint("TOPRIGHT", b, "TOPRIGHT", -6, -1)
    b.meta:SetJustifyH("CENTER")
    CP:TrackFont(b.meta, 9, "", "meta")

    b.body = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.body:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -2)
    b.body:SetPoint("TOPRIGHT", b, "TOPRIGHT", -6, -2)
    b.body:SetJustifyH("LEFT")
    b.body:SetWordWrap(true)
    b.body:SetNonSpaceWrap(true)
    CP:TrackFont(b.body, 11, "", "body")

    b:SetScript("OnEnter", function(selfBtn)
        if selfBtn._cpRawText and selfBtn.rowBg and not selfBtn._cpKeepTint then
            selfBtn.rowBg:SetColorTexture(1, 1, 1, 0.045)
        end
    end)
    b:SetScript("OnLeave", function(selfBtn)
        if selfBtn.rowBg and not selfBtn._cpKeepTint then
            selfBtn.rowBg:SetColorTexture(1, 1, 1, 0)
        end
    end)

    -- Hovering over [Item] / [Spell] / [Quest] / URL links shows tooltip immediately
    b:SetScript("OnHyperlinkEnter", function(selfBtn, link)
        if not link then return end
        local linkType = strsplit(":", link)
        if linkType == "cpurl" then
            local url = link:sub(7)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_CURSOR")
            GameTooltip:SetText(CP:L("TIP_CLICK_URL"), 1, 1, 1)
            GameTooltip:AddLine(url, 0.38, 0.65, 0.98, true)
            GameTooltip:Show()
        elseif linkType == "item" or linkType == "spell" or linkType == "enchant"
            or linkType == "quest" or linkType == "talent" or linkType == "achievement"
            or linkType == "glyph" or linkType == "instancelock" or linkType == "currency" then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_CURSOR")
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            GameTooltip:Show()
        end
    end)

    b:SetScript("OnHyperlinkLeave", function()
        GameTooltip:Hide()
    end)

    -- Clicking a link opens Blizzard ItemRefTooltip, inserts on Shift+Click, or opens URL copy popup
    b:SetScript("OnHyperlinkClick", function(selfBtn, link, text, button)
        selfBtn._cpLinkClicked = true
        if link and link:sub(1, 6) == "cpurl:" then
            local url = link:sub(7)
            CP:ShowCopyPopup(url, CP:L("URL_COPY_TITLE"), false)
            return
        end
        if IsModifiedClick and IsModifiedClick("CHATLINK") and CP.TryInsertLinkIntoFocusedBox then
            if CP:TryInsertLinkIntoFocusedBox(text or link) then
                return
            end
        end
        if SetItemRef then
            pcall(SetItemRef, link, text, button, selfBtn)
        end
    end)

    -- Right-Click on a message bubble copies its text (Left-Click reserved for hyperlinks)
    b:SetScript("OnClick", function(selfBtn, button)
        if selfBtn._cpLinkClicked then
            selfBtn._cpLinkClicked = false
            return
        end
        if button == "RightButton" and selfBtn._cpRawText then
            CP:ShowCopyPopup(selfBtn._cpRawText)
        end
    end)

    -- Clickable sender name overlay for Guild/Party/Raid messages (covers timestamp + sender name on line 1)
    b.senderBtn = CreateFrame("Button", nil, b)
    b.senderBtn:SetPoint("TOPLEFT", b.body, "TOPLEFT", -2, 1)
    b.senderBtn:SetHeight(15)
    b.senderBtn:SetWidth(90)
    b.senderBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.senderBtn:SetScript("OnEnter", function(selfSB)
        if not b._cpWhisperTarget then return end
        if b.rowBg and not b._cpKeepTint then b.rowBg:SetColorTexture(1, 1, 1, 0.055) end
        GameTooltip:SetOwner(selfSB, "ANCHOR_TOPLEFT")
        if b._cpSenderIsChannel then
            GameTooltip:SetText(string.format(CP:L("TIP_CLICK_WHISPER"), b._cpWhisperLabel or b._cpWhisperTarget), 1, 1, 1)
            GameTooltip:AddLine(CP:L("TIP_RIGHT_CLICK_MENU"), 0.72, 0.78, 0.88)
        else
            GameTooltip:SetText(b._cpWhisperLabel or b._cpWhisperTarget, 1, 1, 1)
            GameTooltip:AddLine(CP:L("TIP_RIGHT_CLICK_MENU"), 0.72, 0.78, 0.88)
        end
        GameTooltip:Show()
    end)
    b.senderBtn:SetScript("OnLeave", function()
        if b.rowBg and not b._cpKeepTint then b.rowBg:SetColorTexture(1, 1, 1, 0) end
        GameTooltip:Hide()
    end)
    b.senderBtn:SetScript("OnClick", function(_, button)
        if button == "RightButton" and b._cpWhisperTarget then
            GameTooltip:Hide()
            CP:ShowPlayerMenu(b._cpWhisperTarget, b._cpWhisperLabel or b._cpWhisperTarget, not b._cpSenderIsChannel)
        elseif button == "LeftButton" and b._cpSenderIsChannel and b._cpWhisperTarget then
            CP:StartNewConversation(b._cpWhisperTarget)
        end
    end)
    b.senderBtn:Hide()

    ui.bubblePool[idx] = b
    return b
end

local function UpdateScrollBottomIndicator()
    if not ui.msgScroll or not ui.msgContent then return end
    local maxS = math.max(0, (ui.msgContent:GetHeight() or 0) - (ui.msgScroll:GetHeight() or 0))
    local cur = ui.msgScroll:GetVerticalScroll() or 0
    ui.msgPinnedToBottom = (maxS - cur) <= 24
    if ui.scrollBottomBtn then
        ui.scrollBottomBtn:SetShown(maxS > 24 and not ui.msgPinnedToBottom)
    end
end

local function BuildMessageGroups(messages, startIdx, isChannel, activeQLower)
    local groups = {}
    local showJL = (SocialPulseDB == nil) or (SocialPulseDB.showJoinLeave ~= false)
    for i = startIdx, #messages do
        local m = messages[i]
        if not (m.dir == "sys" and m.sysType == "roster" and not showJL) then
            local plainMsg = CP:StripWoWFormatting(m.text or "")
            local isMatch = (activeQLower ~= "") and (
                string.find(string.lower(plainMsg), activeQLower, 1, true) ~= nil
                or (m.sender and string.find(string.lower(m.sender), activeQLower, 1, true) ~= nil)
            )
            if not (isChannel and activeQLower ~= "" and not isMatch) then
                local dayLabel = FormatDayLabel(m.time)
                local prev = groups[#groups]
                local canGroup = false
                if prev and prev.dir ~= "sys" and m.dir ~= "sys" and prev.dayLabel == dayLabel and prev.dir == m.dir and prev.tag == m.tag and #prev.items < 8 then
                    local sameSender = (not isChannel) or (prev.sender == m.sender and prev.fullSender == m.fullSender)
                    local dt = math.abs((m.time or 0) - (prev.lastTime or 0))
                    if sameSender and dt <= 180 then
                        canGroup = true
                    end
                end
                if canGroup then
                    table.insert(prev.items, m)
                    prev.lastTime = m.time or prev.lastTime
                    if isMatch then prev.isSearchMatch = true end
                else
                    table.insert(groups, {
                        dayLabel = dayLabel,
                        dir = m.dir,
                        sysType = m.sysType,
                        action = m.action,
                        sender = m.sender,
                        fullSender = m.fullSender,
                        classFile = m.classFile,
                        level = m.level,
                        tag = m.tag,
                        firstTime = m.time,
                        lastTime = m.time,
                        isSearchMatch = isMatch,
                        items = { m },
                    })
                end
            end
        end
    end
    return groups
end

local function FormatCompactFeedGroup(g, conv, isChannel, activeQ, theme)
    if g.dir == "sys" then
        local m = g.items and g.items[1]
        local raw = (m and m.text) or ""
        local curHM = (m and m.time) and date("%H:%M", m.time) or ""
        local ts = curHM ~= "" and ("|cff64748B" .. curHM .. "|r  ") or ""
        if g.sysType == "session" then
            return "|cff38BDF8—  " .. raw .. "  —|r", raw, ""
        end
        local badge = "|cff64748B•|r "
        if g.action == "join" then
            badge = "|cff4ADE80+|r "
        elseif g.action == "leave" then
            badge = "|cffF87171-|r "
        end
        return ts .. badge .. "|cff94A3B8" .. raw .. "|r", raw, ""
    end

    local isOut = (g.dir == "out")
    local groupClass = g.classFile or ((not isChannel and not isOut and conv) and conv.classFile) or nil
    local nameHex = isOut and (theme.accentHex or "EED082") or CP:GetClassHex(groupClass)
    local senderName = isOut and CP:L("YOU")
        or ((not isChannel and conv and conv.isBNet) and (conv.shortName or conv.name) or g.sender or (conv and (conv.shortName or conv.name)) or "?")

    local tagPrefix = ""
    if isChannel and g.tag == "RW" then
        tagPrefix = "|cffFF4444[RW]|r "
    elseif isChannel and g.tag == "L" then
        tagPrefix = "|cffFFD700[L]|r "
    elseif isChannel and g.tag == "O" then
        tagPrefix = "|cff40C0FF[O]|r "
    end

    local showLoc = SocialPulseDB and SocialPulseDB.showMsgLocation == true
    local showClass = SocialPulseDB and SocialPulseDB.showMsgClass == true
    local showLevel = SocialPulseDB and SocialPulseDB.showMsgLevel == true
    local classStyle = (SocialPulseDB and SocialPulseDB.msgClassStyle) or "icon"

    local dispLines = {}
    local rawLines = {}
    local prevHM = nil
    local prevZone = nil
    for idx, m in ipairs(g.items) do
        local raw = m.text or ""
        table.insert(rawLines, raw)
        local disp = CP:FormatMessageForDisplay(raw, activeQ)
        local curHM = m.time and date("%H:%M", m.time) or ""
        local curZone = (showLoc and m.zone and m.zone ~= "") and m.zone or nil
        if idx == 1 then
            local ts = curHM ~= "" and ("|cff64748B" .. curHM .. "|r  ") or ""
            local mClass = m.classFile or groupClass
            local mLevel = m.level or g.level
            local classIconPrefix = ""
            if showClass and classStyle == "icon" and mClass and CP.GetClassIconMarkup then
                local ico = CP:GetClassIconMarkup(mClass, 13)
                if ico then classIconPrefix = ico .. " " end
            end
            local infoParts = {}
            if showLevel and mLevel and mLevel > 0 then
                infoParts[#infoParts + 1] = tostring(mLevel)
            end
            if showClass and classStyle == "text" and mClass and CP.GetClassDisplayName then
                local cn = CP:GetClassDisplayName(mClass)
                if cn then
                    infoParts[#infoParts + 1] = "|cff" .. CP:GetClassHex(mClass) .. cn .. "|r|cff94A3B8"
                end
            end
            local infoTag = (#infoParts > 0) and (" |cff94A3B8(" .. table.concat(infoParts, " ") .. ")|r") or ""
            local locTag = curZone and (" |cff64748B[" .. curZone .. "]|r") or ""
            table.insert(dispLines, ts .. tagPrefix .. classIconPrefix .. "|cff" .. nameHex .. senderName .. "|r" .. infoTag .. locTag .. "|cff" .. nameHex .. ":|r  |cffF1F5F9" .. disp .. "|r")
        else
            local locInline = (curZone and curZone ~= prevZone) and ("|cff64748B[" .. curZone .. "]|r ") or ""
            if curHM ~= "" and curHM ~= prevHM then
                table.insert(dispLines, "|cff64748B" .. curHM .. "|r  |cff475569›|r " .. locInline .. "|cffE2E8F0" .. disp .. "|r")
            else
                table.insert(dispLines, "        |cff475569›|r " .. locInline .. "|cffE2E8F0" .. disp .. "|r")
            end
        end
        prevHM = curHM
        prevZone = curZone
    end
    return table.concat(dispLines, "\n"), table.concat(rawLines, "\n"), senderName
end

local function RenderMessages(conv, isChannel, emptyOverride)
    for _, b in ipairs(ui.bubblePool) do
        b:Hide()
    end
    local targetId = isChannel and ("chan:" .. tostring(conv and (conv.guildKey or conv.id) or "")) or ("conv:" .. tostring(conv and conv.key or ""))
    if targetId ~= ui.lastRenderedTarget then
        ui.lastRenderedTarget = targetId
        ui.msgPinnedToBottom = true
    end
    if not conv or not conv.messages or #conv.messages == 0 then
        ui.emptyStateText:SetText(emptyOverride or CP:L("SELECT_CHAT"))
        ui.emptyStateText:Show()
        ui.msgContent:SetHeight(100)
        if ui.msgScrollBar then ui.msgScrollBar:Hide() end
        if ui.scrollBottomBtn then ui.scrollBottomBtn:Hide() end
        return
    end

    local prevScroll = ui.msgScroll:GetVerticalScroll() or 0
    ui.emptyStateText:Hide()
    local t = CP:GetTheme()
    local contentWidth = math.max(300, ui.msgScroll:GetWidth() - 12)
    ui.msgContent:SetWidth(contentWidth)

    local activeQ = isChannel and (CP.channelSearchQuery or "") or (CP.searchQuery or "")
    local activeQLower = string.lower(activeQ)
    local startIdx = math.max(1, #conv.messages - 299)
    local groups = BuildMessageGroups(conv.messages, startIdx, isChannel, activeQLower)

    if #groups == 0 then
        ui.emptyStateText:SetText(string.format(CP:L("SEARCH_MATCHES"), 0))
        ui.emptyStateText:Show()
        ui.msgContent:SetHeight(100)
        if ui.msgScrollBar then ui.msgScrollBar:Hide() end
        if ui.scrollBottomBtn then ui.scrollBottomBtn:Hide() end
        return
    end

    local y = 3
    local poolIdx = 0
    local lastDay = nil
    local bodyFontSz = CP.GetChatFontSize and CP:GetChatFontSize() or 11
    local rowW = contentWidth - 4

    for _, g in ipairs(groups) do
        if g.dayLabel ~= lastDay then
            lastDay = g.dayLabel
            poolIdx = poolIdx + 1
            local sep = AcquireBubble(poolIdx)
            sep._cpRawText = nil
            sep._cpKeepTint = false
            sep._cpWhisperTarget = nil
            sep._cpWhisperLabel = nil
            if sep.senderBtn then sep.senderBtn:Hide() end
            if sep.rowBg then sep.rowBg:SetColorTexture(1, 1, 1, 0) end
            if sep.rowAccent then sep.rowAccent:Hide() end
            sep:ClearAllPoints()
            sep:SetPoint("TOPLEFT", ui.msgContent, "TOPLEFT", 2, -y)
            sep:SetSize(rowW, 15)
            sep.meta:Show()
            sep.meta:SetJustifyH("CENTER")
            sep.meta:SetTextColor(0.56, 0.62, 0.72)
            sep.meta:SetText("—  " .. g.dayLabel .. "  —")
            sep.body:SetText("")
            sep:Show()
            y = y + 16
        end

        poolIdx = poolIdx + 1
        local b = AcquireBubble(poolIdx)
        local isOut = (g.dir == "out")
        local dispText, rawText, senderName = FormatCompactFeedGroup(g, conv, isChannel, activeQ, t)
        b._cpRawText = rawText
        b.meta:Hide()

        b:SetWidth(rowW)
        b.body:SetWidth(rowW - 12)
        b.body:SetTextColor(0.95, 0.97, 1.00)
        b.body:SetText(dispText)

        local bodyH = math.max(bodyFontSz + 2, b.body:GetStringHeight() or (bodyFontSz + 2))
        local totalH = bodyH + 4
        b:SetHeight(totalH)

        -- Subtle highlight only for search matches or Raid Warnings; clean boxless flow otherwise
        if g.isSearchMatch then
            b._cpKeepTint = true
            b.rowBg:SetColorTexture(0.98, 0.84, 0.25, 0.13)
            b.rowAccent:SetColorTexture(0.98, 0.84, 0.25, 0.85)
            b.rowAccent:Show()
        elseif isChannel and g.tag == "RW" then
            b._cpKeepTint = true
            b.rowBg:SetColorTexture(0.85, 0.18, 0.12, 0.16)
            b.rowAccent:SetColorTexture(1.00, 0.34, 0.22, 0.90)
            b.rowAccent:Show()
        else
            b._cpKeepTint = false
            b.rowBg:SetColorTexture(1, 1, 1, 0)
            b.rowAccent:Hide()
        end

        -- Clickable sender overlay (Channels: Left-Click whisper, Right-Click menu; Whispers: Right-Click menu)
        if not isOut and g.dir ~= "sys" then
            local targetWho = isChannel and (g.fullSender or g.sender) or (conv and not conv.isBNet and not conv.isTest and conv.name or nil)
            local targetLbl = isChannel and (g.sender or g.fullSender) or (conv and (conv.shortName or conv.name) or nil)
            if targetWho then
                b._cpWhisperTarget = targetWho
                b._cpWhisperLabel = targetLbl or targetWho
                b._cpSenderIsChannel = isChannel
                if b.senderBtn then
                    local approxW = math.min(rowW - 24, math.max(54, math.floor((#senderName + 7) * (bodyFontSz * 0.58))))
                    b.senderBtn:SetSize(approxW, bodyFontSz + 4)
                    b.senderBtn:Show()
                end
            else
                b._cpWhisperTarget = nil
                b._cpWhisperLabel = nil
                if b.senderBtn then b.senderBtn:Hide() end
            end
        else
            b._cpWhisperTarget = nil
            b._cpWhisperLabel = nil
            if b.senderBtn then b.senderBtn:Hide() end
        end

        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ui.msgContent, "TOPLEFT", 2, -y)
        b:Show()

        y = y + totalH + 1
    end

    ui.msgContent:SetHeight(math.max(ui.msgScroll:GetHeight(), y + 4))
    local viewH = ui.msgScroll:GetHeight() or 200
    local contentH = ui.msgContent:GetHeight() or viewH
    local maxScroll = math.max(0, contentH - viewH)
    local targetScroll = (ui.msgPinnedToBottom or maxScroll <= 2) and maxScroll or math.max(0, math.min(maxScroll, prevScroll))
    ui.msgScroll:SetVerticalScroll(targetScroll)
    if ui.msgScrollBar then
        ui.msgScrollBar:SetMinMaxValues(0, maxScroll)
        ui.msgScrollBar:SetValue(targetScroll)
        UpdateScrollbarThumb(ui.msgScrollBar, viewH, contentH)
        ui.msgScrollBar:SetShown(maxScroll > 2)
    end
    if ui.scrollBottomBtn then
        ui.scrollBottomBtn:SetShown(maxScroll > 24 and not ui.msgPinnedToBottom)
    end
end

function CP:RefreshUI()
    if not ui.mainFrame or not ui.sidebarFrame or not ui.msgScroll then return end
    local t = self:GetTheme()

    -- Unread badge in title bar
    local totalUnread = self:GetTotalUnread()
    if totalUnread > 0 then
        ui.unreadPill:Show()
        ui.unreadPillText:SetText(tostring(totalUnread))
        self:ApplyPillButtonSkin(ui.unreadPill, t.accent[1], t.accent[2], t.accent[3], 0.95)
    else
        ui.unreadPill:Hide()
    end

    -- Update bottom channel tabs (active state + unread counts)
    for _, ctb in ipairs(ui.channelTabButtons) do
        local cid = ctb._cpChan
        local meta = self.CHANNEL_META[cid]
        ctb._cpActive = (cid == self.activeChannel)
        self:StyleButton(ctb, false)
        local label = meta and self:L(meta.lkey) or cid
        local unread = 0
        if cid == "whisper" then
            unread = totalUnread
        elseif self.channels[cid] then
            unread = self.channels[cid].unread or 0
        end
        if unread > 0 then
            ctb:SetText(label .. " (" .. tostring(unread) .. ")")
        else
            ctb:SetText(label)
        end
        if ctb.dot and meta then
            local c = meta.color
            ctb.dot:SetVertexColor(c[1], c[2], c[3], ctb._cpActive and 1.0 or 0.85)
        end
    end

    local function SyncTitleCheck(chk, isOn)
        if not chk then return end
        chk.check:SetShown(isOn)
        chk.check:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
        chk:SetBackdropColor(t.surface[1], t.surface[2], t.surface[3], 0.95)
        chk:SetBackdropBorderColor(t.btnBorder[1], t.btnBorder[2], t.btnBorder[3], 0.85)
    end
    local clsOn = (SocialPulseDB == nil) or (SocialPulseDB.showMsgClass ~= false)
    SyncTitleCheck(ui.chkShowJoinLeave, (SocialPulseDB == nil) or (SocialPulseDB.showJoinLeave ~= false))
    SyncTitleCheck(ui.chkShowLoc, (SocialPulseDB == nil) or (SocialPulseDB.showMsgLocation ~= false))
    SyncTitleCheck(ui.chkShowLevel, (SocialPulseDB == nil) or (SocialPulseDB.showMsgLevel ~= false))
    SyncTitleCheck(ui.chkShowClass, clsOn)
    if ui.btnClassStyle then
        local style = (SocialPulseDB and SocialPulseDB.msgClassStyle) or "icon"
        ui.btnClassStyle:SetText(style == "text" and "Text" or "Icon")
        ui.btnClassStyle:SetAlpha(clsOn and 1.0 or 0.42)
    end

    -- Branch A: Per-Session Channel Mode (Party / Raid) -> reuse left sidebar for session history!
    if self.activeChannel == "party" or self.activeChannel == "raid" then
        local chanId = self.activeChannel
        local ch = self.channels[chanId]
        local meta = self.CHANNEL_META[chanId]
        local avail = self:IsChannelAvailable(chanId)

        ui.sidebarFrame:Show()
        ui.vertDivider:Show()
        for _, tb in ipairs(ui.tabButtons) do tb:Hide() end
        if ui.btnGuildSwitch then ui.btnGuildSwitch:Hide() end

        local scope = (SocialPulseDB and SocialPulseDB.sessionCharScope) or "char"
        if ui.btnScopeChar and ui.btnScopeAll then
            ui.btnScopeChar:Show()
            ui.btnScopeAll:Show()
            ui.btnScopeChar._cpActive = (scope == "char")
            ui.btnScopeAll._cpActive = (scope == "all")
            self:StyleButton(ui.btnScopeChar, false)
            self:StyleButton(ui.btnScopeAll, false)
        end

        ui.chatPane:ClearAllPoints()
        ui.chatPane:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPRIGHT", 14, 0)
        ui.chatPane:SetPoint("BOTTOMRIGHT", ui.mainFrame, "BOTTOMRIGHT", -14, 42)
        if ui.chanSearchBox then ui.chanSearchBox:Hide() end

        local curCharKey = self:GetPlayerIdentity()
        local sessions = self:GetFilteredSessions(chanId, self.searchQuery)
        local activeSess = nil
        local wantedId = self.activeSessionId[chanId]
        if wantedId then
            for _, s in ipairs(sessions) do
                if s and s.id == wantedId then activeSess = s break end
            end
        end
        if not activeSess and sessions[1] then
            activeSess = sessions[1]
            self.activeSessionId[chanId] = activeSess.id
        end

        local sideH = ui.sidebarFrame:GetHeight() or 394
        local visibleRows = math.max(3, math.min(ui.MAX_CONV_POOL, math.floor((sideH - 64) / 48)))
        ui.MAX_CONV_ROWS = visibleRows
        local maxOffset = math.max(0, #sessions - visibleRows)
        if ui.convScrollOffset > maxOffset then ui.convScrollOffset = maxOffset end
        if ui.convScrollOffset < 0 then ui.convScrollOffset = 0 end

        for i = 1, #ui.convRows do
            local row = ui.convRows[i]
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", 4, -60 - (i - 1) * 48)
            local sess = (i <= visibleRows) and sessions[i + ui.convScrollOffset] or nil
            if sess then
                row._cpKey = nil
                row._cpSessionId = sess.id
                row._cpSessionChan = chanId
                local isSel = activeSess and (sess.id == activeSess.id)
                local bOff = t.borderless and true or false
                if isSel then
                    self:ApplyCardSkin(row, t.bubbleOut[1] * 0.95, t.bubbleOut[2] * 0.95, t.bubbleOut[3] * 0.95, 0.72, t.accent[1], t.accent[2], t.accent[3], bOff and 0 or 0.92)
                else
                    self:ApplyCardSkin(row, t.btnBg[1] * 0.95, t.btnBg[2] * 0.95, t.btnBg[3] * 0.95, 0.56, 0.80, 0.86, 0.98, bOff and 0 or 0.20)
                end
                if row.avatar then
                    row.avatar:SetClass(sess.charClass, sess.active == true)
                end

                local prefix = ""
                if sess.pinned then prefix = "|cffFFD700[*]|r " end
                if sess.active then prefix = prefix .. "|cff22C55E[LIVE]|r " end
                row.name:SetText(prefix .. "|cff" .. (meta and meta.hex or "AAAAFF") .. self:GetSessionDisplayTitle(sess) .. "|r")

                local memTxt = (type(sess.members) == "table" and #sess.members > 0) and table.concat(sess.members, ", ") or ""
                local cntTxt = tostring(#(sess.messages or {})) .. " msg" .. ((#(sess.messages or {}) == 1) and "" or "s")
                local prevStr = (memTxt ~= "") and (memTxt .. " • " .. cntTxt) or cntTxt
                if #prevStr > 26 then prevStr = string.sub(prevStr, 1, 25) .. "…" end
                if (scope == "all" or (sess.charKey and sess.charKey ~= curCharKey)) and sess.charName and sess.charName ~= "" then
                    local cHex = self:GetClassHex(sess.charClass)
                    prevStr = "|cff" .. cHex .. "[" .. sess.charName .. "]|r " .. prevStr
                end
                row.preview:SetText(prevStr)
                row.time:SetText(FormatSidebarTime(sess.lastTime or sess.startedAt))

                if (sess.unread or 0) > 0 then
                    row.badge:Show()
                    row.badgeText:SetText(tostring(sess.unread))
                    row.badgeBg:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.96)
                else
                    row.badge:Hide()
                end
                row:Show()
            else
                row._cpKey = nil
                row._cpSessionId = nil
                row._cpSessionChan = nil
                row:Hide()
            end
        end

        if #sessions == 0 then
            if scope == "char" then
                ui.sidebarFrame.emptyText:SetText("No saved " .. chanId .. " sessions for this character.\nClick All Chars to view alts.")
            else
                ui.sidebarFrame.emptyText:SetText("No saved " .. chanId .. " sessions yet.")
            end
            ui.sidebarFrame.emptyText:Show()
        else
            ui.sidebarFrame.emptyText:Hide()
        end

        ui.headerBar:Show()
        ui.headerAvatar:Hide()
        ui.requestBar:Hide()

        ui.btnInvite:Hide()
        ui.btnWho:Hide()
        if ui.btnTrade then ui.btnTrade:Hide() end
        ui.btnMute:Hide()
        if ui.btnPopout then ui.btnPopout:Hide() end
        if ui.headerClickBtn then ui.headerClickBtn:Hide() end
        ui.btnCopyLog:Show()
        ui.btnClear:Show()

        if activeSess then
            if ui.btnRename then
                ui.btnRename:Show()
                ui.btnRename:ClearAllPoints()
                ui.btnRename:SetPoint("BOTTOMLEFT", ui.headerBar, "BOTTOMLEFT", 8, 7)
            end
            ui.btnNote:Show()
            ui.btnNote:ClearAllPoints()
            ui.btnNote:SetWidth(44)
            ui.btnNote:SetPoint("LEFT", ui.btnRename, "RIGHT", 5, 0)

            ui.btnPin:Show()
            ui.btnPin:ClearAllPoints()
            ui.btnPin:SetWidth(48)
            ui.btnPin:SetPoint("LEFT", ui.btnNote, "RIGHT", 5, 0)
            ui.btnPin:SetText(activeSess.pinned and self:L("UNPIN") or self:L("PIN"))
        else
            if ui.btnRename then ui.btnRename:Hide() end
            ui.btnNote:Hide()
            ui.btnPin:Hide()
        end

        ui.headerName:ClearAllPoints()
        ui.headerName:SetPoint("TOPLEFT", ui.headerBar, "TOPLEFT", 12, -8)
        ui.headerName:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -124, -8)
        ui.headerMeta:ClearAllPoints()
        ui.headerMeta:SetPoint("TOPLEFT", ui.headerName, "BOTTOMLEFT", 0, -2)
        ui.headerMeta:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -124, -24)

        if activeSess then
            local liveTag = activeSess.active and "  |cff22C55E[LIVE]|r" or ""
            local dtStr = activeSess.startedAt and date("%b %d %H:%M", activeSess.startedAt) or ""
            local sessTitle = self:GetSessionDisplayTitle(activeSess)
            ui.headerName:SetText("|cff" .. (meta and meta.hex or "AAAAFF") .. sessTitle .. "|r" .. liveTag)
            local mParts = {}
            if dtStr ~= "" then mParts[#mParts + 1] = dtStr end
            if activeSess.charName and activeSess.charName ~= "" then
                local cHex = self:GetClassHex(activeSess.charClass)
                mParts[#mParts + 1] = "|cff" .. cHex .. activeSess.charName .. "|r"
            end
            if activeSess.customName and activeSess.customName ~= "" and activeSess.zone and activeSess.zone ~= "" and activeSess.zone ~= activeSess.customName then
                mParts[#mParts + 1] = activeSess.zone
            end
            if type(activeSess.members) == "table" and #activeSess.members > 0 then
                mParts[#mParts + 1] = table.concat(activeSess.members, ", ")
            end
            mParts[#mParts + 1] = tostring(#(activeSess.messages or {})) .. " msgs"
            ui.headerMeta:SetText("|cff94A3B8" .. table.concat(mParts, "  •  ") .. "|r")

            if activeSess.note and activeSess.note ~= "" then
                ui.headerBar:SetHeight(80)
                ui.headerNote:ClearAllPoints()
                ui.headerNote:SetPoint("TOPLEFT", ui.headerMeta, "BOTTOMLEFT", 0, -2)
                ui.headerNote:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -36)
                ui.headerNote:SetJustifyH("LEFT")
                ui.headerNote:SetText("|cffFFD700" .. self:L("NOTE") .. ":|r " .. activeSess.note)
                ui.headerNote:Show()
            else
                ui.headerBar:SetHeight(66)
                ui.headerNote:Hide()
            end
        else
            ui.headerBar:SetHeight(48)
            ui.headerNote:Hide()
            ui.headerName:SetText("|cff" .. (meta and meta.hex or "AAAAFF") .. (meta and self:L(meta.lkey) or chanId) .. "|r")
            ui.headerMeta:SetText(self:GetChannelStatusText(chanId))
        end

        self:LayoutTemplateBar()
        ui.msgScroll:ClearAllPoints()
        ui.msgScroll:SetPoint("TOPLEFT", ui.headerBar, "BOTTOMLEFT", 0, -6)
        ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -10, 8)
        ui.msgScrollBar:ClearAllPoints()
        ui.msgScrollBar:SetPoint("TOPRIGHT", ui.headerBar, "BOTTOMRIGHT", -1, -8)
        ui.msgScrollBar:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -1, 10)

        local canSendHere = avail and activeSess and activeSess.active
        if canSendHere then
            if ui.inputBox.SetEnabled then ui.inputBox:SetEnabled(true)
            else
                if ui.inputBox.EnableKeyboard then ui.inputBox:EnableKeyboard(true) end
                if ui.inputBox.EnableMouse then ui.inputBox:EnableMouse(true) end
            end
            ui.sendBtn:Enable()
            ui.sendBtn:SetAlpha(1.0)
            if not ui.inputBox:HasFocus() then
                ui.inputBox:SetText((ch and ch.draft) or "")
            end
            UpdateCharCounterDisplay(ui.inputBox:GetText(), ui.charCountText, ui.charCountWrap, 255)
            ui.inputPlaceholder:SetText(string.format(self:L("CHAN_INPUT_PLACEHOLDER"), meta and self:L(meta.lkey) or chanId))
            ui.inputPlaceholder:SetShown((ui.inputBox:GetText() or "") == "")
        else
            if ui.inputBox:HasFocus() then ui.inputBox:ClearFocus() end
            ui.inputBox:SetText("")
            UpdateCharCounterDisplay("", ui.charCountText, ui.charCountWrap, 255)
            if ui.inputBox.SetEnabled then ui.inputBox:SetEnabled(false)
            else
                if ui.inputBox.EnableKeyboard then ui.inputBox:EnableKeyboard(false) end
                if ui.inputBox.EnableMouse then ui.inputBox:EnableMouse(false) end
            end
            ui.sendBtn:Disable()
            ui.sendBtn:SetAlpha(0.45)
            if activeSess and not activeSess.active then
                ui.inputPlaceholder:SetText("Archived session (read-only)")
            else
                local notKey = (chanId == "party") and "NOT_IN_PARTY" or "NOT_IN_RAID"
                ui.inputPlaceholder:SetText(self:L(notKey))
            end
            ui.inputPlaceholder:Show()
        end

        local emptyMsg = (activeSess and ("No messages in this " .. chanId .. " session."))
            or self:L((chanId == "party") and "NOT_IN_PARTY" or "NOT_IN_RAID")
        RenderMessages(activeSess, true, emptyMsg)
        return
    end

    -- Branch B: Guild Channel Mode -> full-width single feed (scoped per <GuildName>-<Realm>)
    if self.activeChannel ~= "whisper" then
        local chanId = self.activeChannel
        local ch = (chanId == "guild") and self:GetActiveGuildBucket() or self.channels[chanId]
        local meta = self.CHANNEL_META[chanId]
        local avail = self:IsChannelAvailable(chanId)
        local curGKey = (chanId == "guild") and self:GetCurrentGuildKey() or nil
        local isViewingCurrentGuild = (chanId ~= "guild") or (curGKey ~= nil and ch and ch.guildKey == curGKey)
        local canSendGuild = avail and isViewingCurrentGuild

        ui.sidebarFrame:Hide()
        ui.vertDivider:Hide()
        if ui.btnScopeChar then ui.btnScopeChar:Hide() end
        if ui.btnScopeAll then ui.btnScopeAll:Hide() end

        ui.chatPane:ClearAllPoints()
        ui.chatPane:SetPoint("TOPLEFT", ui.mainFrame, "TOPLEFT", 14, -38)
        ui.chatPane:SetPoint("BOTTOMRIGHT", ui.mainFrame, "BOTTOMRIGHT", -14, 42)

        ui.headerBar:Show()
        ui.headerBar:SetHeight(48)
        ui.headerAvatar:Hide()
        ui.headerNote:Hide()
        ui.requestBar:Hide()

        ui.btnInvite:Hide()
        ui.btnWho:Hide()
        if ui.btnTrade then ui.btnTrade:Hide() end
        ui.btnPin:Hide()
        ui.btnMute:Hide()
        ui.btnNote:Hide()
        if ui.btnRename then ui.btnRename:Hide() end
        if ui.btnPopout then ui.btnPopout:Hide() end
        if ui.headerClickBtn then ui.headerClickBtn:Hide() end
        ui.btnCopyLog:Show()
        ui.btnClear:Show()
        if ui.chanSearchBox then ui.chanSearchBox:Show() end

        local guilds = (chanId == "guild") and self:GetGuildHistoryList() or {}
        local showGuildSwitcher = (chanId == "guild") and (#guilds > 1 or (ch and ch.guildKey and not isViewingCurrentGuild))
        if ui.btnGuildSwitch then
            if showGuildSwitcher then
                local gIdx = 1
                for idx, gb in ipairs(guilds) do
                    if ch and gb.guildKey == ch.guildKey then gIdx = idx break end
                end
                local gTitle = (ch and ch.guildName and ch.guildName ~= "") and ch.guildName or "Guild"
                if #gTitle > 14 then gTitle = string.sub(gTitle, 1, 13) .. "…" end
                ui.btnGuildSwitch:SetText(gTitle .. " (" .. tostring(gIdx) .. "/" .. tostring(math.max(1, #guilds)) .. ")")
                ui.btnGuildSwitch:Show()
            else
                ui.btnGuildSwitch:Hide()
            end
        end

        local rightPad = showGuildSwitcher and -410 or -275
        ui.headerName:ClearAllPoints()
        ui.headerName:SetPoint("TOPLEFT", ui.headerBar, "TOPLEFT", 12, -8)
        ui.headerName:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", rightPad, -8)
        local gHeaderTitle = (chanId == "guild" and ch and ch.guildName and ch.guildName ~= "")
            and (self:L("CHAN_GUILD") .. " — <" .. ch.guildName .. ">")
            or (meta and self:L(meta.lkey) or chanId)
        ui.headerName:SetText("|cff" .. (meta and meta.hex or "38BDF8") .. gHeaderTitle .. "|r")

        ui.headerMeta:ClearAllPoints()
        ui.headerMeta:SetPoint("TOPLEFT", ui.headerName, "BOTTOMLEFT", 0, -2)
        ui.headerMeta:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", rightPad, -24)
        ui.headerMeta:SetText(self:GetChannelStatusText(chanId, ch))

        self:LayoutTemplateBar()

        ui.msgScroll:ClearAllPoints()
        ui.msgScroll:SetPoint("TOPLEFT", ui.headerBar, "BOTTOMLEFT", 0, -6)
        ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -10, 8)
        ui.msgScrollBar:ClearAllPoints()
        ui.msgScrollBar:SetPoint("TOPRIGHT", ui.headerBar, "BOTTOMRIGHT", -1, -8)
        ui.msgScrollBar:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -1, 10)

        if canSendGuild then
            if ui.inputBox.SetEnabled then
                ui.inputBox:SetEnabled(true)
            else
                if ui.inputBox.EnableKeyboard then ui.inputBox:EnableKeyboard(true) end
                if ui.inputBox.EnableMouse then ui.inputBox:EnableMouse(true) end
            end
            ui.sendBtn:Enable()
            ui.sendBtn:SetAlpha(1.0)
            if not ui.inputBox:HasFocus() then
                ui.inputBox:SetText((ch and ch.draft) or "")
            end
            UpdateCharCounterDisplay(ui.inputBox:GetText(), ui.charCountText, ui.charCountWrap, 255)
            ui.inputPlaceholder:SetText(string.format(self:L("CHAN_INPUT_PLACEHOLDER"), meta and self:L(meta.lkey) or chanId))
            ui.inputPlaceholder:SetShown((ui.inputBox:GetText() or "") == "")
        else
            if ui.inputBox:HasFocus() then ui.inputBox:ClearFocus() end
            ui.inputBox:SetText("")
            UpdateCharCounterDisplay("", ui.charCountText, ui.charCountWrap, 255)
            if ui.inputBox.SetEnabled then
                ui.inputBox:SetEnabled(false)
            else
                if ui.inputBox.EnableKeyboard then ui.inputBox:EnableKeyboard(false) end
                if ui.inputBox.EnableMouse then ui.inputBox:EnableMouse(false) end
            end
            ui.sendBtn:Disable()
            ui.sendBtn:SetAlpha(0.45)
            if chanId == "guild" and ch and ch.guildName and not isViewingCurrentGuild then
                ui.inputPlaceholder:SetText("Viewing <" .. ch.guildName .. "> archive (read-only)")
            else
                local notKey = (chanId == "guild" and "NOT_IN_GUILD") or (chanId == "party" and "NOT_IN_PARTY") or "NOT_IN_RAID"
                ui.inputPlaceholder:SetText(self:L(notKey))
            end
            ui.inputPlaceholder:Show()
        end

        local emptyMsg
        if not avail then
            local notKey = (chanId == "guild" and "NOT_IN_GUILD") or (chanId == "party" and "NOT_IN_PARTY") or "NOT_IN_RAID"
            emptyMsg = self:L(notKey)
        else
            emptyMsg = string.format(self:L("CHAN_NO_MESSAGES"), meta and self:L(meta.lkey) or chanId)
        end
        RenderMessages(ch, true, emptyMsg)
        return
    end

    -- Whisper Mode -> show sidebar + right chat pane
    ui.sidebarFrame:Show()
    ui.vertDivider:Show()
    for _, tb in ipairs(ui.tabButtons) do tb:Show() end
    if ui.btnScopeChar then ui.btnScopeChar:Hide() end
    if ui.btnScopeAll then ui.btnScopeAll:Hide() end
    if ui.btnGuildSwitch then ui.btnGuildSwitch:Hide() end
    ui.chatPane:ClearAllPoints()
    ui.chatPane:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPRIGHT", 14, 0)
    ui.chatPane:SetPoint("BOTTOMRIGHT", ui.mainFrame, "BOTTOMRIGHT", -14, 42)
    if ui.chanSearchBox then ui.chanSearchBox:Hide() end

    ui.headerAvatar:Show()
    ui.headerName:ClearAllPoints()
    ui.headerName:SetPoint("TOPLEFT", ui.headerAvatar, "TOPRIGHT", 9, -1)
    if ui.btnPopout then
        ui.headerName:SetPoint("TOPRIGHT", ui.btnPopout, "TOPLEFT", -6, 0)
    else
        ui.headerName:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -9)
    end
    ui.headerMeta:ClearAllPoints()
    ui.headerMeta:SetPoint("TOPLEFT", ui.headerName, "BOTTOMLEFT", 0, -2)
    ui.headerMeta:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -26)
    ui.btnInvite:Show()
    ui.btnWho:Show()
    if ui.btnTrade then ui.btnTrade:Show() end
    if ui.btnRename then ui.btnRename:Hide() end
    ui.btnPin:Show()
    ui.btnPin:ClearAllPoints()
    ui.btnPin:SetWidth(52)
    ui.btnPin:SetPoint("LEFT", ui.btnTrade, "RIGHT", 5, 0)
    ui.btnMute:Show()
    ui.btnNote:Show()
    ui.btnNote:ClearAllPoints()
    ui.btnNote:SetWidth(42)
    ui.btnNote:SetPoint("LEFT", ui.btnMute, "RIGHT", 5, 0)
    if ui.btnPopout then ui.btnPopout:Show() end
    if ui.headerClickBtn then ui.headerClickBtn:Show() end
    ui.btnCopyLog:Show()
    ui.btnClear:Show()
    self:LayoutTemplateBar()

    if ui.inputBox.SetEnabled then
        ui.inputBox:SetEnabled(true)
    else
        if ui.inputBox.EnableKeyboard then ui.inputBox:EnableKeyboard(true) end
        if ui.inputBox.EnableMouse then ui.inputBox:EnableMouse(true) end
    end
    ui.sendBtn:Enable()
    ui.sendBtn:SetAlpha(1.0)
    ui.inputPlaceholder:SetText(self:L("INPUT_PLACEHOLDER"))

    -- Tab highlights + live pending Requests badge
    local reqCount = self:GetRequestCount()
    local tabMap = {
        all = "TAB_ALL", unread = "TAB_UNREAD", pinned = "TAB_PINNED",
        friends = "TAB_FRIENDS", requests = "TAB_REQUESTS",
    }
    for _, tb in ipairs(ui.tabButtons) do
        tb._cpActive = (tb._cpTab == self.activeTab)
        local lbl = self:L(tabMap[tb._cpTab])
        if tb._cpTab == "requests" and reqCount > 0 then
            if tb._cpActive then
                tb:SetText(lbl .. " (" .. tostring(reqCount) .. ")")
            else
                tb:SetText("|cffFBBF24" .. lbl .. " (" .. tostring(reqCount) .. ")|r")
            end
        else
            tb:SetText(lbl)
        end
        self:StyleButton(tb, false)
    end

    -- Conversation list (dynamic row count based on sidebar height)
    local sideH = ui.sidebarFrame:GetHeight() or 394
    local visibleRows = math.max(3, math.min(ui.MAX_CONV_POOL, math.floor((sideH - 86) / 48)))
    ui.MAX_CONV_ROWS = visibleRows

    local list = self:GetFilteredConversations()
    local maxOffset = math.max(0, #list - visibleRows)
    if ui.convScrollOffset > maxOffset then ui.convScrollOffset = maxOffset end
    if ui.convScrollOffset < 0 then ui.convScrollOffset = 0 end

    for i = 1, #ui.convRows do
        local row = ui.convRows[i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", 4, -84 - (i - 1) * 48)
        row._cpSessionId = nil
        row._cpSessionChan = nil
        local conv = (i <= visibleRows) and list[i + ui.convScrollOffset] or nil
        if conv then
            row._cpKey = conv.key
            local isSel = (conv.key == self.activeKey)
            local bOff = t.borderless and true or false
            if isSel then
                self:ApplyCardSkin(row, t.bubbleOut[1] * 0.95, t.bubbleOut[2] * 0.95, t.bubbleOut[3] * 0.95, 0.72, t.accent[1], t.accent[2], t.accent[3], bOff and 0 or 0.92)
            else
                self:ApplyCardSkin(row, t.btnBg[1] * 0.95, t.btnBg[2] * 0.95, t.btnBg[3] * 0.95, 0.56, 0.80, 0.86, 0.98, bOff and 0 or 0.20)
            end

            local dispClass = (conv.isBNet and conv.online == false) and nil or conv.classFile
            if row.avatar then
                row.avatar:SetClass(dispClass, conv.online)
            end

            local hex = self:GetClassHex(dispClass)
            local prefix = ""
            if conv.pinned then prefix = "|cffFFD700[*]|r " end
            if conv.muted then prefix = prefix .. "|cff888888[M]|r " end
            if conv.isBNet then prefix = prefix .. "|cff00B4FF[B]|r " end
            row.name:SetText(prefix .. "|cff" .. hex .. (conv.shortName or conv.name) .. "|r")

            local preview = ""
            if conv._matchPreview and (self.searchQuery or "") ~= "" then
                local mp = conv._matchPreview
                if #mp > 20 then mp = string.sub(mp, 1, 19) .. "…" end
                preview = "|cffFDE047(" .. tostring(conv._matchCount or 1) .. ")|r " .. mp
            else
                local lastMsg = conv.messages[#conv.messages]
                preview = lastMsg and self:StripWoWFormatting(lastMsg.text or "") or ""
                if #preview > 22 then preview = string.sub(preview, 1, 21) .. "…" end
            end
            row.preview:SetText(preview)
            row.time:SetText(FormatSidebarTime(conv.lastTime))

            if (conv.unread or 0) > 0 then
                row.badge:Show()
                row.badgeText:SetText(tostring(conv.unread))
                row.badgeBg:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.96)
            else
                row.badge:Hide()
            end
            row:Show()
        else
            row._cpKey = nil
            row:Hide()
        end
    end

    if #list == 0 then
        ui.sidebarFrame.emptyText:Show()
    else
        ui.sidebarFrame.emptyText:Hide()
    end

    -- Active conversation pane
    local activeConv = self.activeKey and SocialPulseDB.conversations[self.activeKey]
    if activeConv then
        ui.headerBar:Show()
        local activeClass = (activeConv.isBNet and activeConv.online == false) and nil or activeConv.classFile
        if ui.headerAvatar then
            ui.headerAvatar:SetClass(activeClass, activeConv.online)
        end
        local hex = self:GetClassHex(activeClass)
        ui.headerName:SetText("|cff" .. hex .. (activeConv.name or "") .. "|r")

        local metaParts = {}
        table.insert(metaParts, activeConv.isBNet and ("|cff00B4FF" .. self:L("BNET_TAG") .. "|r") or self:L("WHISPER_TAG"))
        if not (activeConv.isBNet and activeConv.online == false) then
            if activeConv.isBNet and activeConv.charName and activeConv.charName ~= "" then
                table.insert(metaParts, activeConv.charName)
            end
            if activeConv.level and activeConv.level > 0 then
                table.insert(metaParts, "Lv " .. tostring(activeConv.level))
            end
            if activeConv.zone and activeConv.zone ~= "" then
                table.insert(metaParts, activeConv.zone)
            end
        end
        if activeConv.online == true then
            table.insert(metaParts, "|cff22C55E" .. self:L("ONLINE") .. "|r")
        elseif activeConv.online == false then
            local offDur = self.GetConversationOfflineDuration and self:GetConversationOfflineDuration(activeConv) or nil
            local offTxt = offDur and (self:L("OFFLINE") .. " (" .. offDur .. ")") or self:L("OFFLINE")
            table.insert(metaParts, "|cff94A3B8" .. offTxt .. "|r")
        end
        ui.headerMeta:SetText(table.concat(metaParts, "  •  "))

        if activeConv.note and activeConv.note ~= "" then
            ui.headerBar:SetHeight(80)
            ui.headerNote:ClearAllPoints()
            ui.headerNote:SetPoint("TOPLEFT", ui.headerMeta, "BOTTOMLEFT", 0, -2)
            ui.headerNote:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -36)
            ui.headerNote:SetJustifyH("LEFT")
            ui.headerNote:SetText("|cffFFD700" .. self:L("NOTE") .. ":|r " .. activeConv.note)
            ui.headerNote:Show()
        else
            ui.headerBar:SetHeight(66)
            ui.headerNote:Hide()
        end

        ui.btnPin:SetText(activeConv.pinned and self:L("UNPIN") or self:L("PIN"))
        ui.btnMute:SetText(activeConv.muted and self:L("UNMUTE") or self:L("MUTE"))

        local isRealChar = (not activeConv.isBNet) and (not activeConv.isTest)
        if ui.btnTrade then ui.btnTrade:SetAlpha(isRealChar and 1.0 or 0.42) end
        if ui.btnWho then
            ui.btnWho:SetText(activeConv.isBNet and "Chars" or self:L("WHO"))
            ui.btnWho:SetAlpha((not activeConv.isTest) and 1.0 or 0.42)
        end

        if activeConv.isRequest then
            if ui.reqTitleText then ui.reqTitleText:SetText("|cffFBBF24!|r  " .. self:L("REQ_BANNER_TITLE")) end
            if ui.reqDescText then ui.reqDescText:SetText(self:L("REQ_BANNER_DESC")) end
            ui.requestBar:Show()
            ui.msgScroll:ClearAllPoints()
            ui.msgScroll:SetPoint("TOPLEFT", ui.requestBar, "BOTTOMLEFT", 0, -6)
            ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -10, 8)
            ui.msgScrollBar:ClearAllPoints()
            ui.msgScrollBar:SetPoint("TOPRIGHT", ui.requestBar, "BOTTOMRIGHT", -1, -8)
            ui.msgScrollBar:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -1, 10)
        else
            ui.requestBar:Hide()
            ui.msgScroll:ClearAllPoints()
            ui.msgScroll:SetPoint("TOPLEFT", ui.headerBar, "BOTTOMLEFT", 0, -6)
            ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -10, 8)
            ui.msgScrollBar:ClearAllPoints()
            ui.msgScrollBar:SetPoint("TOPRIGHT", ui.headerBar, "BOTTOMRIGHT", -1, -8)
            ui.msgScrollBar:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -1, 10)
        end

        -- Restore draft if input box not currently typing another
        if not ui.inputBox:HasFocus() then
            ui.inputBox:SetText(activeConv.draft or "")
        end
        local limit = activeConv.isBNet and 500 or 255
        UpdateCharCounterDisplay(ui.inputBox:GetText(), ui.charCountText, ui.charCountWrap, limit)
        ui.inputPlaceholder:SetShown((ui.inputBox:GetText() or "") == "")
        RenderMessages(activeConv, false, self:L("SELECT_CHAT"))
    else
        ui.headerBar:Hide()
        ui.requestBar:Hide()
        UpdateCharCounterDisplay("", ui.charCountText, ui.charCountWrap, 255)
        RenderMessages(nil, false, self:L("SELECT_CHAT"))
    end
end

function CP:ApplyTheme()
    if not ui.mainFrame then return end
    local t = self:GetTheme()
    self:ApplyFrameTheme(ui.mainFrame, false)
    ui.mainFrame:SetScale((SocialPulseDB and SocialPulseDB.scale) or 1.0)
    ui.titleText:SetText("|cffF8FAFC" .. self:L("TITLE") .. "|r")
    if ui.logoTex then
        ui.logoTex:SetTexture(t.iconTex or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga")
        ui.logoTex:SetVertexColor(1, 1, 1, 1)
    end

    -- Open breathing frosted glass: no heavy dark box around sidebar or chat feed!
    ui.sidebarFrame:SetBackdrop(nil)
    ui.msgScroll:SetBackdrop(nil)

    local bOff = t.borderless and true or false
    ui.headerBar:SetBackdrop(nil)
    self:ApplyCardSkin(ui.headerBar, t.header[1] * 1.15, t.header[2] * 1.15, t.header[3] * 1.15, 0.76, 0.85, 0.92, 1.00, bOff and 0 or 0.24)

    if ui.inputWrap then
        self:ApplyPillInputSkin(ui.inputWrap, t.surface[1] * 1.35, t.surface[2] * 1.35, t.surface[3] * 1.35, 0.82, 0.82, 0.90, 1.00, bOff and 0 or 0.28)
    end

    if ui.msgScrollBar and ui.msgScrollBar._cpThumb then
        ui.msgScrollBar._cpThumb:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.85)
    end
    if ui.topDivider then
        ui.topDivider:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], bOff and 0.12 or 0.45)
    end
    if ui.bottomDivider then
        ui.bottomDivider:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], bOff and 0.10 or 0.32)
    end
    if ui.vertDivider then
        ui.vertDivider:SetColorTexture(0.85, 0.92, 1.00, 0.14)
    end

    for _, btn in ipairs(themedButtons) do
        self:StyleButton(btn, false)
    end
    for _, box in ipairs(themedInputs) do
        self:StyleThemedInput(box)
    end

    if self.ApplyToastTheme then self:ApplyToastTheme() end
    if self.ApplyWidgetTheme then self:ApplyWidgetTheme() end
    if self.ApplyFriendsOverlayTheme then self:ApplyFriendsOverlayTheme() end
    if self.ApplyMinimapTheme then self:ApplyMinimapTheme() end
    if self.ApplyPhrasebookTheme then self:ApplyPhrasebookTheme() end
    if self.ApplySettingsTheme then self:ApplySettingsTheme() end
    if self.ApplyPopoutsTheme then self:ApplyPopoutsTheme() end
    self:RefreshUI()
end

function CP:ApplyLanguage()
    if not ui.mainFrame then return end
    ui.titleText:SetText("|cffF8FAFC" .. self:L("TITLE") .. "|r")
    ui.newBtn:SetText("+ " .. self:L("NEW_CHAT"))
    ui.settingsBtn:SetText(self:L("SETTINGS"))
    ui.searchPlaceholder:SetText(self:L("SEARCH_PLACEHOLDER"))
    if ui.chanSearchPlaceholder then ui.chanSearchPlaceholder:SetText(self:L("SEARCH_CHAN_PLACEHOLDER")) end
    ui.inputPlaceholder:SetText(self:L("INPUT_PLACEHOLDER"))
    ui.sendBtn:SetText(self:L("SEND"))
    if ui.btnPhrases then ui.btnPhrases:SetText(self:L("PHRASEBOOK_BTN")) end
    if ui.btnLoc then ui.btnLoc:SetText(self:L("LOC_BTN")) end
    ui.sidebarFrame.emptyText:SetText(self:L("NO_CHATS"))
    ui.emptyStateText:SetText(self:L("SELECT_CHAT"))

    ui.btnInvite:SetText(self:L("INVITE"))
    ui.btnWho:SetText(self:L("WHO"))
    if ui.btnTrade then ui.btnTrade:SetText(self:L("TRADE")) end
    ui.btnNote:SetText(self:L("NOTE"))
    if ui.btnPopout then ui.btnPopout:SetText(self:L("POPOUT_BTN")) end
    if ui.btnCopyLog then ui.btnCopyLog:SetText(self:L("COPY_LOG")) end
    ui.btnClear:SetText(self:L("CLEAR_CHAT"))
    ui.btnAcceptReq:SetText(self:L("ACCEPT_REQ"))
    ui.btnBlockReq:SetText(self:L("BLOCK_REQ"))
    if ui.reqTitleText then ui.reqTitleText:SetText("|cffFBBF24!|r  " .. self:L("REQ_BANNER_TITLE")) end
    if ui.reqDescText then ui.reqDescText:SetText(self:L("REQ_BANNER_DESC")) end

    local tabMap = {
        all = "TAB_ALL", unread = "TAB_UNREAD", pinned = "TAB_PINNED",
        friends = "TAB_FRIENDS", requests = "TAB_REQUESTS",
    }
    for _, tb in ipairs(ui.tabButtons) do
        tb:SetText(self:L(tabMap[tb._cpTab]))
    end

    if self.ApplyToastLanguage then self:ApplyToastLanguage() end
    if self.UpdateWidget then self:UpdateWidget() end
    if self.ApplySettingsLanguage then self:ApplySettingsLanguage() end
    if self.RefreshPhrasebook then self:RefreshPhrasebook() end
    if self.ApplyPopoutsLanguage then self:ApplyPopoutsLanguage() end
    self:ApplySmartFonts()
    self:RefreshUI()
end

function CP:InsertIntoInput(text)
    if not ui.inputBox then return end
    ui.inputBox:SetText(text or "")
    ui.inputBox:SetFocus()
    ui.inputBox:SetCursorPosition(#(text or ""))
end

function CP:AppendIntoInput(text)
    if not ui.inputBox then return end
    local cur = ui.inputBox:GetText() or ""
    local add = tostring(text or "")
    local sep = (cur ~= "" and cur:sub(-1) ~= " ") and " " or ""
    local full = cur .. sep .. add
    ui.inputBox:SetText(full)
    ui.inputBox:SetFocus()
    ui.inputBox:SetCursorPosition(#full)
end

function CP:RefreshSecureButtons()
    if IsInCombatLock() then return end
    if self.LayoutTemplateBar then self:LayoutTemplateBar() end
    if self.RefreshUI then self:RefreshUI() end
end

function CP:ShowMainWindow(focusInput)
    if not ui.mainFrame then return end
    if self.HideToast then self:HideToast() end
    ui.mainFrame:Show()
    if self.activeChannel == "whisper" then
        if self.activeKey then
            self:MarkRead(self.activeKey)
        end
    elseif self.channels[self.activeChannel] then
        self.channels[self.activeChannel].unread = 0
    end
    self:RefreshUI()
    if focusInput and ui.inputBox then
        if self.activeChannel == "whisper" and self.activeKey then
            ui.inputBox:SetFocus()
        elseif self.activeChannel ~= "whisper" and self:IsChannelAvailable(self.activeChannel) then
            ui.inputBox:SetFocus()
        end
    end
end

function CP:ToggleMainWindow()
    if not ui.mainFrame then return end
    if ui.mainFrame:IsShown() then
        ui.mainFrame:Hide()
    else
        self:ShowMainWindow(false)
    end
end

function CP:LayoutTemplateBar()
    if not ui.headerBar or not ui.btnInvite then return end
    if self.activeChannel ~= "whisper" then
        ui.btnClear:SetWidth(56)
        ui.btnClear:ClearAllPoints()
        ui.btnClear:SetPoint("RIGHT", ui.headerBar, "RIGHT", -10, 0)
        if ui.btnClear.label then ui.btnClear.label:SetWidth(50) end

        ui.btnCopyLog:SetWidth(58)
        ui.btnCopyLog:ClearAllPoints()
        ui.btnCopyLog:SetPoint("RIGHT", ui.btnClear, "LEFT", -6, 0)
        if ui.btnCopyLog.label then ui.btnCopyLog.label:SetWidth(52) end

        if ui.chanSearchBox then
            ui.chanSearchBox:ClearAllPoints()
            ui.chanSearchBox:SetPoint("RIGHT", ui.btnCopyLog, "LEFT", -8, 0)
            ui.chanSearchBox:SetWidth(134)
        end
        return
    end

    -- Top-right utility buttons on Row 1 (Pop | Copy | Clear)
    ui.btnClear:SetWidth(56)
    ui.btnClear:ClearAllPoints()
    ui.btnClear:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -8, -7)
    if ui.btnClear.label then ui.btnClear.label:SetWidth(50) end

    ui.btnCopyLog:SetWidth(54)
    ui.btnCopyLog:ClearAllPoints()
    ui.btnCopyLog:SetPoint("RIGHT", ui.btnClear, "LEFT", -4, 0)
    if ui.btnCopyLog.label then ui.btnCopyLog.label:SetWidth(48) end

    if ui.btnPopout then
        ui.btnPopout:SetWidth(40)
        ui.btnPopout:ClearAllPoints()
        ui.btnPopout:SetPoint("RIGHT", ui.btnCopyLog, "LEFT", -4, 0)
        if ui.btnPopout.label then ui.btnPopout.label:SetWidth(34) end
    end

    -- Row 2 player & conversation actions (6 roomy responsive buttons)
    local w = ui.headerBar:GetWidth() or 380
    local pad = 8
    local gap = 5
    local btns = { ui.btnInvite, ui.btnWho, ui.btnTrade, ui.btnPin, ui.btnMute, ui.btnNote }
    local weights = { 1.00, 0.84, 1.00, 1.02, 1.00, 0.78 }
    local totalWeight = 0
    for _, wt in ipairs(weights) do totalWeight = totalWeight + wt end

    local avail = math.max(220, w - pad * 2 - gap * (#btns - 1))
    local maxTotal = 420
    local useW = math.min(avail, maxTotal)

    local x = pad
    for i, b in ipairs(btns) do
        local bw = math.floor((useW * (weights[i] / totalWeight)) + 0.5)
        if b then
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", ui.headerBar, "BOTTOMLEFT", x, 5)
            if b.label then
                b.label:SetWidth(math.max(18, bw - 6))
                b.label:SetWordWrap(false)
            end
        end
        x = x + bw + gap
    end
end

function CP:LayoutBottomTabs()
    if not ui.bottomTabBar or #ui.channelTabButtons == 0 then return end
    local w = ui.bottomTabBar:GetWidth() or 520
    local gap = 6
    local n = #ui.channelTabButtons
    local btnW = math.max(70, math.floor((w - gap * (n - 1)) / n))
    local x = 0
    for i, ctb in ipairs(ui.channelTabButtons) do
        ctb:SetWidth(btnW)
        ctb:ClearAllPoints()
        ctb:SetPoint("LEFT", ui.bottomTabBar, "LEFT", x, 0)
        x = x + btnW + gap
    end
end

function CP:InitUI()
    local f = CreateFrame("Frame", "SocialPulseMainFrame", UIParent, "BackdropTemplate")
    local initW = (SocialPulseDB.windowSize and SocialPulseDB.windowSize.w) or 650
    local initH = (SocialPulseDB.windowSize and SocialPulseDB.windowSize.h) or 440
    f:SetSize(initW, initH)
    if SocialPulseDB.windowPos then
        local p = SocialPulseDB.windowPos
        f:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(626, 340, 1100, 760)
    else
        if f.SetMinResize then f:SetMinResize(626, 340) end
        if f.SetMaxResize then f:SetMaxResize(1100, 760) end
    end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relPoint, x, y = selfFrame:GetPoint()
        SocialPulseDB.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulseMainFrame")
    ui.mainFrame = f
    self.mainFrame = f
    self:RegisterFontRoot(f)

    -- Bottom-Right Resize Grip
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(f:GetFrameLevel() + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        f:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        SocialPulseDB.windowSize = { w = math.floor(f:GetWidth() + 0.5), h = math.floor(f:GetHeight() + 0.5) }
        CP:LayoutTemplateBar()
        CP:LayoutBottomTabs()
        CP:RefreshUI()
    end)

    -- Top Title Bar with glowing SocialPulse wave logo
    ui.logoTex = f:CreateTexture(nil, "OVERLAY")
    ui.logoTex:SetSize(24, 24)
    ui.logoTex:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -9)
    ui.logoTex:SetTexture(self.TEX.LOGO_PULSE)

    ui.titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ui.titleText:SetPoint("LEFT", ui.logoTex, "RIGHT", 6, 0)
    self:TrackFont(ui.titleText, 15)

    ui.unreadPill = CreateFrame("Frame", nil, f, "BackdropTemplate")
    ui.unreadPill:SetSize(22, 16)
    ui.unreadPill:SetPoint("LEFT", ui.titleText, "RIGHT", 8, 0)
    ui.unreadPill:SetBackdrop(BACKDROP_DARK)
    ui.unreadPill:SetBackdropBorderColor(1, 1, 1, 0.2)
    ui.unreadPillText = ui.unreadPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.unreadPillText:SetPoint("CENTER", ui.unreadPill, "CENTER", 0, 0)
    ui.unreadPillText:SetTextColor(0.05, 0.06, 0.08)
    self:TrackFont(ui.unreadPillText, 10)
    ui.unreadPill:Hide()

    ui.closeBtn = self:CreateModernBtn(f, 22, 22, "X", function() f:Hide() end)
    ui.closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)

    ui.settingsBtn = self:CreateModernBtn(f, 68, 20, self:L("SETTINGS"), function()
        if CP.ToggleSettings then CP:ToggleSettings() end
    end)
    ui.settingsBtn:SetPoint("RIGHT", ui.closeBtn, "LEFT", -6, 0)

    ui.newBtn = self:CreateModernBtn(f, 62, 20, "+ " .. self:L("NEW_CHAT"), function()
        CP:ShowPrompt(CP:L("NEW_CHAT_PROMPT"), "", CP:L("START_CHAT"), function(name)
            CP:StartNewConversation(name)
        end)
    end)
    ui.newBtn:SetPoint("RIGHT", ui.settingsBtn, "LEFT", -6, 0)

    ui.btnFontInc = self:CreateModernBtn(f, 26, 20, "A+", function()
        CP:AdjustChatFontSize(1)
        if GameTooltip:IsOwned(ui.btnFontInc) then
            GameTooltip:SetText(string.format(CP:L("TIP_FONT_INC"), CP:GetChatFontSize()), 1, 1, 1)
        end
    end)
    ui.btnFontInc:SetPoint("RIGHT", ui.newBtn, "LEFT", -8, 0)
    ui.btnFontInc:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(string.format(CP:L("TIP_FONT_INC"), CP:GetChatFontSize()), 1, 1, 1)
        GameTooltip:Show()
    end)
    ui.btnFontInc:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    ui.btnFontDec = self:CreateModernBtn(f, 26, 20, "A-", function()
        CP:AdjustChatFontSize(-1)
        if GameTooltip:IsOwned(ui.btnFontDec) then
            GameTooltip:SetText(string.format(CP:L("TIP_FONT_DEC"), CP:GetChatFontSize()), 1, 1, 1)
        end
    end)
    ui.btnFontDec:SetPoint("RIGHT", ui.btnFontInc, "LEFT", -4, 0)
    ui.btnFontDec:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(string.format(CP:L("TIP_FONT_DEC"), CP:GetChatFontSize()), 1, 1, 1)
        GameTooltip:Show()
    end)
    ui.btnFontDec:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Message metadata toggles right on the main chat title bar: Cls [Icon/Text]  Lvl  Loc  J/L
    local function CreateTitleCheck(label, anchorTo, offsetX, hitRight, onClick, tipTitle, tipDesc)
        local cb = CreateFrame("CheckButton", nil, f, "BackdropTemplate")
        cb:SetSize(14, 14)
        cb:SetPoint("RIGHT", anchorTo, "LEFT", offsetX, 0)
        cb:SetBackdrop(BACKDROP_DARK)
        cb:SetBackdropColor(0.08, 0.09, 0.13, 0.95)
        cb:SetBackdropBorderColor(0.35, 0.40, 0.50, 0.85)
        cb.check = cb:CreateTexture(nil, "OVERLAY")
        cb.check:SetPoint("TOPLEFT", cb, "TOPLEFT", 2.5, -2.5)
        cb.check:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -2.5, 2.5)
        cb.check:SetColorTexture(0.22, 0.74, 0.97, 0.95)
        cb.lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.lbl:SetPoint("LEFT", cb, "RIGHT", 3, 0)
        cb.lbl:SetText(label)
        cb.lbl:SetTextColor(0.84, 0.88, 0.95)
        self:TrackFont(cb.lbl, 10)
        cb:SetHitRectInsets(0, -hitRight, -4, -4)
        cb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        cb:SetScript("OnClick", onClick)
        cb:SetScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:SetText(tipTitle, 1, 1, 1)
            GameTooltip:AddLine(tipDesc, 0.78, 0.84, 0.92, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return cb
    end

    ui.chkShowJoinLeave = CreateTitleCheck("J/L", ui.btnFontDec, -26, 22, function()
        if not SocialPulseDB then return end
        SocialPulseDB.showJoinLeave = not (SocialPulseDB.showJoinLeave ~= false)
        CP:RefreshUI()
        if CP.RefreshSettingsUI then CP:RefreshSettingsUI() end
    end, "Show Join / Leave Events", "Display member joined and left notices inside Party and Raid session history.")

    ui.chkShowLoc = CreateTitleCheck("Loc", ui.chkShowJoinLeave, -26, 22, function()
        if not SocialPulseDB then return end
        SocialPulseDB.showMsgLocation = not (SocialPulseDB.showMsgLocation ~= false)
        CP:RefreshUI()
        if CP.RefreshPopouts then CP:RefreshPopouts() end
    end, "Show Sender Location", "Display each person's zone at the time their message was sent (across Whispers, Guild, Party, Raid, and Pop-outs).")

    ui.chkShowLevel = CreateTitleCheck("Lvl", ui.chkShowLoc, -26, 22, function()
        if not SocialPulseDB then return end
        SocialPulseDB.showMsgLevel = not (SocialPulseDB.showMsgLevel ~= false)
        CP:RefreshUI()
        if CP.RefreshPopouts then CP:RefreshPopouts() end
    end, "Show Sender Level", "Display each person's level at the time their message was sent (when known via group, guild, friends, or Battle.net).")

    ui.btnClassStyle = self:CreateModernBtn(f, 30, 16, "Icon", function()
        if not SocialPulseDB then return end
        SocialPulseDB.msgClassStyle = (SocialPulseDB.msgClassStyle == "text") and "icon" or "text"
        CP:RefreshUI()
        if CP.RefreshPopouts then CP:RefreshPopouts() end
    end)
    ui.btnClassStyle:SetPoint("RIGHT", ui.chkShowLevel, "LEFT", -6, 0)
    self:TrackFont(ui.btnClassStyle.label, 9)
    AttachBtnTip(ui.btnClassStyle, "Class Display Style", function()
        local cur = (SocialPulseDB and SocialPulseDB.msgClassStyle == "text") and "Text" or "Icon"
        return "Currently showing class as " .. cur .. ". Click to toggle between class Icon and Text."
    end)

    ui.chkShowClass = CreateTitleCheck("Cls", ui.btnClassStyle, -24, 20, function(_, button)
        if not SocialPulseDB then return end
        if button == "RightButton" then
            SocialPulseDB.msgClassStyle = (SocialPulseDB.msgClassStyle == "text") and "icon" or "text"
        else
            SocialPulseDB.showMsgClass = not (SocialPulseDB.showMsgClass ~= false)
        end
        CP:RefreshUI()
        if CP.RefreshPopouts then CP:RefreshPopouts() end
    end, "Show Sender Class", "Display each person's class at the time their message was sent. Click Icon/Text (or Right-Click) to switch between icon and text.")

    -- Glowing neon divider beneath title bar
    ui.topDivider = self:CreateGlowDivider(f)
    ui.topDivider:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -32)
    ui.topDivider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -32)

    -- Left Sidebar
    ui.sidebarFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
    ui.sidebarFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -38)
    ui.sidebarFrame:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 42)
    ui.sidebarFrame:SetWidth(212)
    ui.sidebarFrame:SetBackdrop(BACKDROP_DARK)
    ui.sidebarFrame:EnableMouseWheel(true)
    ui.sidebarFrame:SetScript("OnMouseWheel", function(_, delta)
        ui.convScrollOffset = ui.convScrollOffset - delta
        CP:RefreshUI()
    end)

    -- Search box + clear button
    ui.searchBox = CreateFrame("EditBox", nil, ui.sidebarFrame, "BackdropTemplate")
    ui.searchBox:SetSize(198, 24)
    ui.searchBox:SetPoint("TOP", ui.sidebarFrame, "TOP", 0, -6)
    self:RegisterThemedInput(ui.searchBox)
    ui.searchBox:SetFontObject("GameFontHighlightSmall")
    ui.searchBox:SetTextInsets(8, 22, 0, 0)
    ui.searchBox:SetAutoFocus(false)
    ui.searchBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:SetText("")
        selfBox:ClearFocus()
    end)
    ui.searchBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        CP.searchQuery = txt
        ui.searchPlaceholder:SetShown(txt == "")
        if ui.searchClearBtn then ui.searchClearBtn:SetShown(txt ~= "") end
        ui.convScrollOffset = 0
        CP:RefreshUI()
    end)

    ui.searchPlaceholder = ui.searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.searchPlaceholder:SetPoint("LEFT", ui.searchBox, "LEFT", 8, 0)
    ui.searchPlaceholder:SetTextColor(0.50, 0.55, 0.64)
    self:TrackFont(ui.searchPlaceholder, 10)

    ui.searchClearBtn = CreateFrame("Button", nil, ui.searchBox)
    ui.searchClearBtn:SetSize(16, 16)
    ui.searchClearBtn:SetPoint("RIGHT", ui.searchBox, "RIGHT", -5, 0)
    ui.searchClearBtn.label = ui.searchClearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.searchClearBtn.label:SetPoint("CENTER", ui.searchClearBtn, "CENTER", 0, 0)
    ui.searchClearBtn.label:SetText("x")
    ui.searchClearBtn.label:SetTextColor(0.65, 0.72, 0.82)
    self:TrackFont(ui.searchClearBtn.label, 10)
    ui.searchClearBtn:SetScript("OnEnter", function(sb) sb.label:SetTextColor(1, 1, 1) end)
    ui.searchClearBtn:SetScript("OnLeave", function(sb) sb.label:SetTextColor(0.65, 0.72, 0.82) end)
    ui.searchClearBtn:SetScript("OnClick", function()
        ui.searchBox:SetText("")
        ui.searchBox:ClearFocus()
    end)
    ui.searchClearBtn:Hide()

    -- Smart Folder Tabs (2 rows: 3 + 2 compact pills)
    local tabsSpec = {
        { id = "all",      w = 63, x = 7,   y = -36 },
        { id = "unread",   w = 65, x = 73,  y = -36 },
        { id = "pinned",   w = 64, x = 141, y = -36 },
        { id = "friends",  w = 97, x = 7,   y = -58 },
        { id = "requests", w = 98, x = 107, y = -58 },
    }
    for _, spec in ipairs(tabsSpec) do
        local tb = self:CreateModernBtn(ui.sidebarFrame, spec.w, 19, "", function()
            CP.activeTab = spec.id
            ui.convScrollOffset = 0
            CP:RefreshUI()
        end)
        tb._cpTab = spec.id
        tb:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", spec.x, spec.y)
        self:TrackFont(tb.label, 10)
        table.insert(ui.tabButtons, tb)
    end

    -- Party / Raid Character Scope Pills (shown in Party & Raid sidebar)
    ui.btnScopeChar = self:CreateModernBtn(ui.sidebarFrame, 97, 19, "This Char", function()
        if SocialPulseDB then SocialPulseDB.sessionCharScope = "char" end
        ui.convScrollOffset = 0
        CP:RefreshUI()
    end)
    ui.btnScopeChar:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", 7, -36)
    self:TrackFont(ui.btnScopeChar.label, 10)
    AttachBtnTip(ui.btnScopeChar, "This Character Only", "Show only Party/Raid sessions played on your currently loaded character.")
    ui.btnScopeChar:Hide()

    ui.btnScopeAll = self:CreateModernBtn(ui.sidebarFrame, 98, 19, "All Chars", function()
        if SocialPulseDB then SocialPulseDB.sessionCharScope = "all" end
        ui.convScrollOffset = 0
        CP:RefreshUI()
    end)
    ui.btnScopeAll:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", 107, -36)
    self:TrackFont(ui.btnScopeAll.label, 10)
    AttachBtnTip(ui.btnScopeAll, "All Characters", "Show Party/Raid sessions across all characters on your account.")
    ui.btnScopeAll:Hide()

    -- Subtle vertical glass separator between sidebar and chat pane
    ui.vertDivider = f:CreateTexture(nil, "ARTWORK")
    ui.vertDivider:SetWidth(1)
    ui.vertDivider:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPRIGHT", 6, -4)
    ui.vertDivider:SetPoint("BOTTOMLEFT", ui.sidebarFrame, "BOTTOMRIGHT", 6, 4)
    ui.vertDivider:SetColorTexture(0.85, 0.92, 1.00, 0.14)

    -- Conversation List Rows (44px rounded class-tinted glass cards with circular avatar)
    for i = 1, ui.MAX_CONV_POOL do
        local row = CreateFrame("Button", nil, ui.sidebarFrame)
        row:SetSize(202, 44)
        row:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPLEFT", 4, -84 - (i - 1) * 48)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        row.avatar = self:CreateClassAvatar(row, 30)
        row.avatar:SetPoint("LEFT", row, "LEFT", 7, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("TOPLEFT", row.avatar, "TOPRIGHT", 8, -1)
        row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -40, -7)
        row.name:SetJustifyH("LEFT")
        CP:TrackFont(row.name, 11)

        row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.time:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -7)
        row.time:SetTextColor(0.58, 0.64, 0.74)
        CP:TrackFont(row.time, 9)

        row.preview = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.preview:SetPoint("BOTTOMLEFT", row.avatar, "BOTTOMRIGHT", 8, 1)
        row.preview:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -44, 7)
        row.preview:SetJustifyH("LEFT")
        row.preview:SetTextColor(0.76, 0.80, 0.88)
        CP:TrackFont(row.preview, 9)

        row.delBtn = CreateFrame("Button", nil, row)
        row.delBtn:SetSize(14, 14)
        row.delBtn:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 6)
        row.delBtn.label = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.delBtn.label:SetPoint("CENTER", row.delBtn, "CENTER", 0, 0)
        row.delBtn.label:SetText("x")
        row.delBtn.label:SetTextColor(0.58, 0.64, 0.74)
        CP:TrackFont(row.delBtn.label, 10)
        row.delBtn:SetScript("OnEnter", function(selfBtn)
            selfBtn.label:SetTextColor(1, 0.38, 0.40)
        end)
        row.delBtn:SetScript("OnLeave", function(selfBtn)
            selfBtn.label:SetTextColor(0.58, 0.64, 0.74)
        end)
        row.delBtn:SetScript("OnClick", function()
            if row._cpSessionId and row._cpSessionChan then
                CP:DeleteSession(row._cpSessionChan, row._cpSessionId)
            elseif row._cpKey then
                CP:DeleteConversation(row._cpKey)
            end
        end)

        row.badge = CreateFrame("Frame", nil, row)
        row.badge:SetSize(18, 18)
        row.badge:SetPoint("RIGHT", row.delBtn, "LEFT", -4, 1)
        row.badgeBg = row.badge:CreateTexture(nil, "BACKGROUND")
        row.badgeBg:SetAllPoints(row.badge)
        row.badgeBg:SetTexture(self.TEX.CIRCLE_DOT)
        row.badgeText = row.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.badgeText:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
        row.badgeText:SetTextColor(0.04, 0.07, 0.11)
        CP:TrackFont(row.badgeText, 9)
        row.badge:Hide()

        row:SetScript("OnClick", function(selfRow, btn)
            if selfRow._cpSessionId and selfRow._cpSessionChan then
                if btn == "RightButton" then
                    CP:TogglePinSession(selfRow._cpSessionChan, selfRow._cpSessionId)
                else
                    CP:SelectSession(selfRow._cpSessionChan, selfRow._cpSessionId)
                end
                return
            end
            if not selfRow._cpKey then return end
            if btn == "RightButton" then
                CP:TogglePin(selfRow._cpKey)
            else
                CP:SelectConversation(selfRow._cpKey)
            end
        end)

        row:Hide()
        ui.convRows[i] = row
    end

    ui.sidebarFrame.emptyText = ui.sidebarFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.sidebarFrame.emptyText:SetPoint("CENTER", ui.sidebarFrame, "CENTER", 0, -24)
    ui.sidebarFrame.emptyText:SetWidth(180)
    ui.sidebarFrame.emptyText:SetJustifyH("CENTER")
    ui.sidebarFrame.emptyText:SetTextColor(0.55, 0.60, 0.70)
    self:TrackFont(ui.sidebarFrame.emptyText, 10)

    -- Right Chat Pane
    ui.chatPane = CreateFrame("Frame", nil, f)
    ui.chatPane:SetPoint("TOPLEFT", ui.sidebarFrame, "TOPRIGHT", 14, 0)
    ui.chatPane:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 42)

    -- Live Player Context Header (compact 2-row responsive layout)
    ui.headerBar = CreateFrame("Frame", nil, ui.chatPane, "BackdropTemplate")
    ui.headerBar:SetPoint("TOPLEFT", ui.chatPane, "TOPLEFT", 0, 0)
    ui.headerBar:SetPoint("TOPRIGHT", ui.chatPane, "TOPRIGHT", 0, 0)
    ui.headerBar:SetHeight(66)

    ui.headerAvatar = self:CreateClassAvatar(ui.headerBar, 30)
    ui.headerAvatar:SetPoint("TOPLEFT", ui.headerBar, "TOPLEFT", 9, -6)

    ui.headerName = ui.headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ui.headerName:SetPoint("TOPLEFT", ui.headerAvatar, "TOPRIGHT", 9, -1)
    ui.headerName:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -9)
    ui.headerName:SetJustifyH("LEFT")
    self:TrackFont(ui.headerName, 13)

    ui.headerMeta = ui.headerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.headerMeta:SetPoint("TOPLEFT", ui.headerName, "BOTTOMLEFT", 0, -2)
    ui.headerMeta:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -26)
    ui.headerMeta:SetJustifyH("LEFT")
    ui.headerMeta:SetTextColor(0.76, 0.82, 0.90)
    self:TrackFont(ui.headerMeta, 10)

    ui.headerNote = ui.headerBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.headerNote:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -10, -9)
    ui.headerNote:SetJustifyH("RIGHT")
    ui.headerNote:SetTextColor(0.95, 0.85, 0.45)
    self:TrackFont(ui.headerNote, 9)
    ui.headerNote:Hide()

    -- Channel Search Box (shown in Guild / Party / Raid header)
    ui.chanSearchBox = CreateFrame("EditBox", nil, ui.headerBar, "BackdropTemplate")
    ui.chanSearchBox:SetSize(134, 22)
    ui.chanSearchBox:SetPoint("RIGHT", ui.headerBar, "RIGHT", -132, 0)
    self:RegisterThemedInput(ui.chanSearchBox)
    ui.chanSearchBox:SetFontObject("GameFontHighlightSmall")
    ui.chanSearchBox:SetTextInsets(8, 20, 0, 0)
    ui.chanSearchBox:SetAutoFocus(false)
    ui.chanSearchBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:SetText("")
        selfBox:ClearFocus()
    end)
    ui.chanSearchBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        CP.channelSearchQuery = txt
        if ui.chanSearchPlaceholder then ui.chanSearchPlaceholder:SetShown(txt == "") end
        if ui.chanSearchClearBtn then ui.chanSearchClearBtn:SetShown(txt ~= "") end
        CP:RefreshUI()
    end)
    ui.chanSearchBox:Hide()

    ui.chanSearchPlaceholder = ui.chanSearchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.chanSearchPlaceholder:SetPoint("LEFT", ui.chanSearchBox, "LEFT", 8, 0)
    ui.chanSearchPlaceholder:SetTextColor(0.50, 0.55, 0.64)
    self:TrackFont(ui.chanSearchPlaceholder, 9)

    ui.chanSearchClearBtn = CreateFrame("Button", nil, ui.chanSearchBox)
    ui.chanSearchClearBtn:SetSize(14, 14)
    ui.chanSearchClearBtn:SetPoint("RIGHT", ui.chanSearchBox, "RIGHT", -4, 0)
    ui.chanSearchClearBtn.label = ui.chanSearchClearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.chanSearchClearBtn.label:SetPoint("CENTER", ui.chanSearchClearBtn, "CENTER", 0, 0)
    ui.chanSearchClearBtn.label:SetText("x")
    ui.chanSearchClearBtn.label:SetTextColor(0.65, 0.72, 0.82)
    self:TrackFont(ui.chanSearchClearBtn.label, 9)
    ui.chanSearchClearBtn:SetScript("OnClick", function()
        ui.chanSearchBox:SetText("")
        ui.chanSearchBox:ClearFocus()
    end)
    ui.chanSearchClearBtn:Hide()

    -- Guild History Switcher (shown in Guild header when multiple guilds are saved)
    ui.btnGuildSwitch = self:CreateModernBtn(ui.headerBar, 128, 22, "Guild", function()
        CP:CycleGuildHistory()
    end)
    ui.btnGuildSwitch:SetPoint("RIGHT", ui.chanSearchBox, "LEFT", -6, 0)
    self:TrackFont(ui.btnGuildSwitch.label, 10)
    AttachBtnTip(ui.btnGuildSwitch, "Switch Guild History", function()
        local list = CP:GetGuildHistoryList()
        local names = {}
        for _, gb in ipairs(list) do
            names[#names + 1] = "<" .. (gb.guildName or gb.guildKey) .. "> (" .. tostring(#(gb.messages or {})) .. ")"
        end
        return "Click to cycle saved guild histories (shared by alts in the same guild, separate across different guilds).\n\nSaved: " .. table.concat(names, ", ")
    end)
    ui.btnGuildSwitch:Hide()

    -- Context Action Buttons cleanly placed on the second row (never overlaps player name!)
    ui.btnInvite = self:CreateModernBtn(ui.headerBar, 48, 19, self:L("INVITE"), function()
        CP:InviteContact(CP.activeKey)
    end)
    ui.btnInvite:SetPoint("BOTTOMLEFT", ui.headerBar, "BOTTOMLEFT", 8, 7)
    AttachBtnTip(ui.btnInvite, "Invite to Group", "Send a party invite to this player.")

    ui.btnWho = self:CreateModernBtn(ui.headerBar, 44, 19, self:L("WHO"), function()
        CP:WhoContact(CP.activeKey)
    end)
    ui.btnWho:SetPoint("LEFT", ui.btnInvite, "RIGHT", 5, 0)
    AttachBtnTip(ui.btnWho,
        function()
            local c = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
            return (c and c.isBNet) and "Known Characters" or "Who Lookup"
        end,
        function()
            local c = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
            if c and c.isBNet then
                return "View all tracked WoW characters, levels, and last known locations for this Battle.net friend."
            end
            return "Query the server (/who) for this player's level, class, guild, and current zone."
        end
    )

    ui.btnTrade = self:CreateModernBtn(ui.headerBar, 48, 19, self:L("TRADE"), function()
        CP:TradeContact(CP.activeKey)
    end)
    ui.btnTrade:SetPoint("LEFT", ui.btnWho, "RIGHT", 5, 0)
    AttachBtnTip(ui.btnTrade, "Trade", "Initiate trade with this character if they are nearby (in-game characters only).")

    ui.btnPin = self:CreateModernBtn(ui.headerBar, 52, 19, self:L("PIN"), function()
        if CP.activeChannel == "party" or CP.activeChannel == "raid" then
            local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
            if sid then CP:TogglePinSession(CP.activeChannel, sid) end
        else
            CP:TogglePin(CP.activeKey)
        end
    end)
    ui.btnPin:SetPoint("LEFT", ui.btnTrade, "RIGHT", 5, 0)
    AttachBtnTip(ui.btnPin,
        function()
            if CP.activeChannel == "party" or CP.activeChannel == "raid" then
                local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
                local s = sid and CP:GetSessionById(CP.activeChannel, sid)
                return (s and s.pinned) and "Unpin Session" or "Pin Session"
            end
            local c = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
            return (c and c.pinned) and "Unpin Conversation" or "Pin Conversation"
        end,
        "Keeps this chat pinned at the top of your sidebar and protects it from auto-prune and session caps."
    )

    ui.btnMute = self:CreateModernBtn(ui.headerBar, 50, 19, self:L("MUTE"), function()
        CP:ToggleMute(CP.activeKey)
    end)
    ui.btnMute:SetPoint("LEFT", ui.btnPin, "RIGHT", 5, 0)
    AttachBtnTip(ui.btnMute,
        function()
            local c = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
            return (c and c.muted) and "Unmute Alerts" or "Mute Alerts"
        end,
        "Silences sounds, popups, and unread badges for this person without /ignoring them. Messages are still logged."
    )

    ui.btnNote = self:CreateModernBtn(ui.headerBar, 42, 19, self:L("NOTE"), function()
        if CP.activeChannel == "party" or CP.activeChannel == "raid" then
            local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
            local sess = sid and CP:GetSessionById(CP.activeChannel, sid)
            if not sess then return end
            CP:ShowPrompt("Note for " .. CP:GetSessionDisplayTitle(sess) .. ":", sess.note or "", CP:L("SAVE"), function(val)
                CP:SetSessionNote(CP.activeChannel, sid, val)
            end)
            return
        end
        local conv = CP.activeKey and SocialPulseDB.conversations[CP.activeKey]
        if not conv then return end
        CP:ShowPrompt(string.format(CP:L("NOTE_PROMPT"), conv.shortName), conv.note or "", CP:L("SAVE"), function(val)
            conv.note = val or ""
            CP:RefreshUI()
        end)
    end)
    ui.btnNote:SetPoint("LEFT", ui.btnMute, "RIGHT", 5, 0)
    AttachBtnTip(ui.btnNote,
        function()
            return (CP.activeChannel == "party" or CP.activeChannel == "raid") and "Session Note" or "Player Note"
        end,
        "Add or edit a personal note displayed in this conversation's header (searchable in the sidebar)."
    )

    ui.btnRename = self:CreateModernBtn(ui.headerBar, 54, 19, "Rename", function()
        if CP.activeChannel ~= "party" and CP.activeChannel ~= "raid" then return end
        local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
        local sess = sid and CP:GetSessionById(CP.activeChannel, sid)
        if not sess then return end
        CP:ShowPrompt("Rename session (leave blank to reset to zone):", sess.customName or "", CP:L("SAVE"), function(val)
            CP:RenameSession(CP.activeChannel, sid, val)
        end)
    end)
    ui.btnRename:SetPoint("BOTTOMLEFT", ui.headerBar, "BOTTOMLEFT", 8, 7)
    AttachBtnTip(ui.btnRename, "Rename Session", "Set a custom title for this party/raid session (leave empty to revert to the zone name).")
    ui.btnRename:Hide()

    -- Row 1 Top-Right utility buttons (Pop-out | Copy | Clear)
    ui.btnClear = self:CreateModernBtn(ui.headerBar, 56, 19, self:L("CLEAR_CHAT"), function()
        if CP.activeChannel == "whisper" then
            CP:ClearConversation(CP.activeKey)
        elseif CP.activeChannel == "party" or CP.activeChannel == "raid" then
            local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
            if sid then CP:ClearSession(CP.activeChannel, sid) end
        else
            CP:ClearChannel(CP.activeChannel)
        end
    end)
    ui.btnClear:SetPoint("TOPRIGHT", ui.headerBar, "TOPRIGHT", -8, -7)
    ui.btnClear:SetFrameLevel(ui.headerBar:GetFrameLevel() + 5)
    AttachBtnTip(ui.btnClear, "Clear History", "Clears all saved messages from this conversation.")

    ui.btnCopyLog = self:CreateModernBtn(ui.headerBar, 54, 19, self:L("COPY_LOG"), function()
        if CP.activeChannel == "whisper" then
            local conv = CP.activeKey and SocialPulseDB.conversations[CP.activeKey]
            if not conv then return end
            local log = CP:FormatConversationExport(CP.activeKey)
            CP:ShowCopyPopup(log, CP:L("EXPORT_TITLE") .. " (" .. (conv.shortName or conv.name) .. ")", true)
        elseif CP.activeChannel == "party" or CP.activeChannel == "raid" then
            local sid = CP.activeSessionId and CP.activeSessionId[CP.activeChannel]
            local sess = sid and CP:GetSessionById(CP.activeChannel, sid)
            if not sess then return end
            local log = CP:FormatSessionExport(CP.activeChannel, sid)
            CP:ShowCopyPopup(log, CP:L("EXPORT_TITLE") .. " (" .. CP:GetSessionDisplayTitle(sess) .. ")", true)
        else
            local meta = CP.CHANNEL_META[CP.activeChannel]
            local log = CP:FormatChannelExport(CP.activeChannel)
            local title = meta and CP:L(meta.lkey) or CP.activeChannel
            if CP.activeChannel == "guild" then
                local b = CP:GetActiveGuildBucket()
                if b and b.guildName and b.guildName ~= "" then title = "<" .. b.guildName .. ">" end
            end
            CP:ShowCopyPopup(log, CP:L("EXPORT_TITLE") .. " (" .. title .. ")", true)
        end
    end)
    ui.btnCopyLog:SetPoint("RIGHT", ui.btnClear, "LEFT", -4, 0)
    ui.btnCopyLog:SetFrameLevel(ui.headerBar:GetFrameLevel() + 5)
    AttachBtnTip(ui.btnCopyLog, "Copy Chat Log", "Open a selectable copy of this conversation's message history.")

    ui.btnPopout = self:CreateModernBtn(ui.headerBar, 40, 19, self:L("POPOUT_BTN"), function()
        if CP.activeKey then
            local k = CP.activeKey
            if ui.mainFrame then ui.mainFrame:Hide() end
            CP:PopOutConversation(k, true)
        end
    end)
    ui.btnPopout:SetPoint("RIGHT", ui.btnCopyLog, "LEFT", -4, 0)
    ui.btnPopout:SetFrameLevel(ui.headerBar:GetFrameLevel() + 5)
    ui.btnPopout:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_POPOUT"), 1, 1, 1)
        GameTooltip:Show()
    end)
    ui.btnPopout:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- Right-click player name/avatar in main header for quick player menu (stops cleanly left of Pop-out button!)
    ui.headerClickBtn = CreateFrame("Button", nil, ui.headerBar)
    ui.headerClickBtn:SetPoint("TOPLEFT", ui.headerAvatar, "TOPLEFT", -2, 2)
    ui.headerClickBtn:SetPoint("RIGHT", ui.btnPopout, "LEFT", -6, 0)
    ui.headerClickBtn:SetPoint("BOTTOM", ui.headerAvatar, "BOTTOM", 0, -2)
    ui.headerClickBtn:SetFrameLevel(ui.headerBar:GetFrameLevel() + 1)
    ui.headerClickBtn:RegisterForClicks("RightButtonUp")
    ui.headerClickBtn:SetScript("OnEnter", function(selfBtn)
        local conv = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
        if not conv or conv.isBNet or conv.isTest then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(conv.shortName or conv.name, 1, 1, 1)
        GameTooltip:AddLine(CP:L("TIP_RIGHT_CLICK_MENU"), 0.72, 0.78, 0.88)
        GameTooltip:Show()
    end)
    ui.headerClickBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ui.headerClickBtn:SetScript("OnClick", function(_, button)
        if button ~= "RightButton" then return end
        local conv = CP.activeKey and SocialPulseDB and SocialPulseDB.conversations[CP.activeKey]
        if conv and not conv.isBNet and not conv.isTest then
            GameTooltip:Hide()
            CP:ShowPlayerMenu(conv.name, conv.shortName or conv.name, true)
        end
    end)

    -- High-Visibility Request Action Banner (shown only for unaccepted unknown senders)
    ui.requestBar = CreateFrame("Frame", nil, ui.chatPane, "BackdropTemplate")
    ui.requestBar:SetPoint("TOPLEFT", ui.headerBar, "BOTTOMLEFT", 0, -5)
    ui.requestBar:SetPoint("TOPRIGHT", ui.headerBar, "BOTTOMRIGHT", 0, -5)
    ui.requestBar:SetHeight(52)
    self:ApplyCardSkin(ui.requestBar, 0.24, 0.15, 0.04, 0.94, 0.98, 0.72, 0.18, 0.92)
    ui.requestBar:Hide()

    ui.reqAccentBar = ui.requestBar:CreateTexture(nil, "OVERLAY")
    ui.reqAccentBar:SetWidth(4)
    ui.reqAccentBar:SetPoint("TOPLEFT", ui.requestBar, "TOPLEFT", 2, -4)
    ui.reqAccentBar:SetPoint("BOTTOMLEFT", ui.requestBar, "BOTTOMLEFT", 2, 4)
    ui.reqAccentBar:SetColorTexture(0.98, 0.74, 0.18, 1.0)

    ui.btnBlockReq = self:CreateModernBtn(ui.requestBar, 72, 22, self:L("BLOCK_REQ"), function()
        CP:IgnoreContact(CP.activeKey)
    end)
    ui.btnBlockReq._cpSemantic = "danger"
    ui.btnBlockReq:SetPoint("RIGHT", ui.requestBar, "RIGHT", -8, 0)
    self:StyleButton(ui.btnBlockReq, false)
    ui.btnBlockReq:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_BLOCK_REQ"), 1, 0.65, 0.65)
        GameTooltip:Show()
    end)
    ui.btnBlockReq:HookScript("OnLeave", function() GameTooltip:Hide() end)

    ui.btnAcceptReq = self:CreateModernBtn(ui.requestBar, 74, 22, self:L("ACCEPT_REQ"), function()
        CP:AcceptRequest(CP.activeKey)
    end)
    ui.btnAcceptReq._cpSemantic = "accept"
    ui.btnAcceptReq:SetPoint("RIGHT", ui.btnBlockReq, "LEFT", -6, 0)
    self:StyleButton(ui.btnAcceptReq, false)
    ui.btnAcceptReq:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_ACCEPT_REQ"), 0.55, 1, 0.72)
        GameTooltip:Show()
    end)
    ui.btnAcceptReq:HookScript("OnLeave", function() GameTooltip:Hide() end)

    ui.reqTitleText = ui.requestBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ui.reqTitleText:SetPoint("TOPLEFT", ui.requestBar, "TOPLEFT", 12, -7)
    ui.reqTitleText:SetPoint("TOPRIGHT", ui.btnAcceptReq, "TOPLEFT", -8, -7)
    ui.reqTitleText:SetJustifyH("LEFT")
    ui.reqTitleText:SetWordWrap(false)
    ui.reqTitleText:SetTextColor(1.0, 0.90, 0.55)
    self:TrackFont(ui.reqTitleText, 11)

    ui.reqDescText = ui.requestBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.reqDescText:SetPoint("TOPLEFT", ui.reqTitleText, "BOTTOMLEFT", 0, -2)
    ui.reqDescText:SetPoint("BOTTOMRIGHT", ui.btnAcceptReq, "BOTTOMLEFT", -8, 5)
    ui.reqDescText:SetJustifyH("LEFT")
    ui.reqDescText:SetJustifyV("TOP")
    ui.reqDescText:SetWordWrap(true)
    ui.reqDescText:SetTextColor(0.92, 0.90, 0.84)
    self:TrackFont(ui.reqDescText, 9)

    -- Unified Full-Capsule Input Bar with Live Char Counter & Send pill
    ui.inputWrap = CreateFrame("Frame", nil, ui.chatPane)
    ui.inputWrap:SetHeight(32)
    ui.inputWrap:SetPoint("BOTTOMLEFT", ui.chatPane, "BOTTOMLEFT", 0, 0)
    ui.inputWrap:SetPoint("BOTTOMRIGHT", ui.chatPane, "BOTTOMRIGHT", 0, 0)

    ui.sendBtn = self:CreateModernBtn(ui.inputWrap, 64, 24, self:L("SEND"), function()
        local txt = ui.inputBox:GetText()
        ui.historyIdx = nil
        ui.historyDraft = ""
        ui.msgPinnedToBottom = true
        if CP.activeChannel == "whisper" then
            if not CP.activeKey then return end
            ui.inputBox:SetText("")
            CP:SendMessageTo(CP.activeKey, txt)
        else
            if not CP:IsChannelAvailable(CP.activeChannel) then return end
            ui.inputBox:SetText("")
            CP:SendChannelMessage(CP.activeChannel, txt)
        end
    end)
    ui.sendBtn._cpPrimary = true
    ui.sendBtn:SetPoint("RIGHT", ui.inputWrap, "RIGHT", -4, 0)

    ui.charCountWrap = CreateFrame("Frame", nil, ui.inputWrap)
    ui.charCountWrap:SetSize(46, 22)
    ui.charCountWrap:SetPoint("RIGHT", ui.sendBtn, "LEFT", -3, 0)
    ui.charCountWrap:EnableMouse(true)
    ui.charCountWrap:SetScript("OnEnter", function(selfW)
        if (selfW._cpParts or 1) > 1 then
            GameTooltip:SetOwner(selfW, "ANCHOR_TOP")
            GameTooltip:SetText(string.format(CP:L("TIP_CHAR_SPLIT"), selfW._cpParts), 0.38, 0.78, 0.98, 1, true)
            GameTooltip:Show()
        end
    end)
    ui.charCountWrap:SetScript("OnLeave", function() GameTooltip:Hide() end)

    ui.charCountText = ui.charCountWrap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.charCountText:SetAllPoints(ui.charCountWrap)
    ui.charCountText:SetJustifyH("RIGHT")
    self:TrackFont(ui.charCountText, 9)

    ui.inputBox = CreateFrame("EditBox", "SocialPulseInputBox", ui.inputWrap)
    ui.inputBox:SetHeight(26)
    ui.inputBox:SetPoint("LEFT", ui.inputWrap, "LEFT", 8, 0)
    ui.inputBox:SetPoint("RIGHT", ui.charCountWrap, "LEFT", -4, 0)
    ui.inputBox:SetFontObject("GameFontHighlightSmall")
    ui.inputBox:SetTextInsets(4, 4, 0, 0)
    ui.inputBox:SetMaxLetters(1000)
    ui.inputBox:SetAutoFocus(false)
    if ui.inputBox.SetAltArrowKeyMode then
        ui.inputBox:SetAltArrowKeyMode(false)
    end
    ui.inputBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
    ui.inputBox:SetScript("OnEnterPressed", function(selfBox)
        local txt = selfBox:GetText()
        ui.historyIdx = nil
        ui.historyDraft = ""
        ui.msgPinnedToBottom = true
        if CP.activeChannel == "whisper" then
            if not CP.activeKey then return end
            selfBox:SetText("")
            CP:SendMessageTo(CP.activeKey, txt)
        else
            if not CP:IsChannelAvailable(CP.activeChannel) then return end
            selfBox:SetText("")
            CP:SendChannelMessage(CP.activeChannel, txt)
        end
    end)
    ui.inputBox:SetScript("OnKeyDown", function(selfBox, key)
        if key ~= "UP" and key ~= "DOWN" then return end
        local hist = CP.sentHistory
        if not hist or #hist == 0 then return end
        if key == "UP" then
            if ui.historyIdx == nil then
                ui.historyDraft = selfBox:GetText() or ""
                ui.historyIdx = #hist
            elseif ui.historyIdx > 1 then
                ui.historyIdx = ui.historyIdx - 1
            end
            ui.isNavigatingHistory = true
            selfBox:SetText(hist[ui.historyIdx] or "")
            selfBox:SetCursorPosition(#(hist[ui.historyIdx] or ""))
            ui.isNavigatingHistory = false
        elseif key == "DOWN" then
            if ui.historyIdx == nil then return end
            ui.isNavigatingHistory = true
            if ui.historyIdx < #hist then
                ui.historyIdx = ui.historyIdx + 1
                selfBox:SetText(hist[ui.historyIdx] or "")
                selfBox:SetCursorPosition(#(hist[ui.historyIdx] or ""))
            else
                ui.historyIdx = nil
                selfBox:SetText(ui.historyDraft or "")
                selfBox:SetCursorPosition(#(ui.historyDraft or ""))
            end
            ui.isNavigatingHistory = false
        end
    end)
    ui.inputBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        ui.inputPlaceholder:SetShown(txt == "")
        if not ui.isNavigatingHistory then
            ui.historyIdx = nil
        end
        local limit = 255
        if CP.activeChannel == "whisper" then
            if CP.activeKey and SocialPulseDB.conversations[CP.activeKey] then
                SocialPulseDB.conversations[CP.activeKey].draft = txt
                if SocialPulseDB.conversations[CP.activeKey].isBNet then
                    limit = 500
                end
            end
        elseif CP.activeChannel == "guild" then
            local b = CP:GetActiveGuildBucket()
            if b then b.draft = txt end
        elseif CP.channels[CP.activeChannel] then
            CP.channels[CP.activeChannel].draft = txt
        end
        UpdateCharCounterDisplay(txt, ui.charCountText, ui.charCountWrap, limit)
    end)

    ui.inputPlaceholder = ui.inputBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.inputPlaceholder:SetPoint("LEFT", ui.inputBox, "LEFT", 4, 0)
    ui.inputPlaceholder:SetTextColor(0.48, 0.54, 0.64)
    self:TrackFont(ui.inputPlaceholder, 10)

    -- Shift-click Item/Spell/Quest/Profession link insertion into SocialPulse main, toast, or pop-out input boxes
    -- Supports Classic Era, WoW Forever (1.60.1), and Retail (11.x / 12.x ChatFrameUtil.InsertLink)
    local lastInsertedLink, lastInsertedTime = nil, 0
    function CP:GetFocusedInputBox()
        local kb = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or nil
        if ui.inputBox and (ui.inputBox:HasFocus() or kb == ui.inputBox) then
            return ui.inputBox
        end
        if CP.toastReplyBox and (CP.toastReplyBox:HasFocus() or kb == CP.toastReplyBox) then
            return CP.toastReplyBox
        end
        for _, pf in pairs(ui.popoutFrames) do
            if pf and pf:IsShown() and pf.inputBox and (pf.inputBox:HasFocus() or kb == pf.inputBox) then
                return pf.inputBox
            end
        end
        return nil
    end

    function CP:TryInsertLinkIntoFocusedBox(link)
        if not link or (CP.IsSecret and CP.IsSecret(link)) then return false end
        local str = tostring(link)
        if str == "" then return false end

        local box = self:GetFocusedInputBox()
        if not box then return false end

        -- Deduplicate if multiple Blizzard hooks fire for the exact same Shift+Click
        local now = GetTime and GetTime() or 0
        if str == lastInsertedLink and (now - lastInsertedTime) < 0.08 then
            return true
        end
        lastInsertedLink = str
        lastInsertedTime = now

        box:Insert(str)

        -- Prevent Blizzard's StackSplitFrame from popping up over stacked bag items when linking into SocialPulse
        if StackSplitFrame then
            if StackSplitFrame:IsShown() then
                pcall(StackSplitFrame.Hide, StackSplitFrame)
            elseif C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if StackSplitFrame and StackSplitFrame:IsShown() then
                        pcall(StackSplitFrame.Hide, StackSplitFrame)
                    end
                end)
            end
        end
        return true
    end

    if hooksecurefunc and not CP._linkHooked then
        CP._linkHooked = true
        if ChatFrameUtil and ChatFrameUtil.InsertLink then
            hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
                CP:TryInsertLinkIntoFocusedBox(link)
            end)
        end
        if ChatEdit_InsertLink then
            hooksecurefunc("ChatEdit_InsertLink", function(link)
                CP:TryInsertLinkIntoFocusedBox(link)
            end)
        end
        if HandleModifiedItemClick then
            hooksecurefunc("HandleModifiedItemClick", function(link)
                if IsModifiedClick and IsModifiedClick("CHATLINK") then
                    CP:TryInsertLinkIntoFocusedBox(link)
                end
            end)
        end
        if SetItemRef then
            hooksecurefunc("SetItemRef", function(link, text)
                if IsModifiedClick and IsModifiedClick("CHATLINK") then
                    CP:TryInsertLinkIntoFocusedBox(text or link)
                end
            end)
        end
    end

    -- Message Scroll Frame + Sleek Modern Vertical Scrollbar
    ui.msgScroll = CreateFrame("ScrollFrame", "SocialPulseMsgScroll", ui.chatPane, "BackdropTemplate")
    ui.msgScroll:SetPoint("TOPLEFT", ui.headerBar, "BOTTOMLEFT", 0, -6)
    ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -10, 8)
    ui.msgScroll:EnableMouseWheel(true)
    ui.msgScroll:SetScript("OnMouseWheel", function(selfScroll, delta)
        local cur = selfScroll:GetVerticalScroll()
        local maxS = math.max(0, ui.msgContent:GetHeight() - selfScroll:GetHeight())
        local nxt = math.max(0, math.min(maxS, cur - delta * 36))
        selfScroll:SetVerticalScroll(nxt)
        if ui.msgScrollBar then
            ui.msgScrollBar:SetValue(nxt)
        end
        UpdateScrollBottomIndicator()
    end)

    ui.msgScrollBar = CreateFrame("Slider", "SocialPulseMsgScrollBar", ui.chatPane)
    ui.msgScrollBar:SetOrientation("VERTICAL")
    ui.msgScrollBar:SetWidth(6)
    ui.msgScrollBar:SetPoint("TOPRIGHT", ui.headerBar, "BOTTOMRIGHT", -1, -8)
    ui.msgScrollBar:SetPoint("BOTTOMRIGHT", ui.inputWrap, "TOPRIGHT", -1, 10)
    ui.msgScrollBar:SetMinMaxValues(0, 0)
    ui.msgScrollBar:SetValue(0)
    ui.msgScrollBar:SetValueStep(1)

    local sbTrack = ui.msgScrollBar:CreateTexture(nil, "BACKGROUND")
    sbTrack:SetAllPoints(ui.msgScrollBar)
    sbTrack:SetColorTexture(0.85, 0.92, 1.00, 0.18)

    local sbThumb = ui.msgScrollBar:CreateTexture(nil, "OVERLAY")
    sbThumb:SetSize(6, 36)
    sbThumb:SetTexture(self.TEX.CAPSULE_FILL)
    sbThumb:SetVertexColor(0.93, 0.80, 0.48, 0.92)
    ui.msgScrollBar:SetThumbTexture(sbThumb)
    ui.msgScrollBar._cpThumb = sbThumb

    ui.msgScrollBar:SetScript("OnValueChanged", function(_, value)
        if ui.msgScroll then
            ui.msgScroll:SetVerticalScroll(value)
            UpdateScrollBottomIndicator()
        end
    end)
    ui.msgScrollBar:Hide()

    -- Floating Scroll-to-Bottom Button (appears when scrolled up)
    ui.scrollBottomBtn = self:CreateModernBtn(ui.chatPane, 24, 24, "", function()
        ui.msgPinnedToBottom = true
        local maxS = math.max(0, (ui.msgContent:GetHeight() or 0) - (ui.msgScroll:GetHeight() or 0))
        ui.msgScroll:SetVerticalScroll(maxS)
        if ui.msgScrollBar then
            ui.msgScrollBar:SetValue(maxS)
        end
        ui.scrollBottomBtn:Hide()
    end)
    ui.scrollBottomBtn._cpPrimary = true
    ApplyScrollBottomIcon(ui.scrollBottomBtn)
    ui.scrollBottomBtn:SetFrameLevel(ui.msgScroll:GetFrameLevel() + 12)
    ui.scrollBottomBtn:SetPoint("BOTTOMRIGHT", ui.msgScroll, "BOTTOMRIGHT", -8, 8)
    ui.scrollBottomBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_SCROLL_BOTTOM"), 1, 1, 1)
        GameTooltip:Show()
    end)
    ui.scrollBottomBtn:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    ui.scrollBottomBtn:Hide()

    ui.msgContent = CreateFrame("Frame", nil, ui.msgScroll)
    ui.msgContent:SetSize(390, 200)
    ui.msgScroll:SetScrollChild(ui.msgContent)

    ui.emptyStateText = ui.chatPane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ui.emptyStateText:SetPoint("CENTER", ui.msgScroll, "CENTER", 0, 0)
    ui.emptyStateText:SetJustifyH("CENTER")
    ui.emptyStateText:SetTextColor(0.55, 0.62, 0.72)
    self:TrackFont(ui.emptyStateText, 11)

    -- Bottom Channel Tab Bar (Whispers | Guild | Party | Raid)
    ui.bottomDivider = self:CreateGlowDivider(f)
    ui.bottomDivider:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 37)
    ui.bottomDivider:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 37)

    ui.bottomTabBar = CreateFrame("Frame", nil, f)
    ui.bottomTabBar:SetHeight(24)
    ui.bottomTabBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 9)
    ui.bottomTabBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 9)

    for _, chanId in ipairs(self.CHANNEL_ORDER) do
        local meta = self.CHANNEL_META[chanId]
        local ctb = self:CreateModernBtn(ui.bottomTabBar, 110, 23, self:L(meta.lkey), function()
            CP:SelectChannel(chanId)
        end)
        ctb._cpChan = chanId
        self:TrackFont(ctb.label, 10)
        ctb.label:ClearAllPoints()
        ctb.label:SetPoint("CENTER", ctb, "CENTER", 5, 0)

        local dot = ctb:CreateTexture(nil, "OVERLAY")
        dot:SetSize(7, 7)
        dot:SetPoint("RIGHT", ctb.label, "LEFT", -5, 0)
        dot:SetTexture(self.TEX.CIRCLE_DOT)
        dot:SetVertexColor(meta.color[1], meta.color[2], meta.color[3], 0.90)
        ctb.dot = dot

        table.insert(ui.channelTabButtons, ctb)
    end

    self:LayoutTemplateBar()
    self:LayoutBottomTabs()
    f:SetScript("OnSizeChanged", function()
        CP:LayoutTemplateBar()
        CP:LayoutBottomTabs()
        CP:RefreshUI()
    end)
end

-- =========================================================================
-- Pop-Out Detached Mini-Windows (keep 1 or more whispers pinned separately)
-- =========================================================================

local popoutCounter = 0

local function AcquirePopoutBubble(pf, idx)
    local b = pf.bubbles[idx]
    if b then return b end

    b = CreateFrame("Button", nil, pf.msgContent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetHyperlinksEnabled(true)

    b.rowBg = b:CreateTexture(nil, "BACKGROUND")
    b.rowBg:SetAllPoints(b)
    b.rowBg:SetColorTexture(1, 1, 1, 0)

    b.meta = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.meta:SetPoint("TOPLEFT", b, "TOPLEFT", 5, -1)
    b.meta:SetPoint("TOPRIGHT", b, "TOPRIGHT", -5, -1)
    b.meta:SetJustifyH("CENTER")
    CP:TrackFont(b.meta, 9, "", "meta")

    b.body = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.body:SetPoint("TOPLEFT", b, "TOPLEFT", 5, -2)
    b.body:SetPoint("TOPRIGHT", b, "TOPRIGHT", -5, -2)
    b.body:SetJustifyH("LEFT")
    b.body:SetWordWrap(true)
    b.body:SetNonSpaceWrap(true)
    CP:TrackFont(b.body, 11, "", "body")

    b:SetScript("OnEnter", function(selfBtn)
        if selfBtn._cpRawText and selfBtn.rowBg then
            selfBtn.rowBg:SetColorTexture(1, 1, 1, 0.045)
        end
    end)
    b:SetScript("OnLeave", function(selfBtn)
        if selfBtn.rowBg then
            selfBtn.rowBg:SetColorTexture(1, 1, 1, 0)
        end
    end)

    b:SetScript("OnHyperlinkEnter", function(selfBtn, link)
        if not link then return end
        local linkType = strsplit(":", link)
        if linkType == "cpurl" then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_CURSOR")
            GameTooltip:SetText(CP:L("TIP_CLICK_URL"), 1, 1, 1)
            GameTooltip:AddLine(link:sub(7), 0.38, 0.65, 0.98, true)
            GameTooltip:Show()
        elseif linkType == "item" or linkType == "spell" or linkType == "enchant"
            or linkType == "quest" or linkType == "talent" or linkType == "achievement"
            or linkType == "glyph" or linkType == "instancelock" or linkType == "currency" then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_CURSOR")
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnHyperlinkClick", function(selfBtn, link, text, button)
        selfBtn._cpLinkClicked = true
        if link and link:sub(1, 6) == "cpurl:" then
            CP:ShowCopyPopup(link:sub(7), CP:L("URL_COPY_TITLE"), false)
            return
        end
        if IsModifiedClick and IsModifiedClick("CHATLINK") and CP.TryInsertLinkIntoFocusedBox then
            if CP:TryInsertLinkIntoFocusedBox(text or link) then
                return
            end
        end
        if SetItemRef then
            pcall(SetItemRef, link, text, button, selfBtn)
        end
    end)
    b:SetScript("OnClick", function(selfBtn, button)
        if selfBtn._cpLinkClicked then
            selfBtn._cpLinkClicked = false
            return
        end
        if button == "RightButton" and selfBtn._cpRawText then
            CP:ShowCopyPopup(selfBtn._cpRawText)
        end
    end)

    -- Right-click player name on incoming pop-out messages opens Player Menu
    b.senderBtn = CreateFrame("Button", nil, b)
    b.senderBtn:SetPoint("TOPLEFT", b.body, "TOPLEFT", -2, 1)
    b.senderBtn:SetHeight(15)
    b.senderBtn:SetWidth(86)
    b.senderBtn:RegisterForClicks("RightButtonUp")
    b.senderBtn:SetScript("OnEnter", function(selfSB)
        if not b._cpWhisperTarget then return end
        if b.rowBg then b.rowBg:SetColorTexture(1, 1, 1, 0.055) end
        GameTooltip:SetOwner(selfSB, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(b._cpWhisperLabel or b._cpWhisperTarget, 1, 1, 1)
        GameTooltip:AddLine(CP:L("TIP_RIGHT_CLICK_MENU"), 0.72, 0.78, 0.88)
        GameTooltip:Show()
    end)
    b.senderBtn:SetScript("OnLeave", function()
        if b.rowBg then b.rowBg:SetColorTexture(1, 1, 1, 0) end
        GameTooltip:Hide()
    end)
    b.senderBtn:SetScript("OnClick", function(_, button)
        if button == "RightButton" and b._cpWhisperTarget then
            GameTooltip:Hide()
            CP:ShowPlayerMenu(b._cpWhisperTarget, b._cpWhisperLabel or b._cpWhisperTarget, true)
        end
    end)
    b.senderBtn:Hide()

    pf.bubbles[idx] = b
    return b
end

local function LayoutPopoutActions(pf)
    if not pf or not pf.actionBtns then return end
    local w = (pf:GetWidth() or 360) - 20
    local gap = 4
    local btns = pf.actionBtns
    local weights = { 0.96, 0.78, 0.92, 0.74, 1.12, 1.10 }
    local totalW = 0
    for _, wt in ipairs(weights) do totalW = totalW + wt end
    local avail = math.max(220, w - gap * (#btns - 1))
    local x = 10
    for i, b in ipairs(btns) do
        local bw = math.floor((avail * (weights[i] / totalW)) + 0.5)
        b:SetWidth(bw)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", pf, "TOPLEFT", x, -38)
        if b.label then
            b.label:SetWidth(math.max(18, bw - 6))
            b.label:SetWordWrap(false)
        end
        x = x + bw + gap
    end
end

local function UpdatePopoutScrollIndicator(pf)
    if not pf or not pf.msgScroll or not pf.msgContent then return end
    local maxS = math.max(0, (pf.msgContent:GetHeight() or 0) - (pf.msgScroll:GetHeight() or 0))
    local cur = pf.msgScroll:GetVerticalScroll() or 0
    pf._pinnedBottom = (maxS - cur) <= 20
    if pf.scrollBottomBtn then
        pf.scrollBottomBtn:SetShown(maxS > 24 and not pf._pinnedBottom)
    end
end

local function RenderPopoutMessages(pf)
    if not pf or not pf._cpKey then return end
    local conv = SocialPulseDB and SocialPulseDB.conversations and SocialPulseDB.conversations[pf._cpKey]
    if not conv then
        pf:Hide()
        return
    end

    local t = CP:GetTheme()
    local bOff = t.borderless and true or false
    local dispClass = (conv.isBNet and conv.online == false) and nil or conv.classFile
    local hex = CP:GetClassHex(dispClass)
    pf.avatar:SetClass(dispClass, conv.online)
    pf.title:SetText("|cff" .. hex .. (conv.shortName or conv.name) .. "|r")

    local metaParts = {}
    if not (conv.isBNet and conv.online == false) then
        if conv.isBNet and conv.charName and conv.charName ~= "" then table.insert(metaParts, conv.charName) end
        if conv.level and conv.level > 0 then table.insert(metaParts, "Lv " .. tostring(conv.level)) end
        if conv.zone and conv.zone ~= "" then table.insert(metaParts, conv.zone) end
    end
    if conv.online == true then
        table.insert(metaParts, "|cff22C55E" .. CP:L("ONLINE") .. "|r")
    elseif conv.online == false then
        local offDur = CP.GetConversationOfflineDuration and CP:GetConversationOfflineDuration(conv) or nil
        local offTxt = offDur and (CP:L("OFFLINE") .. " (" .. offDur .. ")") or CP:L("OFFLINE")
        table.insert(metaParts, "|cff94A3B8" .. offTxt .. "|r")
    end
    if conv.note and conv.note ~= "" then
        table.insert(metaParts, "|cffFFD700" .. conv.note .. "|r")
    end
    pf.subMeta:SetText(table.concat(metaParts, " • "))

    local isRealChar = (not conv.isBNet) and (not conv.isTest)
    if pf.btnWho then
        pf.btnWho:SetText(conv.isBNet and "Chars" or CP:L("WHO"))
        pf.btnWho:SetAlpha((not conv.isTest) and 1.0 or 0.42)
    end
    if pf.btnTrade then pf.btnTrade:SetAlpha(isRealChar and 1.0 or 0.42) end

    -- Request banner inside pop-out if sender is unknown & unaccepted
    if conv.isRequest then
        pf.reqTitle:SetText("|cffFBBF24!|r " .. CP:L("REQ_BANNER_TITLE"))
        pf.reqBar:Show()
        pf.msgScroll:ClearAllPoints()
        pf.msgScroll:SetPoint("TOPLEFT", pf.reqBar, "BOTTOMLEFT", 0, -4)
        pf.msgScroll:SetPoint("BOTTOMRIGHT", pf.inputWrap, "TOPRIGHT", -6, 6)
    else
        pf.reqBar:Hide()
        pf.msgScroll:ClearAllPoints()
        pf.msgScroll:SetPoint("TOPLEFT", pf, "TOPLEFT", 10, -64)
        pf.msgScroll:SetPoint("BOTTOMRIGHT", pf.inputWrap, "TOPRIGHT", -6, 6)
    end
    pf.scrollBar:ClearAllPoints()
    pf.scrollBar:SetPoint("TOPLEFT", pf.msgScroll, "TOPRIGHT", 4, -2)
    pf.scrollBar:SetPoint("BOTTOMLEFT", pf.msgScroll, "BOTTOMRIGHT", 4, 2)

    -- Sync draft if not focused
    if pf.inputBox and not pf.inputBox:HasFocus() then
        pf.inputBox:SetText(conv.draft or "")
    end

    for _, b in ipairs(pf.bubbles) do
        b:Hide()
    end

    local contentWidth = math.max(200, (pf.msgScroll:GetWidth() or 300) - 8)
    pf.msgContent:SetWidth(contentWidth)

    local prevScroll = pf.msgScroll:GetVerticalScroll() or 0
    local y = 3
    local poolIdx = 0
    local lastDay = nil
    local startIdx = math.max(1, #conv.messages - 299)
    local groups = BuildMessageGroups(conv.messages, startIdx, false, "")
    local bodyFontSz = CP.GetChatFontSize and CP:GetChatFontSize() or 11
    local rowW = contentWidth - 4

    for _, g in ipairs(groups) do
        if g.dayLabel ~= lastDay then
            lastDay = g.dayLabel
            poolIdx = poolIdx + 1
            local sep = AcquirePopoutBubble(pf, poolIdx)
            sep._cpRawText = nil
            sep._cpWhisperTarget = nil
            sep._cpWhisperLabel = nil
            if sep.senderBtn then sep.senderBtn:Hide() end
            if sep.rowBg then sep.rowBg:SetColorTexture(1, 1, 1, 0) end
            sep:ClearAllPoints()
            sep:SetPoint("TOPLEFT", pf.msgContent, "TOPLEFT", 2, -y)
            sep:SetSize(rowW, 14)
            sep.meta:Show()
            sep.meta:SetJustifyH("CENTER")
            sep.meta:SetTextColor(0.56, 0.62, 0.72)
            sep.meta:SetText("—  " .. g.dayLabel .. "  —")
            sep.body:SetText("")
            sep:Show()
            y = y + 15
        end

        poolIdx = poolIdx + 1
        local b = AcquirePopoutBubble(pf, poolIdx)
        local isOut = (g.dir == "out")
        local dispText, rawText, senderName = FormatCompactFeedGroup(g, conv, false, "", t)
        b._cpRawText = rawText
        b.meta:Hide()
        if b.rowBg then b.rowBg:SetColorTexture(1, 1, 1, 0) end

        if not isOut and not conv.isBNet and not conv.isTest and conv.name then
            b._cpWhisperTarget = conv.name
            b._cpWhisperLabel = conv.shortName or conv.name
            if b.senderBtn then
                local approxW = math.min(rowW - 24, math.max(54, math.floor((#senderName + 7) * (bodyFontSz * 0.58))))
                b.senderBtn:SetSize(approxW, bodyFontSz + 4)
                b.senderBtn:Show()
            end
        else
            b._cpWhisperTarget = nil
            b._cpWhisperLabel = nil
            if b.senderBtn then b.senderBtn:Hide() end
        end

        b:SetWidth(rowW)
        b.body:SetWidth(rowW - 10)
        b.body:SetTextColor(0.95, 0.97, 1.00)
        b.body:SetText(dispText)

        local bodyH = math.max(bodyFontSz + 2, b.body:GetStringHeight() or (bodyFontSz + 2))
        local totalH = bodyH + 4
        b:SetHeight(totalH)

        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", pf.msgContent, "TOPLEFT", 2, -y)
        b:Show()
        y = y + totalH + 1
    end

    pf.msgContent:SetHeight(math.max(pf.msgScroll:GetHeight() or 120, y + 4))
    local viewH = pf.msgScroll:GetHeight() or 120
    local contentH = pf.msgContent:GetHeight() or viewH
    local maxScroll = math.max(0, contentH - viewH)
    local targetScroll = (pf._pinnedBottom ~= false or maxScroll <= 2) and maxScroll or math.max(0, math.min(maxScroll, prevScroll))
    pf.msgScroll:SetVerticalScroll(targetScroll)
    if pf.scrollBar then
        pf.scrollBar:SetMinMaxValues(0, maxScroll)
        pf.scrollBar:SetValue(targetScroll)
        UpdateScrollbarThumb(pf.scrollBar, viewH, contentH)
        pf.scrollBar:SetShown(maxScroll > 2)
    end
    if pf.scrollBottomBtn then
        pf.scrollBottomBtn:SetShown(maxScroll > 24 and not pf._pinnedBottom)
    end
end

local function CreatePopoutFrame(key)
    popoutCounter = popoutCounter + 1
    local fname = "SocialPulsePopoutFrame" .. tostring(popoutCounter)
    local pf = CreateFrame("Frame", fname, UIParent, "BackdropTemplate")
    local initW = (SocialPulseDB and SocialPulseDB.popoutSize and SocialPulseDB.popoutSize.w) or 360
    local initH = (SocialPulseDB and SocialPulseDB.popoutSize and SocialPulseDB.popoutSize.h) or 308
    pf:SetSize(initW, initH)
    local offset = ((popoutCounter - 1) % 4) * 26
    if SocialPulseDB and SocialPulseDB.popoutPos then
        local p = SocialPulseDB.popoutPos
        pf:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", (p.x or 140) + offset, (p.y or 40) - offset)
    else
        pf:SetPoint("CENTER", UIParent, "CENTER", 140 + offset, 40 - offset)
    end
    pf:SetFrameStrata("HIGH")
    pf:SetToplevel(true)
    pf:SetClampedToScreen(true)
    pf:EnableMouse(true)
    pf:SetMovable(true)
    pf:SetResizable(true)
    if pf.SetResizeBounds then
        pf:SetResizeBounds(290, 215, 580, 520)
    else
        if pf.SetMinResize then pf:SetMinResize(290, 215) end
        if pf.SetMaxResize then pf:SetMaxResize(580, 520) end
    end
    pf:RegisterForDrag("LeftButton")
    pf:SetScript("OnDragStart", pf.StartMoving)
    pf:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relPoint, x, y = selfFrame:GetPoint()
        if SocialPulseDB then
            SocialPulseDB.popoutPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    pf._cpKey = key
    pf._pinnedBottom = true
    pf._histIdx = nil
    pf._histDraft = ""
    pf._navHist = false
    pf.bubbles = {}
    CP:RegisterFontRoot(pf)

    -- Resize grip
    local grip = CreateFrame("Button", nil, pf)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", pf, "BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(pf:GetFrameLevel() + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() pf:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        pf:StopMovingOrSizing()
        if SocialPulseDB then
            SocialPulseDB.popoutSize = { w = math.floor(pf:GetWidth() + 0.5), h = math.floor(pf:GetHeight() + 0.5) }
        end
        LayoutPopoutActions(pf)
        RenderPopoutMessages(pf)
    end)

    -- Row 1 Header
    pf.avatar = CP:CreateClassAvatar(pf, 26)
    pf.avatar:SetPoint("TOPLEFT", pf, "TOPLEFT", 10, -7)

    pf.closeBtn = CP:CreateModernBtn(pf, 20, 20, "X", function()
        pf:Hide()
    end)
    pf.closeBtn:SetPoint("TOPRIGHT", pf, "TOPRIGHT", -8, -8)

    pf.dockBtn = CP:CreateModernBtn(pf, 44, 20, CP:L("DOCK_BTN"), function()
        local k = pf._cpKey
        pf:Hide()
        if k then
            CP:SelectConversation(k)
            CP:ShowMainWindow(true)
        end
    end)
    pf.dockBtn:SetPoint("RIGHT", pf.closeBtn, "LEFT", -4, 0)
    CP:TrackFont(pf.dockBtn.label, 9)
    pf.dockBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_DOCK"), 1, 1, 1)
        GameTooltip:Show()
    end)
    pf.dockBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    pf.title = pf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pf.title:SetPoint("TOPLEFT", pf.avatar, "TOPRIGHT", 7, 1)
    pf.title:SetPoint("TOPRIGHT", pf.dockBtn, "TOPLEFT", -6, 1)
    pf.title:SetJustifyH("LEFT")
    pf.title:SetWordWrap(false)
    CP:TrackFont(pf.title, 12)

    pf.subMeta = pf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pf.subMeta:SetPoint("TOPLEFT", pf.title, "BOTTOMLEFT", 0, -1)
    pf.subMeta:SetPoint("TOPRIGHT", pf.dockBtn, "TOPLEFT", -6, -13)
    pf.subMeta:SetJustifyH("LEFT")
    pf.subMeta:SetWordWrap(false)
    pf.subMeta:SetTextColor(0.72, 0.78, 0.88)
    CP:TrackFont(pf.subMeta, 9)

    -- Right-click player avatar/name in pop-out header for Player Menu (Left-Drag still moves window!)
    pf.headerClickBtn = CreateFrame("Button", nil, pf)
    pf.headerClickBtn:SetPoint("TOPLEFT", pf.avatar, "TOPLEFT", -2, 2)
    pf.headerClickBtn:SetPoint("BOTTOMRIGHT", pf.subMeta, "BOTTOMRIGHT", 0, -2)
    pf.headerClickBtn:RegisterForClicks("RightButtonUp")
    pf.headerClickBtn:RegisterForDrag("LeftButton")
    pf.headerClickBtn:SetScript("OnDragStart", function() pf:StartMoving() end)
    pf.headerClickBtn:SetScript("OnDragStop", function()
        pf:StopMovingOrSizing()
        local point, _, relPoint, x, y = pf:GetPoint()
        if SocialPulseDB then
            SocialPulseDB.popoutPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    pf.headerClickBtn:SetScript("OnEnter", function(selfBtn)
        local conv = pf._cpKey and SocialPulseDB and SocialPulseDB.conversations[pf._cpKey]
        if not conv or conv.isBNet or conv.isTest then return end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(conv.shortName or conv.name, 1, 1, 1)
        GameTooltip:AddLine(CP:L("TIP_RIGHT_CLICK_MENU"), 0.72, 0.78, 0.88)
        GameTooltip:Show()
    end)
    pf.headerClickBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pf.headerClickBtn:SetScript("OnClick", function(_, button)
        if button ~= "RightButton" then return end
        local conv = pf._cpKey and SocialPulseDB and SocialPulseDB.conversations[pf._cpKey]
        if conv and not conv.isBNet and not conv.isTest then
            GameTooltip:Hide()
            CP:ShowPlayerMenu(conv.name, conv.shortName or conv.name, true)
        end
    end)

    -- Row 2 Compact Action Bar (Invite | Who | Trade | Note | Copy History | Clear)
    pf.btnInvite = CP:CreateModernBtn(pf, 48, 18, CP:L("INVITE"), function()
        CP:InviteContact(pf._cpKey)
    end)
    CP:TrackFont(pf.btnInvite.label, 9)
    AttachBtnTip(pf.btnInvite, "Invite to Group", "Send a party invite to this player.")

    pf.btnWho = CP:CreateModernBtn(pf, 40, 18, CP:L("WHO"), function()
        CP:WhoContact(pf._cpKey)
    end)
    CP:TrackFont(pf.btnWho.label, 9)
    AttachBtnTip(pf.btnWho,
        function()
            local c = pf._cpKey and SocialPulseDB and SocialPulseDB.conversations[pf._cpKey]
            return (c and c.isBNet) and "Known Characters" or "Who Lookup"
        end,
        function()
            local c = pf._cpKey and SocialPulseDB and SocialPulseDB.conversations[pf._cpKey]
            if c and c.isBNet then
                return "View all tracked WoW characters, levels, and last known locations for this Battle.net friend."
            end
            return "Query the server (/who) for this player's level, class, guild, and current zone."
        end
    )

    pf.btnTrade = CP:CreateModernBtn(pf, 46, 18, CP:L("TRADE"), function()
        CP:TradeContact(pf._cpKey)
    end)
    CP:TrackFont(pf.btnTrade.label, 9)
    AttachBtnTip(pf.btnTrade, "Trade", "Initiate trade with this character if they are nearby (in-game characters only).")

    pf.btnNote = CP:CreateModernBtn(pf, 38, 18, CP:L("NOTE"), function()
        local conv = pf._cpKey and SocialPulseDB.conversations[pf._cpKey]
        if not conv then return end
        CP:ShowPrompt(string.format(CP:L("NOTE_PROMPT"), conv.shortName), conv.note or "", CP:L("SAVE"), function(val)
            conv.note = val or ""
            CP:RefreshUI()
            CP:RefreshPopouts(pf._cpKey)
        end)
    end)
    CP:TrackFont(pf.btnNote.label, 9)
    AttachBtnTip(pf.btnNote, "Player Note", "Add or edit a personal note displayed in this conversation's header.")

    pf.btnCopy = CP:CreateModernBtn(pf, 54, 18, CP:L("COPY_LOG"), function()
        local conv = pf._cpKey and SocialPulseDB.conversations[pf._cpKey]
        if not conv then return end
        local log = CP:FormatConversationExport(pf._cpKey)
        CP:ShowCopyPopup(log, CP:L("EXPORT_TITLE") .. " (" .. (conv.shortName or conv.name) .. ")", true)
    end)
    CP:TrackFont(pf.btnCopy.label, 9)
    AttachBtnTip(pf.btnCopy, "Copy Chat Log", "Open a selectable copy of this conversation's message history.")

    pf.btnClear = CP:CreateModernBtn(pf, 54, 18, CP:L("CLEAR_CHAT"), function()
        CP:ClearConversation(pf._cpKey)
    end)
    CP:TrackFont(pf.btnClear.label, 9)
    AttachBtnTip(pf.btnClear, "Clear History", "Clears all saved messages from this conversation.")

    pf.actionBtns = { pf.btnInvite, pf.btnWho, pf.btnTrade, pf.btnNote, pf.btnCopy, pf.btnClear }

    pf.divider = CP:CreateGlowDivider(pf)
    pf.divider:SetPoint("TOPLEFT", pf, "TOPLEFT", 10, -59)
    pf.divider:SetPoint("TOPRIGHT", pf, "TOPRIGHT", -10, -59)

    -- Compact Request Banner inside Pop-out (shown only for unknown unaccepted senders)
    pf.reqBar = CreateFrame("Frame", nil, pf, "BackdropTemplate")
    pf.reqBar:SetPoint("TOPLEFT", pf, "TOPLEFT", 10, -64)
    pf.reqBar:SetPoint("TOPRIGHT", pf, "TOPRIGHT", -10, -64)
    pf.reqBar:SetHeight(34)
    CP:ApplyCardSkin(pf.reqBar, 0.24, 0.15, 0.04, 0.94, 0.98, 0.72, 0.18, 0.92)
    pf.reqBar:Hide()

    pf.reqBlockBtn = CP:CreateModernBtn(pf.reqBar, 60, 20, CP:L("BLOCK_REQ"), function()
        CP:IgnoreContact(pf._cpKey)
    end)
    pf.reqBlockBtn._cpSemantic = "danger"
    pf.reqBlockBtn:SetPoint("RIGHT", pf.reqBar, "RIGHT", -6, 0)
    CP:TrackFont(pf.reqBlockBtn.label, 9)
    CP:StyleButton(pf.reqBlockBtn, false)

    pf.reqAcceptBtn = CP:CreateModernBtn(pf.reqBar, 62, 20, CP:L("ACCEPT_REQ"), function()
        CP:AcceptRequest(pf._cpKey)
    end)
    pf.reqAcceptBtn._cpSemantic = "accept"
    pf.reqAcceptBtn:SetPoint("RIGHT", pf.reqBlockBtn, "LEFT", -4, 0)
    CP:TrackFont(pf.reqAcceptBtn.label, 9)
    CP:StyleButton(pf.reqAcceptBtn, false)

    pf.reqTitle = pf.reqBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pf.reqTitle:SetPoint("LEFT", pf.reqBar, "LEFT", 8, 0)
    pf.reqTitle:SetPoint("RIGHT", pf.reqAcceptBtn, "LEFT", -6, 0)
    pf.reqTitle:SetJustifyH("LEFT")
    pf.reqTitle:SetWordWrap(false)
    pf.reqTitle:SetTextColor(1.0, 0.90, 0.55)
    CP:TrackFont(pf.reqTitle, 10)

    -- Input Wrap
    pf.inputWrap = CreateFrame("Frame", nil, pf)
    pf.inputWrap:SetHeight(30)
    pf.inputWrap:SetPoint("BOTTOMLEFT", pf, "BOTTOMLEFT", 10, 10)
    pf.inputWrap:SetPoint("BOTTOMRIGHT", pf, "BOTTOMRIGHT", -16, 10)

    pf.sendBtn = CP:CreateModernBtn(pf.inputWrap, 54, 22, CP:L("SEND"), function()
        local txt = pf.inputBox:GetText()
        pf._histIdx = nil
        pf._histDraft = ""
        pf._pinnedBottom = true
        pf.inputBox:SetText("")
        CP:SendMessageTo(pf._cpKey, txt)
    end)
    pf.sendBtn._cpPrimary = true
    pf.sendBtn:SetPoint("RIGHT", pf.inputWrap, "RIGHT", -4, 0)
    CP:TrackFont(pf.sendBtn.label, 9)

    pf.charWrap = CreateFrame("Frame", nil, pf.inputWrap)
    pf.charWrap:SetSize(42, 20)
    pf.charWrap:SetPoint("RIGHT", pf.sendBtn, "LEFT", -2, 0)
    pf.charWrap:EnableMouse(true)
    pf.charWrap:SetScript("OnEnter", function(selfW)
        if (selfW._cpParts or 1) > 1 then
            GameTooltip:SetOwner(selfW, "ANCHOR_TOP")
            GameTooltip:SetText(string.format(CP:L("TIP_CHAR_SPLIT"), selfW._cpParts), 0.38, 0.78, 0.98, 1, true)
            GameTooltip:Show()
        end
    end)
    pf.charWrap:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pf.charText = pf.charWrap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pf.charText:SetAllPoints(pf.charWrap)
    pf.charText:SetJustifyH("RIGHT")
    CP:TrackFont(pf.charText, 8)

    pf.inputBox = CreateFrame("EditBox", nil, pf.inputWrap)
    pf.inputBox:SetHeight(24)
    pf.inputBox:SetPoint("LEFT", pf.inputWrap, "LEFT", 8, 0)
    pf.inputBox:SetPoint("RIGHT", pf.charWrap, "LEFT", -2, 0)
    pf.inputBox:SetFontObject("GameFontHighlightSmall")
    pf.inputBox:SetTextInsets(4, 4, 0, 0)
    pf.inputBox:SetMaxLetters(1000)
    pf.inputBox:SetAutoFocus(false)
    if pf.inputBox.SetAltArrowKeyMode then
        pf.inputBox:SetAltArrowKeyMode(false)
    end
    pf.inputBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
    pf.inputBox:SetScript("OnEnterPressed", function(selfBox)
        local txt = selfBox:GetText()
        pf._histIdx = nil
        pf._histDraft = ""
        pf._pinnedBottom = true
        selfBox:SetText("")
        CP:SendMessageTo(pf._cpKey, txt)
    end)
    pf.inputBox:SetScript("OnKeyDown", function(selfBox, k)
        if k ~= "UP" and k ~= "DOWN" then return end
        local hist = CP.sentHistory
        if not hist or #hist == 0 then return end
        if k == "UP" then
            if pf._histIdx == nil then
                pf._histDraft = selfBox:GetText() or ""
                pf._histIdx = #hist
            elseif pf._histIdx > 1 then
                pf._histIdx = pf._histIdx - 1
            end
            pf._navHist = true
            selfBox:SetText(hist[pf._histIdx] or "")
            selfBox:SetCursorPosition(#(hist[pf._histIdx] or ""))
            pf._navHist = false
        elseif k == "DOWN" then
            if pf._histIdx == nil then return end
            pf._navHist = true
            if pf._histIdx < #hist then
                pf._histIdx = pf._histIdx + 1
                selfBox:SetText(hist[pf._histIdx] or "")
                selfBox:SetCursorPosition(#(hist[pf._histIdx] or ""))
            else
                pf._histIdx = nil
                selfBox:SetText(pf._histDraft or "")
                selfBox:SetCursorPosition(#(pf._histDraft or ""))
            end
            pf._navHist = false
        end
    end)
    pf.inputBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        pf.placeholder:SetShown(txt == "")
        if not pf._navHist then
            pf._histIdx = nil
        end
        local conv = SocialPulseDB and SocialPulseDB.conversations and SocialPulseDB.conversations[pf._cpKey]
        if conv then conv.draft = txt end
        local lim = (conv and conv.isBNet) and 500 or 255
        UpdateCharCounterDisplay(txt, pf.charText, pf.charWrap, lim)
    end)

    pf.placeholder = pf.inputBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pf.placeholder:SetPoint("LEFT", pf.inputBox, "LEFT", 4, 0)
    pf.placeholder:SetTextColor(0.48, 0.54, 0.64)
    pf.placeholder:SetText(CP:L("INPUT_PLACEHOLDER"))
    CP:TrackFont(pf.placeholder, 9)

    -- Scroll Frame + Vertical Scrollbar + Floating Scroll-to-Bottom Button
    pf.msgScroll = CreateFrame("ScrollFrame", nil, pf)
    pf.msgScroll:SetPoint("TOPLEFT", pf, "TOPLEFT", 10, -64)
    pf.msgScroll:SetPoint("BOTTOMRIGHT", pf.inputWrap, "TOPRIGHT", -6, 6)
    pf.msgScroll:EnableMouseWheel(true)
    pf.msgScroll:SetScript("OnMouseWheel", function(selfScroll, delta)
        local cur = selfScroll:GetVerticalScroll()
        local maxS = math.max(0, (pf.msgContent:GetHeight() or 100) - selfScroll:GetHeight())
        local nxt = math.max(0, math.min(maxS, cur - delta * 30))
        selfScroll:SetVerticalScroll(nxt)
        if pf.scrollBar then pf.scrollBar:SetValue(nxt) end
        UpdatePopoutScrollIndicator(pf)
    end)

    pf.scrollBar = CreateFrame("Slider", nil, pf)
    pf.scrollBar:SetOrientation("VERTICAL")
    pf.scrollBar:SetWidth(6)
    pf.scrollBar:SetPoint("TOPLEFT", pf.msgScroll, "TOPRIGHT", 4, -2)
    pf.scrollBar:SetPoint("BOTTOMLEFT", pf.msgScroll, "BOTTOMRIGHT", 4, 2)
    pf.scrollBar:SetMinMaxValues(0, 0)
    pf.scrollBar:SetValue(0)
    pf.scrollBar:SetValueStep(1)

    local sbTrack = pf.scrollBar:CreateTexture(nil, "BACKGROUND")
    sbTrack:SetAllPoints(pf.scrollBar)
    sbTrack:SetColorTexture(0.85, 0.92, 1.00, 0.18)

    local sbThumb = pf.scrollBar:CreateTexture(nil, "OVERLAY")
    sbThumb:SetSize(6, 32)
    sbThumb:SetTexture(CP.TEX.CAPSULE_FILL)
    sbThumb:SetVertexColor(0.93, 0.80, 0.48, 0.92)
    pf.scrollBar:SetThumbTexture(sbThumb)
    pf.scrollBar._cpThumb = sbThumb

    pf.scrollBar:SetScript("OnValueChanged", function(_, value)
        if pf.msgScroll then
            pf.msgScroll:SetVerticalScroll(value)
            UpdatePopoutScrollIndicator(pf)
        end
    end)
    pf.scrollBar:Hide()

    pf.scrollBottomBtn = CP:CreateModernBtn(pf, 24, 24, "", function()
        pf._pinnedBottom = true
        local maxS = math.max(0, (pf.msgContent:GetHeight() or 0) - (pf.msgScroll:GetHeight() or 0))
        pf.msgScroll:SetVerticalScroll(maxS)
        if pf.scrollBar then pf.scrollBar:SetValue(maxS) end
        pf.scrollBottomBtn:Hide()
    end)
    pf.scrollBottomBtn._cpPrimary = true
    ApplyScrollBottomIcon(pf.scrollBottomBtn)
    pf.scrollBottomBtn:SetFrameLevel(pf.msgScroll:GetFrameLevel() + 12)
    pf.scrollBottomBtn:SetPoint("BOTTOMRIGHT", pf.msgScroll, "BOTTOMRIGHT", -6, 6)
    pf.scrollBottomBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(CP:L("TIP_SCROLL_BOTTOM"), 1, 1, 1)
        GameTooltip:Show()
    end)
    pf.scrollBottomBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    pf.scrollBottomBtn:Hide()

    pf.msgContent = CreateFrame("Frame", nil, pf.msgScroll)
    pf.msgContent:SetSize(310, 140)
    pf.msgScroll:SetScrollChild(pf.msgContent)

    LayoutPopoutActions(pf)
    pf:SetScript("OnSizeChanged", function()
        LayoutPopoutActions(pf)
        RenderPopoutMessages(pf)
    end)

    return pf
end

function CP:PopOutConversation(key, focusInput)
    if not key or not SocialPulseDB or not SocialPulseDB.conversations[key] then return end
    local pf = ui.popoutFrames[key]
    if not pf then
        pf = CreatePopoutFrame(key)
        ui.popoutFrames[key] = pf
    end
    self:MarkRead(key)
    self:ApplyPopoutsTheme()
    self:ApplySmartFonts()
    pf._pinnedBottom = true
    pf:Show()
    pf:Raise()
    LayoutPopoutActions(pf)
    RenderPopoutMessages(pf)
    if focusInput and pf.inputBox then
        pf.inputBox:SetFocus()
    end
end

function CP:ClosePopout(key)
    local pf = key and ui.popoutFrames[key]
    if pf then
        pf:Hide()
    end
end

function CP:CloseAllPopouts()
    for _, pf in pairs(ui.popoutFrames) do
        if pf then pf:Hide() end
    end
end

function CP:IsPopoutOpenFor(key)
    local pf = key and ui.popoutFrames[key]
    return (pf and pf:IsShown()) and true or false
end

function CP:RefreshPopouts(onlyKey)
    if onlyKey then
        local pf = ui.popoutFrames[onlyKey]
        if pf and pf:IsShown() then
            RenderPopoutMessages(pf)
        end
        return
    end
    for _, pf in pairs(ui.popoutFrames) do
        if pf and pf:IsShown() then
            RenderPopoutMessages(pf)
        end
    end
end

function CP:InsertIntoPopoutInput(key, text)
    local pf = key and ui.popoutFrames[key]
    if not pf or not pf.inputBox then return end
    pf.inputBox:SetText(text or "")
    pf.inputBox:SetFocus()
    pf.inputBox:SetCursorPosition(#(text or ""))
end

function CP:ApplyPopoutsTheme()
    local t = self:GetTheme()
    local bOff = t.borderless and true or false
    for _, pf in pairs(ui.popoutFrames) do
        if pf then
            self:ApplyFrameTheme(pf, true)
            pf:SetScale((SocialPulseDB and SocialPulseDB.scale) or 1.0)
            if pf.divider then
                pf.divider:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], bOff and 0.12 or 0.45)
            end
            if pf.scrollBar and pf.scrollBar._cpThumb then
                pf.scrollBar._cpThumb:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.85)
            end
            if pf.inputWrap then
                self:ApplyPillInputSkin(pf.inputWrap, t.surface[1] * 1.35, t.surface[2] * 1.35, t.surface[3] * 1.35, 0.84, 0.82, 0.90, 1.00, bOff and 0 or 0.28)
            end
            if pf:IsShown() then
                RenderPopoutMessages(pf)
            end
        end
    end
end

function CP:ApplyPopoutsLanguage()
    for _, pf in pairs(ui.popoutFrames) do
        if pf then
            if pf.dockBtn then pf.dockBtn:SetText(self:L("DOCK_BTN")) end
            if pf.btnInvite then pf.btnInvite:SetText(self:L("INVITE")) end
            if pf.btnWho then pf.btnWho:SetText(self:L("WHO")) end
            if pf.btnTrade then pf.btnTrade:SetText(self:L("TRADE")) end
            if pf.btnNote then pf.btnNote:SetText(self:L("NOTE")) end
            if pf.btnCopy then pf.btnCopy:SetText(self:L("COPY_LOG")) end
            if pf.btnClear then pf.btnClear:SetText(self:L("CLEAR_CHAT")) end
            if pf.reqAcceptBtn then pf.reqAcceptBtn:SetText(self:L("ACCEPT_REQ")) end
            if pf.reqBlockBtn then pf.reqBlockBtn:SetText(self:L("BLOCK_REQ")) end
            if pf.sendBtn then pf.sendBtn:SetText(self:L("SEND")) end
            if pf.placeholder then pf.placeholder:SetText(self:L("INPUT_PLACEHOLDER")) end
            if pf:IsShown() then
                RenderPopoutMessages(pf)
            end
        end
    end
end

function CP:HidePopoutsForCombat()
    ui.popoutsHiddenForCombat = {}
    for key, pf in pairs(ui.popoutFrames) do
        if pf and pf:IsShown() then
            ui.popoutsHiddenForCombat[key] = true
            pf:Hide()
        end
    end
end

function CP:RestorePopoutsAfterCombat()
    for key in pairs(ui.popoutsHiddenForCombat) do
        local pf = ui.popoutFrames[key]
        if pf then
            pf:Show()
            RenderPopoutMessages(pf)
        end
    end
    ui.popoutsHiddenForCombat = {}
end
