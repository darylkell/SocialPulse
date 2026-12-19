local _, CP = ...

-- Modern Settings Panel for SocialPulse
-- 20-language live dropdown, 10-theme live selector, sound previewer, sliders, and combat/spam toggles.

local settingsFrame
local titleFS
local langLabel, langBtn, langMenu
local themeLabel, themeBtn, themeMenu
local soundLabel, soundBtn, soundMenu
local pruneLabel, pruneBtn, pruneMenu
local opacityLabel, opacitySlider, scaleLabel, scaleSlider
local chkPlaySound, chkShowToast, chkAutoOpen, chkDefaultPopout, chkPopoutOnReply, chkCombatHide, chkRequests, chkMinimap, chkWidget, chkFriendsOverlay
local chkAutoInvite, chkAutoInviteFriends, autoInviteKwLabel, autoInviteKwBox
local chkShowJoinLeave, chkMergeRoster
local testBtn, clearBtn

local function CloseAllMenus(except)
    if langMenu and langMenu ~= except then langMenu:Hide() end
    if themeMenu and themeMenu ~= except then themeMenu:Hide() end
    if soundMenu and soundMenu ~= except then soundMenu:Hide() end
    if pruneMenu and pruneMenu ~= except then pruneMenu:Hide() end
end

local function FormatPruneLabel(days)
    days = tonumber(days) or 0
    if days <= 0 then
        return CP:L("PRUNE_OFF")
    end
    return string.format(CP:L("PRUNE_DAYS"), days)
end

local function CreateCheckbox(parent, x, y, onToggle)
    local cb = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    cb:SetSize(16, 16)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb:SetBackdrop(CP.BACKDROP_DARK)
    cb:SetBackdropColor(0.08, 0.09, 0.13, 0.95)
    cb:SetBackdropBorderColor(0.35, 0.40, 0.50, 0.85)

    cb.check = cb:CreateTexture(nil, "OVERLAY")
    cb.check:SetPoint("TOPLEFT", cb, "TOPLEFT", 3, -3)
    cb.check:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -3, 3)
    cb.check:SetColorTexture(0.22, 0.74, 0.97, 0.95)
    cb.check:Hide()

    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    cb.text:SetJustifyH("LEFT")
    cb.text:SetTextColor(0.90, 0.93, 0.98)
    CP:TrackFont(cb.text, 10)

    function cb:SetValue(val)
        self._val = val and true or false
        self.check:SetShown(self._val)
    end

    cb:SetScript("OnClick", function(selfBtn)
        selfBtn:SetValue(not selfBtn._val)
        if onToggle then onToggle(selfBtn._val) end
    end)

    return cb
end

local function CreateCleanSlider(parent, name, x, y, width, minVal, maxVal, step, onChange)
    local s = CreateFrame("Slider", name, parent, "BackdropTemplate")
    s:SetSize(width, 14)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minVal, maxVal)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:SetBackdrop(CP.BACKDROP_DARK)
    s:SetBackdropColor(0.08, 0.09, 0.13, 0.95)
    s:SetBackdropBorderColor(0.30, 0.35, 0.45, 0.75)

    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(12, 16)
    thumb:SetColorTexture(0.22, 0.74, 0.97, 0.95)
    s:SetThumbTexture(thumb)
    s._cpThumb = thumb

    s:SetScript("OnValueChanged", function(_, value)
        if onChange then onChange(value) end
    end)
    return s
end

local function CreateDropdownMenu(parent, width, itemHeight, maxVisible)
    local menu = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel((parent:GetFrameLevel() or 10) + 25)
    menu:EnableMouse(true)
    menu:SetWidth(width)
    menu:Hide()
    menu._items = {}
    menu._scrollOffset = 0
    menu._itemHeight = itemHeight or 20
    menu._maxVisible = maxVisible or 10
    menu:EnableMouseWheel(true)

    local solid = menu:CreateTexture(nil, "BACKGROUND", nil, -6)
    solid:SetPoint("TOPLEFT", menu, "TOPLEFT", 2, -2)
    solid:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -2, 2)
    solid:SetColorTexture(0.05, 0.07, 0.12, 0.98)
    menu._solidBg = solid

    CP:RegisterFontRoot(menu)
    return menu
end

function CP:RefreshSettingsUI()
    if not settingsFrame then return end
    local lang = (SocialPulseDB and SocialPulseDB.language) or "enUS"
    local themeKey = (SocialPulseDB and SocialPulseDB.theme) or "frost"
    local soundKey = (SocialPulseDB and SocialPulseDB.soundKey) or "tell"
    local t = self:GetTheme()

    langBtn:SetText((self.LANGUAGE_NAMES[lang] or lang) .. "  v")
    themeBtn:SetText((self.THEMES[themeKey] and self.THEMES[themeKey].name or themeKey) .. "  v")
    local sInfo = self.SOUNDS[soundKey] or self.SOUNDS.tell
    soundBtn:SetText(self:L(sInfo.lkey) .. "  v")
    if pruneBtn then
        pruneBtn:SetText(FormatPruneLabel(SocialPulseDB.autoPruneDays) .. "  v")
    end

    opacitySlider:SetValue(math.floor(((SocialPulseDB.alpha or 0.70) * 100) + 0.5))
    opacityLabel:SetText(self:L("OPT_OPACITY") .. ": " .. tostring(math.floor(((SocialPulseDB.alpha or 0.70) * 100) + 0.5)) .. "%")

    scaleSlider:SetValue(math.floor(((SocialPulseDB.scale or 1.0) * 100) + 0.5))
    scaleLabel:SetText(self:L("OPT_SCALE") .. ": " .. tostring(math.floor(((SocialPulseDB.scale or 1.0) * 100) + 0.5)) .. "%")

    chkPlaySound:SetValue(SocialPulseDB.playSound ~= false)
    chkShowToast:SetValue(SocialPulseDB.showToast ~= false)
    chkAutoOpen:SetValue(SocialPulseDB.autoOpen == true)
    if chkDefaultPopout then chkDefaultPopout:SetValue(SocialPulseDB.defaultPopout ~= false) end
    if chkPopoutOnReply then chkPopoutOnReply:SetValue(SocialPulseDB.popoutOnReply ~= false) end
    chkCombatHide:SetValue(SocialPulseDB.combatHide ~= false)
    chkRequests:SetValue(SocialPulseDB.requestsFilter ~= false)
    chkMinimap:SetValue(SocialPulseDB.showMinimap ~= false)
    chkWidget:SetValue(SocialPulseDB.showWidget ~= false)
    if chkFriendsOverlay then chkFriendsOverlay:SetValue(SocialPulseDB.showFriendsOverlay ~= false) end
    if chkShowJoinLeave then chkShowJoinLeave:SetValue(SocialPulseDB.showJoinLeave ~= false) end
    if chkMergeRoster then chkMergeRoster:SetValue(SocialPulseDB.mergeSameRosterSessions == true) end
    if chkAutoInvite then chkAutoInvite:SetValue(SocialPulseDB.autoInvite == true) end
    if chkAutoInviteFriends then
        chkAutoInviteFriends:SetValue(SocialPulseDB.autoInviteFriendsOnly ~= false)
        chkAutoInviteFriends:SetAlpha(SocialPulseDB.autoInvite and 1.0 or 0.55)
    end
    if autoInviteKwBox then
        if not autoInviteKwBox:HasFocus() then
            autoInviteKwBox:SetText(SocialPulseDB.autoInviteKeywords or "inv,123")
        end
        autoInviteKwBox:SetAlpha(SocialPulseDB.autoInvite and 1.0 or 0.55)
    end
    if autoInviteKwLabel then
        autoInviteKwLabel:SetAlpha(SocialPulseDB.autoInvite and 1.0 or 0.55)
    end

    for _, cb in ipairs({ chkPlaySound, chkShowToast, chkAutoOpen, chkDefaultPopout, chkPopoutOnReply, chkCombatHide, chkRequests, chkMinimap, chkWidget, chkFriendsOverlay, chkAutoInvite, chkAutoInviteFriends, chkShowJoinLeave, chkMergeRoster }) do
        if cb then
            cb.check:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
            cb:SetBackdropColor(t.surface[1], t.surface[2], t.surface[3], 0.95)
            cb:SetBackdropBorderColor(t.btnBorder[1], t.btnBorder[2], t.btnBorder[3], 0.85)
        end
    end
    for _, sl in ipairs({ opacitySlider, scaleSlider }) do
        sl:SetBackdropColor(t.surface[1], t.surface[2], t.surface[3], 0.95)
        sl:SetBackdropBorderColor(t.btnBorder[1], t.btnBorder[2], t.btnBorder[3], 0.80)
        sl._cpThumb:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
    end
    for _, menu in ipairs({ langMenu, themeMenu, soundMenu, pruneMenu }) do
        if menu then
            self:ApplyCardSkin(menu, t.bg[1] * 1.15, t.bg[2] * 1.15, t.bg[3] * 1.15, 0.98, t.accent[1], t.accent[2], t.accent[3], 0.72)
            if menu._solidBg then
                menu._solidBg:SetColorTexture(t.bg[1], t.bg[2], t.bg[3], 0.98)
            end
            if menu._scrollThumb then
                menu._scrollThumb:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.90)
            end
        end
    end
    titleFS:SetText("|cff" .. (t.accentHex or "38BDF8") .. self:L("TITLE") .. "|r — " .. self:L("SETTINGS"))
end

function CP:ApplySettingsTheme()
    if not settingsFrame then return end
    self:ApplyFrameTheme(settingsFrame, true)
    self:RefreshSettingsUI()
end

function CP:ApplySettingsLanguage()
    if not settingsFrame then return end
    titleFS:SetText("|cff38BDF8" .. self:L("TITLE") .. "|r — " .. self:L("SETTINGS"))
    langLabel:SetText(self:L("OPT_LANGUAGE"))
    themeLabel:SetText(self:L("OPT_THEME"))
    soundLabel:SetText(self:L("OPT_SOUND"))
    if pruneLabel then pruneLabel:SetText(self:L("OPT_AUTO_PRUNE")) end

    chkPlaySound.text:SetText(self:L("OPT_PLAY_SOUND"))
    chkShowToast.text:SetText(self:L("OPT_SHOW_TOAST"))
    chkAutoOpen.text:SetText(self:L("OPT_AUTO_OPEN"))
    if chkDefaultPopout then chkDefaultPopout.text:SetText(self:L("OPT_DEFAULT_POPOUT")) end
    if chkPopoutOnReply then chkPopoutOnReply.text:SetText(self:L("OPT_POPOUT_ON_REPLY")) end
    chkCombatHide.text:SetText(self:L("OPT_COMBAT_HIDE"))
    chkRequests.text:SetText(self:L("OPT_REQUESTS_FILTER"))
    chkMinimap.text:SetText(self:L("OPT_SHOW_MINIMAP"))
    chkWidget.text:SetText(self:L("OPT_SHOW_WIDGET"))
    if chkFriendsOverlay then chkFriendsOverlay.text:SetText("Show Friends Overlay") end
    if chkShowJoinLeave then chkShowJoinLeave.text:SetText("Show Join/Leave events in Party & Raid history") end
    if chkMergeRoster then chkMergeRoster.text:SetText("Keep identical party/raid roster in one session") end
    if chkAutoInvite then chkAutoInvite.text:SetText(self:L("OPT_AUTO_INVITE")) end
    if chkAutoInviteFriends then chkAutoInviteFriends.text:SetText(self:L("OPT_AUTO_INVITE_FRIENDS")) end
    if autoInviteKwLabel then autoInviteKwLabel:SetText(self:L("OPT_AUTO_INVITE_KW")) end

    testBtn:SetText(self:L("OPT_TEST_MSG"))
    clearBtn:SetText(self:L("OPT_CLEAR_ALL"))
    self:RefreshSettingsUI()
end

function CP:ToggleSettings()
    if not settingsFrame then return end
    if settingsFrame:IsShown() then
        CloseAllMenus(nil)
        settingsFrame:Hide()
    else
        self:RefreshSettingsUI()
        settingsFrame:Show()
    end
end

function CP:InitSettings()
    local f = CreateFrame("Frame", "SocialPulseSettingsFrame", UIParent, "BackdropTemplate")
    f:SetSize(386, 632)
    f:SetPoint("CENTER", UIParent, "CENTER", 20, 20)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnHide", function() CloseAllMenus(nil) end)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulseSettingsFrame")
    settingsFrame = f
    self:RegisterFontRoot(f)

    titleFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleFS:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    self:TrackFont(titleFS, 13)

    local closeBtn = self:CreateModernBtn(f, 22, 20, "X", function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)

    -- Language Row
    langLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -46)
    self:TrackFont(langLabel, 11)

    langBtn = self:CreateModernBtn(f, 190, 22, "English  v", function()
        CloseAllMenus(langMenu)
        if langMenu:IsShown() then
            langMenu:Hide()
        else
            langMenu:Show()
        end
    end)
    langBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -42)

    -- 20-language scrollable dropdown with visible scrollbar
    langMenu = CreateDropdownMenu(f, 200, 22, 9)
    langMenu:SetPoint("TOPRIGHT", langBtn, "BOTTOMRIGHT", 0, -4)
    langMenu:SetHeight(9 * 22 + 10)
    local langRows = {}
    local langScrollBar = CreateFrame("Slider", nil, langMenu)
    langScrollBar:SetOrientation("VERTICAL")
    langScrollBar:SetWidth(5)
    langScrollBar:SetPoint("TOPRIGHT", langMenu, "TOPRIGHT", -5, -6)
    langScrollBar:SetPoint("BOTTOMRIGHT", langMenu, "BOTTOMRIGHT", -5, 6)
    langScrollBar:SetMinMaxValues(0, math.max(0, #CP.LANGUAGE_ORDER - 9))
    langScrollBar:SetValueStep(1)
    langScrollBar:SetObeyStepOnDrag(true)

    local lTrack = langScrollBar:CreateTexture(nil, "BACKGROUND")
    lTrack:SetAllPoints(langScrollBar)
    lTrack:SetColorTexture(0.85, 0.92, 1.00, 0.14)

    local lThumb = langScrollBar:CreateTexture(nil, "OVERLAY")
    lThumb:SetSize(5, 34)
    lThumb:SetTexture(self.TEX.CAPSULE_FILL)
    lThumb:SetVertexColor(0.93, 0.80, 0.48, 0.90)
    langScrollBar:SetThumbTexture(lThumb)
    langMenu._scrollThumb = lThumb

    local function RefreshLangMenu()
        local maxOff = math.max(0, #CP.LANGUAGE_ORDER - 9)
        if langMenu._scrollOffset > maxOff then langMenu._scrollOffset = maxOff end
        if langMenu._scrollOffset < 0 then langMenu._scrollOffset = 0 end
        langScrollBar:SetValue(langMenu._scrollOffset)
        for i = 1, 9 do
            local code = CP.LANGUAGE_ORDER[i + langMenu._scrollOffset]
            local row = langRows[i]
            if code then
                row._code = code
                row:SetText(CP.LANGUAGE_NAMES[code] or code)
                row._cpActive = (SocialPulseDB.language == code)
                CP:StyleButton(row, false)
                row:Show()
            else
                row:Hide()
            end
        end
    end
    for i = 1, 9 do
        local row = self:CreateModernBtn(langMenu, 178, 20, "", function(selfBtn)
            if selfBtn._code then
                CP:SetLanguage(selfBtn._code)
                RefreshLangMenu()
            end
        end)
        row:SetPoint("TOPLEFT", langMenu, "TOPLEFT", 6, -5 - (i - 1) * 22)
        langRows[i] = row
    end
    langScrollBar:SetScript("OnValueChanged", function(_, value)
        local v = math.floor(value + 0.5)
        if v ~= langMenu._scrollOffset then
            langMenu._scrollOffset = v
            RefreshLangMenu()
        end
    end)
    langMenu:SetScript("OnMouseWheel", function(_, delta)
        langMenu._scrollOffset = langMenu._scrollOffset - delta
        RefreshLangMenu()
    end)
    langMenu:SetScript("OnShow", RefreshLangMenu)

    -- Theme Row
    themeLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    themeLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -76)
    self:TrackFont(themeLabel, 11)

    themeBtn = self:CreateModernBtn(f, 190, 22, "Frosted Obsidian Glass  v", function()
        CloseAllMenus(themeMenu)
        if themeMenu:IsShown() then themeMenu:Hide() else themeMenu:Show() end
    end)
    themeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -72)

    themeMenu = CreateDropdownMenu(f, 190, 20, #self.THEME_ORDER)
    themeMenu:SetPoint("TOPLEFT", themeBtn, "BOTTOMLEFT", 0, -2)
    themeMenu:SetHeight(#self.THEME_ORDER * 20 + 6)
    for i, tKey in ipairs(self.THEME_ORDER) do
        local row = self:CreateModernBtn(themeMenu, 184, 18, self.THEMES[tKey].name, function()
            CP:SetTheme(tKey)
        end)
        row:SetPoint("TOPLEFT", themeMenu, "TOPLEFT", 3, -3 - (i - 1) * 20)
    end

    -- Sound Row
    soundLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    soundLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -106)
    self:TrackFont(soundLabel, 11)

    soundBtn = self:CreateModernBtn(f, 190, 22, "Whisper Chime  v", function()
        CloseAllMenus(soundMenu)
        if soundMenu:IsShown() then soundMenu:Hide() else soundMenu:Show() end
    end)
    soundBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -102)

    soundMenu = CreateDropdownMenu(f, 190, 20, #self.SOUND_ORDER)
    soundMenu:SetPoint("TOPLEFT", soundBtn, "BOTTOMLEFT", 0, -2)
    soundMenu:SetHeight(#self.SOUND_ORDER * 20 + 6)
    local soundRows = {}
    for i, sKey in ipairs(self.SOUND_ORDER) do
        local row = self:CreateModernBtn(soundMenu, 184, 18, "", function()
            SocialPulseDB.soundKey = sKey
            CP:PlayNotifySound(sKey)
            CP:RefreshSettingsUI()
        end)
        row._sKey = sKey
        row:SetPoint("TOPLEFT", soundMenu, "TOPLEFT", 3, -3 - (i - 1) * 20)
        soundRows[i] = row
    end
    soundMenu:SetScript("OnShow", function()
        for _, row in ipairs(soundRows) do
            row:SetText(CP:L(CP.SOUNDS[row._sKey].lkey))
        end
    end)

    -- Auto-Prune Old Chats Row
    pruneLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pruneLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -136)
    self:TrackFont(pruneLabel, 11)

    pruneBtn = self:CreateModernBtn(f, 190, 22, "Off  v", function()
        CloseAllMenus(pruneMenu)
        if pruneMenu:IsShown() then pruneMenu:Hide() else pruneMenu:Show() end
    end)
    pruneBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -132)

    pruneMenu = CreateDropdownMenu(f, 190, 20, #self.PRUNE_OPTIONS)
    pruneMenu:SetPoint("TOPLEFT", pruneBtn, "BOTTOMLEFT", 0, -2)
    pruneMenu:SetHeight(#self.PRUNE_OPTIONS * 20 + 6)
    local pruneRows = {}
    for i, days in ipairs(self.PRUNE_OPTIONS) do
        local row = self:CreateModernBtn(pruneMenu, 184, 18, "", function()
            SocialPulseDB.autoPruneDays = days
            pruneMenu:Hide()
            CP:RefreshSettingsUI()
            if days > 0 and CP.PruneOldConversations then
                CP:PruneOldConversations(false)
            end
        end)
        row._days = days
        row:SetPoint("TOPLEFT", pruneMenu, "TOPLEFT", 3, -3 - (i - 1) * 20)
        pruneRows[i] = row
    end
    pruneMenu:SetScript("OnShow", function()
        for _, row in ipairs(pruneRows) do
            row:SetText(FormatPruneLabel(row._days))
            row._cpActive = ((SocialPulseDB.autoPruneDays or 0) == row._days)
            CP:StyleButton(row, false)
        end
    end)

    -- Opacity & Scale Sliders
    opacityLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    opacityLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -168)
    self:TrackFont(opacityLabel, 10)

    opacitySlider = CreateCleanSlider(f, "SocialPulseOpacitySlider", 16, -184, 168, 40, 100, 2, function(val)
        SocialPulseDB.alpha = val / 100
        opacityLabel:SetText(CP:L("OPT_OPACITY") .. ": " .. tostring(math.floor(val + 0.5)) .. "%")
        CP:ApplyTheme()
    end)

    scaleLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scaleLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 200, -168)
    self:TrackFont(scaleLabel, 10)

    scaleSlider = CreateCleanSlider(f, "SocialPulseScaleSlider", 200, -184, 170, 75, 135, 5, function(val)
        SocialPulseDB.scale = val / 100
        scaleLabel:SetText(CP:L("OPT_SCALE") .. ": " .. tostring(math.floor(val + 0.5)) .. "%")
        if CP.mainFrame then CP.mainFrame:SetScale(SocialPulseDB.scale) end
        if CP.ApplyPopoutsTheme then CP:ApplyPopoutsTheme() end
        if CP.ApplyFriendsOverlayTheme then CP:ApplyFriendsOverlayTheme() end
    end)

    -- Checkboxes
    chkPlaySound = CreateCheckbox(f, 16, -214, function(v) SocialPulseDB.playSound = v end)
    chkShowToast = CreateCheckbox(f, 16, -238, function(v) SocialPulseDB.showToast = v end)
    chkAutoOpen = CreateCheckbox(f, 16, -262, function(v) SocialPulseDB.autoOpen = v end)
    chkDefaultPopout = CreateCheckbox(f, 16, -286, function(v) SocialPulseDB.defaultPopout = v end)
    chkPopoutOnReply = CreateCheckbox(f, 16, -310, function(v) SocialPulseDB.popoutOnReply = v end)
    chkCombatHide = CreateCheckbox(f, 16, -334, function(v) SocialPulseDB.combatHide = v end)
    chkRequests = CreateCheckbox(f, 16, -358, function(v) SocialPulseDB.requestsFilter = v end)
    chkMinimap = CreateCheckbox(f, 16, -382, function(v)
        SocialPulseDB.showMinimap = v
        if CP.UpdateMinimapVisibility then CP:UpdateMinimapVisibility() end
    end)
    chkWidget = CreateCheckbox(f, 16, -406, function(v)
        SocialPulseDB.showWidget = v
        if CP.UpdateWidgetVisibility then CP:UpdateWidgetVisibility() end
    end)
    chkFriendsOverlay = CreateCheckbox(f, 16, -430, function(v)
        SocialPulseDB.showFriendsOverlay = v
        if CP.UpdateFriendsOverlayVisibility then CP:UpdateFriendsOverlayVisibility() end
    end)

    -- Auto-Invite Keyword Section
    chkAutoInvite = CreateCheckbox(f, 16, -456, function(v)
        SocialPulseDB.autoInvite = v
        CP:RefreshSettingsUI()
    end)
    chkAutoInviteFriends = CreateCheckbox(f, 34, -480, function(v)
        SocialPulseDB.autoInviteFriendsOnly = v
    end)

    autoInviteKwLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    autoInviteKwLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 34, -508)
    autoInviteKwLabel:SetTextColor(0.84, 0.88, 0.95)
    self:TrackFont(autoInviteKwLabel, 10)

    autoInviteKwBox = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    autoInviteKwBox:SetSize(230, 22)
    autoInviteKwBox:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -503)
    self:RegisterThemedInput(autoInviteKwBox)
    autoInviteKwBox:SetFontObject("GameFontHighlightSmall")
    autoInviteKwBox:SetTextInsets(8, 8, 0, 0)
    autoInviteKwBox:SetAutoFocus(false)
    autoInviteKwBox:SetMaxLetters(100)
    autoInviteKwBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
    autoInviteKwBox:SetScript("OnEnterPressed", function(selfBox)
        SocialPulseDB.autoInviteKeywords = selfBox:GetText() or ""
        selfBox:ClearFocus()
    end)
    autoInviteKwBox:SetScript("OnTextChanged", function(selfBox)
        if SocialPulseDB then
            SocialPulseDB.autoInviteKeywords = selfBox:GetText() or ""
        end
    end)

    -- Party / Raid Session History Options
    chkShowJoinLeave = CreateCheckbox(f, 16, -534, function(v)
        SocialPulseDB.showJoinLeave = v
        if CP.RefreshUI then CP:RefreshUI() end
    end)
    chkMergeRoster = CreateCheckbox(f, 16, -558, function(v)
        SocialPulseDB.mergeSameRosterSessions = v
    end)

    -- Bottom Action Buttons
    testBtn = self:CreateModernBtn(f, 170, 26, self:L("OPT_TEST_MSG"), function()
        CP:SimulateTestWhisper()
    end)
    testBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 16)

    clearBtn = self:CreateModernBtn(f, 170, 26, self:L("OPT_CLEAR_ALL"), function()
        CP:ClearAllHistory()
    end)
    clearBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
end
