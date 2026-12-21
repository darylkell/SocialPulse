local addonName, CP = ...

CP.Version = "1.1.0"
CP.activeKey = nil
CP.lastIncomingKey = nil
CP.activeTab = "all" -- all | unread | pinned | friends | requests
CP.activeChannel = "whisper" -- whisper | guild | party | raid
CP.activeSessionId = { party = nil, raid = nil }
CP.activeGuildKey = nil
CP.SESSION_MAX_COUNT = 40
CP.SESSION_MAX_MSGS = 300
CP.searchQuery = ""
CP.channelSearchQuery = ""
CP.inCombat = false
CP.combatQueuedCount = 0
CP.combatQueuedSenders = {}
CP.combatAutoReplied = {}
CP.wasOpenBeforeCombat = false
CP.PRUNE_OPTIONS = { 0, 7, 14, 30, 60 }

CP.CHANNEL_ORDER = { "whisper", "guild", "party", "raid" }
CP.CHANNEL_META = {
    whisper = { lkey = "CHAN_WHISPER", color = { 0.91, 0.47, 0.98 }, hex = "E879F9" },
    guild   = { lkey = "CHAN_GUILD",   color = { 0.25, 1.00, 0.25 }, hex = "40FF40" },
    party   = { lkey = "CHAN_PARTY",   color = { 0.67, 0.67, 1.00 }, hex = "AAAAFF" },
    raid    = { lkey = "CHAN_RAID",    color = { 1.00, 0.50, 0.00 }, hex = "FF7F00" },
}
CP.channels = {
    guild = { id = "guild", messages = {}, unread = 0, draft = "" },
    party = { id = "party", messages = {}, unread = 0, draft = "" },
    raid  = { id = "raid",  messages = {}, unread = 0, draft = "" },
}
CP.sentHistory = {}

-- Safe WoW 12.0+ Secret Value guard (no-op on Classic / 1.60.1 Forever)
local function IsSecret(val)
    if val == nil then return false end
    if issecretvalue and issecretvalue(val) then return true end
    if issecrettable and issecrettable(val) then return true end
    return false
end
CP.IsSecret = IsSecret

-- Sound options (safe SOUNDKIT + numeric fallbacks for Classic / Forever / Retail)
CP.SOUND_ORDER = { "tell", "ready", "map", "coin", "level", "none" }
CP.SOUNDS = {
    tell  = { lkey = "SOUND_TELL",  id = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081 },
    ready = { lkey = "SOUND_READY", id = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960 },
    map   = { lkey = "SOUND_MAP",   id = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175 },
    coin  = { lkey = "SOUND_COIN",  id = (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120 },
    level = { lkey = "SOUND_LEVEL", id = (SOUNDKIT and SOUNDKIT.LEVEL_UP) or 888 },
    none  = { lkey = "SOUND_NONE",  id = nil },
}

-- 3 Signature 2027 Textured Rounded Themes for SocialPulse
CP.THEMES = {
    obsidian = {
        name = "Frosted Obsidian Glass", accentHex = "38BDF8",
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_obsidian.tga",
        tileTex  = nil,
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_obsidian.tga",
        bg = {0.06, 0.08, 0.12}, side = {0.09, 0.12, 0.17}, header = {0.11, 0.15, 0.22}, surface = {0.05, 0.07, 0.11},
        border = {0.38, 0.78, 0.98}, accent = {0.22, 0.74, 0.97},
        btnBg = {0.14, 0.19, 0.27}, btnBorder = {0.30, 0.62, 0.82}, btnHover = {0.20, 0.34, 0.48},
        btnActive = {0.16, 0.44, 0.62},
        bubbleIn = {0.13, 0.17, 0.24}, bubbleOut = {0.11, 0.32, 0.46},
    },
    carbon = {
        name = "Neo-Tech Carbon Mesh", accentHex = "22D3EE",
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_carbon.tga",
        tileTex  = "Interface\\AddOns\\SocialPulse\\Textures\\tex_carbon_mesh.tga",
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_carbon.tga",
        bg = {0.05, 0.08, 0.13}, side = {0.07, 0.11, 0.18}, header = {0.09, 0.15, 0.24}, surface = {0.04, 0.07, 0.11},
        border = {0.13, 0.83, 0.93}, accent = {0.13, 0.83, 0.93},
        btnBg = {0.11, 0.18, 0.28}, btnBorder = {0.15, 0.72, 0.85}, btnHover = {0.14, 0.36, 0.48},
        btnActive = {0.10, 0.48, 0.58},
        bubbleIn = {0.11, 0.17, 0.26}, bubbleOut = {0.08, 0.34, 0.44},
    },
    arcane = {
        name = "Arcane Glassmorphism", accentHex = "EED082",
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_arcane.tga",
        tileTex  = nil,
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_arcane.tga",
        bg = {0.07, 0.09, 0.16}, side = {0.10, 0.12, 0.20}, header = {0.11, 0.14, 0.23}, surface = {0.06, 0.08, 0.14},
        border = {0.92, 0.79, 0.48}, accent = {0.93, 0.80, 0.48},
        btnBg = {0.13, 0.16, 0.25}, btnBorder = {0.85, 0.74, 0.48}, btnHover = {0.22, 0.24, 0.34},
        btnActive = {0.92, 0.79, 0.48},
        bubbleIn = {0.14, 0.17, 0.26}, bubbleOut = {0.42, 0.34, 0.20},
    },
    noir = {
        name = "Midnight Noir", accentHex = "E2E8F0",
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_noir.tga",
        tileTex  = nil,
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_silver.tga",
        bg = {0.04, 0.04, 0.05}, side = {0.07, 0.07, 0.09}, header = {0.08, 0.08, 0.10}, surface = {0.03, 0.03, 0.04},
        border = {0.65, 0.68, 0.74}, accent = {0.88, 0.90, 0.94},
        btnBg = {0.10, 0.10, 0.13}, btnBorder = {0.55, 0.58, 0.64}, btnHover = {0.18, 0.19, 0.23},
        btnActive = {0.88, 0.90, 0.94},
        bubbleIn = {0.11, 0.11, 0.14}, bubbleOut = {0.24, 0.25, 0.30},
    },
    slate = {
        name = "Titanium Gray", accentHex = "CBD5E1",
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_slate.tga",
        tileTex  = nil,
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_silver.tga",
        bg = {0.11, 0.12, 0.15}, side = {0.15, 0.16, 0.20}, header = {0.16, 0.18, 0.22}, surface = {0.09, 0.10, 0.12},
        border = {0.68, 0.72, 0.78}, accent = {0.82, 0.86, 0.91},
        btnBg = {0.18, 0.20, 0.24}, btnBorder = {0.58, 0.62, 0.68}, btnHover = {0.26, 0.28, 0.34},
        btnActive = {0.82, 0.86, 0.91},
        bubbleIn = {0.19, 0.21, 0.25}, bubbleOut = {0.30, 0.33, 0.39},
    },
    borderless = {
        name = "Borderless Stealth", accentHex = "CBD5E1", borderless = true,
        panelTex = "Interface\\AddOns\\SocialPulse\\Textures\\panel_borderless.tga",
        tileTex  = nil,
        iconTex  = "Interface\\AddOns\\SocialPulse\\Textures\\icon_chatpulse_silver.tga",
        bg = {0.04, 0.05, 0.06}, side = {0.07, 0.08, 0.10}, header = {0.08, 0.09, 0.11}, surface = {0.03, 0.04, 0.05},
        border = {0.00, 0.00, 0.00}, accent = {0.84, 0.88, 0.92},
        btnBg = {0.11, 0.12, 0.15}, btnBorder = {0.00, 0.00, 0.00}, btnHover = {0.20, 0.22, 0.26},
        btnActive = {0.84, 0.88, 0.92},
        bubbleIn = {0.11, 0.12, 0.15}, bubbleOut = {0.22, 0.24, 0.29},
    },
}
CP.THEME_ORDER = { "arcane", "obsidian", "carbon", "noir", "slate", "borderless" }

local DEFAULTS = {
    language = nil, -- auto-detected on first load (WoWTR -> trTR, else GetLocale(), else enUS)
    theme = "arcane",
    alpha = 0.70,
    scale = 1.0,
    fontSize = 11,
    soundKey = "tell",
    playSound = true,
    showToast = true,
    autoOpen = false,
    combatHide = true,
    autoBusy = false,
    autoBusyMsg = nil,
    sendTemplatesInEnglish = true,
    requestsFilter = true,
    defaultPopout = true,
    popoutOnReply = true,
    autoInvite = false,
    autoInviteKeywords = "inv,123",
    autoInviteFriendsOnly = true,
    autoPruneDays = 0,
    customTemplates = {},
    showMinimap = true,
    showWidget = true,
    showFriendsOverlay = true,
    showMsgLocation = true,
    showMsgClass = true,
    showMsgLevel = true,
    msgClassStyle = "icon",
    showJoinLeave = true,
    mergeSameRosterSessions = false,
    sessionCharScope = "char",
    minimapAngle = 232,
    conversations = {},
    channels = {},
    sessions = {},
    guildHistories = {},
}

function CP:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(tostring(msg))
    end
end

function CP:GetTheme()
    local key = (SocialPulseDB and SocialPulseDB.theme) or "obsidian"
    if not self.THEMES[key] then
        if SocialPulseDB then SocialPulseDB.theme = "obsidian" end
        key = "obsidian"
    end
    return self.THEMES[key]
end

function CP:SetTheme(key)
    if not self.THEMES[key] then return end
    SocialPulseDB.theme = key
    if self.ApplyTheme then self:ApplyTheme() end
    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshSettingsUI then self:RefreshSettingsUI() end
    self:Print(string.format(self:L("MSG_THEME_SET"), self.THEMES[key].name))
end

function CP:GetChatFontSize()
    local sz = (SocialPulseDB and SocialPulseDB.fontSize) or 11
    if sz < 9 then sz = 9 end
    if sz > 20 then sz = 20 end
    return sz
end

function CP:AdjustChatFontSize(delta)
    local cur = self:GetChatFontSize()
    local nxt = math.max(9, math.min(20, cur + (delta or 0)))
    if nxt == cur then return end
    if SocialPulseDB then
        SocialPulseDB.fontSize = nxt
    end
    if self.ApplySmartFonts then self:ApplySmartFonts() end
    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshPopouts then self:RefreshPopouts() end
end

function CP:PlayNotifySound(overrideKey)
    local key = overrideKey or (SocialPulseDB and SocialPulseDB.soundKey) or "tell"
    if not overrideKey and SocialPulseDB and SocialPulseDB.playSound == false then return end
    local info = self.SOUNDS[key]
    if info and info.id and PlaySound then
        pcall(PlaySound, info.id, "Master")
    end
end

function CP:StripRealm(name)
    if not name then return "" end
    local short = strsplit("-", name)
    return short or name
end

function CP:NormalizeKey(name, isBNet, bnetID, battleTag)
    if isBNet then
        if battleTag and battleTag ~= "" then
            return "bnet:" .. string.lower(battleTag)
        end
        if bnetID then
            return "bnet:" .. tostring(bnetID)
        end
    end
    local clean = tostring(name or ""):gsub("%s+", "")
    return "char:" .. string.lower(clean)
end

function CP:ResolveBNetAccountInfo(bnetID)
    if not bnetID then return nil, nil end
    if C_BattleNet and C_BattleNet.GetAccountInfoByID then
        local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnetID)
        if ok and type(info) == "table" then
            local accName = (not IsSecret(info.accountName) and type(info.accountName) == "string" and info.accountName ~= "") and info.accountName or nil
            local tag = (not IsSecret(info.battleTag) and type(info.battleTag) == "string" and info.battleTag ~= "") and info.battleTag or nil
            return accName, tag
        end
    end
    return nil, nil
end

function CP:GetClassHex(classFile)
    if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return string.format("%02x%02x%02x", math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))
    end
    return "38BDF8"
end

function CP:GetClassColorRGB(classFile)
    if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return c.r, c.g, c.b
    end
    return 0.85, 0.90, 0.96
end

function CP:GetClassDisplayName(classFile)
    if not classFile or classFile == "" then return nil end
    if LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile] then
        return LOCALIZED_CLASS_NAMES_MALE[classFile]
    end
    return classFile:sub(1, 1):upper() .. classFile:sub(2):lower()
end

function CP:GetClassIconMarkup(classFile, size)
    if not classFile or not CLASS_ICON_TCOORDS then return nil end
    local tc = CLASS_ICON_TCOORDS[classFile]
    if not tc then return nil end
    local s = size or 13
    local x1 = math.floor(tc[1] * 256 + 4)
    local x2 = math.floor(tc[2] * 256 - 4)
    local y1 = math.floor(tc[3] * 256 + 4)
    local y2 = math.floor(tc[4] * 256 - 4)
    return string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t", s, s, x1, x2, y1, y2)
end

function CP:FormatExportMeta(m)
    if not m then return "" end
    local showClass = SocialPulseDB and SocialPulseDB.showMsgClass == true
    local showLevel = SocialPulseDB and SocialPulseDB.showMsgLevel == true
    local showLoc = SocialPulseDB and SocialPulseDB.showMsgLocation == true
    local infoParts = {}
    if showLevel and m.level and m.level > 0 then
        infoParts[#infoParts + 1] = tostring(m.level)
    end
    if showClass and m.classFile and m.classFile ~= "" then
        local cn = self:GetClassDisplayName(m.classFile)
        if cn then infoParts[#infoParts + 1] = cn end
    end
    local out = ""
    if #infoParts > 0 then
        out = out .. " (" .. table.concat(infoParts, " ") .. ")"
    end
    if showLoc and m.zone and m.zone ~= "" then
        out = out .. " [" .. m.zone .. "]"
    end
    return out
end

-- Gather player metadata from Friends / Guild / Group if available
function CP:LookupPlayerMeta(name)
    local meta = { isFriend = false, isGuild = false, isGroup = false, online = nil, classFile = nil, zone = nil, level = nil }
    if not name or name == "" then return meta end
    local shortTarget = string.lower(self:StripRealm(name))

    -- Check Friends List (Modern C_FriendList or Classic GetFriendInfo)
    if C_FriendList and C_FriendList.GetNumFriends then
        local n = C_FriendList.GetNumFriends() or 0
        for i = 1, n do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.name and string.lower(self:StripRealm(info.name)) == shortTarget then
                meta.isFriend = true
                meta.online = info.connected
                meta.zone = info.area
                meta.level = info.level
                if info.className then
                    for cf, locName in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do
                        if locName == info.className then meta.classFile = cf break end
                    end
                    if not meta.classFile then
                        for cf, locName in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do
                            if locName == info.className then meta.classFile = cf break end
                        end
                    end
                end
                break
            end
        end
    elseif GetNumFriends and GetFriendInfo then
        local n = GetNumFriends() or 0
        for i = 1, n do
            local fname, flevel, fclass, farea, fconnected = GetFriendInfo(i)
            if fname and string.lower(self:StripRealm(fname)) == shortTarget then
                meta.isFriend = true
                meta.online = fconnected
                meta.zone = farea
                meta.level = flevel
                break
            end
        end
    end

    -- Check Guild Roster
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        local gCount = GetNumGuildMembers() or 0
        for i = 1, gCount do
            local gName, _, _, gLevel, _, gZone, _, _, gOnline, _, gClass = GetGuildRosterInfo(i)
            if gName and string.lower(self:StripRealm(gName)) == shortTarget then
                meta.isGuild = true
                meta.online = gOnline
                meta.zone = meta.zone or gZone
                meta.level = meta.level or gLevel
                meta.classFile = meta.classFile or gClass
                break
            end
        end
    end

    -- Check Party / Raid (GetRaidRosterInfo works across zones even when UnitLevel returns 0)
    if IsInGroup and IsInGroup() then
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        if GetRaidRosterInfo and count > 0 then
            for i = 1, count do
                local okR, rName, _, _, rLevel, _, rClassFile, rZone, rOnline = pcall(GetRaidRosterInfo, i)
                if okR and rName and not IsSecret(rName) and string.lower(self:StripRealm(rName)) == shortTarget then
                    meta.isGroup = true
                    if meta.online == nil and rOnline ~= nil then meta.online = rOnline and true or false end
                    if rClassFile and not IsSecret(rClassFile) and rClassFile ~= "" then meta.classFile = meta.classFile or rClassFile end
                    if rLevel and not IsSecret(rLevel) and rLevel > 0 then meta.level = meta.level or rLevel end
                    if rZone and not IsSecret(rZone) and rZone ~= "" then meta.zone = meta.zone or rZone end
                    break
                end
            end
        end
        local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
        local limit = (prefix == "raid") and count or 4
        for i = 1, limit do
            local unit = prefix .. i
            if UnitExists and UnitExists(unit) then
                local uName = UnitName(unit)
                if uName and not IsSecret(uName) and string.lower(self:StripRealm(uName)) == shortTarget then
                    meta.isGroup = true
                    meta.online = UnitIsConnected and UnitIsConnected(unit)
                    local _, cf = UnitClass(unit)
                    meta.classFile = meta.classFile or cf
                    local lv = UnitLevel and UnitLevel(unit)
                    if lv and lv > 0 then meta.level = meta.level or lv end
                    break
                end
            end
        end
    end

    -- Check nearby live units (target / mouseover / focus) for strangers in range
    if not meta.level or not meta.classFile or not meta.zone then
        for _, unit in ipairs({ "target", "mouseover", "focus" }) do
            if UnitExists and UnitExists(unit) and UnitIsPlayer and UnitIsPlayer(unit) then
                local uName = UnitName and UnitName(unit)
                if uName and not IsSecret(uName) and string.lower(self:StripRealm(uName)) == shortTarget then
                    if meta.online == nil then meta.online = true end
                    if UnitClass then
                        local _, cf = UnitClass(unit)
                        if cf and cf ~= "" then meta.classFile = meta.classFile or cf end
                    end
                    local lv = UnitLevel and UnitLevel(unit)
                    if lv and lv > 0 then meta.level = meta.level or lv end
                    local curZ = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
                    if curZ and not IsSecret(curZ) and curZ ~= "" then meta.zone = meta.zone or curZ end
                    break
                end
            end
        end
    end

    return meta
end

function CP:GetOrCreateConversation(name, isBNet, bnetID, guid, battleTag)
    local conv, key
    if isBNet then
        local accName, resolvedTag = self:ResolveBNetAccountInfo(bnetID)
        battleTag = (battleTag and battleTag ~= "") and battleTag or resolvedTag
        if (not name or name == "") and accName then
            name = accName
        end
        -- Match existing B.net conversation by persistent BattleTag first
        if battleTag then
            local tagLow = string.lower(battleTag)
            for k, c in pairs(SocialPulseDB.conversations) do
                if c and c.isBNet and c.battleTag and string.lower(c.battleTag) == tagLow then
                    conv = c
                    key = k
                    break
                end
            end
        end
        -- Fall back to legacy numeric bnetID key if not owned by a different BattleTag
        if not conv and bnetID then
            local legacyKey = "bnet:" .. tostring(bnetID)
            local c = SocialPulseDB.conversations[legacyKey]
            if c and c.isBNet and (not c.battleTag or (battleTag and string.lower(c.battleTag) == string.lower(battleTag))) then
                conv = c
                key = legacyKey
            end
        end
        key = key or self:NormalizeKey(name, true, bnetID, battleTag)
        conv = conv or SocialPulseDB.conversations[key]
    else
        key = self:NormalizeKey(name, false, nil)
        conv = SocialPulseDB.conversations[key]
    end

    if not conv then
        local meta = isBNet and { isFriend = true, online = true } or self:LookupPlayerMeta(name)
        local classFile = meta.classFile
        if not classFile and guid and not IsSecret(guid) and GetPlayerInfoByGUID then
            local ok, _, engClass = pcall(GetPlayerInfoByGUID, guid)
            if ok and engClass then classFile = engClass end
        end

        local known = isBNet or meta.isFriend or meta.isGuild or meta.isGroup
        local isReq = (SocialPulseDB.requestsFilter ~= false) and (not known)

        conv = {
            key = key,
            name = name,
            shortName = self:StripRealm(name),
            isBNet = isBNet and true or false,
            bnetID = bnetID,
            battleTag = isBNet and battleTag or nil,
            classFile = classFile,
            zone = meta.zone,
            level = meta.level,
            isFriend = (isBNet or meta.isFriend or meta.isGuild) and true or false,
            online = meta.online,
            pinned = false,
            muted = false,
            isRequest = isReq,
            unread = 0,
            lastTime = time(),
            draft = "",
            note = "",
            messages = {},
        }
        SocialPulseDB.conversations[key] = conv
    else
        -- Refresh metadata if newly available (including live B.net K-string name & session ID)
        if name and name ~= "" then
            conv.name = name
            conv.shortName = self:StripRealm(name)
        end
        if conv.isBNet then
            if bnetID then conv.bnetID = bnetID end
            if battleTag then conv.battleTag = battleTag end
        end
        if guid and not IsSecret(guid) and not conv.classFile and GetPlayerInfoByGUID then
            local ok, _, engClass = pcall(GetPlayerInfoByGUID, guid)
            if ok and engClass then conv.classFile = engClass end
        end
        if not conv.isBNet then
            local meta = self:LookupPlayerMeta(conv.name)
            if meta.classFile then conv.classFile = meta.classFile end
            if meta.zone then conv.zone = meta.zone end
            if meta.level then conv.level = meta.level end
            if meta.online ~= nil then conv.online = meta.online end
            if meta.isFriend or meta.isGuild then
                conv.isFriend = true
                conv.isRequest = false
            end
        end
    end
    return conv
end

function CP:ResolveSenderZone(dir, sender, isBNet, bnetID)
    if dir == "out" then
        local z = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
        if z and not IsSecret(z) and z ~= "" then return z end
        return nil
    end
    if isBNet then
        if self.GetBNetZoneByID then
            local bz = self:GetBNetZoneByID(bnetID, sender)
            if bz and bz ~= "" then return bz end
        end
        return nil
    end
    if not sender or sender == "" then return nil end
    local shortLow = string.lower(self:StripRealm(sender))

    -- 1. Check Raid / Party roster (GetRaidRosterInfo returns exact zone for raid & party members)
    if IsInGroup and IsInGroup() then
        local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        if GetRaidRosterInfo and n > 0 then
            for i = 1, n do
                local okR, rName, _, _, _, _, _, rZone = pcall(GetRaidRosterInfo, i)
                if okR and rName and not IsSecret(rName) and string.lower(self:StripRealm(rName)) == shortLow then
                    if rZone and not IsSecret(rZone) and rZone ~= "" then return rZone end
                    break
                end
            end
        end
        local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
        local limit = (prefix == "raid") and n or 4
        if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
            for i = 1, limit do
                local unit = prefix .. i
                if UnitExists and UnitExists(unit) then
                    local uName = UnitName and UnitName(unit)
                    if uName and not IsSecret(uName) and string.lower(self:StripRealm(uName)) == shortLow then
                        local okM, mapID = pcall(C_Map.GetBestMapForUnit, unit)
                        if okM and mapID then
                            local okI, mapInfo = pcall(C_Map.GetMapInfo, mapID)
                            if okI and mapInfo and mapInfo.name and mapInfo.name ~= "" then
                                return mapInfo.name
                            end
                        end
                        break
                    end
                end
            end
        end
    end

    -- 2. Friends list & Guild roster
    local meta = self:LookupPlayerMeta(sender)
    if meta and meta.zone and meta.zone ~= "" then
        return meta.zone
    end
    return nil
end

function CP:ResolveSenderSnapshot(dir, sender, isBNet, bnetID, guid, conv)
    if dir == "out" then
        local z = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
        if z and (IsSecret(z) or z == "") then z = nil end
        local cf = nil
        if UnitClass then
            local _, eng = UnitClass("player")
            cf = eng
        end
        local lv = UnitLevel and UnitLevel("player")
        if lv and lv <= 0 then lv = nil end
        return z, cf, lv
    end

    if isBNet then
        local z, cf, lv = nil, nil, nil
        if self.GetBNetMetaByID then
            z, cf, lv = self:GetBNetMetaByID(bnetID, sender)
        elseif self.GetBNetZoneByID then
            z = self:GetBNetZoneByID(bnetID, sender)
        end
        if conv then
            cf = cf or conv.classFile
            lv = lv or (conv.level and conv.level > 0 and conv.level or nil)
            z = z or conv.zone
        end
        return z, cf, lv
    end

    local z = self:ResolveSenderZone(dir, sender, false, nil)
    local cf, lv = nil, nil
    if guid and not IsSecret(guid) and GetPlayerInfoByGUID then
        local ok, _, engClass = pcall(GetPlayerInfoByGUID, guid)
        if ok and engClass and engClass ~= "" then cf = engClass end
    end
    if sender and sender ~= "" then
        local meta = self:LookupPlayerMeta(sender)
        if meta then
            z = z or (meta.zone and meta.zone ~= "" and meta.zone or nil)
            cf = cf or meta.classFile
            if meta.level and meta.level > 0 then lv = meta.level end
        end
    end
    if conv then
        cf = cf or conv.classFile
        lv = lv or (conv.level and conv.level > 0 and conv.level or nil)
    end
    return z, cf, lv
end

function CP:AppendMessage(conv, dir, text, senderName, zone, classFile, level)
    if not conv or not text or text == "" then return end
    local now = time()
    table.insert(conv.messages, {
        dir = dir, -- "in" | "out" | "sys"
        text = text,
        time = now,
        sender = senderName or (dir == "out" and self:L("YOU") or conv.shortName),
        zone = (zone and zone ~= "") and zone or nil,
        classFile = (classFile and classFile ~= "") and classFile or nil,
        level = (level and level > 0) and level or nil,
    })
    conv.lastTime = now
end

function CP:GetTotalUnread()
    local total = 0
    if not SocialPulseDB or not SocialPulseDB.conversations then return 0 end
    for _, conv in pairs(SocialPulseDB.conversations) do
        if not conv.muted and (conv.unread or 0) > 0 then
            if (not self.ShouldNotifyConversation) or self:ShouldNotifyConversation(conv) then
                total = total + (conv.unread or 0)
            end
        end
    end
    return total
end

function CP:MarkRead(key)
    local conv = key and SocialPulseDB.conversations[key]
    if conv then
        conv.unread = 0
        if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
        if self.UpdateWidget then self:UpdateWidget() end
        if self.RefreshFriendsOverlay then self:RefreshFriendsOverlay() end
    end
end

function CP:MarkAllRead()
    if not SocialPulseDB or not SocialPulseDB.conversations then return end
    for _, conv in pairs(SocialPulseDB.conversations) do
        if conv then conv.unread = 0 end
    end
    if self.HideToast then self:HideToast() end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshPopouts then self:RefreshPopouts() end
    if self.RefreshFriendsOverlay then self:RefreshFriendsOverlay() end
end

function CP:SelectConversation(key)
    if not key or not SocialPulseDB.conversations[key] then return end
    self.activeChannel = "whisper"
    self.activeKey = key
    self:MarkRead(key)
    if self.RefreshUI then self:RefreshUI() end
end

-- Channel helpers (Guild / Party / Raid)
function CP:IsChannelAvailable(chanId)
    if chanId == "whisper" then return true end
    if chanId == "guild" then
        return (IsInGuild and IsInGuild()) and true or false
    elseif chanId == "party" then
        if IsInGroup and IsInGroup() then return true end
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return true end
        if GetNumPartyMembers and (GetNumPartyMembers() or 0) > 0 then return true end
        return false
    elseif chanId == "raid" then
        if IsInRaid and IsInRaid() then return true end
        if GetNumRaidMembers and (GetNumRaidMembers() or 0) > 0 then return true end
        return false
    end
    return false
end

-- Character & Guild scoping helpers
function CP:GetPlayerIdentity()
    local name = (UnitName and UnitName("player")) or "Player"
    if IsSecret(name) or name == "" then name = "Player" end
    local shortName = self:StripRealm(name)
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
    if IsSecret(realm) then realm = "" end
    realm = tostring(realm or ""):gsub("%s+", "")
    local charKey = (realm ~= "") and (shortName .. "-" .. realm) or shortName
    local charClass = nil
    if UnitClass then
        local _, eng = UnitClass("player")
        charClass = eng
    end
    return charKey, shortName, charClass, realm
end

function CP:GetCurrentGuildKey()
    if not (IsInGuild and IsInGuild()) then return nil, nil, nil end
    local gName = GetGuildInfo and GetGuildInfo("player")
    if not gName or IsSecret(gName) or gName == "" then return nil, nil, nil end
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
    if IsSecret(realm) then realm = "" end
    realm = tostring(realm or ""):gsub("%s+", "")
    local gKey = (realm ~= "") and (gName .. "-" .. realm) or gName
    return gKey, gName, realm
end

function CP:EnsureGuildBucket(guildKey, guildName, realm)
    if not SocialPulseDB then return nil end
    if type(SocialPulseDB.guildHistories) ~= "table" then SocialPulseDB.guildHistories = {} end
    if not guildKey or guildKey == "" then return nil end
    local b = SocialPulseDB.guildHistories[guildKey]
    if not b then
        b = {
            id = "guild",
            guildKey = guildKey,
            guildName = guildName or guildKey,
            realm = realm or "",
            messages = {},
            unread = 0,
            draft = "",
            lastTime = 0,
        }
        SocialPulseDB.guildHistories[guildKey] = b
    else
        b.id = "guild"
        b.guildKey = guildKey
        if guildName and guildName ~= "" then b.guildName = guildName end
        if realm and realm ~= "" then b.realm = realm end
        if type(b.messages) ~= "table" then b.messages = {} end
        if b.unread == nil then b.unread = 0 end
        if b.draft == nil then b.draft = "" end
    end
    return b
end

function CP:MigrateLegacyGuildHistory()
    if not SocialPulseDB then return end
    local legacy = SocialPulseDB.channels and SocialPulseDB.channels.guild and SocialPulseDB.channels.guild.messages
    if not (legacy and #legacy > 0) then return end
    local gKey, gName, gRealm = self:GetCurrentGuildKey()
    if not gKey then return end
    local bucket = self:EnsureGuildBucket(gKey, gName, gRealm)
    if not bucket then return end
    for i = 1, #legacy do
        table.insert(bucket.messages, legacy[i])
    end
    while #bucket.messages > 500 do
        table.remove(bucket.messages, 1)
    end
    local lastM = bucket.messages[#bucket.messages]
    bucket.lastTime = math.max(bucket.lastTime or 0, (lastM and lastM.time) or time())
    SocialPulseDB.channels.guild.messages = {}
end

function CP:GetGuildHistoryList()
    if not SocialPulseDB then return {} end
    if type(SocialPulseDB.guildHistories) ~= "table" then SocialPulseDB.guildHistories = {} end
    local curKey, curName, curRealm = self:GetCurrentGuildKey()
    if curKey then
        self:EnsureGuildBucket(curKey, curName, curRealm)
    end
    local out = {}
    for k, b in pairs(SocialPulseDB.guildHistories) do
        if b and ((k == curKey) or (b.messages and #b.messages > 0)) then
            out[#out + 1] = b
        end
    end
    table.sort(out, function(a, b)
        local aCur = (curKey ~= nil and a.guildKey == curKey)
        local bCur = (curKey ~= nil and b.guildKey == curKey)
        if aCur ~= bCur then return aCur end
        return (a.lastTime or 0) > (b.lastTime or 0)
    end)
    return out
end

function CP:GetActiveGuildBucket()
    if not SocialPulseDB then return self.channels and self.channels.guild end
    self:MigrateLegacyGuildHistory()
    if type(SocialPulseDB.guildHistories) ~= "table" then SocialPulseDB.guildHistories = {} end
    local curKey, curName, curRealm = self:GetCurrentGuildKey()
    if self.activeGuildKey and SocialPulseDB.guildHistories[self.activeGuildKey] then
        local b = SocialPulseDB.guildHistories[self.activeGuildKey]
        if (b.guildKey == curKey) or (b.messages and #b.messages > 0) then
            return b
        end
    end
    if curKey then
        self.activeGuildKey = curKey
        return self:EnsureGuildBucket(curKey, curName, curRealm)
    end
    local list = self:GetGuildHistoryList()
    if list[1] then
        self.activeGuildKey = list[1].guildKey
        return list[1]
    end
    return self.channels and self.channels.guild
end

function CP:SelectGuildHistory(guildKey)
    if not guildKey then return end
    self.activeGuildKey = guildKey
    local b = SocialPulseDB and SocialPulseDB.guildHistories and SocialPulseDB.guildHistories[guildKey]
    if b then b.unread = 0 end
    if self.channels and self.channels.guild then
        local sum = 0
        for _, gb in pairs((SocialPulseDB and SocialPulseDB.guildHistories) or {}) do
            sum = sum + (gb and gb.unread or 0)
        end
        self.channels.guild.unread = sum
    end
    if self.RefreshUI then self:RefreshUI() end
end

function CP:CycleGuildHistory()
    local list = self:GetGuildHistoryList()
    if #list <= 1 then return end
    local cur = self:GetActiveGuildBucket()
    local curKey = cur and cur.guildKey
    local nextIdx = 1
    for i, b in ipairs(list) do
        if b.guildKey == curKey then
            nextIdx = (i % #list) + 1
            break
        end
    end
    self:SelectGuildHistory(list[nextIdx].guildKey)
end

function CP:GetChannelStatusText(chanId, guildBucket)
    if chanId == "guild" then
        local b = guildBucket or self:GetActiveGuildBucket()
        local savedCount = (b and b.messages) and #b.messages or 0
        local savedSuffix = (savedCount > 0) and ("  •  |cff94A3B8" .. tostring(savedCount) .. " saved|r") or ""
        local curKey, curName = self:GetCurrentGuildKey()
        local isCurrent = (curKey ~= nil and b and b.guildKey == curKey)

        if not self:IsChannelAvailable("guild") then
            if b and b.guildName and b.guildName ~= "" then
                return "<" .. b.guildName .. ">  •  |cff94A3B8Archived guild|r" .. savedSuffix
            end
            return "|cff94A3B8" .. self:L("NOT_IN_GUILD") .. "|r" .. savedSuffix
        end
        if b and b.guildKey and not isCurrent then
            return "<" .. (b.guildName or b.guildKey) .. ">  •  |cff94A3B8Other guild archive|r" .. savedSuffix
        end
        local gName = curName or (GetGuildInfo and GetGuildInfo("player"))
        local onlineCount = 0
        if GetNumGuildMembers then
            local _, online = GetNumGuildMembers()
            if online and online > 0 then onlineCount = online end
        end
        local parts = {}
        if gName and gName ~= "" then table.insert(parts, "<" .. gName .. ">") end
        if onlineCount > 0 then
            table.insert(parts, "|cff22C55E" .. tostring(onlineCount) .. " " .. self:L("ONLINE") .. "|r")
        end
        return ((#parts > 0) and table.concat(parts, "  •  ") or self:L("CHAN_GUILD")) .. savedSuffix
    end

    local ch = self.channels and self.channels[chanId]
    local savedCount = (ch and ch.messages) and #ch.messages or 0
    local savedSuffix = (savedCount > 0) and ("  •  |cff94A3B8" .. tostring(savedCount) .. " saved|r") or ""
    if chanId == "party" then
        if not self:IsChannelAvailable("party") then
            return "|cff94A3B8" .. self:L("NOT_IN_PARTY") .. "|r" .. savedSuffix
        end
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or ((GetNumPartyMembers and GetNumPartyMembers() or 0) + 1)
        return string.format(self:L("CHAN_MEMBERS"), math.max(1, count)) .. savedSuffix
    elseif chanId == "raid" then
        if not self:IsChannelAvailable("raid") then
            return "|cff94A3B8" .. self:L("NOT_IN_RAID") .. "|r" .. savedSuffix
        end
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or (GetNumRaidMembers and GetNumRaidMembers() or 0)
        return string.format(self:L("CHAN_MEMBERS"), math.max(1, count)) .. savedSuffix
    end
    return ""
end

function CP:SelectChannel(chanId)
    if not self.CHANNEL_META[chanId] then return end
    self.activeChannel = chanId
    if chanId == "guild" then
        local b = self:GetActiveGuildBucket()
        if b then b.unread = 0 end
        if self.channels.guild then self.channels.guild.unread = 0 end
    elseif chanId ~= "whisper" and self.channels[chanId] then
        self.channels[chanId].unread = 0
    end
    if chanId == "party" or chanId == "raid" then
        self:SyncGroupSessions()
        local list = self:GetFilteredSessions(chanId, "")
        local cur = self:GetSessionById(chanId, self.activeSessionId[chanId])
        if not cur then
            self.activeSessionId[chanId] = list[1] and list[1].id or nil
        end
        local sel = self:GetSessionById(chanId, self.activeSessionId[chanId])
        if sel then sel.unread = 0 end
    end
    if self.RefreshUI then self:RefreshUI() end
end

-- Per-Session Party & Raid History
local sessionSeq = 0

local function GetCurrentZoneAndInstance()
    local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
    if IsSecret(zone) then zone = "" end
    local inInst = false
    if IsInInstance then
        local ok, isInst, instType = pcall(IsInInstance)
        if ok and isInst and (instType == "party" or instType == "raid" or instType == "pvp" or instType == "arena" or instType == "scenario") then
            inInst = true
        end
    end
    if zone == "" then zone = "Azeroth" end
    return zone, inInst
end

local function SnapshotGroupMembers(chanId)
    local members = {}
    local seen = {}
    if not (IsInGroup and IsInGroup()) then return members end
    local isRaid = (chanId == "raid") or (IsInRaid and IsInRaid())
    local count = isRaid and ((GetNumGroupMembers and GetNumGroupMembers()) or 0) or 4
    local prefix = isRaid and "raid" or "party"
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists and UnitExists(unit) and UnitIsPlayer and UnitIsPlayer(unit) and not (UnitIsUnit and UnitIsUnit(unit, "player")) then
            local nm = UnitName and UnitName(unit)
            if nm and not IsSecret(nm) and nm ~= "" and nm ~= (UNKNOWNOBJECT or "Unknown") then
                local short = CP:StripRealm(nm)
                local low = string.lower(short)
                if not seen[low] then
                    seen[low] = true
                    members[#members + 1] = short
                end
            end
        end
    end
    table.sort(members)
    return members
end

local function MergeMembers(dst, src)
    local seen = {}
    for _, n in ipairs(dst) do seen[string.lower(n)] = true end
    for _, n in ipairs(src) do
        local low = string.lower(n)
        if not seen[low] then
            seen[low] = true
            dst[#dst + 1] = n
        end
    end
end

function CP:GetSessionList(chanId)
    if not SocialPulseDB then return {} end
    if type(SocialPulseDB.sessions) ~= "table" then SocialPulseDB.sessions = {} end
    if type(SocialPulseDB.sessions[chanId]) ~= "table" then SocialPulseDB.sessions[chanId] = {} end
    return SocialPulseDB.sessions[chanId]
end

function CP:GetSessionById(chanId, sid)
    if not (chanId and sid) then return nil end
    for _, s in ipairs(self:GetSessionList(chanId)) do
        if s and s.id == sid then return s end
    end
    return nil
end

function CP:GetActiveSession(chanId)
    for _, s in ipairs(self:GetSessionList(chanId)) do
        if s and s.active then return s end
    end
    return nil
end

function CP:EnforceSessionCap(chanId)
    local list = self:GetSessionList(chanId)
    local unpinned = 0
    for _, s in ipairs(list) do
        if s and (not s.pinned) and (not s.active) then
            unpinned = unpinned + 1
        end
    end
    while unpinned > (self.SESSION_MAX_COUNT or 40) do
        local oldestIdx, oldestTime = nil, math.huge
        for idx, s in ipairs(list) do
            if s and (not s.pinned) and (not s.active) then
                local lt = tonumber(s.lastTime or s.startedAt) or 0
                if lt < oldestTime then
                    oldestTime = lt
                    oldestIdx = idx
                end
            end
        end
        if not oldestIdx then break end
        local rem = table.remove(list, oldestIdx)
        if rem and self.activeSessionId[chanId] == rem.id then
            self.activeSessionId[chanId] = nil
        end
        unpinned = unpinned - 1
    end
end

CP.liveGroupRoster = { party = nil, raid = nil }

local function RosterSignature(members)
    if type(members) ~= "table" or #members == 0 then return nil end
    local seen, sorted = {}, {}
    for _, n in ipairs(members) do
        local low = string.lower(tostring(n or ""))
        if low ~= "" and not seen[low] then
            seen[low] = true
            sorted[#sorted + 1] = low
        end
    end
    if #sorted == 0 then return nil end
    table.sort(sorted)
    return table.concat(sorted, ",")
end

local function BuildRosterMap(members)
    local map = {}
    for _, n in ipairs(members or {}) do
        local low = string.lower(tostring(n or ""))
        if low ~= "" then map[low] = n end
    end
    return map
end

local function SessionHasChatMessages(sess)
    if not sess or type(sess.messages) ~= "table" then return false end
    for _, m in ipairs(sess.messages) do
        if m and m.dir ~= "sys" then return true end
    end
    return false
end

function CP:GetSessionDisplayTitle(sess)
    if not sess then return "Session" end
    if sess.customName and sess.customName ~= "" then
        return sess.customName
    end
    return (sess.zone and sess.zone ~= "") and sess.zone or "Session"
end

function CP:RenameSession(chanId, sid, newName)
    local s = self:GetSessionById(chanId, sid)
    if not s then return end
    local clean = tostring(newName or ""):gsub("^%s+", ""):gsub("%s+$", "")
    s.customName = (clean ~= "") and clean or nil
    if self.RefreshUI then self:RefreshUI() end
end

function CP:SetSessionNote(chanId, sid, note)
    local s = self:GetSessionById(chanId, sid)
    if not s then return end
    local clean = tostring(note or ""):gsub("^%s+", ""):gsub("%s+$", "")
    s.note = (clean ~= "") and clean or nil
    if self.RefreshUI then self:RefreshUI() end
end

function CP:TryMergeSessionByRoster(chanId, finishedSess)
    if not (SocialPulseDB and SocialPulseDB.mergeSameRosterSessions) then return false end
    if not finishedSess or not SessionHasChatMessages(finishedSess) then return false end
    local sig = RosterSignature(finishedSess.members)
    if not sig then return false end

    local list = self:GetSessionList(chanId)
    local target, targetTime = nil, -1
    for _, s in ipairs(list) do
        if s and s ~= finishedSess and not s.active and not s.isDemo then
            local sameChar = (not s.charKey) or (not finishedSess.charKey) or (s.charKey == finishedSess.charKey)
            if sameChar and RosterSignature(s.members) == sig then
                local lt = tonumber(s.lastTime or s.startedAt) or 0
                if lt > targetTime then
                    target = s
                    targetTime = lt
                end
            end
        end
    end
    if not target then return false end

    target.messages = target.messages or {}
    local startT = finishedSess.startedAt or time()
    local zLabel = (finishedSess.zone and finishedSess.zone ~= "") and finishedSess.zone or "Azeroth"
    table.insert(target.messages, {
        dir = "sys",
        sysType = "session",
        text = "Session resumed — " .. zLabel .. " (" .. date("%b %d %H:%M", startT) .. ")",
        time = startT,
    })
    for _, m in ipairs(finishedSess.messages or {}) do
        table.insert(target.messages, m)
    end
    local maxCap = math.max(600, (self.SESSION_MAX_MSGS or 300) * 2)
    while #target.messages > maxCap do
        table.remove(target.messages, 1)
    end
    target.lastTime = math.max(target.lastTime or 0, finishedSess.lastTime or startT)
    if finishedSess.inInstance and finishedSess.zone and finishedSess.zone ~= "" then
        target.zone = finishedSess.zone
        target.inInstance = true
    end
    if (not target.note or target.note == "") and finishedSess.note and finishedSess.note ~= "" then
        target.note = finishedSess.note
    end
    if finishedSess.pinned then target.pinned = true end

    for idx, s in ipairs(list) do
        if s == finishedSess then
            table.remove(list, idx)
            break
        end
    end
    if self.activeSessionId[chanId] == finishedSess.id then
        self.activeSessionId[chanId] = target.id
    end
    return true
end

function CP:FinalizeActiveSessionsOnLogout()
    for _, chanId in ipairs({ "party", "raid" }) do
        local list = self:GetSessionList(chanId)
        local active = self:GetActiveSession(chanId)
        if active then
            active.active = false
            self.liveGroupRoster[chanId] = nil
            if not SessionHasChatMessages(active) then
                for idx, s in ipairs(list) do
                    if s == active then table.remove(list, idx) break end
                end
            else
                if not self:TryMergeSessionByRoster(chanId, active) then
                    self:EnforceSessionCap(chanId)
                end
            end
        end
    end
end

function CP:SyncGroupSessions()
    if not SocialPulseDB then return end
    local inRaid = (IsInRaid and IsInRaid()) and true or false
    local inParty = (not inRaid) and self:IsChannelAvailable("party")
    local zone, inInst = GetCurrentZoneAndInstance()
    local now = time()

    for _, chanId in ipairs({ "party", "raid" }) do
        local list = self:GetSessionList(chanId)
        local isNowIn = (chanId == "raid") and inRaid or inParty
        local active = self:GetActiveSession(chanId)

        if isNowIn then
            local curMembers = SnapshotGroupMembers(chanId)
            local curMap = BuildRosterMap(curMembers)
            if not active then
                local cKey, cName, cClass = self:GetPlayerIdentity()
                sessionSeq = sessionSeq + 1
                active = {
                    id = chanId .. ":" .. tostring(now) .. ":" .. tostring(sessionSeq),
                    chanId = chanId,
                    charKey = cKey,
                    charName = cName,
                    charClass = cClass,
                    startedAt = now,
                    lastTime = now,
                    zone = zone,
                    inInstance = inInst,
                    members = curMembers,
                    active = true,
                    pinned = false,
                    unread = 0,
                    messages = {},
                }
                table.insert(list, 1, active)
                self.liveGroupRoster[chanId] = curMap
                if not self.activeSessionId[chanId] then
                    self.activeSessionId[chanId] = active.id
                end
            else
                local prevMap = self.liveGroupRoster[chanId]
                if prevMap then
                    local joined, left = {}, {}
                    for low, disp in pairs(curMap) do
                        if not prevMap[low] then joined[#joined + 1] = disp end
                    end
                    for low, disp in pairs(prevMap) do
                        if not curMap[low] then left[#left + 1] = disp end
                    end
                    table.sort(joined)
                    table.sort(left)
                    for _, disp in ipairs(joined) do
                        table.insert(active.messages, {
                            dir = "sys",
                            sysType = "roster",
                            action = "join",
                            text = disp .. " joined the " .. chanId .. ".",
                            time = now,
                            zone = zone,
                        })
                    end
                    for _, disp in ipairs(left) do
                        table.insert(active.messages, {
                            dir = "sys",
                            sysType = "roster",
                            action = "leave",
                            text = disp .. " left the " .. chanId .. ".",
                            time = now,
                            zone = zone,
                        })
                    end
                    if #joined > 0 or #left > 0 then
                        while #active.messages > (self.SESSION_MAX_MSGS or 300) do
                            table.remove(active.messages, 1)
                        end
                    end
                end
                self.liveGroupRoster[chanId] = curMap

                MergeMembers(active.members, curMembers)
                if inInst and (not active.inInstance or active.zone ~= zone) then
                    active.zone = zone
                    active.inInstance = true
                elseif (not active.zone or active.zone == "" or active.zone == "Azeroth") and zone ~= "" then
                    active.zone = zone
                end
            end
        elseif active then
            active.active = false
            self.liveGroupRoster[chanId] = nil
            if not SessionHasChatMessages(active) then
                for idx, s in ipairs(list) do
                    if s == active then
                        table.remove(list, idx)
                        break
                    end
                end
                if self.activeSessionId[chanId] == active.id then
                    self.activeSessionId[chanId] = list[1] and list[1].id or nil
                end
            else
                if not self:TryMergeSessionByRoster(chanId, active) then
                    self:EnforceSessionCap(chanId)
                end
            end
        else
            self.liveGroupRoster[chanId] = nil
        end
    end
end

function CP:GetFilteredSessions(chanId, query)
    local list = self:GetSessionList(chanId)
    local q = string.lower(tostring(query or "")):gsub("^%s+", ""):gsub("%s+$", "")
    local scope = (SocialPulseDB and SocialPulseDB.sessionCharScope) or "char"
    local curCharKey = self:GetPlayerIdentity()
    local out = {}
    for _, s in ipairs(list) do
        if s then
            local passScope = (scope == "all") or (s.active == true) or (s.charKey == curCharKey)
            local pass = passScope and (q == "")
            if passScope and not pass then
                if s.customName and string.find(string.lower(s.customName), q, 1, true) then pass = true end
                if not pass and s.note and string.find(string.lower(s.note), q, 1, true) then pass = true end
                if not pass and s.charName and string.find(string.lower(s.charName), q, 1, true) then pass = true end
                if not pass and s.zone and string.find(string.lower(s.zone), q, 1, true) then pass = true end
                if not pass and type(s.members) == "table" then
                    for _, mn in ipairs(s.members) do
                        if string.find(string.lower(mn), q, 1, true) then pass = true break end
                    end
                end
                if not pass and type(s.messages) == "table" then
                    for i = #s.messages, 1, -1 do
                        local m = s.messages[i]
                        if m and ((m.text and string.find(string.lower(m.text), q, 1, true))
                            or (m.sender and string.find(string.lower(m.sender), q, 1, true))) then
                            pass = true
                            break
                        end
                    end
                end
            end
            if pass then out[#out + 1] = s end
        end
    end
    table.sort(out, function(a, b)
        if (a.active and true or false) ~= (b.active and true or false) then
            return a.active == true
        end
        if (a.pinned and true or false) ~= (b.pinned and true or false) then
            return a.pinned == true
        end
        return (a.lastTime or a.startedAt or 0) > (b.lastTime or b.startedAt or 0)
    end)
    return out
end

function CP:SelectSession(chanId, sid)
    if not (chanId and sid) then return end
    local s = self:GetSessionById(chanId, sid)
    if not s then return end
    self.activeSessionId[chanId] = sid
    s.unread = 0
    if self.channels[chanId] then self.channels[chanId].unread = 0 end
    if self.RefreshUI then self:RefreshUI() end
end

function CP:TogglePinSession(chanId, sid)
    local s = self:GetSessionById(chanId, sid)
    if not s then return end
    s.pinned = not s.pinned
    if self.RefreshUI then self:RefreshUI() end
end

function CP:ClearSession(chanId, sid)
    local s = self:GetSessionById(chanId, sid)
    if not s then return end
    s.messages = {}
    s.unread = 0
    if self.RefreshUI then self:RefreshUI() end
end

function CP:DeleteSession(chanId, sid)
    local list = self:GetSessionList(chanId)
    for idx, s in ipairs(list) do
        if s and s.id == sid then
            if s.active then
                s.messages = {}
                s.unread = 0
            else
                table.remove(list, idx)
                if self.activeSessionId[chanId] == sid then
                    self.activeSessionId[chanId] = list[1] and list[1].id or nil
                end
            end
            break
        end
    end
    if self.RefreshUI then self:RefreshUI() end
end

function CP:FormatSessionExport(chanId, sid)
    local s = self:GetSessionById(chanId, sid)
    if not s or not s.messages or #s.messages == 0 then return "" end
    local showJL = (SocialPulseDB == nil) or (SocialPulseDB.showJoinLeave ~= false)
    local lines = {}
    for i = 1, #s.messages do
        local m = s.messages[i]
        if not (m.dir == "sys" and m.sysType == "roster" and not showJL) then
            local ts = m.time and date("%Y-%m-%d %H:%M", m.time) or ""
            if m.dir == "sys" then
                table.insert(lines, string.format("[%s] * %s", ts, self:StripWoWFormatting(m.text)))
            else
                local who = (m.dir == "out") and self:L("YOU") or (m.sender or "?")
                table.insert(lines, string.format("[%s] %s%s: %s", ts, who, self:FormatExportMeta(m), self:StripWoWFormatting(m.text)))
            end
        end
    end
    return table.concat(lines, "\n")
end

function CP:ClearChannel(chanId)
    if chanId == "guild" then
        local b = self:GetActiveGuildBucket()
        if not b then return end
        b.messages = {}
        b.unread = 0
        if self.channels and self.channels.guild then
            self.channels.guild.unread = 0
        end
        if self.RefreshUI then self:RefreshUI() end
        return
    end
    local ch = chanId and self.channels[chanId]
    if not ch then return end
    ch.messages = {}
    ch.unread = 0
    if self.RefreshUI then self:RefreshUI() end
end

function CP:FormatChannelExport(chanId)
    local ch = (chanId == "guild") and self:GetActiveGuildBucket() or (chanId and self.channels[chanId])
    if not ch or not ch.messages or #ch.messages == 0 then return "" end
    local lines = {}
    for i = 1, #ch.messages do
        local m = ch.messages[i]
        local ts = m.time and date("%Y-%m-%d %H:%M", m.time) or ""
        local who = (m.dir == "out") and self:L("YOU") or (m.sender or "?")
        table.insert(lines, string.format("[%s] %s%s: %s", ts, who, self:FormatExportMeta(m), self:StripWoWFormatting(m.text)))
    end
    return table.concat(lines, "\n")
end

function CP:HandleChannelMessage(chanId, sender, msg, guid, tag)
    if IsSecret(sender) or IsSecret(msg) then return end
    if not sender or sender == "" or not msg or msg == "" then return end
    local ch = self.channels[chanId]
    if not ch then return end

    local shortSender = self:StripRealm(sender)
    local pName = UnitName and UnitName("player") or ""
    local pGuid = UnitGUID and UnitGUID("player")
    local isSelf = false
    if guid and not IsSecret(guid) and pGuid and not IsSecret(pGuid) and guid == pGuid then
        isSelf = true
    elseif pName ~= "" and string.lower(shortSender) == string.lower(self:StripRealm(pName)) then
        isSelf = true
    end

    local dir = isSelf and "out" or "in"
    local senderZone, classFile, senderLevel = self:ResolveSenderSnapshot(dir, sender, false, nil, guid, nil)
    local msgObj = {
        dir = dir,
        text = msg,
        time = time(),
        sender = isSelf and self:L("YOU") or shortSender,
        fullSender = isSelf and nil or sender,
        classFile = classFile,
        level = senderLevel,
        tag = tag,
        zone = senderZone,
    }

    if chanId == "party" or chanId == "raid" then
        self:SyncGroupSessions()
        local sess = self:GetActiveSession(chanId)
        if not sess then
            local z, inInst = GetCurrentZoneAndInstance()
            local cKey, cName, cClass = self:GetPlayerIdentity()
            sessionSeq = sessionSeq + 1
            sess = {
                id = chanId .. ":" .. tostring(msgObj.time) .. ":" .. tostring(sessionSeq),
                chanId = chanId,
                charKey = cKey,
                charName = cName,
                charClass = cClass,
                startedAt = msgObj.time,
                lastTime = msgObj.time,
                zone = z,
                inInstance = inInst,
                members = SnapshotGroupMembers(chanId),
                active = true,
                pinned = false,
                unread = 0,
                messages = {},
            }
            table.insert(self:GetSessionList(chanId), 1, sess)
        end
        if not isSelf and shortSender ~= "" then
            MergeMembers(sess.members, { shortSender })
        end
        table.insert(sess.messages, msgObj)
        if #sess.messages > (self.SESSION_MAX_MSGS or 300) then
            table.remove(sess.messages, 1)
        end
        sess.lastTime = msgObj.time
        if not self.activeSessionId[chanId] then
            self.activeSessionId[chanId] = sess.id
        end

        if not isSelf then
            local mainVisible = self.mainFrame and self.mainFrame:IsShown()
            local isViewingThis = mainVisible and (self.activeChannel == chanId) and (self.activeSessionId[chanId] == sess.id)
            if not isViewingThis then
                sess.unread = (sess.unread or 0) + 1
                ch.unread = (ch.unread or 0) + 1
            end
        end
    else
        local targetCh = ch
        local curGKey, curGName, curGRealm = nil, nil, nil
        if chanId == "guild" then
            curGKey, curGName, curGRealm = self:GetCurrentGuildKey()
            if curGKey then
                targetCh = self:EnsureGuildBucket(curGKey, curGName, curGRealm) or ch
            end
        end
        table.insert(targetCh.messages, msgObj)
        if #targetCh.messages > 500 then
            table.remove(targetCh.messages, 1)
        end
        targetCh.lastTime = msgObj.time

        if not isSelf then
            local mainVisible = self.mainFrame and self.mainFrame:IsShown()
            local viewingGuild = (chanId ~= "guild") or (not curGKey) or (self.activeGuildKey == curGKey)
            local isViewingThis = mainVisible and (self.activeChannel == chanId) and viewingGuild
            if not isViewingThis then
                targetCh.unread = (targetCh.unread or 0) + 1
                if targetCh ~= ch then
                    ch.unread = (ch.unread or 0) + 1
                end
            end
        end
    end

    if self.mainFrame and self.mainFrame:IsShown() and self.RefreshUI then
        self:RefreshUI()
    end
end

function CP:PushSentHistory(text)
    local s = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then return end
    if self.sentHistory[#self.sentHistory] == s then return end
    table.insert(self.sentHistory, s)
    if #self.sentHistory > 30 then
        table.remove(self.sentHistory, 1)
    end
end

function CP:InvitePlayerByName(name)
    if not name or name == "" then return end
    local invFn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if invFn then pcall(invFn, name) end
end

function CP:GetLocalPlayerInfo(name)
    if not name or name == "" then return nil end
    local shortTarget = string.lower(self:StripRealm(name))
    local info = {
        name = self:StripRealm(name),
        fullName = name,
        level = nil,
        classFile = nil,
        classStr = nil,
        guild = nil,
        rank = nil,
        zone = nil,
        online = nil,
        found = false,
    }

    -- Check Guild Roster
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        local gCount = GetNumGuildMembers() or 0
        local myGuild = GetGuildInfo and GetGuildInfo("player")
        for i = 1, gCount do
            local gName, gRank, _, gLevel, gClassLoc, gZone, _, _, gOnline, _, gClass = GetGuildRosterInfo(i)
            if gName and string.lower(self:StripRealm(gName)) == shortTarget then
                info.found = true
                info.name = self:StripRealm(gName)
                info.fullName = gName
                info.level = gLevel
                info.classFile = gClass
                info.classStr = gClassLoc
                info.guild = myGuild
                info.rank = gRank
                info.zone = gZone
                info.online = gOnline and true or false
                break
            end
        end
    end

    -- Check Party / Raid
    if IsInGroup and IsInGroup() then
        local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        for i = 1, count do
            local unit = prefix .. i
            if UnitExists and UnitExists(unit) then
                local uName = UnitName(unit)
                if uName and string.lower(self:StripRealm(uName)) == shortTarget then
                    info.found = true
                    info.online = (UnitIsConnected and UnitIsConnected(unit)) and true or false
                    local locClass, cf = UnitClass(unit)
                    info.classFile = info.classFile or cf
                    info.classStr = info.classStr or locClass
                    info.level = info.level or (UnitLevel and UnitLevel(unit))
                    local uGuild = GetGuildInfo and GetGuildInfo(unit)
                    if uGuild and uGuild ~= "" then info.guild = info.guild or uGuild end
                    break
                end
            end
        end
    end

    -- Check Friends List
    if C_FriendList and C_FriendList.GetNumFriends then
        local n = C_FriendList.GetNumFriends() or 0
        for i = 1, n do
            local fi = C_FriendList.GetFriendInfoByIndex(i)
            if fi and fi.name and string.lower(self:StripRealm(fi.name)) == shortTarget then
                info.found = true
                info.online = fi.connected and true or false
                info.zone = info.zone or fi.area
                info.level = info.level or fi.level
                info.classStr = info.classStr or fi.className
                break
            end
        end
    elseif GetNumFriends and GetFriendInfo then
        local n = GetNumFriends() or 0
        for i = 1, n do
            local fname, flevel, fclass, farea, fconnected = GetFriendInfo(i)
            if fname and string.lower(self:StripRealm(fname)) == shortTarget then
                info.found = true
                info.online = fconnected and true or false
                info.zone = info.zone or farea
                info.level = info.level or flevel
                info.classStr = info.classStr or fclass
                break
            end
        end
    end

    if info.classFile and not info.classStr and LOCALIZED_CLASS_NAMES_MALE then
        info.classStr = LOCALIZED_CLASS_NAMES_MALE[info.classFile]
    end
    return info.found and info or nil
end

function CP:GetCachedConversationInfo(name)
    if not name or name == "" or not SocialPulseDB or not SocialPulseDB.conversations then return nil end
    local shortTarget = string.lower(self:StripRealm(name))
    for _, conv in pairs(SocialPulseDB.conversations) do
        if conv and not conv.isBNet and conv.name and string.lower(self:StripRealm(conv.name)) == shortTarget then
            local classStr = conv.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[conv.classFile]
            return {
                name = conv.shortName or self:StripRealm(conv.name),
                fullName = conv.name,
                level = conv.level,
                classFile = conv.classFile,
                classStr = classStr,
                zone = conv.zone,
                online = conv.online,
                note = conv.note,
                cachedOnly = true,
            }
        end
    end
    return nil
end

function CP:QueryServerWho(name)
    if not name or name == "" then return end
    local short = self:StripRealm(name)
    self.pendingWhoTarget = short
    self.pendingWhoFull = name
    self.pendingWhoTime = GetTime and GetTime() or time()

    if self.ShowWhoPopup then
        self:ShowWhoPopup({
            name = short,
            fullName = name,
            searching = true,
            canRunWho = true,
        })
    end

    local query = 'n-"' .. short .. '"'
    if C_FriendList and C_FriendList.SendWho then
        if C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, true) end
        pcall(C_FriendList.SendWho, query)
    elseif SendWho then
        if SetWhoToUI then pcall(SetWhoToUI, 1) end
        pcall(SendWho, query)
    end
end

function CP:WhoPlayerByName(name)
    if not name or name == "" then return end

    -- 1. Instant local lookup (Guild / Party / Raid / Friends) -> 0ms
    local localInfo = self:GetLocalPlayerInfo(name)
    if localInfo then
        if self.ShowWhoPopup then
            self:ShowWhoPopup(localInfo)
        end
        return
    end

    -- 2. Trigger live server /who directly from this hardware click
    self:QueryServerWho(name)
end

function CP:HandleWhoListUpdate()
    if not self.pendingWhoTarget then return end
    local now = GetTime and GetTime() or time()
    if (now - (self.pendingWhoTime or 0)) > 30 then
        self.pendingWhoTarget = nil
        return
    end

    local targetLower = string.lower(self.pendingWhoTarget)
    local matched = nil

    if C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo then
        local num = C_FriendList.GetNumWhoResults() or 0
        for i = 1, num do
            local wi = C_FriendList.GetWhoInfo(i)
            if wi and wi.fullName then
                local sn = self:StripRealm(wi.fullName)
                if string.lower(sn) == targetLower or num == 1 then
                    matched = {
                        name = sn,
                        fullName = wi.fullName,
                        level = wi.level,
                        classFile = wi.filename,
                        classStr = wi.classStr,
                        race = wi.raceStr,
                        guild = wi.fullGuildName,
                        zone = wi.area,
                        online = true,
                    }
                    break
                end
            end
        end
    elseif GetNumWhoResults and GetWhoInfo then
        local num = GetNumWhoResults() or 0
        for i = 1, num do
            local wName, wGuild, wLevel, wRace, wClass, wZone, wClassFile = GetWhoInfo(i)
            if wName then
                local sn = self:StripRealm(wName)
                if string.lower(sn) == targetLower or num == 1 then
                    matched = {
                        name = sn,
                        fullName = wName,
                        level = wLevel,
                        classFile = wClassFile,
                        classStr = wClass,
                        race = wRace,
                        guild = wGuild,
                        zone = wZone,
                        online = true,
                    }
                    break
                end
            end
        end
    end

    local fallbackName = self.pendingWhoTarget
    local fallbackFull = self.pendingWhoFull or fallbackName
    self.pendingWhoTarget = nil

    if matched and SocialPulseDB and SocialPulseDB.conversations then
        local tLow = string.lower(matched.name or "")
        local nowTs = time()
        for _, conv in pairs(SocialPulseDB.conversations) do
            if conv and (not conv.isBNet) and conv.name and string.lower(self:StripRealm(conv.name)) == tLow then
                if matched.level and matched.level > 0 then conv.level = matched.level end
                if matched.classFile then conv.classFile = matched.classFile end
                if matched.zone and matched.zone ~= "" then conv.zone = matched.zone end
                conv.online = true
                -- Backfill recent incoming messages (last 15 min) that arrived before /who resolved
                if type(conv.messages) == "table" then
                    for i = #conv.messages, 1, -1 do
                        local m = conv.messages[i]
                        if m and m.dir == "in" then
                            if (nowTs - (m.time or 0)) > 900 then break end
                            if (not m.level or m.level <= 0) and matched.level and matched.level > 0 then
                                m.level = matched.level
                            end
                            if (not m.classFile or m.classFile == "") and matched.classFile then
                                m.classFile = matched.classFile
                            end
                            if (not m.zone or m.zone == "") and matched.zone and matched.zone ~= "" then
                                m.zone = matched.zone
                            end
                        end
                    end
                end
            end
        end
        if self.RefreshUI then self:RefreshUI() end
        if self.RefreshPopouts then self:RefreshPopouts() end
    end

    if self.ShowWhoPopup then
        if matched then
            matched.canRunWho = true
            self:ShowWhoPopup(matched)
        else
            self:ShowWhoPopup({
                name = fallbackName,
                fullName = fallbackFull,
                notFound = true,
                canRunWho = true,
            })
        end
    end
end

function CP:SendChannelMessage(chanId, text)
    local ch = chanId and self.channels[chanId]
    if not ch then return end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end

    if not self:IsChannelAvailable(chanId) then return end

    text = self:ResolveTemplate(text)
    self:PushSentHistory(text)
    ch.draft = ""

    local chatType = "GUILD"
    if chanId == "party" then
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
            and not (LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)) then
            chatType = "INSTANCE_CHAT"
        else
            chatType = "PARTY"
        end
    elseif chanId == "raid" then
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
            and not (LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)) then
            chatType = "INSTANCE_CHAT"
        else
            chatType = "RAID"
        end
    end

    local sendFn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if sendFn then
        local chunks = self:SplitLongMessage(text, 255)
        for i, chunk in ipairs(chunks) do
            if i == 1 or not (C_Timer and C_Timer.After) then
                pcall(sendFn, chunk, chatType)
            else
                C_Timer.After((i - 1) * 0.15, function()
                    pcall(sendFn, chunk, chatType)
                end)
            end
        end
    end
end

-- Location & Coordinates helpers (Classic / Forever / Retail safe)
function CP:GetPlayerCoords()
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
        local okMap, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        if okMap and mapID then
            local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
            if okPos and pos and pos.GetXY then
                local x, y = pos:GetXY()
                if x and y and (x > 0 or y > 0) then
                    return string.format("%.1f, %.1f", x * 100, y * 100)
                end
            end
        end
    elseif GetPlayerMapPosition then
        local ok, x, y = pcall(GetPlayerMapPosition, "player")
        if ok and x and y and (x > 0 or y > 0) then
            return string.format("%.1f, %.1f", x * 100, y * 100)
        end
    end
    return nil
end

function CP:GetPlayerLocationText()
    local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or self:L("UNKNOWN_ZONE")
    local sub = GetSubZoneText and GetSubZoneText() or ""
    local coords = self:GetPlayerCoords()
    local base = zone
    if sub ~= "" and sub ~= zone then
        base = zone .. " - " .. sub
    end
    if coords then
        return base .. " (" .. coords .. ")"
    end
    return base
end

-- UTF-8 & WoW Hyperlink-safe message splitter for 255-byte chat limit
local function SplitIntoTokens(text)
    local tokens = {}
    local pos = 1
    local len = #text
    while pos <= len do
        local s1, e1 = text:find("|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", pos)
        local s2, e2 = text:find("|cn[^:]+:|H.-|h.-|h|r", pos)
        local s3, e3 = text:find("|H.-|h.-|h", pos)
        local s, e = s1, e1
        if s2 and (not s or s2 < s) then s, e = s2, e2 end
        if s3 and (not s or s3 < s) then s, e = s3, e3 end
        if s then
            if s > pos then
                table.insert(tokens, { kind = "text", val = text:sub(pos, s - 1) })
            end
            table.insert(tokens, { kind = "link", val = text:sub(s, e) })
            pos = e + 1
        else
            table.insert(tokens, { kind = "text", val = text:sub(pos) })
            break
        end
    end
    return tokens
end

local function SafeUTF8Cut(str, maxBytes)
    if #str <= maxBytes then return str, "" end
    local cut = maxBytes
    -- Prefer cutting at a space if reasonably close
    local lastSpace = nil
    for i = cut, math.max(1, cut - 40), -1 do
        if str:byte(i) == 32 then
            lastSpace = i
            break
        end
    end
    if lastSpace and lastSpace > 1 then
        local left = str:sub(1, lastSpace - 1):gsub("%s+$", "")
        local right = str:sub(lastSpace + 1):gsub("^%s+", "")
        return left, right
    end
    -- Avoid cutting inside a UTF-8 multibyte sequence (continuation bytes: 0x80..0xBF)
    while cut > 1 do
        local nextB = str:byte(cut + 1)
        if nextB and nextB >= 128 and nextB < 192 then
            cut = cut - 1
        else
            break
        end
    end
    return str:sub(1, cut), str:sub(cut + 1)
end

function CP:SplitLongMessage(text, maxBytes)
    maxBytes = maxBytes or 255
    text = tostring(text or "")
    if #text <= maxBytes then
        return { text }
    end

    local limit = math.max(40, maxBytes - 8) -- reserve room for "(1/2) "
    local tokens = SplitIntoTokens(text)
    local rawChunks = {}
    local cur = ""

    local function Flush()
        local trimmed = cur:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then
            table.insert(rawChunks, trimmed)
        end
        cur = ""
    end

    for _, tok in ipairs(tokens) do
        if tok.kind == "link" then
            if #cur > 0 and (#cur + #tok.val) > limit then
                Flush()
            end
            cur = cur .. tok.val
        else
            local rem = tok.val
            while #rem > 0 do
                local spaceLeft = limit - #cur
                if spaceLeft <= 0 then
                    Flush()
                    spaceLeft = limit
                end
                if #rem <= spaceLeft then
                    cur = cur .. rem
                    rem = ""
                else
                    local left, right = SafeUTF8Cut(rem, spaceLeft)
                    if left == "" and #cur > 0 then
                        Flush()
                    else
                        cur = cur .. left
                        Flush()
                        rem = right
                    end
                end
            end
        end
    end
    Flush()

    if #rawChunks <= 1 then
        return { text }
    end

    local total = #rawChunks
    local out = {}
    for i = 1, total do
        table.insert(out, string.format("(%d/%d) %s", i, total, rawChunks[i]))
    end
    return out
end

-- Safe URL Linkifier & Search Highlighter (never corrupts existing WoW hyperlinks)
local function TransformPlainSegments(text, fn)
    if not text or text == "" then return "" end
    local out = {}
    local pos = 1
    local len = #text
    while pos <= len do
        local s1, e1 = text:find("|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", pos)
        local s2, e2 = text:find("|cn[^:]+:|H.-|h.-|h|r", pos)
        local s3, e3 = text:find("|H.-|h.-|h", pos)
        local s4, e4 = text:find("|T.-|t", pos)
        local s, e = s1, e1
        if s2 and (not s or s2 < s) then s, e = s2, e2 end
        if s3 and (not s or s3 < s) then s, e = s3, e3 end
        if s4 and (not s or s4 < s) then s, e = s4, e4 end
        if s then
            if s > pos then
                local transformed = fn(text:sub(pos, s - 1))
                table.insert(out, transformed or "")
            end
            table.insert(out, text:sub(s, e))
            pos = e + 1
        else
            local transformed = fn(text:sub(pos))
            table.insert(out, transformed or "")
            break
        end
    end
    return table.concat(out)
end

local function LinkifyPlain(segment)
    -- Match http(s)://..., www...., or well-known WoW community domains
    local function WrapUrl(raw)
        local url, trail = raw:match("^(.-)([%.,!%?;:%)]*)$")
        if not url or #url < 6 then return raw end
        return "|cff60A5FA|Hcpurl:" .. url .. "|h[" .. url .. "]|h|r" .. (trail or "")
    end
    local s = segment
    s = s:gsub("https?://[%w%-%._~:/%?#%[%]@!$&'%(%)%*%+,;=%%]+", WrapUrl)
    -- Avoid double-wrapping already wrapped links
    s = TransformPlainSegments(s, function(sub)
        sub = sub:gsub("www%.[%w%-%._~:/%?#%[%]@!$&'%(%)%*%+,;=%%]+", WrapUrl)
        return sub
    end)
    s = TransformPlainSegments(s, function(sub)
        sub = sub:gsub("[Dd]iscord%.gg/[%w%-]+", WrapUrl)
        sub = sub:gsub("[Dd]iscord%.com/invite/[%w%-]+", WrapUrl)
        sub = sub:gsub("[Ww]owhead%.com/[%w%-%._~/%?=&]+", WrapUrl)
        sub = sub:gsub("[Ww]arcraftlogs%.com/[%w%-%._~/%?=&]+", WrapUrl)
        sub = sub:gsub("[Rr]aider%.io/[%w%-%._~/%?=&]+", WrapUrl)
        return sub
    end)
    return s
end

function CP:LinkifyURLs(text)
    if not text or text == "" then return "" end
    return TransformPlainSegments(tostring(text), LinkifyPlain)
end

function CP:HighlightSearchText(text, query)
    if not text or text == "" or not query or query == "" then return text or "" end
    local qLower = string.lower(query)
    local qLen = #qLower
    if qLen == 0 then return text end
    return TransformPlainSegments(text, function(seg)
        local segLower = string.lower(seg)
        if not segLower:find(qLower, 1, true) then
            return seg
        end
        local parts = {}
        local pos = 1
        while pos <= #seg do
            local s, e = segLower:find(qLower, pos, true)
            if not s then
                table.insert(parts, seg:sub(pos))
                break
            end
            if s > pos then
                table.insert(parts, seg:sub(pos, s - 1))
            end
            table.insert(parts, "|cffFDE047" .. seg:sub(s, e) .. "|r")
            pos = e + 1
        end
        return table.concat(parts)
    end)
end

local RAID_ICON_TAGS = {
    rt1 = 1, star = 1,
    rt2 = 2, circle = 2, coin = 2,
    rt3 = 3, diamond = 3,
    rt4 = 4, triangle = 4,
    rt5 = 5, moon = 5,
    rt6 = 6, square = 6,
    rt7 = 7, cross = 7, x = 7,
    rt8 = 8, skull = 8,
}

function CP:ReplaceRaidIcons(text)
    if not text or text == "" then return "" end
    return TransformPlainSegments(tostring(text), function(seg)
        local replaced = seg:gsub("{([^}%s]+)}", function(tag)
            local lower = string.lower(tag)
            local idx = RAID_ICON_TAGS[lower]
            if not idx and ICON_TAG_LIST and ICON_TAG_LIST[lower] then
                idx = tonumber(ICON_TAG_LIST[lower])
            end
            if idx and idx >= 1 and idx <= 8 then
                return "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. tostring(idx) .. ":0|t"
            end
            return "{" .. tag .. "}"
        end)
        return replaced
    end)
end

function CP:FormatMessageForDisplay(text, searchQuery)
    local formatted = self:LinkifyURLs(text or "")
    formatted = self:ReplaceRaidIcons(formatted)
    if searchQuery and searchQuery ~= "" then
        formatted = self:HighlightSearchText(formatted, searchQuery)
    end
    return formatted
end

function CP:OpenConversationPreferred(key, focusInput)
    if not key or not SocialPulseDB or not SocialPulseDB.conversations[key] then return end
    if SocialPulseDB.defaultPopout ~= false and self.PopOutConversation then
        self:PopOutConversation(key, focusInput)
    else
        self:SelectConversation(key)
        if self.ShowMainWindow then self:ShowMainWindow(focusInput) end
    end
end

function CP:GetLastIncomingConversationKey()
    if self.lastIncomingKey and SocialPulseDB and SocialPulseDB.conversations and SocialPulseDB.conversations[self.lastIncomingKey] then
        return self.lastIncomingKey
    end
    local bestKey, bestTime = nil, 0
    for k, conv in pairs((SocialPulseDB and SocialPulseDB.conversations) or {}) do
        if conv and (conv.lastTime or 0) > bestTime then
            bestTime = conv.lastTime or 0
            bestKey = k
        end
    end
    return bestKey
end

function CP:HandleReplyKeyHook(chatFrame)
    if not SocialPulseDB or SocialPulseDB.popoutOnReply == false then return end
    if not self.PopOutConversation then return end

    local target, tellType = nil, nil
    if ChatEdit_GetLastTellTarget then
        local ok, t, tt = pcall(ChatEdit_GetLastTellTarget)
        if ok and t and not IsSecret(t) and t ~= "" then
            target, tellType = t, tt
        end
    elseif ChatFrameUtil and ChatFrameUtil.GetLastTellTarget then
        local ok, t, tt = pcall(ChatFrameUtil.GetLastTellTarget)
        if ok and t and not IsSecret(t) and t ~= "" then
            target, tellType = t, tt
        end
    end

    local key = nil
    if target then
        if tellType == "BN_WHISPER" then
            -- Match existing BNet conversation by name
            local lowerT = string.lower(tostring(target))
            for k, conv in pairs(SocialPulseDB.conversations or {}) do
                if conv and conv.isBNet and string.lower(tostring(conv.name or "")) == lowerT then
                    key = k
                    break
                end
            end
        else
            local conv = self:GetOrCreateConversation(target, false, nil, nil)
            if conv then key = conv.key end
        end
    end
    if not key then
        key = self:GetLastIncomingConversationKey()
    end
    if not key then return end

    -- Cleanly deactivate Blizzard's default chat input box so typing goes straight into SocialPulse
    local eb = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
        or (chatFrame and chatFrame.editBox)
        or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    if eb then
        if ChatEdit_DeactivateChat then
            pcall(ChatEdit_DeactivateChat, eb)
        else
            pcall(eb.ClearFocus, eb)
            pcall(eb.Hide, eb)
        end
    end

    if self.HideToast then self:HideToast() end
    -- Defer SetFocus by 1 frame so the triggering 'r' keystroke isn't typed into the EditBox
    if C_Timer and C_Timer.After then
        self:OpenConversationPreferred(key, false)
        C_Timer.After(0, function()
            self:OpenConversationPreferred(key, true)
        end)
    else
        self:OpenConversationPreferred(key, true)
    end
end

function CP:StartNewConversation(targetName)
    targetName = tostring(targetName or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if targetName == "" then return end
    local conv = self:GetOrCreateConversation(targetName, false, nil, nil)
    conv.isRequest = false
    self.activeTab = "all"
    self:SelectConversation(conv.key)
    if self.ShowMainWindow then self:ShowMainWindow(true) end
end

function CP:GetOutboundTemplate(key)
    if SocialPulseDB and SocialPulseDB.sendTemplatesInEnglish ~= false then
        return self:LFor(key, "enUS")
    end
    return self:L(key)
end

function CP:ResolveTemplate(text)
    local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or self:L("UNKNOWN_ZONE")
    local pname = (UnitName and UnitName("player")) or "Player"
    local _, pclass = UnitClass and UnitClass("player")
    local plevel = (UnitLevel and UnitLevel("player")) or ""
    local ilvl = ""
    if GetAverageItemLevel then
        local ok, avg = pcall(GetAverageItemLevel)
        if ok and avg then ilvl = tostring(math.floor(avg)) end
    end

    local coords = self:GetPlayerCoords() or zone
    local location = self:GetPlayerLocationText()

    local res = tostring(text or "")
    res = res:gsub("{zone}", zone)
    res = res:gsub("{coords}", coords)
    res = res:gsub("{location}", location)
    res = res:gsub("{name}", pname)
    res = res:gsub("{class}", pclass or "")
    res = res:gsub("{level}", tostring(plevel))
    res = res:gsub("{ilvl}", ilvl)
    return res
end

function CP:SendMessageTo(key, text)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end

    text = self:ResolveTemplate(text)
    self:PushSentHistory(text)
    conv.isRequest = false
    conv.draft = ""

    -- Simulated test contact handling
    if conv.isTest then
        local myZ, myCF, myLv = self:ResolveSenderSnapshot("out")
        self:AppendMessage(conv, "out", text, self:L("YOU"), myZ, myCF, myLv)
        self:MarkRead(key)
        if self.RefreshUI then self:RefreshUI() end
        if self.RefreshPopouts then self:RefreshPopouts(key) end
        if C_Timer and C_Timer.After then
            C_Timer.After(1.1, function()
                self:HandleIncoming("in", conv.name, "SocialPulse test echo: " .. text, false, nil, nil, true)
            end)
        end
        return
    end

    if conv.isBNet and conv.bnetID and BNSendWhisper then
        local chunks = self:SplitLongMessage(text, 500)
        for i, chunk in ipairs(chunks) do
            if i == 1 or not (C_Timer and C_Timer.After) then
                pcall(BNSendWhisper, conv.bnetID, chunk)
            else
                C_Timer.After((i - 1) * 0.15, function()
                    pcall(BNSendWhisper, conv.bnetID, chunk)
                end)
            end
        end
    else
        local sendFn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        if sendFn then
            local chunks = self:SplitLongMessage(text, 255)
            for i, chunk in ipairs(chunks) do
                if i == 1 or not (C_Timer and C_Timer.After) then
                    pcall(sendFn, chunk, "WHISPER", nil, conv.name)
                else
                    C_Timer.After((i - 1) * 0.15, function()
                        pcall(sendFn, chunk, "WHISPER", nil, conv.name)
                    end)
                end
            end
        end
    end
end

-- Custom Quick Templates CRUD
function CP:GetCustomTemplates()
    if not SocialPulseDB then return {} end
    if not SocialPulseDB.customTemplates then
        SocialPulseDB.customTemplates = {}
    end
    return SocialPulseDB.customTemplates
end

function CP:AddCustomTemplate(label, text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end
    label = tostring(label or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if label == "" then
        label = (#text > 28) and (text:sub(1, 27) .. "…") or text
    end
    local list = self:GetCustomTemplates()
    table.insert(list, { label = label, text = text })
    if self.RefreshPhrasebook then self:RefreshPhrasebook() end
end

function CP:UpdateCustomTemplate(index, label, text)
    local list = self:GetCustomTemplates()
    if not index or not list[index] then return end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end
    label = tostring(label or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if label == "" then
        label = (#text > 28) and (text:sub(1, 27) .. "…") or text
    end
    list[index].label = label
    list[index].text = text
    if self.RefreshPhrasebook then self:RefreshPhrasebook() end
end

function CP:DeleteCustomTemplate(index)
    local list = self:GetCustomTemplates()
    if not index or not list[index] then return end
    table.remove(list, index)
    if self.RefreshPhrasebook then self:RefreshPhrasebook() end
end

-- Auto-Prune old read, unpinned conversations
function CP:PruneOldConversations(silent)
    if not SocialPulseDB or not SocialPulseDB.conversations then return 0 end
    local days = tonumber(SocialPulseDB.autoPruneDays) or 0
    if days <= 0 then return 0 end
    local cutoff = time() - (days * 86400)
    local removed = 0
    for key, conv in pairs(SocialPulseDB.conversations) do
        if conv and not conv.pinned and (conv.unread or 0) == 0 then
            local lastT = tonumber(conv.lastTime) or 0
            if lastT > 0 and lastT < cutoff then
                SocialPulseDB.conversations[key] = nil
                if self.activeKey == key then
                    self.activeKey = nil
                end
                removed = removed + 1
            end
        end
    end
    if SocialPulseDB.channels then
        for _, ch in pairs(SocialPulseDB.channels) do
            if ch and type(ch.messages) == "table" then
                local kept = {}
                for i = 1, #ch.messages do
                    local m = ch.messages[i]
                    if m and (m.time or 0) >= cutoff then
                        kept[#kept + 1] = m
                    end
                end
                ch.messages = kept
            end
        end
    end
    if SocialPulseDB.guildHistories then
        for _, gb in pairs(SocialPulseDB.guildHistories) do
            if gb and type(gb.messages) == "table" then
                local kept = {}
                for i = 1, #gb.messages do
                    local m = gb.messages[i]
                    if m and (m.time or 0) >= cutoff then
                        kept[#kept + 1] = m
                    end
                end
                gb.messages = kept
            end
        end
    end
    if SocialPulseDB.sessions then
        for _, chanId in ipairs({ "party", "raid" }) do
            local slist = SocialPulseDB.sessions[chanId]
            if type(slist) == "table" then
                local kept = {}
                for i = 1, #slist do
                    local s = slist[i]
                    if s then
                        local lt = tonumber(s.lastTime or s.startedAt) or 0
                        if s.active or s.pinned or lt == 0 or lt >= cutoff then
                            kept[#kept + 1] = s
                        else
                            if self.activeSessionId[chanId] == s.id then
                                self.activeSessionId[chanId] = nil
                            end
                            removed = removed + 1
                        end
                    end
                end
                SocialPulseDB.sessions[chanId] = kept
            end
        end
    end
    if removed > 0 then
        if self.RefreshUI then self:RefreshUI() end
        if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
        if self.UpdateWidget then self:UpdateWidget() end
        if not silent then
            self:Print(string.format(self:L("MSG_PRUNED"), removed, days))
        end
    end
    return removed
end

function CP:GetRequestCount()
    local count = 0
    if not SocialPulseDB or not SocialPulseDB.conversations then return 0 end
    for _, conv in pairs(SocialPulseDB.conversations) do
        if conv and conv.isRequest then
            count = count + 1
        end
    end
    return count
end

-- Quick Actions
function CP:InviteContact(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv or conv.isTest then return end
    if conv.isBNet and conv.bnetID and BNInviteFriend then
        pcall(BNInviteFriend, conv.bnetID)
    else
        local invFn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        if invFn then pcall(invFn, conv.name) end
    end
end

function CP:WhoContact(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv or conv.isTest then return end
    if conv.isBNet then
        if self.ShowBNetCharsPopup then
            self:ShowBNetCharsPopup(conv)
        elseif self.GetBNetFriendWhoInfo and self.ShowWhoPopup then
            self:ShowWhoPopup(self:GetBNetFriendWhoInfo(conv))
        end
        return
    end
    self:WhoPlayerByName(conv.name)
end

function CP:AddFriendByName(name)
    if not name or name == "" then return end
    local addFn = (C_FriendList and C_FriendList.AddFriend) or AddFriend
    if addFn then
        pcall(addFn, name)
    end
end

function CP:AddFriendContact(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv or conv.isBNet or conv.isTest then return end
    self:AddFriendByName(conv.name)
end

function CP:TradePlayerByName(name)
    if not name or name == "" then return end
    if not InitiateTrade then return end
    local shortTarget = string.lower(self:StripRealm(name))

    -- 1. Check current target
    if UnitExists and UnitExists("target") then
        local tName = UnitName("target")
        if tName and string.lower(self:StripRealm(tName)) == shortTarget then
            pcall(InitiateTrade, "target")
            return
        end
    end
    -- 2. Check mouseover
    if UnitExists and UnitExists("mouseover") then
        local mName = UnitName("mouseover")
        if mName and string.lower(self:StripRealm(mName)) == shortTarget then
            pcall(InitiateTrade, "mouseover")
            return
        end
    end
    -- 3. Check party / raid unit tokens
    if IsInGroup and IsInGroup() then
        local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
        local count = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        for i = 1, count do
            local unit = prefix .. i
            if UnitExists and UnitExists(unit) then
                local uName = UnitName(unit)
                if uName and string.lower(self:StripRealm(uName)) == shortTarget then
                    pcall(InitiateTrade, unit)
                    return
                end
            end
        end
    end

    self:Print(string.format(self:L("MSG_TRADE_NEED_TARGET"), self:StripRealm(name)))
end

function CP:TradeContact(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv or conv.isBNet or conv.isTest then return end
    self:TradePlayerByName(conv.name)
end

function CP:CanInviteToGroup()
    local inGroup = (IsInGroup and IsInGroup()) or (GetNumPartyMembers and (GetNumPartyMembers() or 0) > 0) or (GetNumRaidMembers and (GetNumRaidMembers() or 0) > 0)
    if not inGroup then return true end
    if UnitIsGroupLeader and UnitIsGroupLeader("player") then return true end
    if UnitIsGroupAssistant and UnitIsGroupAssistant("player") then return true end
    if IsPartyLeader and IsPartyLeader() then return true end
    if IsRaidLeader and IsRaidLeader() then return true end
    if IsRaidOfficer and IsRaidOfficer() then return true end
    return false
end

function CP:CheckAutoInvite(conv, msg)
    if not conv or conv.isTest or not msg or not SocialPulseDB or not SocialPulseDB.autoInvite then return end
    local kwRaw = tostring(SocialPulseDB.autoInviteKeywords or "")
    if kwRaw == "" then return end

    local cleanedMsg = string.lower(tostring(msg):gsub("^%s+", ""):gsub("%s+$", ""))
    if cleanedMsg == "" then return end

    local matchedKw = nil
    for kw in kwRaw:gmatch("[^,;]+") do
        local k = string.lower(kw:gsub("^%s+", ""):gsub("%s+$", ""))
        if k ~= "" and cleanedMsg == k then
            matchedKw = k
            break
        end
    end
    if not matchedKw then return end

    if SocialPulseDB.autoInviteFriendsOnly ~= false then
        local allowed = conv.isBNet or conv.isFriend
        if not allowed and not conv.isBNet then
            local meta = self:LookupPlayerMeta(conv.name)
            allowed = meta and (meta.isFriend or meta.isGuild)
        end
        if not allowed then return end
    end

    if not self:CanInviteToGroup() then return end

    self:InviteContact(conv.key)
    self:Print(string.format(self:L("MSG_AUTO_INVITED"), conv.shortName or conv.name, matchedKw))
end

function CP:IgnoreContact(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    if not conv.isBNet and not conv.isTest then
        local ignFn = (C_FriendList and C_FriendList.AddIgnore) or AddIgnore
        if ignFn then pcall(ignFn, conv.name) end
    end
    SocialPulseDB.conversations[key] = nil
    if self.activeKey == key then self.activeKey = nil end
    if self.ClosePopout then self:ClosePopout(key) end
    if self.RefreshUI then self:RefreshUI() end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
end

function CP:AcceptRequest(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    conv.isRequest = false
    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshPopouts then self:RefreshPopouts(key) end
end

function CP:TogglePin(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    conv.pinned = not conv.pinned
    if self.RefreshUI then self:RefreshUI() end
end

function CP:ToggleMute(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    conv.muted = not conv.muted
    if self.SyncMuteFromConversation then self:SyncMuteFromConversation(conv) end
    if self.RefreshUI then self:RefreshUI() end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
    if self.RefreshFriendsOverlay then self:RefreshFriendsOverlay() end
end

function CP:StripWoWFormatting(text)
    if not text then return "" end
    local s = tostring(text)
    s = s:gsub("|H[^|]+|h(.-)|h", "%1")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|cn[^:]+:", "")
    s = s:gsub("|r", "")
    return s
end

function CP:FormatConversationExport(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv or not conv.messages or #conv.messages == 0 then return "" end
    local lines = {}
    for i = 1, #conv.messages do
        local m = conv.messages[i]
        local ts = m.time and date("%Y-%m-%d %H:%M", m.time) or ""
        local who = (m.dir == "out") and self:L("YOU") or (conv.isBNet and (conv.shortName or conv.name) or m.sender or conv.shortName or conv.name)
        table.insert(lines, string.format("[%s] %s%s: %s", ts, who, self:FormatExportMeta(m), self:StripWoWFormatting(m.text)))
    end
    return table.concat(lines, "\n")
end

function CP:ClearConversation(key)
    local conv = key and SocialPulseDB.conversations[key]
    if not conv then return end
    conv.messages = {}
    conv.unread = 0
    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshPopouts then self:RefreshPopouts(key) end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
end

function CP:DeleteConversation(key)
    if not key or not SocialPulseDB.conversations[key] then return end
    SocialPulseDB.conversations[key] = nil
    if self.activeKey == key then
        self.activeKey = nil
    end
    if self.ClosePopout then self:ClosePopout(key) end
    if self.RefreshUI then self:RefreshUI() end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
end

function CP:ClearAllHistory()
    SocialPulseDB.conversations = {}
    SocialPulseDB.guildHistories = {}
    SocialPulseDB.sessions = { party = {}, raid = {} }
    if self.channels then
        for _, ch in pairs(self.channels) do
            ch.messages = {}
            ch.unread = 0
        end
    end
    self.activeKey = nil
    self.activeSessionId = { party = nil, raid = nil }
    self.activeGuildKey = nil
    if self.CloseAllPopouts then self:CloseAllPopouts() end
    if self.RefreshUI then self:RefreshUI() end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
    self:Print(self:L("MSG_HISTORY_CLEARED"))
end

function CP:GetFilteredConversations()
    local list = {}
    local q = string.lower(self.searchQuery or "")
    for _, conv in pairs(SocialPulseDB.conversations or {}) do
        conv._matchPreview = nil
        conv._matchCount = 0

        local passTab = false
        if self.activeTab == "all" then
            passTab = not conv.isRequest
        elseif self.activeTab == "unread" then
            passTab = (conv.unread or 0) > 0
        elseif self.activeTab == "pinned" then
            passTab = conv.pinned == true
        elseif self.activeTab == "friends" then
            passTab = conv.isFriend == true or conv.isBNet == true
        elseif self.activeTab == "requests" then
            passTab = conv.isRequest == true
        end

        if passTab and q ~= "" then
            local nameOrNoteMatch = string.find(string.lower(conv.name or ""), q, 1, true)
                or string.find(string.lower(conv.note or ""), q, 1, true)
            local msgMatches = 0
            local latestMatchText = nil
            for i = #conv.messages, 1, -1 do
                local plain = self:StripWoWFormatting(conv.messages[i].text or "")
                if string.find(string.lower(plain), q, 1, true) then
                    msgMatches = msgMatches + 1
                    if not latestMatchText then
                        latestMatchText = plain
                    end
                end
            end
            conv._matchCount = msgMatches
            conv._matchPreview = latestMatchText
            passTab = (nameOrNoteMatch or msgMatches > 0) and true or false
        end

        if passTab then
            table.insert(list, conv)
        end
    end

    table.sort(list, function(a, b)
        if (a.pinned and true or false) ~= (b.pinned and true or false) then
            return a.pinned == true
        end
        return (a.lastTime or 0) > (b.lastTime or 0)
    end)
    return list
end

function CP:HandleIncoming(dir, sender, msg, isBNet, bnetID, guid, isTest)
    if IsSecret(sender) or IsSecret(msg) then return end
    if not sender or sender == "" or not msg then return end

    local conv = self:GetOrCreateConversation(sender, isBNet, bnetID, guid)
    if isTest then
        conv.isTest = true
        conv.classFile = "MAGE"
        conv.zone = "Stormwind City"
        conv.level = 60
        conv.online = true
        conv.isRequest = false
    end

    local msgZone, msgClass, msgLevel
    if isTest then
        if dir == "in" then
            msgZone, msgClass, msgLevel = "Stormwind City", "MAGE", 60
        else
            msgZone, msgClass, msgLevel = self:ResolveSenderSnapshot("out")
        end
    else
        msgZone, msgClass, msgLevel = self:ResolveSenderSnapshot(dir, sender, isBNet, bnetID, guid, conv)
    end
    self:AppendMessage(conv, dir, msg, dir == "out" and self:L("YOU") or conv.shortName, msgZone, msgClass, msgLevel)

    if dir == "in" then
        self.lastIncomingKey = conv.key
        self:CheckAutoInvite(conv, msg)

        local mainVisible = self.mainFrame and self.mainFrame:IsShown()
        local popoutVisible = self.IsPopoutOpenFor and self:IsPopoutOpenFor(conv.key)
        local isViewingThis = (mainVisible and (self.activeChannel == "whisper") and (self.activeKey == conv.key)) or popoutVisible

        if not isViewingThis then
            conv.unread = (conv.unread or 0) + 1
        end

        local shouldNotify = (not conv.muted) and ((not self.ShouldNotifyConversation) or self:ShouldNotifyConversation(conv))
        if shouldNotify then
            local isVIP = self.IsConversationWatchlisted and self:IsConversationWatchlisted(conv)
            if self.inCombat then
                self.combatQueuedCount = self.combatQueuedCount + 1
                self.combatQueuedSenders[conv.key] = true
                if isVIP and self.PlayVIPAlertSound then
                    self:PlayVIPAlertSound(true)
                end
                if SocialPulseDB.autoBusy and not self.combatAutoReplied[conv.key] and not conv.isTest then
                    self.combatAutoReplied[conv.key] = true
                    local busyText = (SocialPulseDB.autoBusyMsg and SocialPulseDB.autoBusyMsg ~= "")
                        and SocialPulseDB.autoBusyMsg
                        or self:GetOutboundTemplate("AUTO_BUSY_DEFAULT")
                    self:SendMessageTo(conv.key, busyText)
                end
            else
                local playedVIP = isVIP and self.PlayVIPAlertSound and self:PlayVIPAlertSound(false)
                if not playedVIP then
                    self:PlayNotifySound()
                end
                if SocialPulseDB.autoOpen and not mainVisible and not popoutVisible then
                    self:MarkRead(conv.key)
                    self:OpenConversationPreferred(conv.key, false) -- never steal focus on incoming
                elseif SocialPulseDB.showToast ~= false and not isViewingThis and self.ShowToast then
                    self:ShowToast(conv, msg)
                end
            end
        end
    else
        conv.isRequest = false
        if (conv.unread or 0) > 0 then
            self:MarkRead(conv.key)
        end
    end

    if self.RefreshUI then self:RefreshUI() end
    if self.RefreshPopouts then self:RefreshPopouts(conv.key) end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    if self.UpdateWidget then self:UpdateWidget() end
    if self.RefreshFriendsOverlay then self:RefreshFriendsOverlay() end
end

function CP:SimulateTestWhisper()
    local samples = {
        "Hey! Are you free for a quick dungeon run? [Hearthstone]",
        "Selam! SocialPulse pop-up bildirimi test mesajı. https://discord.gg/socialpulse",
        "Can you craft or trade in Stormwind? Check wowhead.com/classic",
    }
    local text = samples[math.random(1, #samples)]
    self:HandleIncoming("in", "PulseBot", text, false, nil, nil, true)
end

-- Event Handler
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("CHAT_MSG_WHISPER")
eventFrame:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
eventFrame:RegisterEvent("CHAT_MSG_BN_WHISPER")
eventFrame:RegisterEvent("CHAT_MSG_BN_WHISPER_INFORM")
eventFrame:RegisterEvent("CHAT_MSG_GUILD")
pcall(eventFrame.RegisterEvent, eventFrame, "CHAT_MSG_OFFICER")
eventFrame:RegisterEvent("CHAT_MSG_PARTY")
eventFrame:RegisterEvent("CHAT_MSG_PARTY_LEADER")
eventFrame:RegisterEvent("CHAT_MSG_RAID")
eventFrame:RegisterEvent("CHAT_MSG_RAID_LEADER")
eventFrame:RegisterEvent("CHAT_MSG_RAID_WARNING")
pcall(eventFrame.RegisterEvent, eventFrame, "CHAT_MSG_INSTANCE_CHAT")
pcall(eventFrame.RegisterEvent, eventFrame, "CHAT_MSG_INSTANCE_CHAT_LEADER")
pcall(eventFrame.RegisterEvent, eventFrame, "GROUP_ROSTER_UPDATE")
pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_GUILD_UPDATE")
pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_ENTERING_WORLD")
pcall(eventFrame.RegisterEvent, eventFrame, "ZONE_CHANGED_NEW_AREA")
pcall(eventFrame.RegisterEvent, eventFrame, "WHO_LIST_UPDATE")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_LOGOUT")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName ~= addonName then return end

        SocialPulseDB = SocialPulseDB or {}
        for k, v in pairs(DEFAULTS) do
            if SocialPulseDB[k] == nil then
                if type(v) == "table" then
                    SocialPulseDB[k] = {}
                else
                    SocialPulseDB[k] = v
                end
            end
        end
        if not SocialPulseDB.language then
            SocialPulseDB.language = CP:DetectDefaultLanguage()
        end
        if not SocialPulseDB.conversations then
            SocialPulseDB.conversations = {}
        end
        -- Battle.net K-strings (|Kq...|k) are session-ephemeral and map to different friends on next login
        for _, conv in pairs(SocialPulseDB.conversations) do
            if conv and conv.isBNet and type(conv.name) == "string" and conv.name:find("|K", 1, true) then
                local fallback = (conv.battleTag and conv.battleTag:match("^([^#]+)")) or conv.battleTag or "Battle.net Friend"
                conv.name = fallback
                conv.shortName = fallback
            end
        end
        if not SocialPulseDB.channels then
            SocialPulseDB.channels = {}
        end
        for _, cid in ipairs({ "guild", "party", "raid" }) do
            local ch = SocialPulseDB.channels[cid]
            if not ch then
                SocialPulseDB.channels[cid] = { id = cid, messages = {}, unread = 0, draft = "" }
            else
                ch.id = cid
                if not ch.messages then ch.messages = {} end
                if ch.unread == nil then ch.unread = 0 end
                if ch.draft == nil then ch.draft = "" end
            end
        end
        CP.channels = SocialPulseDB.channels

        -- Initialize Party / Raid per-session history & migrate any legacy flat messages
        if type(SocialPulseDB.sessions) ~= "table" then SocialPulseDB.sessions = {} end
        for _, cid in ipairs({ "party", "raid" }) do
            if type(SocialPulseDB.sessions[cid]) ~= "table" then SocialPulseDB.sessions[cid] = {} end
            local legacy = SocialPulseDB.channels[cid] and SocialPulseDB.channels[cid].messages
            if legacy and #legacy > 0 and #SocialPulseDB.sessions[cid] == 0 then
                local firstT = legacy[1].time or time()
                local lastT = legacy[#legacy].time or firstT
                table.insert(SocialPulseDB.sessions[cid], {
                    id = cid .. ":legacy",
                    chanId = cid,
                    startedAt = firstT,
                    lastTime = lastT,
                    zone = "Previous History",
                    inInstance = false,
                    members = {},
                    active = false,
                    pinned = false,
                    unread = 0,
                    messages = legacy,
                })
                SocialPulseDB.channels[cid].messages = {}
            end
        end
        CP:SyncGroupSessions()

        if CP.PruneOldConversations then CP:PruneOldConversations(true) end
        if CP.InitUI then CP:InitUI() end
        if CP.InitToast then CP:InitToast() end
        if CP.InitWidget then CP:InitWidget() end
        if CP.InitFriendsOverlay then CP:InitFriendsOverlay() end
        if CP.InitSettings then CP:InitSettings() end
        if CP.InitMinimap then CP:InitMinimap() end
        if CP.ApplyLanguage then CP:ApplyLanguage() end
        if CP.ApplyTheme then CP:ApplyTheme() end
        if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end
        if CP.UpdateWidget then CP:UpdateWidget() end

        -- Hook Blizzard's R / Shift+R Reply key to open SocialPulse's compact mini-window directly
        if hooksecurefunc and not CP._replyHooked then
            CP._replyHooked = true
            if ChatFrame_ReplyTell then
                hooksecurefunc("ChatFrame_ReplyTell", function(chatFrame)
                    CP:HandleReplyKeyHook(chatFrame)
                end)
            end
            if ChatFrame_ReplyTell2 then
                hooksecurefunc("ChatFrame_ReplyTell2", function(chatFrame)
                    CP:HandleReplyKeyHook(chatFrame)
                end)
            end
            if ChatFrameUtil and ChatFrameUtil.ReplyTell then
                hooksecurefunc(ChatFrameUtil, "ReplyTell", function(chatFrame)
                    CP:HandleReplyKeyHook(chatFrame)
                end)
            end
            if ChatFrameUtil and ChatFrameUtil.ReplyTell2 then
                hooksecurefunc(ChatFrameUtil, "ReplyTell2", function(chatFrame)
                    CP:HandleReplyKeyHook(chatFrame)
                end)
            end
        end

    elseif event == "CHAT_MSG_WHISPER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleIncoming("in", sender, msg, false, nil, guid, false)

    elseif event == "CHAT_MSG_WHISPER_INFORM" then
        local msg, target, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleIncoming("out", target, msg, false, nil, guid, false)

    elseif event == "CHAT_MSG_BN_WHISPER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, _, bnetID = ...
        CP:HandleIncoming("in", sender, msg, true, bnetID, nil, false)

    elseif event == "CHAT_MSG_BN_WHISPER_INFORM" then
        local msg, target, _, _, _, _, _, _, _, _, _, _, bnetID = ...
        CP:HandleIncoming("out", target, msg, true, bnetID, nil, false)

    elseif event == "CHAT_MSG_GUILD" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("guild", sender, msg, guid, nil)

    elseif event == "CHAT_MSG_OFFICER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("guild", sender, msg, guid, "O")

    elseif event == "CHAT_MSG_PARTY" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("party", sender, msg, guid, nil)

    elseif event == "CHAT_MSG_PARTY_LEADER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("party", sender, msg, guid, "L")

    elseif event == "CHAT_MSG_RAID" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("raid", sender, msg, guid, nil)

    elseif event == "CHAT_MSG_RAID_LEADER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("raid", sender, msg, guid, "L")

    elseif event == "CHAT_MSG_RAID_WARNING" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        CP:HandleChannelMessage("raid", sender, msg, guid, "RW")

    elseif event == "CHAT_MSG_INSTANCE_CHAT" or event == "CHAT_MSG_INSTANCE_CHAT_LEADER" then
        local msg, sender, _, _, _, _, _, _, _, _, _, guid = ...
        local targetChan = (IsInRaid and IsInRaid()) and "raid" or "party"
        local tag = (event == "CHAT_MSG_INSTANCE_CHAT_LEADER") and "L" or nil
        CP:HandleChannelMessage(targetChan, sender, msg, guid, tag)

    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if event == "PLAYER_ENTERING_WORLD" then
            CP:MigrateLegacyGuildHistory()
            if not CP.activeGuildKey then
                CP.activeGuildKey = CP:GetCurrentGuildKey()
            end
        end
        CP:SyncGroupSessions()
        if CP.mainFrame and CP.mainFrame:IsShown() and CP.activeChannel ~= "whisper" and CP.RefreshUI then
            CP:RefreshUI()
        end

    elseif event == "PLAYER_GUILD_UPDATE" then
        CP:MigrateLegacyGuildHistory()
        local curG = CP:GetCurrentGuildKey()
        if curG and not CP.activeGuildKey then
            CP.activeGuildKey = curG
        end
        if CP.mainFrame and CP.mainFrame:IsShown() and CP.activeChannel ~= "whisper" and CP.RefreshUI then
            CP:RefreshUI()
        end

    elseif event == "PLAYER_LOGOUT" then
        CP:FinalizeActiveSessionsOnLogout()

    elseif event == "WHO_LIST_UPDATE" then
        CP:HandleWhoListUpdate()

    elseif event == "PLAYER_REGEN_DISABLED" then
        CP.inCombat = true
        CP.combatQueuedCount = 0
        CP.combatQueuedSenders = {}
        CP.combatAutoReplied = {}
        if SocialPulseDB and SocialPulseDB.combatHide then
            if CP.mainFrame and CP.mainFrame:IsShown() then
                CP.wasOpenBeforeCombat = true
                CP.mainFrame:Hide()
            else
                CP.wasOpenBeforeCombat = false
            end
            if CP.HidePopoutsForCombat then CP:HidePopoutsForCombat() end
        else
            CP.wasOpenBeforeCombat = false
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        CP.inCombat = false
        if CP.wasOpenBeforeCombat and CP.mainFrame then
            CP.wasOpenBeforeCombat = false
            CP.mainFrame:Show()
        end
        if CP.RestorePopoutsAfterCombat then CP:RestorePopoutsAfterCombat() end
        if CP.RefreshSecureButtons then CP:RefreshSecureButtons() end
        if CP.combatQueuedCount > 0 then
            local count = CP.combatQueuedCount
            local senderCount = 0
            local onlyKey = nil
            for k in pairs(CP.combatQueuedSenders or {}) do
                senderCount = senderCount + 1
                onlyKey = k
            end
            CP.combatQueuedCount = 0
            CP.combatQueuedSenders = {}
            CP:PlayNotifySound()

            local singleKey = (senderCount == 1) and onlyKey or nil
            if SocialPulseDB and SocialPulseDB.autoOpen then
                if singleKey then
                    CP:MarkRead(singleKey)
                    CP:OpenConversationPreferred(singleKey, false)
                else
                    CP.activeChannel = "whisper"
                    CP.activeTab = "unread"
                    if CP.ShowMainWindow then CP:ShowMainWindow(false) end
                end
            elseif SocialPulseDB and SocialPulseDB.showToast ~= false and CP.ShowCombatSummaryToast then
                CP:ShowCombatSummaryToast(count, singleKey)
            end
        end
    end
end)

-- Demo Party / Raid / Guild History (/sp demo & /sp cleardemo)
function CP:ClearDemoHistory(silent)
    local removed = 0
    for _, cid in ipairs({ "party", "raid" }) do
        local list = self:GetSessionList(cid)
        for i = #list, 1, -1 do
            if list[i] and list[i].isDemo then
                if self.activeSessionId[cid] == list[i].id then
                    self.activeSessionId[cid] = nil
                end
                table.remove(list, i)
                removed = removed + 1
            end
        end
        if not self.activeSessionId[cid] and list[1] then
            self.activeSessionId[cid] = list[1].id
        end
    end
    local gch = self.channels and self.channels.guild
    if gch and gch.messages then
        for i = #gch.messages, 1, -1 do
            if gch.messages[i] and gch.messages[i].isDemo then
                table.remove(gch.messages, i)
                removed = removed + 1
            end
        end
    end
    if SocialPulseDB and SocialPulseDB.guildHistories then
        for gk, gb in pairs(SocialPulseDB.guildHistories) do
            if gb and gb.isDemo then
                SocialPulseDB.guildHistories[gk] = nil
                if self.activeGuildKey == gk then self.activeGuildKey = nil end
                removed = removed + 1
            elseif gb and gb.messages then
                for i = #gb.messages, 1, -1 do
                    if gb.messages[i] and gb.messages[i].isDemo then
                        table.remove(gb.messages, i)
                        removed = removed + 1
                    end
                end
            end
        end
    end
    if not silent then
        if self.RefreshUI then self:RefreshUI() end
        if removed > 0 then
            self:Print("|cff22D3EE[SocialPulse]|r Cleared demo history.")
        else
            self:Print("|cff22D3EE[SocialPulse]|r No demo history found.")
        end
    end
end

function CP:LoadDemoHistory()
    self:ClearDemoHistory(true)
    local now = time()
    local myCharKey, myCharName, myClass, myRealm = self:GetPlayerIdentity()
    local me = myCharName or "You"
    local myLevel = (UnitLevel and UnitLevel("player")) or 60
    if myLevel <= 0 then myLevel = 60 end
    local altKey = (myRealm ~= "") and ("Aldric-" .. myRealm) or "Aldric"
    local function mkMsg(offsetSec, dir, sender, classFile, level, zone, text, tag)
        return {
            dir = dir,
            text = text,
            time = now - offsetSec,
            sender = (dir == "out") and me or sender,
            fullSender = (dir == "out") and me or sender,
            classFile = (dir == "out") and (classFile or myClass) or classFile,
            level = (dir == "out") and (level or myLevel) or level,
            tag = tag,
            zone = zone,
            isDemo = true,
        }
    end

    local function mkSys(offsetSec, sysType, action, text)
        return {
            dir = "sys",
            sysType = sysType,
            action = action,
            text = text,
            time = now - offsetSec,
            isDemo = true,
        }
    end

    local partyList = self:GetSessionList("party")
    local demoParty = {
        {
            id = "demo:party:1", chanId = "party", isDemo = true,
            charKey = myCharKey, charName = myCharName, charClass = myClass,
            startedAt = now - 7800, lastTime = now - 6900,
            zone = "The Deadmines", inInstance = true, active = false, pinned = false, unread = 0,
            note = "Good tank — add Kaelen for Stockades later",
            members = { "Borin", "Kaelen", "Lyra", "Mira" },
            messages = {
                mkMsg(7800, "in",  "Kaelen", "WARRIOR", 19, "Westfall",      "Everyone ready? Heading down into the mines now.", "L"),
                mkMsg(7720, "in",  "Mira",   "PRIEST",  18, "Moonbrook",     "Right behind you, grabbing water real quick."),
                mkSys(7680, "roster", "join", "Lyra joined the party."),
                mkMsg(7640, "out", me,       nil,       nil,"Westfall",      "Omw, just passing Sentinel Hill."),
                mkMsg(7380, "in",  "Borin",  "MAGE",    20, "The Deadmines", "Sheep on moon, sap on star for this patrol."),
                mkMsg(7120, "in",  "Lyra",   "ROGUE",   19, "The Deadmines", "VanCleef down! Grats on the chest drop."),
                mkSys(7020, "roster", "leave", "Borin left the party."),
                mkMsg(6900, "out", me,       nil,       nil,"The Deadmines", "Smooth run, thanks all!"),
            },
        },
        {
            id = "demo:party:2", chanId = "party", isDemo = true,
            charKey = altKey, charName = "Aldric", charClass = "PALADIN",
            startedAt = now - 91200, lastTime = now - 89400,
            zone = "Scarlet Monastery", inInstance = true, active = false, pinned = true, unread = 0,
            members = { "Rorek", "Sylvie", "Thane" },
            messages = {
                mkMsg(91200, "in",  "Thane",  "PALADIN", 38, "Tirisfal Glades",   "Doing Armory + Cathedral back-to-back.", "L"),
                mkMsg(90800, "in",  "Sylvie", "HUNTER",  37, "Scarlet Monastery", "Watch the patrolling hounds near the courtyard."),
                mkMsg(90200, "out", me,       nil,       nil,"Scarlet Monastery", "Got interrupts covered on Whitemane."),
                mkMsg(89700, "in",  "Rorek",  "WARLOCK", 39, "Scarlet Monastery", "Healthstones down, pull when ready."),
                mkMsg(89400, "in",  "Thane",  "PALADIN", 38, "Scarlet Monastery", "Clean kill! Pinning this one for the loot list."),
            },
        },
        {
            id = "demo:party:3", chanId = "party", isDemo = true,
            charKey = myCharKey, charName = myCharName, charClass = myClass,
            startedAt = now - 259800, lastTime = now - 259200,
            zone = "Elwynn Forest", inInstance = false, active = false, pinned = false, unread = 0,
            members = { "Dax", "Fenn" },
            messages = {
                mkMsg(259800, "in",  "Dax",  "DRUID",  11, "Elwynn Forest", "Hogger just spawned by the gnoll camp!"),
                mkMsg(259500, "out", me,     nil,      nil,"Goldshire",     "Running west from Goldshire now, hold a sec."),
                mkMsg(259200, "in",  "Fenn", "SHAMAN", 10, "Elwynn Forest", "Nice, quest done!"),
            },
        },
    }
    for i = #demoParty, 1, -1 do
        table.insert(partyList, 1, demoParty[i])
    end

    local raidList = self:GetSessionList("raid")
    local demoRaid = {
        {
            id = "demo:raid:1", chanId = "raid", isDemo = true,
            charKey = myCharKey, charName = myCharName, charClass = myClass,
            startedAt = now - 66000, lastTime = now - 64200,
            zone = "Molten Core", inInstance = true, active = false, pinned = false, unread = 0,
            members = { "Aelira", "Gromm", "Korin", "Nessa", "Talia", "Varg" },
            messages = {
                mkMsg(66000, "in",  "Varg",   "WARRIOR", 60, "Blackrock Mountain", "Summons at the window, buffs in 2 mins.", "L"),
                mkMsg(65600, "in",  "Aelira", "PRIEST",  60, "Molten Core",        "Fortitude & Spirit up on groups 1-4."),
                mkMsg(65100, "in",  "Varg",   "WARRIOR", 60, "Molten Core",        "Living Bomb on melee — run out to star!", "RW"),
                mkMsg(64700, "in",  "Gromm",  "MAGE",    60, "Molten Core",        "Decursing raid now."),
                mkMsg(64200, "out", me,       nil,       nil,"Molten Core",        "GG Baron Geddon down!"),
            },
        },
        {
            id = "demo:raid:2", chanId = "raid", isDemo = true,
            charKey = altKey, charName = "Aldric", charClass = "PALADIN",
            startedAt = now - 346800, lastTime = now - 345600,
            zone = "Onyxia's Lair", inInstance = true, active = false, pinned = false, unread = 0,
            members = { "Aelira", "Talia", "Varg" },
            messages = {
                mkMsg(346800, "in",  "Varg",  "WARRIOR", 60, "Dustwallow Marsh", "Check your Onyxia Scale Cloak before pulling.", "L"),
                mkMsg(346200, "in",  "Talia", "HUNTER",  60, "Onyxia's Lair",    "Deep Breath incoming — move to the walls!", "RW"),
                mkMsg(345600, "out", me,      nil,       nil,"Onyxia's Lair",    "Easy one-shot!"),
            },
        },
    }
    for i = #demoRaid, 1, -1 do
        table.insert(raidList, 1, demoRaid[i])
    end

    local curGKey, curGName, curGRealm = self:GetCurrentGuildKey()
    local primaryGuild
    if curGKey then
        primaryGuild = self:EnsureGuildBucket(curGKey, curGName, curGRealm)
    else
        primaryGuild = self:EnsureGuildBucket("demo:guild:1", "Silver Hand", myRealm)
        if primaryGuild then primaryGuild.isDemo = true end
    end
    if primaryGuild and primaryGuild.messages then
        local demoGuild = {
            mkMsg(5400, "in",  "Aelira", "PRIEST",  60, "Stormwind City",     "Anyone up for a quick Deadmines run in 10?"),
            mkMsg(4900, "in",  "Varg",   "WARRIOR", 60, "Ironforge",          "Officer reminder: Molten Core signups close tonight.", "O"),
            mkMsg(4200, "in",  "Borin",  "MAGE",    44, "Stranglethorn Vale", "Portals to Ironforge / Stormwind if anyone needs one."),
            mkMsg(3600, "out", me,       nil,       nil,"Stormwind City",     "Count me in for raid tonight!"),
        }
        for _, m in ipairs(demoGuild) do
            table.insert(primaryGuild.messages, m)
        end
        primaryGuild.lastTime = math.max(primaryGuild.lastTime or 0, now - 3600)
        self.activeGuildKey = primaryGuild.guildKey
    end
    local altGuild = self:EnsureGuildBucket("demo:guild:2", "Order of Dawn", myRealm)
    if altGuild then
        altGuild.isDemo = true
        altGuild.messages = {
            mkMsg(72000, "in", "Thane",  "PALADIN", 38, "Tirisfal Glades", "Alt guild bank now has free bags for new recruits!"),
            mkMsg(71400, "in", "Sylvie", "HUNTER",  37, "Ironforge",       "Awesome, heading to the mailbox now."),
        }
        altGuild.lastTime = now - 71400
    end

    self.activeChannel = "party"
    self.activeSessionId.party = "demo:party:1"
    self.activeSessionId.raid = "demo:raid:1"
    if self.ShowMainWindow then
        self:ShowMainWindow(false)
    elseif self.RefreshUI then
        self:RefreshUI()
    end
    self:Print("|cff22D3EE[SocialPulse]|r Loaded demo Party (3), Raid (2) & Guild (4) history. Run |cffFFD100/sp cleardemo|r to remove it.")
end

-- Slash Commands
SLASH_SOCIALPULSE1 = "/socialpulse"
SLASH_SOCIALPULSE2 = "/sp"
SlashCmdList["SOCIALPULSE"] = function(input)
    local cmd, arg = strsplit(" ", tostring(input or ""), 2)
    cmd = string.lower(cmd or "")
    arg = arg and arg:gsub("^%s+", ""):gsub("%s+$", "") or ""

    if cmd == "" then
        if CP.ToggleMainWindow then CP:ToggleMainWindow() end
    elseif cmd == "config" or cmd == "opt" or cmd == "options" or cmd == "settings" then
        if CP.ToggleSettings then CP:ToggleSettings() end
    elseif cmd == "friends" or cmd == "f" then
        if CP.ToggleFriendsOverlay then CP:ToggleFriendsOverlay() end
    elseif cmd == "watch" or cmd == "watchlist" then
        if CP.ToggleFriendsPicker then CP:ToggleFriendsPicker() end
    elseif cmd == "muted" or cmd == "mute" then
        if CP.ToggleMutedManager then CP:ToggleMutedManager() end
    elseif cmd == "test" then
        CP:SimulateTestWhisper()
    elseif cmd == "demo" then
        CP:LoadDemoHistory()
    elseif cmd == "cleardemo" then
        CP:ClearDemoHistory()
    elseif cmd == "theme" and arg ~= "" then
        local key = string.lower(arg)
        if CP.THEMES[key] then
            CP:SetTheme(key)
        else
            CP:Print("Themes: " .. table.concat(CP.THEME_ORDER, ", "))
        end
    elseif cmd == "lang" and arg ~= "" then
        CP:SetLanguage(arg)
    else
        CP:Print(CP:L("HELP_HEADER"))
        CP:Print(CP:L("HELP_OPEN"))
        CP:Print(CP:L("HELP_CONFIG"))
        CP:Print(CP:L("HELP_FRIENDS"))
        CP:Print(CP:L("HELP_WATCH"))
        CP:Print(CP:L("HELP_MUTED"))
        CP:Print(CP:L("HELP_TEST"))
        CP:Print(CP:L("HELP_DEMO"))
        CP:Print(CP:L("HELP_CLEARDEMO"))
        CP:Print(CP:L("HELP_THEME"))
        CP:Print(CP:L("HELP_LANG"))
    end
end
