local _, CP = ...

-- Minimap button with live unread badge for SocialPulse
-- Automatically uses LibDataBroker-1.1 + LibDBIcon-1.0 when available (full compatibility with
-- square minimaps & button collectors), falling back to a zero-dependency button otherwise.

local minimapBtn, minimapIcon
local badgeFrame, badgeText
local ldbObj, dbiLib
local minimapInitialized = false

local function GetIconPath()
    local t = CP:GetTheme()
    return (t and t.iconTex) or "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse.tga"
end

local function FillMinimapTooltip(tip)
    if not tip then return end
    tip:AddLine("|cff38BDF8SocialPulse|r v" .. CP.Version)
    tip:AddDoubleLine(CP:L("UNREAD_COUNT") .. ":", tostring(CP:GetTotalUnread()), 0.82, 0.86, 0.94, 1, 1, 1)
    if CP.GetOnlineBreakdown then
        local st = CP:GetOnlineBreakdown()
        tip:AddDoubleLine("Online:", tostring(st.total), 0.82, 0.86, 0.94, 0.22, 0.90, 0.48)
        if st.total > 0 then
            if st.wow > 0 then
                tip:AddDoubleLine("  WoW", tostring(st.wow), 0.65, 0.72, 0.82, 0.95, 0.96, 0.98)
            end
            if st.otherWow > 0 then
                tip:AddDoubleLine("  WoW (Other)", tostring(st.otherWow), 0.65, 0.72, 0.82, 0.45, 0.78, 1.0)
            end
            local gameNames = {}
            for gName in pairs(st.games) do gameNames[#gameNames + 1] = gName end
            table.sort(gameNames)
            for _, gName in ipairs(gameNames) do
                tip:AddDoubleLine("  " .. gName, tostring(st.games[gName]), 0.65, 0.72, 0.82, 0.49, 0.83, 0.99)
            end
            if st.bnet > 0 then
                tip:AddDoubleLine("  Battle.net", tostring(st.bnet), 0.65, 0.72, 0.82, 0.56, 0.66, 0.78)
            end
        end
    end
    tip:AddLine(" ")
    tip:AddLine("|cff00FF00" .. CP:L("LEFT_CLICK") .. ":|r " .. CP:L("TIP_OPEN"))
    tip:AddLine("|cffFFAA00" .. CP:L("RIGHT_CLICK") .. ":|r " .. CP:L("TIP_SETTINGS"))
end

local function OnMinimapClick(mouseButton)
    if mouseButton == "RightButton" then
        if CP.ToggleSettings then CP:ToggleSettings() end
    else
        if CP.ToggleMainWindow then CP:ToggleMainWindow() end
    end
end

local function AttachBadge(btn)
    if not btn or badgeFrame then return end
    badgeFrame = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    badgeFrame:SetSize(18, 14)
    badgeFrame:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 4, 4)
    badgeFrame:SetFrameLevel((btn:GetFrameLevel() or 8) + 2)
    badgeFrame:SetBackdrop(CP.BACKDROP_DARK)
    badgeFrame:SetBackdropBorderColor(0.05, 0.06, 0.08, 0.95)
    badgeText = badgeFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badgeText:SetPoint("CENTER", badgeFrame, "CENTER", 0, 0)
    badgeText:SetTextColor(0.05, 0.06, 0.08)
    CP:TrackFont(badgeText, 9)
    badgeFrame:Hide()
end

local function UpdateManualPosition(btn, angle)
    local rad = math.rad(angle or 232)
    local radius = 80
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function CP:UpdateMinimapVisibility()
    local show = (SocialPulseDB == nil) or (SocialPulseDB.showMinimap ~= false)
    if dbiLib and SocialPulseDB and type(SocialPulseDB.minimap) == "table" then
        SocialPulseDB.minimap.hide = not show
        if show then
            dbiLib:Show("SocialPulse")
        else
            dbiLib:Hide("SocialPulse")
        end
        return
    end
    if not minimapBtn then return end
    if show then minimapBtn:Show() else minimapBtn:Hide() end
end

function CP:UpdateMinimapBadge()
    local count = self:GetTotalUnread()
    if ldbObj then
        ldbObj.text = count > 0 and ("SocialPulse (" .. tostring(count) .. ")") or "SocialPulse"
    end
    if not badgeFrame then return end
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
    local path = GetIconPath()
    if ldbObj then
        ldbObj.icon = path
    end
    if minimapIcon then
        minimapIcon:SetTexture(path)
    end
end

local function SetupMinimapNow()
    if minimapInitialized then return end
    minimapInitialized = true

    if SocialPulseDB then
        if type(SocialPulseDB.minimap) ~= "table" then
            SocialPulseDB.minimap = {
                hide = (SocialPulseDB.showMinimap == false),
                minimapPos = SocialPulseDB.minimapAngle or 232,
            }
        end
    end

    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    local DBI = LibStub and LibStub("LibDBIcon-1.0", true)
    if LDB and DBI then
        dbiLib = DBI
        ldbObj = LDB:NewDataObject("SocialPulse", {
            type = "data source",
            text = "SocialPulse",
            icon = GetIconPath(),
            OnClick = function(_, mouseButton) OnMinimapClick(mouseButton) end,
            OnTooltipShow = function(tip) FillMinimapTooltip(tip) end,
        })
        if ldbObj then
            DBI:Register("SocialPulse", ldbObj, SocialPulseDB and SocialPulseDB.minimap or { hide = false })
            minimapBtn = DBI.GetMinimapButton and DBI:GetMinimapButton("SocialPulse") or _G["LibDBIcon10_SocialPulse"]
            if minimapBtn then
                minimapIcon = minimapBtn.icon
                AttachBadge(minimapBtn)
            end
            CP:UpdateMinimapVisibility()
            CP:UpdateMinimapBadge()
            return
        end
    end

    -- Fallback zero-dependency button when LibDBIcon-1.0 is not installed
    if not Minimap then return end
    local btn = CreateFrame("Button", "SocialPulseMinimapButton", Minimap)
    minimapBtn = btn
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(GetIconPath())
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
    minimapIcon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    AttachBadge(btn)
    UpdateManualPosition(btn, (SocialPulseDB and SocialPulseDB.minimapAngle) or 232)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn:SetScript("OnUpdate", function(b)
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if SocialPulseDB then SocialPulseDB.minimapAngle = angle end
            UpdateManualPosition(b, angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseButton) OnMinimapClick(mouseButton) end)

    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        FillMinimapTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    CP:UpdateMinimapVisibility()
    CP:UpdateMinimapBadge()
end

function CP:InitMinimap()
    -- Defer to PLAYER_LOGIN so LibStub / LibDBIcon-1.0 from any other addon is guaranteed loaded
    if IsLoggedIn and IsLoggedIn() then
        SetupMinimapNow()
        return
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(selfFrame)
        selfFrame:UnregisterAllEvents()
        SetupMinimapNow()
    end)
end
