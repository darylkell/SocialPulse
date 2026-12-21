local _, CP = ...

-- Always-On Friends Watchlist Overlay for SocialPulse
-- Tracks Battle.net friends (plus in-game / manually added characters), shows active character & zone,
-- highlights unread messages in red, opens SocialPulse conversations on left-click, and lets you
-- acknowledge/clear unread messages in one click without starting a reply.

local WIDTH = 264
local COMPACT_WIDTH = 176
local HEADER_H = 26
local ROW_H = 22
local MAX_ROWS = 14
local PICK_ROWS = 10
local PICK_ROW_H = 22
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local STAR_ICON = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:11:11|t "

local FO_DEFAULTS = {
    watchlistOnly = false,
    alwaysShowWatchlist = false,
    showGameFriends = true,
    showOffline = false,
    classIcon = true,
    showChar = true,
    showLevel = true,
    showZone = true,
    showDuration = true,
    preferBattleTag = false,
    transparent = false,
    locked = false,
    fadeInCombat = false,
    onlineSound = false,
    notifyEnabled = true,
    notifyBNet = true,
    notifyListed = true,
    notifyOthers = true,
    vipSound = "ready",
    vipInCombat = true,
    pos = nil,
    width = nil,
    watchlist = {},
    mutedKeys = {},
    mutedLabels = {},
    manualChars = {},
    linkedChars = {},
    bnetChars = {},
    lastSeen = {},
    lastPlayed = {},
}

local VIP_SOUND_ORDER = { "ready", "raid", "level", "map", "tell", "off" }
local VIP_SOUNDS = {
    ready = { label = "Ready Check",  id = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960 },
    raid  = { label = "Raid Warning", id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959 },
    level = { label = "Level Up",     id = (SOUNDKIT and SOUNDKIT.LEVEL_UP) or 888 },
    map   = { label = "Map Ping",     id = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175 },
    tell  = { label = "Whisper",      id = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081 },
    off   = { label = "Same as Chat", id = nil },
}

local fo = {}     -- overlay frame & widget refs
local mn = {}     -- dropdown context menu refs
local rm = {}     -- per-row right-click menu refs
local pk = {}     -- watchlist picker refs
local mm = {}     -- muted alerts manager popup refs
local bc = {}     -- Battle.net characters roster popup refs
local rows = {}
local entries = {}
local visibleEntries = {}
local byKey = {}
local alias = {}
local tagNames = {}
local gameFriends = {}
local scrollOffset = 0
local onlineCount = 0
local totalUnread = 0
local wasOnline = {}
local statusState = {}
local readyForOnlineAlerts = false
local refreshQueued = false
local hoverElapsed = 0
local pulseElapsed = 0

local function GetDB()
    if not SocialPulseDB then return nil end
    if type(SocialPulseDB.friendsOverlay) ~= "table" then
        SocialPulseDB.friendsOverlay = {}
    end
    local db = SocialPulseDB.friendsOverlay
    for k, v in pairs(FO_DEFAULTS) do
        if db[k] == nil then
            db[k] = type(v) == "table" and {} or v
        end
    end
    if type(db.watchlist) ~= "table" then db.watchlist = {} end
    if type(db.mutedKeys) ~= "table" then db.mutedKeys = {} end
    if type(db.mutedLabels) ~= "table" then db.mutedLabels = {} end
    if type(db.manualChars) ~= "table" then db.manualChars = {} end
    if type(db.linkedChars) ~= "table" then db.linkedChars = {} end
    if type(db.bnetChars) ~= "table" then db.bnetChars = {} end
    if type(db.lastSeen) ~= "table" then db.lastSeen = {} end
    if type(db.lastPlayed) ~= "table" then db.lastPlayed = {} end
    return db
end

local CharKey
local FormatDisplayName
local ShowRowMenu

local function RecordBNetChar(db, bnetKey, charName, realm, classFile, level, zone)
    if not (db and bnetKey and charName) then return end
    local ck, short = CharKey(charName)
    if not ck then return end
    db.linkedChars[ck] = bnetKey
    if type(db.bnetChars[bnetKey]) ~= "table" then
        db.bnetChars[bnetKey] = {}
    end
    local rec = db.bnetChars[bnetKey][ck]
    if type(rec) ~= "table" then
        rec = {}
        db.bnetChars[bnetKey][ck] = rec
    end
    rec.name = short or charName
    if realm and realm ~= "" then rec.realm = realm end
    if classFile and classFile ~= "" then rec.classFile = classFile end
    if level and tonumber(level) and tonumber(level) > 0 then rec.level = tonumber(level) end
    if zone and zone ~= "" then rec.zone = zone end
    rec.lastSeen = time()
end

local function IsKString(s)
    return type(s) == "string" and s:find("|K", 1, true) ~= nil
end

local function IsBNetConvForEntry(conv, e)
    if not (conv and e and conv.isBNet and e.isBNet) then return false end
    -- Persistent BattleTag is authoritative when present on both sides
    if conv.battleTag and e.tag then
        return string.lower(conv.battleTag) == string.lower(e.tag)
    end
    -- Session bnetID is authoritative when both have IDs (never fall through to K-string name matching)
    if conv.bnetID and e.bnetID then
        return tostring(conv.bnetID) == tostring(e.bnetID)
    end
    -- Plain (non-K-string) name / BattleTag fallback only when IDs are absent
    local cname = conv.name and not IsKString(conv.name) and string.lower(conv.name) or nil
    if not cname then return false end
    if e.tag and cname == string.lower(e.tag) then return true end
    if e.tagShort and cname == string.lower(e.tagShort) then return true end
    if e.bnName and not IsKString(e.bnName) and cname == string.lower(e.bnName) then return true end
    return false
end

local function SyncConversationFromEntry(conv, e)
    if not conv or not e then return false end
    local newOnline = e.online and true or false
    local newClass = e.inGame and e.classFile or (conv.isBNet and nil or conv.classFile)
    local newLevel = e.inGame and e.level or (conv.isBNet and nil or conv.level)
    local newZone = e.inGame and e.zone or (e.online and e.presence or nil)
    local newChar = (e.inGame and conv.isBNet) and e.charName or nil
    local changed = (conv.online ~= newOnline) or (conv.classFile ~= newClass) or (conv.level ~= newLevel) or (conv.zone ~= newZone) or (conv.charName ~= newChar)
    conv.online = newOnline
    conv.classFile = newClass
    conv.level = newLevel
    conv.zone = newZone
    conv.charName = newChar
    if conv.isBNet and e.isBNet then
        local newName = e.bnName or e.name
        if newName and newName ~= "" and conv.name ~= newName then
            conv.name = newName
            conv.shortName = CP:StripRealm(newName)
            changed = true
        end
        if e.bnetID and conv.bnetID ~= e.bnetID then
            conv.bnetID = e.bnetID
            changed = true
        end
        if e.tag and conv.battleTag ~= e.tag then
            conv.battleTag = e.tag
        end
    end
    return changed
end

local function FormatDuration(sec)
    sec = tonumber(sec)
    if not sec or sec < 0 then return nil end
    if sec < 60 then return "<1m" end
    if sec < 3600 then return tostring(math.floor(sec / 60)) .. "m" end
    if sec < 86400 then return tostring(math.floor(sec / 3600)) .. "h" end
    if sec < 86400 * 30 then return tostring(math.floor(sec / 86400)) .. "d" end
    if sec < 86400 * 365 then return tostring(math.floor(sec / (86400 * 30))) .. "mo" end
    return tostring(math.floor(sec / (86400 * 365))) .. "y"
end

local function GetEntryStatusKind(e)
    if not e.online then return "offline" end
    if e.busy then return "busy" end
    if e.away then return "away" end
    return "online"
end

local function GetStatusDurationSec(db, e)
    local now = time()
    if not e.online then
        if e.offlineElapsed and e.offlineElapsed >= 0 then
            return e.offlineElapsed
        end
        local ts = e.lastOnlineTime
        if ts and ts > 1000000000 then
            if ts > 1000000000000 then ts = math.floor(ts / 1000) end
            if ts <= now then return now - ts end
        end
        local seenTs = db and db.lastSeen and db.lastSeen[e.key]
        if seenTs and seenTs <= now then
            return now - seenTs
        end
        return nil
    end
    local st = statusState[e.key]
    if st and st.observed and st.since and st.since <= now then
        return now - st.since
    end
    return nil
end

local function Plain(v)
    if CP.IsSecret and CP.IsSecret(v) then return nil end
    return v
end

local function SafeStr(v)
    v = Plain(v)
    if type(v) == "string" and v ~= "" then return v end
    return nil
end

local classLookup
local function ResolveClassFile(localized, file)
    file = SafeStr(file)
    if file then return file end
    localized = SafeStr(localized)
    if not localized then return nil end
    if not classLookup then
        classLookup = {}
        for _, tbl in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for token, name in pairs(tbl) do
                classLookup[name] = token
            end
        end
    end
    return classLookup[localized]
end

CharKey = function(name)
    name = SafeStr(name)
    if not name then return nil, nil end
    local short = CP:StripRealm(name):gsub("\194\160", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if short == "" then return nil, nil end
    return "c:" .. string.lower(short), short
end

local function OwnerOf(ck, short)
    if not ck then return nil end
    local bk = alias[ck]
    if not bk and short then
        local low = string.lower(short)
        bk = tagNames[low]
        if bk == false then bk = nil end
        if bk then alias[ck] = bk end
    end
    return bk and byKey[bk] or nil
end

local CLIENT_NAMES = {
    WoW  = "WoW",
    App  = "Battle.net",
    BSAp = "Mobile",
    Fen  = "Diablo IV",
    D3   = "Diablo III",
    OSI  = "Diablo II: R",
    ANBS = "Diablo Immortal",
    Pro  = "Overwatch 2",
    WTCG = "Hearthstone",
    S2   = "StarCraft II",
    S1   = "StarCraft",
    Hero = "Heroes of the Storm",
    W3   = "Warcraft III",
    RTRO = "Blizzard Arcade",
    VIPR = "Call of Duty: BO4",
    ODIN = "Call of Duty: MW",
    LAZR = "Call of Duty: MW2",
    ZEUS = "Call of Duty: CW",
    FORE = "Call of Duty: VG",
    AUKS = "Call of Duty",
    GRY  = "Warcraft Rumble",
    WLBY = "Crash 4",
}

local function GetWowFlavorTag(projectID)
    if not projectID or not WOW_PROJECT_ID or projectID == WOW_PROJECT_ID then return nil end
    if WOW_PROJECT_MAINLINE and projectID == WOW_PROJECT_MAINLINE then return "Retail" end
    if WOW_PROJECT_CLASSIC and projectID == WOW_PROJECT_CLASSIC then return "Classic" end
    if WOW_PROJECT_BURNING_CRUSADE_CLASSIC and projectID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC then return "TBC" end
    if WOW_PROJECT_WRATH_CLASSIC and projectID == WOW_PROJECT_WRATH_CLASSIC then return "Wrath" end
    if WOW_PROJECT_CATACLYSM_CLASSIC and projectID == WOW_PROJECT_CATACLYSM_CLASSIC then return "Cata" end
    if WOW_PROJECT_MISTS_CLASSIC and projectID == WOW_PROJECT_MISTS_CLASSIC then return "MoP" end
    return "Other WoW"
end

local function IsWowGame(g)
    return type(g) == "table"
        and Plain(g.isOnline) == true
        and Plain(g.clientProgram) == (BNET_CLIENT_WOW or "WoW")
end

local function GameAccountPriority(g)
    if type(g) ~= "table" or Plain(g.isOnline) ~= true then return 0 end
    local client = SafeStr(g.clientProgram)
    if client == (BNET_CLIENT_WOW or "WoW") then
        if not WOW_PROJECT_ID or Plain(g.wowProjectID) == WOW_PROJECT_ID then
            return 5
        end
        return 4
    elseif client == "BSAp" then
        return 1
    elseif client == "App" or not client then
        return 2
    end
    return 3
end

local function ApplyClientIcon(tex, clientProgram, row, entry)
    if not (tex and clientProgram) then return false end
    if C_Texture and C_Texture.GetTitleIconTexture then
        local ver = (Enum and Enum.TitleIconVersion and Enum.TitleIconVersion.Small) or 0
        tex:SetTexCoord(0, 1, 0, 1)
        pcall(C_Texture.GetTitleIconTexture, clientProgram, ver, function(success, texture)
            if success and texture and row.entry == entry then
                tex:SetTexture(texture)
                tex:SetTexCoord(0, 1, 0, 1)
                tex:Show()
            end
        end)
        return true
    elseif BNet_GetClientTexture then
        local ok, path = pcall(BNet_GetClientTexture, clientProgram)
        if ok and path then
            tex:SetTexture(path)
            tex:SetTexCoord(0, 1, 0, 1)
            return true
        end
    end
    return false
end

-- Gather all SocialPulse conversations that belong to a friend row (B.net + linked characters)
local function GetMatchingConversations(e)
    local matched = {}
    if not e or not SocialPulseDB or not SocialPulseDB.conversations then return matched end

    local db = GetDB()
    local charSet = {}
    if e.charShortLower then charSet[e.charShortLower] = true end
    if e.shortLower then charSet[e.shortLower] = true end
    if e.isBNet and db then
        for ck, bk in pairs(db.linkedChars) do
            if bk == e.key then
                charSet[ck:sub(3)] = true
            end
        end
        for ck, bk in pairs(alias) do
            if bk == e.key then
                charSet[ck:sub(3)] = true
            end
        end
    end

    local seenConv = {}

    for _, conv in pairs(SocialPulseDB.conversations) do
        if conv and not seenConv[conv.key] then
            local hit = false
            if e.isBNet and conv.isBNet then
                hit = IsBNetConvForEntry(conv, e)
            elseif not conv.isBNet then
                local cshort = conv.name and string.lower(CP:StripRealm(conv.name)) or nil
                if cshort and charSet[cshort] then
                    hit = true
                end
            end
            if hit then
                seenConv[conv.key] = true
                matched[#matched + 1] = conv
            end
        end
    end
    return matched
end

local function ComputeUnread(e)
    local db = GetDB()
    if db and e and db.mutedKeys[e.key] then return 0, {} end
    local count = 0
    local msgs = {}
    for _, conv in ipairs(GetMatchingConversations(e)) do
        if not conv.muted and (conv.unread or 0) > 0 then
            if (not CP.ShouldNotifyConversation) or CP:ShouldNotifyConversation(conv) then
                count = count + (conv.unread or 0)
                local list = conv.messages or {}
                local startIdx = math.max(1, #list - (conv.unread or 1) + 1)
                for i = startIdx, #list do
                    local m = list[i]
                    if m and m.dir == "in" then
                        msgs[#msgs + 1] = m
                    end
                end
            end
        end
    end
    table.sort(msgs, function(a, b) return (a.time or 0) < (b.time or 0) end)
    while #msgs > 5 do table.remove(msgs, 1) end
    return count, msgs
end

local function MarkEntryRead(e, hideToast)
    if not e then return false end
    local changed = false
    for _, conv in ipairs(GetMatchingConversations(e)) do
        if (conv.unread or 0) > 0 then
            CP:MarkRead(conv.key)
            changed = true
        end
    end
    if changed then
        if hideToast and CP.HideToast then CP:HideToast() end
        if CP.RefreshUI then CP:RefreshUI() end
        if CP.RefreshPopouts then CP:RefreshPopouts() end
        if CP.RefreshFriendsOverlay then CP:RefreshFriendsOverlay() end
    end
    return changed
end

local function OpenEntryChat(e)
    if not e then return end

    -- If there is already an unread conversation for this person, open the most recent unread thread
    local bestConv, bestTime = nil, -1
    for _, conv in ipairs(GetMatchingConversations(e)) do
        if (conv.unread or 0) > 0 and (conv.lastTime or 0) > bestTime then
            bestConv = conv
            bestTime = conv.lastTime or 0
        end
    end

    local targetKey = bestConv and bestConv.key or nil

    if bestConv then
        SyncConversationFromEntry(bestConv, e)
    elseif not targetKey then
        if e.isBNet and e.bnetID then
            local conv = CP:GetOrCreateConversation(e.bnName or e.name, true, e.bnetID, nil, e.tag)
            if conv then
                conv.isRequest = false
                SyncConversationFromEntry(conv, e)
                targetKey = conv.key
            end
        elseif e.whisper then
            local conv = CP:GetOrCreateConversation(e.whisper, false, nil, nil)
            if conv then
                conv.isRequest = false
                SyncConversationFromEntry(conv, e)
                targetKey = conv.key
            end
        end
    end

    MarkEntryRead(e, true)
    if targetKey then
        CP:OpenConversationPreferred(targetKey, true)
    end
end

local function IsEntryWanted(db, e)
    if db.watchlistOnly then
        return db.watchlist[e.key] == true
    end
    return true
end

local function ScanFriends()
    local db = GetDB()
    if not db then return end

    local list, seen = {}, {}
    wipe(byKey)
    wipe(alias)
    wipe(tagNames)
    wipe(gameFriends)

    -- 1. Battle.net friends
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        local okN, count = pcall(BNGetNumFriends)
        count = okN and tonumber(Plain(count)) or 0
        for i = 1, count do
            local okA, a = pcall(C_BattleNet.GetFriendAccountInfo, i)
            if okA and type(a) == "table" then
                local g = type(a.gameAccountInfo) == "table" and a.gameAccountInfo or {}
                local bestPrio = GameAccountPriority(g)
                if bestPrio < 5 then
                    local okGCount, gn = pcall(C_BattleNet.GetFriendNumGameAccounts, i)
                    gn = okGCount and tonumber(Plain(gn)) or 0
                    for j = 1, gn do
                        local okG, g2 = pcall(C_BattleNet.GetFriendGameAccountInfo, i, j)
                        if okG and type(g2) == "table" then
                            local p2 = GameAccountPriority(g2)
                            if p2 > bestPrio then
                                g = g2
                                bestPrio = p2
                                if bestPrio == 5 then break end
                            end
                        end
                    end
                end

                local bnetID = Plain(a.bnetAccountID)
                local tag = SafeStr(a.battleTag)
                local accName = SafeStr(a.accountName)
                local key = "b:" .. (tag or accName or tostring(bnetID or i))
                if not seen[key] then
                    local online = Plain(g.isOnline) == true
                    local inGame = IsWowGame(g)
                    local clientProg = online and SafeStr(g.clientProgram) or nil
                    local isOtherGame = online and (not inGame) and clientProg ~= nil and clientProg ~= "App" and clientProg ~= "BSAp"
                    local gameName = clientProg and (CLIENT_NAMES[clientProg] or clientProg) or nil
                    local wowFlavor = inGame and GetWowFlavorTag(Plain(g.wowProjectID)) or nil
                    local charName = inGame and SafeStr(g.characterName) or nil
                    local level = inGame and Plain(g.characterLevel) or nil
                    local area = inGame and SafeStr(g.areaName) or nil
                    local realm = inGame and SafeStr(g.realmName) or nil
                    local cf = inGame and ResolveClassFile(g.className, g.classToken) or nil
                    local richPres = (not inGame and online) and SafeStr(g.richPresence) or nil
                    -- Clean duplicate game name prefix inside richPresence if present
                    local activity = richPres
                    if activity and gameName and string.lower(activity) == string.lower(gameName) then
                        activity = nil
                    end
                    local fullPresence = nil
                    if not inGame and online then
                        if gameName and activity then
                            fullPresence = gameName .. " - " .. activity
                        else
                            fullPresence = gameName or activity or "Battle.net"
                        end
                    end

                    local tagShort = tag and tag:match("^([^#]+)") or nil
                    local e = {
                        key = key,
                        isBNet = true,
                        bnetID = bnetID,
                        tag = tag,
                        tagShort = tagShort,
                        bnName = accName,
                        name = accName or tagShort or "?",
                        sortName = string.lower(accName or tag or ""),
                        online = online,
                        inGame = inGame,
                        isOtherGame = isOtherGame,
                        clientProgram = clientProg,
                        gameName = gameName,
                        wowFlavor = wowFlavor,
                        activity = activity,
                        away = Plain(a.isAFK) == true or Plain(g.isGameAFK) == true,
                        busy = Plain(a.isDND) == true or Plain(g.isGameBusy) == true,
                        classFile = cf,
                        level = level,
                        zone = area,
                        presence = fullPresence,
                        lastOnlineTime = tonumber(Plain(a.lastOnlineTime)),
                        note = SafeStr(a.note),
                    }

                    local tn = tagShort
                    if tn then
                        tn = string.lower(tn)
                        if tagNames[tn] == nil then tagNames[tn] = key else tagNames[tn] = false end
                    end

                    if charName then
                        local ck, short = CharKey(charName)
                        e.charName = short or charName
                        e.charShortLower = short and string.lower(short) or nil
                        e.sub = (wowFlavor and ("[" .. wowFlavor .. "] ") or "")
                            .. e.charName
                            .. (level and (" " .. tostring(level)) or "")
                            .. (area and (" - " .. area) or "")
                        local myRealm = GetRealmName and GetRealmName()
                        if realm and myRealm and realm ~= myRealm
                            and not (GetNormalizedRealmName and realm == GetNormalizedRealmName()) then
                            e.whisper = charName .. "-" .. realm:gsub("[%s%-]", "")
                        else
                            e.whisper = charName
                        end
                        if ck then
                            alias[ck] = key
                            RecordBNetChar(db, key, charName, realm, cf, level, area)
                        end
                    elseif online then
                        e.sub = fullPresence or "Battle.net"
                    else
                        e.sub = "Offline"
                    end

                    seen[key] = true
                    byKey[key] = e
                    list[#list + 1] = e
                end
            end
        end
    end

    -- Restore remembered character -> B.net links
    for ck, bk in pairs(db.linkedChars) do
        if byKey[bk] then alias[ck] = bk end
    end

    -- 2. In-game character friends (and stealth-online reveal for B.net friends appearing offline)
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        local okN, count = pcall(C_FriendList.GetNumFriends)
        count = okN and tonumber(Plain(count)) or 0
        for i = 1, count do
            local okF, f = pcall(C_FriendList.GetFriendInfoByIndex, i)
            if okF and type(f) == "table" then
                local ck, short = CharKey(f.name)
                local online = Plain(f.connected) == true
                local level = Plain(f.level)
                local area = SafeStr(f.area)
                local cf = ResolveClassFile(f.className)
                if ck then
                    gameFriends[ck] = {
                        name = SafeStr(f.name) or short,
                        short = short,
                        online = online,
                        away = Plain(f.afk) == true,
                        busy = Plain(f.dnd) == true,
                        level = level,
                        zone = area,
                        classFile = cf,
                        note = SafeStr(f.notes),
                    }
                end

                local owner = OwnerOf(ck, short)
                if owner then
                    if online and not owner.inGame then
                        owner.online = true
                        owner.inGame = true
                        owner.hiddenOnline = true
                        owner.charName = short
                        owner.charShortLower = short and string.lower(short) or nil
                        owner.whisper = SafeStr(f.name) or short
                        owner.level = level
                        owner.zone = area
                        owner.classFile = cf or owner.classFile
                        owner.sub = (short or "")
                            .. (level and (" " .. tostring(level)) or "")
                            .. (area and (" - " .. area) or "")
                        RecordBNetChar(db, owner.key, short, nil, cf, level, area)
                    elseif online then
                        RecordBNetChar(db, owner.key, short, nil, cf, level, area)
                    end
                elseif ck and not seen[ck] and (db.showGameFriends or db.manualChars[ck] or db.watchlist[ck]) then
                    local e = {
                        key = ck,
                        isBNet = false,
                        isManual = db.manualChars[ck] ~= nil,
                        name = short,
                        shortLower = string.lower(short),
                        sortName = string.lower(short),
                        whisper = SafeStr(f.name) or short,
                        online = online,
                        inGame = online,
                        away = Plain(f.afk) == true,
                        busy = Plain(f.dnd) == true,
                        classFile = cf,
                        level = level,
                        zone = area,
                        note = SafeStr(f.notes),
                        sub = online and (((level and tostring(level) or "") .. (area and (" - " .. area) or "")):gsub("^ %- ", "")) or "Offline",
                    }
                    seen[ck] = true
                    list[#list + 1] = e
                end
            end
        end
    end

    -- 3. Guild roster check: reveal linked alts, manually tracked guild chars, & offline timestamps
    local guildOfflineSec = {}
    if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
        local gCount = tonumber(Plain(GetNumGuildMembers())) or 0
        for i = 1, gCount do
            local gName, _, _, gLevel, gClass, gZone, _, _, gOnline, _, gToken = GetGuildRosterInfo(i)
            local ck, short = CharKey(gName)
            if Plain(gOnline) == true then
                local owner = OwnerOf(ck, short)
                if owner and not owner.inGame then
                    owner.online = true
                    owner.inGame = true
                    owner.hiddenOnline = true
                    owner.charName = short
                    owner.charShortLower = short and string.lower(short) or nil
                    owner.whisper = SafeStr(gName) or short
                    owner.level = Plain(gLevel)
                    owner.zone = SafeStr(gZone)
                    owner.classFile = ResolveClassFile(gClass, gToken) or owner.classFile
                    owner.sub = (short or "")
                        .. (owner.level and (" " .. tostring(owner.level)) or "")
                        .. (owner.zone and (" - " .. owner.zone) or "")
                    RecordBNetChar(db, owner.key, short, nil, owner.classFile, owner.level, owner.zone)
                elseif owner then
                    RecordBNetChar(db, owner.key, short, nil, ResolveClassFile(gClass, gToken), Plain(gLevel), SafeStr(gZone))
                elseif ck and db.manualChars[ck] and not seen[ck] then
                    local lvl = Plain(gLevel)
                    local zn = SafeStr(gZone)
                    local e = {
                        key = ck,
                        isBNet = false,
                        isManual = true,
                        name = short,
                        shortLower = string.lower(short),
                        sortName = string.lower(short),
                        whisper = SafeStr(gName) or short,
                        online = true,
                        inGame = true,
                        classFile = ResolveClassFile(gClass, gToken),
                        level = lvl,
                        zone = zn,
                        sub = ((lvl and tostring(lvl) or "") .. (zn and (" - " .. zn) or "")):gsub("^ %- ", ""),
                    }
                    seen[ck] = true
                    list[#list + 1] = e
                end
            elseif ck and GetGuildRosterLastOnline then
                local okLO, yrs, mos, days, hrs = pcall(GetGuildRosterLastOnline, i)
                if okLO and hrs then
                    guildOfflineSec[ck] = ((yrs or 0) * 365 + (mos or 0) * 30 + (days or 0)) * 86400 + (hrs or 0) * 3600
                end
            end
        end
    end

    -- 4. Manually added character names not currently seen in friends/guild
    for ck, rawName in pairs(db.manualChars) do
        if not seen[ck] and not alias[ck] then
            local _, short = CharKey(rawName)
            short = short or ck:sub(3)
            seen[ck] = true
            list[#list + 1] = {
                key = ck,
                isBNet = false,
                isManual = true,
                name = short,
                shortLower = string.lower(short),
                sortName = string.lower(short),
                whisper = rawName,
                online = false,
                inGame = false,
                sub = "Offline",
            }
        end
    end

    -- Compute unread counts, sync live status to SocialPulse conversations, track durations, and sort
    onlineCount = 0
    totalUnread = 0
    local now = time()
    local nowOnline = {}
    local anyConvChanged = false

    for _, e in ipairs(list) do
        if not e.online and not e.isBNet and guildOfflineSec[e.key] then
            e.offlineElapsed = guildOfflineSec[e.key]
        end

        local kind = GetEntryStatusKind(e)
        local prev = statusState[e.key]
        if not prev then
            statusState[e.key] = { state = kind, since = now, observed = false }
        elseif prev.state ~= kind then
            prev.state = kind
            prev.since = now
            prev.observed = true
        end
        if e.online then
            db.lastSeen[e.key] = now
            if e.inGame then
                db.lastPlayed[e.key] = {
                    isWow = true,
                    game = e.wowFlavor and ("WoW (" .. e.wowFlavor .. ")") or "WoW",
                    charName = e.charName or e.name,
                    level = e.level,
                    classFile = e.classFile,
                    zone = e.zone,
                    time = now,
                }
            elseif e.isOtherGame and e.gameName then
                db.lastPlayed[e.key] = {
                    isWow = false,
                    game = e.gameName,
                    activity = e.activity,
                    time = now,
                }
            end
        end

        -- Keep SocialPulse main window & pop-outs live-synced with friend status/zone/character
        for _, conv in ipairs(GetMatchingConversations(e)) do
            if SyncConversationFromEntry(conv, e) then
                anyConvChanged = true
            end
        end

        e.unread, e.unreadMsgs = ComputeUnread(e)
        local wanted = IsEntryWanted(db, e)
        if wanted then
            totalUnread = totalUnread + e.unread
        end
        if e.online then
            nowOnline[e.key] = true
            if wanted then
                onlineCount = onlineCount + 1
                if readyForOnlineAlerts and db.onlineSound and not wasOnline[e.key] then
                    CP:Print("|cff38BDF8SocialPulse:|r " .. e.name .. " is now online.")
                    if PlaySound then
                        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_BNET_TOAST) or 18019, "Master")
                    end
                end
            end
        end
    end
    wasOnline = nowOnline

    table.sort(list, function(a, b)
        local ra = (a.unread > 0 and 0)
            or (a.inGame and (a.wowFlavor and 1.5 or 1))
            or (a.isOtherGame and 2)
            or (a.online and 2.5)
            or 3
        local rb = (b.unread > 0 and 0)
            or (b.inGame and (b.wowFlavor and 1.5 or 1))
            or (b.isOtherGame and 2)
            or (b.online and 2.5)
            or 3
        if ra ~= rb then return ra < rb end
        local wa = (db.watchlist[a.key] or a.isManual) and 0 or 1
        local wb = (db.watchlist[b.key] or b.isManual) and 0 or 1
        if wa ~= wb then return wa < wb end
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end
        return a.key < b.key
    end)

    entries = list

    if anyConvChanged or (CP.mainFrame and CP.mainFrame:IsShown()) then
        if CP.RefreshUI then CP:RefreshUI() end
    end
    if anyConvChanged then
        if CP.RefreshPopouts then CP:RefreshPopouts() end
    end
    if bc.frame and bc.frame:IsShown() and bc.render then
        bc.render()
    end
end

local function FindBNetEntryForConv(conv)
    if not conv then return nil end
    for _, e in ipairs(entries) do
        if IsBNetConvForEntry(conv, e) then
            return e
        end
    end
    return nil
end

function CP:IsConversationWatchlisted(conv)
    if not conv then return false end
    local db = GetDB()
    if not db then return false end
    if conv.isBNet then
        local match = FindBNetEntryForConv(conv)
        if match and db.watchlist[match.key] == true then return true end
        return false
    end
    local shortLow = conv.name and string.lower(self:StripRealm(conv.name)) or nil
    if not shortLow then return false end
    local ck = "c:" .. shortLow
    if db.watchlist[ck] == true then return true end
    local bk = alias[ck] or db.linkedChars[ck]
    if bk and db.watchlist[bk] == true then return true end
    return false
end

function CP:SyncMuteFromConversation(conv)
    if not conv then return end
    local db = GetDB()
    if not db then return end
    local val = conv.muted and true or nil
    if conv.isBNet then
        local match = FindBNetEntryForConv(conv)
        if match then
            db.mutedKeys[match.key] = val
            db.mutedLabels[match.key] = val and (match.name .. (match.tag and (" (" .. match.tag .. ")") or "")) or nil
        end
    else
        local shortLow = conv.name and string.lower(self:StripRealm(conv.name)) or nil
        if shortLow then
            local ck = "c:" .. shortLow
            db.mutedKeys[ck] = val
            db.mutedLabels[ck] = val and (conv.shortName or self:StripRealm(conv.name)) or nil
            local bk = alias[ck] or db.linkedChars[ck]
            if bk then
                db.mutedKeys[bk] = val
                local bEntry = byKey[bk]
                db.mutedLabels[bk] = val and (bEntry and bEntry.name or bk:sub(3)) or nil
            end
        end
    end
    if mm.frame and mm.frame:IsShown() and mm.render then mm.render() end
end

function CP:ShouldNotifyConversation(conv)
    if not conv then return false end
    if conv.muted then return false end
    local db = GetDB()
    if not db then return true end
    if not db.notifyEnabled then return false end

    local isBNet = false
    local isListed = false

    if conv.isBNet then
        isBNet = true
        local match = FindBNetEntryForConv(conv)
        if match then
            if db.mutedKeys[match.key] then return false end
            if db.watchlist[match.key] then isListed = true end
        end
    else
        local shortLow = conv.name and string.lower(self:StripRealm(conv.name)) or nil
        if shortLow then
            local ck = "c:" .. shortLow
            if db.mutedKeys[ck] then return false end
            local bk = alias[ck] or db.linkedChars[ck]
            if bk then
                if db.mutedKeys[bk] then return false end
                isBNet = true
                if db.watchlist[bk] then isListed = true end
            end
            if db.watchlist[ck] or db.manualChars[ck] then
                isListed = true
            end
        end
    end

    if isListed and db.notifyListed then return true end
    if isBNet and db.notifyBNet then return true end
    if (not isBNet) and (not isListed) and db.notifyOthers then return true end
    return false
end

function CP:PlayVIPAlertSound(inCombat)
    local db = GetDB()
    if not db then return false end
    if inCombat and not db.vipInCombat then return false end
    local key = db.vipSound or "ready"
    local info = VIP_SOUNDS[key]
    if not info or not info.id then return false end
    if PlaySound then
        pcall(PlaySound, info.id, "Master")
    end
    if FlashClientIcon then
        pcall(FlashClientIcon)
    end
    return true
end

function CP:GetBNetMetaByID(bnetID, senderName)
    local match = FindBNetEntryForConv({ isBNet = true, bnetID = bnetID, name = senderName })
    if not match then return nil, nil, nil end
    local z = nil
    if match.inGame and match.zone and match.zone ~= "" then
        z = match.zone
    elseif match.isOtherGame and match.gameName then
        z = match.presence or match.gameName
    elseif match.online and match.presence then
        z = match.presence
    end
    local cf = match.inGame and match.classFile or nil
    local lv = (match.inGame and match.level and match.level > 0) and match.level or nil
    return z, cf, lv
end

function CP:GetBNetZoneByID(bnetID, senderName)
    local z = self:GetBNetMetaByID(bnetID, senderName)
    return z
end

function CP:GetOnlineBreakdown()
    local stats = { total = 0, wow = 0, otherWow = 0, bnet = 0, games = {} }
    for _, e in ipairs(entries) do
        if e.online then
            stats.total = stats.total + 1
            if e.inGame then
                if e.wowFlavor then
                    stats.otherWow = stats.otherWow + 1
                else
                    stats.wow = stats.wow + 1
                end
            elseif e.isOtherGame and e.gameName then
                stats.games[e.gameName] = (stats.games[e.gameName] or 0) + 1
            else
                stats.bnet = stats.bnet + 1
            end
        end
    end
    return stats
end

function CP:GetConversationOfflineDuration(conv)
    if not conv or conv.online ~= false then return nil end
    local db = GetDB()
    local match = nil
    if conv.isBNet then
        match = FindBNetEntryForConv(conv)
    else
        local shortLow = conv.name and string.lower(self:StripRealm(conv.name)) or nil
        if shortLow then
            for _, e in ipairs(entries) do
                if (not e.isBNet) and e.shortLower == shortLow then
                    match = e
                    break
                end
            end
        end
    end
    if not match then return nil end
    return FormatDuration(GetStatusDurationSec(db, match))
end

local BC_ROW_H = 24
local BC_DEF_W, BC_DEF_H = 480, 360
local BC_MIN_W, BC_MIN_H = 360, 220
local BC_MAX_W, BC_MAX_H = 820, 720

local function SaveBNetCharsLayout()
    if not bc.frame then return end
    local db = GetDB()
    if not db then return end
    local x, y = bc.frame:GetLeft(), bc.frame:GetTop()
    if x and y then
        db.charsPos = { math.floor(x + 0.5), math.floor(y + 0.5) }
    end
    local w, h = bc.frame:GetWidth(), bc.frame:GetHeight()
    if w and h then
        db.charsSize = { math.floor(w + 0.5), math.floor(h + 0.5) }
    end
end

local function GetBCRow(i)
    if bc.rows[i] then return bc.rows[i] end
    local f = bc.frame
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(BC_ROW_H)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -64 - (i - 1) * BC_ROW_H)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -64 - (i - 1) * BC_ROW_H)

    row.zebra = row:CreateTexture(nil, "BACKGROUND")
    row.zebra:SetAllPoints()
    row.zebra:SetColorTexture(1, 1, 1, 0.035)
    row.zebra:Hide()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.icon:SetTexture(CLASS_ICONS)
    row.icon:Hide()

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row, "LEFT", 22, 0)
    row.name:SetWidth(140)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    CP:TrackFont(row.name, 10)

    row.delBtn = CP:CreateModernBtn(row, 18, 16, "X", function()
        if not (row.ck and bc.bnetKey) then return end
        if StaticPopupDialogs and StaticPopup_Show then
            StaticPopupDialogs["SOCIALPULSE_DELETE_BNET_CHAR"] = StaticPopupDialogs["SOCIALPULSE_DELETE_BNET_CHAR"] or {
                text = "Remove \"%s\" from known characters?",
                button1 = OKAY or "OK",
                button2 = CANCEL or "Cancel",
                timeout = 0,
                whileDead = true,
                hideOnEscape = true,
                preferredIndex = 3,
                OnAccept = function(_, data)
                    if not (data and data.bnetKey and data.ck) then return end
                    local db = GetDB()
                    if db and db.bnetChars[data.bnetKey] then
                        db.bnetChars[data.bnetKey][data.ck] = nil
                    end
                    if db and db.linkedChars[data.ck] == data.bnetKey then
                        db.linkedChars[data.ck] = nil
                    end
                    bc.render()
                end,
            }
            StaticPopup_Show("SOCIALPULSE_DELETE_BNET_CHAR", row.charName or row.ck:sub(3), nil, {
                bnetKey = bc.bnetKey,
                ck = row.ck,
            })
        end
    end)
    row.delBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)

    row.seen = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.seen:SetPoint("RIGHT", row.delBtn, "LEFT", -6, 0)
    row.seen:SetWidth(58)
    row.seen:SetJustifyH("RIGHT")
    row.seen:SetWordWrap(false)
    CP:TrackFont(row.seen, 9)

    row.loc = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.loc:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row.loc:SetPoint("RIGHT", row.seen, "LEFT", -6, 0)
    row.loc:SetJustifyH("LEFT")
    row.loc:SetWordWrap(false)
    row.loc:SetTextColor(0.74, 0.80, 0.88)
    CP:TrackFont(row.loc, 10)

    row:Hide()
    bc.rows[i] = row
    return row
end

local function RenderBNetCharsPopup()
    if not (bc.frame and bc.frame:IsShown() and bc.bnetKey) then return end
    local db = GetDB()
    if not db then return end
    local t = CP:GetTheme()

    local entry = byKey[bc.bnetKey]
    local displayName = (entry and FormatDisplayName(db, entry)) or bc.displayName or "Battle.net Friend"
    bc.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. displayName .. "|r — Characters")

    local statusLine = ""
    if entry then
        local durText = FormatDuration(GetStatusDurationSec(db, entry))
        if entry.inGame then
            statusLine = "|cff22C55EIn WoW|r" .. (entry.charName and ("  •  Playing " .. entry.charName) or "")
        elseif entry.online then
            statusLine = "|cff38BDF8Online|r  •  " .. (entry.presence or "Battle.net")
        else
            statusLine = "|cff94A3B8Offline|r" .. (durText and ("  •  " .. durText .. " ago") or "")
        end
        if entry.tag then
            statusLine = "|cff788496" .. entry.tag .. "|r  •  " .. statusLine
        end
    end
    bc.subtitle:SetText(statusLine)

    -- Collect tracked characters + any legacy linkedChars
    local rosterMap = type(db.bnetChars[bc.bnetKey]) == "table" and db.bnetChars[bc.bnetKey] or {}
    local list, seenCk = {}, {}
    local activeCk = (entry and entry.inGame and entry.charShortLower) and ("c:" .. entry.charShortLower) or nil

    for ck, rec in pairs(rosterMap) do
        if type(rec) == "table" then
            seenCk[ck] = true
            list[#list + 1] = {
                ck = ck,
                name = rec.name or ck:sub(3),
                realm = rec.realm,
                classFile = rec.classFile,
                level = rec.level,
                zone = rec.zone,
                lastSeen = tonumber(rec.lastSeen) or 0,
                isActive = (activeCk == ck),
            }
        end
    end
    for ck, bk in pairs(db.linkedChars) do
        if bk == bc.bnetKey and not seenCk[ck] then
            seenCk[ck] = true
            list[#list + 1] = {
                ck = ck,
                name = ck:sub(3),
                lastSeen = 0,
                isActive = (activeCk == ck),
            }
        end
    end

    table.sort(list, function(a, b)
        if a.isActive ~= b.isActive then return a.isActive end
        if a.lastSeen ~= b.lastSeen then return a.lastSeen > b.lastSeen end
        return string.lower(a.name) < string.lower(b.name)
    end)

    local curW = bc.frame:GetWidth() or BC_DEF_W
    local curH = bc.frame:GetHeight() or BC_DEF_H
    local visRows = math.max(3, math.floor((curH - 116) / BC_ROW_H))
    local nameW = math.max(120, math.min(200, math.floor(curW * 0.28)))
    if bc.hdrLoc then
        bc.hdrLoc:ClearAllPoints()
        bc.hdrLoc:SetPoint("TOPLEFT", bc.frame, "TOPLEFT", 12 + 22 + nameW + 6, -49)
    end

    bc.list = list
    local maxOff = math.max(0, #list - visRows)
    bc.offset = math.max(0, math.min(bc.offset or 0, maxOff))

    local now = time()
    bc.empty:SetShown(#list == 0)
    bc.scrollHint:SetShown(#list > visRows)

    for i = 1, math.max(visRows, #bc.rows) do
        local c = (i <= visRows) and list[i + bc.offset] or nil
        if c then
            local row = GetBCRow(i)
            row.name:SetWidth(nameW)
            row.ck = c.ck
            row.charName = c.name
            row.zebra:SetShown(i % 2 == 0)

            local tc = c.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c.classFile] or nil
            if tc then
                row.icon:SetTexCoord(tc[1] + 0.02, tc[2] - 0.02, tc[3] + 0.02, tc[4] - 0.02)
                row.icon:Show()
            else
                row.icon:Hide()
            end

            local lvlStr = (c.level and c.level > 0) and (" |cff788496(" .. tostring(c.level) .. ")|r") or ""
            row.name:SetText(c.name .. lvlStr)
            if c.classFile then
                local cr, cg, cb = CP:GetClassColorRGB(c.classFile)
                row.name:SetTextColor(cr, cg, cb)
            else
                row.name:SetTextColor(0.92, 0.95, 0.99)
            end

            local loc = c.zone or "Unknown location"
            if c.realm and c.realm ~= "" and GetRealmName and c.realm ~= GetRealmName() then
                loc = loc .. " (" .. c.realm .. ")"
            end
            row.loc:SetText(loc)

            if c.isActive then
                row.seen:SetText("|cff22C55ENow|r")
            elseif c.lastSeen > 0 and c.lastSeen <= now then
                row.seen:SetText("|cff94A3B8" .. (FormatDuration(now - c.lastSeen) or "") .. " ago|r")
            else
                row.seen:SetText("|cff64748B—|r")
            end

            row:Show()
        elseif bc.rows[i] then
            bc.rows[i].ck = nil
            bc.rows[i].charName = nil
            bc.rows[i]:Hide()
        end
    end
end

local function BuildBNetCharsPopup()
    if bc.frame then return end
    local db = GetDB()
    local f = CreateFrame("Frame", "SocialPulseBNetCharsFrame", UIParent, "BackdropTemplate")
    local initW = (db and type(db.charsSize) == "table" and tonumber(db.charsSize[1])) or BC_DEF_W
    local initH = (db and type(db.charsSize) == "table" and tonumber(db.charsSize[2])) or BC_DEF_H
    initW = math.max(BC_MIN_W, math.min(BC_MAX_W, initW))
    initH = math.max(BC_MIN_H, math.min(BC_MAX_H, initH))
    f:SetSize(initW, initH)
    if db and type(db.charsPos) == "table" and tonumber(db.charsPos[1]) and tonumber(db.charsPos[2]) then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.charsPos[1], db.charsPos[2])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(BC_MIN_W, BC_MIN_H, BC_MAX_W, BC_MAX_H)
    else
        if f.SetMinResize then f:SetMinResize(BC_MIN_W, BC_MIN_H) end
        if f.SetMaxResize then f:SetMaxResize(BC_MAX_W, BC_MAX_H) end
    end
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local x, y = selfFrame:GetLeft(), selfFrame:GetTop()
        if x and y then
            selfFrame:ClearAllPoints()
            selfFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
        SaveBNetCharsLayout()
    end)
    f:SetScript("OnHide", SaveBNetCharsLayout)
    f:SetScript("OnSizeChanged", function()
        RenderBNetCharsPopup()
    end)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulseBNetCharsFrame")
    CP:RegisterFontRoot(f)
    bc.frame = f
    bc.rows = {}
    bc.offset = 0
    bc.render = RenderBNetCharsPopup

    bc.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bc.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -10)
    bc.title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -38, -10)
    bc.title:SetJustifyH("LEFT")
    CP:TrackFont(bc.title, 12)

    bc.subtitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bc.subtitle:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -27)
    bc.subtitle:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -27)
    bc.subtitle:SetJustifyH("LEFT")
    CP:TrackFont(bc.subtitle, 10)

    local closeBtn = CP:CreateModernBtn(f, 20, 18, "X", function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)

    bc.div = CP:CreateGlowDivider(f)
    bc.div:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -44)
    bc.div:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -44)

    -- Column headers
    local hdrChar = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hdrChar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -49)
    hdrChar:SetText("CHARACTER")
    CP:TrackFont(hdrChar, 9)

    local hdrLoc = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hdrLoc:SetPoint("TOPLEFT", f, "TOPLEFT", 174, -49)
    hdrLoc:SetText("LAST KNOWN LOCATION")
    CP:TrackFont(hdrLoc, 9)
    bc.hdrLoc = hdrLoc

    local hdrSeen = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hdrSeen:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -49)
    hdrSeen:SetText("LAST SEEN")
    CP:TrackFont(hdrSeen, 9)

    bc.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    bc.empty:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -72)
    bc.empty:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -72)
    bc.empty:SetText("No characters recorded yet. Characters are tracked automatically when seen in WoW.")
    bc.empty:SetJustifyH("LEFT")
    CP:TrackFont(bc.empty, 10)
    bc.empty:Hide()

    bc.scrollHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    bc.scrollHint:SetPoint("BOTTOM", f, "BOTTOM", 0, 38)
    bc.scrollHint:SetText("Scroll wheel for more characters")
    CP:TrackFont(bc.scrollHint, 9)
    bc.scrollHint:Hide()

    -- Manual alt link bar
    local linkBox = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    linkBox:SetHeight(22)
    linkBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    linkBox:SetFontObject("GameFontHighlightSmall")
    linkBox:SetTextInsets(8, 8, 0, 0)
    linkBox:SetAutoFocus(false)
    linkBox:SetMaxLetters(48)
    CP:RegisterThemedInput(linkBox)

    local ph = linkBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", linkBox, "LEFT", 9, 0)
    ph:SetText("Link alt character name...")
    CP:TrackFont(ph, 10)
    linkBox:SetScript("OnTextChanged", function(selfBox) ph:SetShown((selfBox:GetText() or "") == "") end)
    linkBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)

    local function DoLinkAlt()
        local raw = (linkBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" or not bc.bnetKey then return end
        local db = GetDB()
        RecordBNetChar(db, bc.bnetKey, raw, nil, nil, nil, nil)
        linkBox:SetText("")
        linkBox:ClearFocus()
        CP:RefreshFriendsOverlay()
        RenderBNetCharsPopup()
    end
    linkBox:SetScript("OnEnterPressed", DoLinkAlt)

    local linkBtn = CP:CreateModernBtn(f, 80, 22, "+ Link Alt", DoLinkAlt)
    linkBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 12)
    linkBox:SetPoint("RIGHT", linkBtn, "LEFT", -6, 0)

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(f:GetFrameLevel() + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        local x, y = f:GetLeft(), f:GetTop()
        if x and y then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
        f:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        SaveBNetCharsLayout()
        RenderBNetCharsPopup()
    end)

    f:SetScript("OnMouseWheel", function(_, delta)
        bc.offset = (bc.offset or 0) - delta * 2
        RenderBNetCharsPopup()
    end)
end

function CP:ShowBNetCharsPopup(conv)
    if not conv then return end
    BuildBNetCharsPopup()
    local match = FindBNetEntryForConv(conv)
    bc.bnetKey = match and match.key or ("b:" .. tostring(conv.name or conv.bnetID or "?"))
    bc.displayName = conv.shortName or conv.name
    bc.offset = 0
    local t = self:GetTheme()
    self:ApplyFrameTheme(bc.frame, true)
    if bc.div then
        bc.div:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], t.borderless and 0.12 or 0.42)
    end
    bc.frame:Show()
    bc.frame:Raise()
    RenderBNetCharsPopup()
end

function CP:GetBNetFriendWhoInfo(conv)
    if not conv then return nil end
    local match = FindBNetEntryForConv(conv)
    if not match then
        return {
            name = conv.shortName or conv.name,
            fullName = conv.name,
            online = conv.online,
            zone = conv.zone,
            level = conv.level,
            classFile = conv.classFile,
            note = conv.note,
        }
    end
    local classStr = match.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[match.classFile] or nil
    local durText = FormatDuration(GetStatusDurationSec(GetDB(), match))
    local zoneLine = match.inGame and match.zone or (match.online and (match.presence or "Battle.net") or (durText and ("Offline for " .. durText) or "Offline"))
    local displayName = match.name
    if match.inGame and match.charName then
        displayName = match.name .. " (" .. match.charName .. ")"
    end
    local noteParts = {}
    if match.tag then noteParts[#noteParts + 1] = match.tag end
    if match.note and match.note ~= "" then noteParts[#noteParts + 1] = match.note end
    return {
        name = displayName,
        fullName = match.whisper or match.bnName or match.name,
        level = match.inGame and match.level or nil,
        classFile = match.inGame and match.classFile or nil,
        classStr = classStr,
        zone = zoneLine,
        online = match.online,
        note = (#noteParts > 0) and table.concat(noteParts, " • ") or nil,
    }
end

local function UpdateOverlayAlpha()
    if not fo.frame then return end
    local db = GetDB()
    local menuOpen = (mn.frame and mn.frame:IsShown()) or (rm.frame and rm.frame:IsShown())
    if db and db.fadeInCombat and CP.inCombat and totalUnread == 0 and not fo.frame:IsMouseOver() and not menuOpen then
        fo.frame:SetAlpha(0.35)
    else
        fo.frame:SetAlpha(1.0)
    end
end

local function ApplyChromeVisibility(showChrome)
    if not fo.frame then return end
    local db = GetDB()
    if fo.frame._cpPanelBg then fo.frame._cpPanelBg:SetShown(showChrome) end
    if fo.frame._cpTileTex then
        local t = CP:GetTheme()
        fo.frame._cpTileTex:SetShown(showChrome and t.tileTex ~= nil)
    end
    if fo.divider then fo.divider:SetShown(showChrome) end
    local a = showChrome and 1 or 0
    if fo.title then fo.title:SetAlpha(a) end
    if fo.chatBtn then fo.chatBtn:SetAlpha(a) end
    if fo.pickBtn then fo.pickBtn:SetAlpha(a) end
    if fo.resizeGrip then
        local locked = db and db.locked
        fo.resizeGrip:SetShown(not locked)
        fo.resizeGrip:SetAlpha((showChrome and not locked) and 0.65 or 0)
    end
end

local function OnOverlayUpdate(self, elapsed)
    local db = GetDB()
    if db and (db.transparent or db.fadeInCombat) then
        hoverElapsed = hoverElapsed + elapsed
        if hoverElapsed >= 0.08 then
            hoverElapsed = 0
            local over = (self:IsMouseOver()
                or (mn.frame and mn.frame:IsShown())
                or (rm.frame and rm.frame:IsShown())) and true or false
            if db.transparent and over ~= self._isHover then
                self._isHover = over
                ApplyChromeVisibility(over)
            end
            if db.fadeInCombat then
                UpdateOverlayAlpha()
            end
        end
    end

    if totalUnread > 0 then
        pulseElapsed = pulseElapsed + elapsed
        local pulse = 0.28 + 0.16 * math.sin(pulseElapsed * 4.5)
        for i = 1, #rows do
            local r = rows[i]
            if r:IsShown() and r.entry and r.entry.unread > 0 then
                r.unreadBg:SetColorTexture(0.92, 0.14, 0.18, pulse)
                r.unreadBorder:SetColorTexture(1.0, 0.28, 0.32, math.min(1, pulse + 0.45))
            end
        end
    end
end

local function UpdateOverlayOnUpdateScript()
    if not fo.frame then return end
    local db = GetDB()
    local needsUpdate = (db and (db.transparent or (db.fadeInCombat and CP.inCombat))) or (totalUnread > 0)
    fo.frame:SetScript("OnUpdate", needsUpdate and OnOverlayUpdate or nil)
    UpdateOverlayAlpha()
end

local function FormatWowCharSummary(rec, now)
    if not rec or not rec.name then return nil end
    local hex = rec.classFile and CP:GetClassHex(rec.classFile) or "E2E8F0"
    local s = "|cff" .. hex .. rec.name .. "|r"
    if rec.level and rec.level > 0 then
        s = s .. " |cff94A3B8(" .. tostring(rec.level) .. ")|r"
    end
    if rec.zone and rec.zone ~= "" then
        s = s .. " - " .. rec.zone
    end
    if rec.lastSeen and rec.lastSeen > 0 and rec.lastSeen <= now then
        local ago = FormatDuration(now - rec.lastSeen)
        if ago then s = s .. " |cff788496(" .. ago .. " ago)|r" end
    end
    return s
end

local function GetMostRecentBNetChar(db, bnetKey)
    local roster = db and bnetKey and db.bnetChars and db.bnetChars[bnetKey]
    if type(roster) ~= "table" then return nil end
    local best, bestTime = nil, -1
    for _, rec in pairs(roster) do
        if type(rec) == "table" and rec.name then
            local ts = tonumber(rec.lastSeen) or 0
            if ts > bestTime then
                best = rec
                bestTime = ts
            end
        end
    end
    return best
end

local function ShowRowTooltip(btn)
    local e = btn.entry
    if not e then return end
    local db = GetDB()
    local now = time()
    GameTooltip:SetOwner(btn, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local cx = fo.frame and fo.frame:GetCenter()
    if cx and cx < (UIParent:GetWidth() / 2) then
        GameTooltip:SetPoint("TOPLEFT", fo.frame, "TOPRIGHT", 6, 0)
    else
        GameTooltip:SetPoint("TOPRIGHT", fo.frame, "TOPLEFT", -6, 0)
    end

    GameTooltip:AddLine(e.name, 1, 1, 1)
    if e.tag then GameTooltip:AddLine(e.tag, 0.51, 0.77, 1) end
    if e.sub and e.sub ~= "" then GameTooltip:AddLine(e.sub, 0.85, 0.88, 0.94) end
    local durSec = GetStatusDurationSec(db, e)
    local durText = FormatDuration(durSec)
    if durText then
        local kind = GetEntryStatusKind(e)
        if kind == "offline" then
            GameTooltip:AddLine("Offline for " .. durText, 0.58, 0.62, 0.70)
        elseif kind == "away" then
            GameTooltip:AddLine("Away for " .. durText, 0.96, 0.72, 0.24)
        elseif kind == "busy" then
            GameTooltip:AddLine("Busy for " .. durText, 0.95, 0.36, 0.36)
        else
            GameTooltip:AddLine("Online for " .. durText, 0.36, 0.88, 0.54)
        end
    end

    -- Last played info when offline, in Battle.net App/Mobile, or in a non-WoW game
    if db and not e.inGame then
        local lp = db.lastPlayed and db.lastPlayed[e.key]
        local lastWowRec = e.isBNet and GetMostRecentBNetChar(db, e.key) or nil
        if not e.isOtherGame then
            if type(lp) == "table" then
                if lp.isWow then
                    local sum = FormatWowCharSummary({
                        name = lp.charName,
                        level = lp.level,
                        classFile = lp.classFile,
                        zone = lp.zone,
                        lastSeen = lp.time,
                    }, now)
                    if sum then
                        local prefix = (lp.game and lp.game ~= "WoW") and (lp.game .. " · ") or ""
                        GameTooltip:AddLine("|cff94A3B8Last played:|r " .. prefix .. sum, 0.85, 0.88, 0.94, true)
                    end
                else
                    local gameStr = "|cff7DD3FC" .. tostring(lp.game or "Game") .. "|r"
                    if lp.activity and lp.activity ~= "" then
                        gameStr = gameStr .. " - " .. lp.activity
                    end
                    if lp.time and lp.time > 0 and lp.time <= now then
                        local ago = FormatDuration(now - lp.time)
                        if ago then gameStr = gameStr .. " |cff788496(" .. ago .. " ago)|r" end
                    end
                    GameTooltip:AddLine("|cff94A3B8Last played:|r " .. gameStr, 0.85, 0.88, 0.94, true)
                    if lastWowRec then
                        local wsum = FormatWowCharSummary(lastWowRec, now)
                        if wsum then
                            GameTooltip:AddLine("|cff94A3B8Last WoW char:|r " .. wsum, 0.85, 0.88, 0.94, true)
                        end
                    end
                end
            elseif lastWowRec then
                local wsum = FormatWowCharSummary(lastWowRec, now)
                if wsum then
                    GameTooltip:AddLine("|cff94A3B8Last played:|r " .. wsum, 0.85, 0.88, 0.94, true)
                end
            end
        elseif lastWowRec then
            local wsum = FormatWowCharSummary(lastWowRec, now)
            if wsum then
                GameTooltip:AddLine("|cff94A3B8Last WoW char:|r " .. wsum, 0.85, 0.88, 0.94, true)
            end
        end
    end

    if db and db.mutedKeys[e.key] then
        GameTooltip:AddLine("Alerts muted for this person", 0.95, 0.45, 0.45)
    end
    if e.hiddenOnline then GameTooltip:AddLine("Appearing offline on Battle.net", 1, 0.65, 0.2) end
    if e.note then GameTooltip:AddLine(e.note, 1, 0.82, 0, true) end

    if e.unread > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("%d unread message%s:", e.unread, e.unread == 1 and "" or "s"), 1, 0.35, 0.35)
        for _, m in ipairs(e.unreadMsgs or {}) do
            local ts = m.time and date("%H:%M", m.time) or ""
            GameTooltip:AddLine("|cff94A3B8" .. ts .. "|r " .. tostring(m.text or ""), 1, 0.72, 0.95, true)
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: Open SocialPulse chat", 0.45, 0.85, 1)
    if e.unread > 0 then
        GameTooltip:AddLine("Right-click or [OK]: Mark read (no reply)", 0.35, 0.95, 0.55)
    else
        GameTooltip:AddLine("Right-click: Actions menu", 0.72, 0.76, 0.84)
    end
    GameTooltip:AddLine("Ctrl+Click: Toggle watchlist star", 0.72, 0.76, 0.84)
    GameTooltip:Show()
end

local function CreateRow(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, fo.frame)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", fo.frame, "TOPLEFT", 6, -HEADER_H - 4 - (i - 1) * ROW_H)
    r:SetPoint("TOPRIGHT", fo.frame, "TOPRIGHT", -6, -HEADER_H - 4 - (i - 1) * ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- Subtle zebra stripe for tabular readability
    r.zebraBg = r:CreateTexture(nil, "BACKGROUND", nil, -2)
    r.zebraBg:SetAllPoints()
    r.zebraBg:SetColorTexture(1, 1, 1, 0.035)
    r.zebraBg:Hide()

    -- Unread red glow + left accent bar
    r.unreadBg = r:CreateTexture(nil, "BACKGROUND", nil, -1)
    r.unreadBg:SetAllPoints()
    r.unreadBg:SetColorTexture(0.92, 0.14, 0.18, 0.34)
    r.unreadBg:Hide()

    r.unreadBorder = r:CreateTexture(nil, "BORDER")
    r.unreadBorder:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.unreadBorder:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
    r.unreadBorder:SetWidth(3)
    r.unreadBorder:SetColorTexture(1.0, 0.28, 0.32, 0.95)
    r.unreadBorder:Hide()

    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.10)

    r.status = r:CreateTexture(nil, "ARTWORK")
    r.status:SetSize(13, 13)
    r.status:SetPoint("LEFT", r, "LEFT", 5, 0)

    r.classIcon = r:CreateTexture(nil, "ARTWORK")
    r.classIcon:SetSize(14, 14)
    r.classIcon:SetPoint("LEFT", r.status, "RIGHT", 3, 0)
    r.classIcon:SetTexture(CLASS_ICONS)
    r.classIcon:Hide()

    -- Explicit Acknowledge button (only visible when unread > 0)
    r.ackBtn = CreateFrame("Button", nil, r)
    r.ackBtn:SetSize(18, 18)
    r.ackBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.ackBtn.bg = r.ackBtn:CreateTexture(nil, "BACKGROUND")
    r.ackBtn.bg:SetAllPoints()
    r.ackBtn.bg:SetTexture(CP.TEX.CIRCLE_DOT)
    r.ackBtn.bg:SetVertexColor(0.14, 0.62, 0.34, 0.90)
    r.ackBtn.txt = r.ackBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.ackBtn.txt:SetPoint("CENTER", 0, 0)
    r.ackBtn.txt:SetText("OK")
    CP:TrackFont(r.ackBtn.txt, 8)
    r.ackBtn:SetScript("OnEnter", function(selfBtn)
        selfBtn.bg:SetVertexColor(0.20, 0.82, 0.46, 1.0)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Mark read without replying", 0.35, 1.0, 0.55)
        GameTooltip:Show()
    end)
    r.ackBtn:SetScript("OnLeave", function(selfBtn)
        selfBtn.bg:SetVertexColor(0.14, 0.62, 0.34, 0.90)
        GameTooltip:Hide()
    end)
    r.ackBtn:SetScript("OnClick", function()
        if r.entry then MarkEntryRead(r.entry, true) end
    end)
    r.ackBtn:Hide()

    r.badge = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.badge:SetPoint("RIGHT", r.ackBtn, "LEFT", -4, 0)
    CP:TrackFont(r.badge, 10)

    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.status, "RIGHT", 5, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    CP:TrackFont(r.name, 11)

    r.char = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.char:SetJustifyH("LEFT")
    r.char:SetWordWrap(false)
    CP:TrackFont(r.char, 10)

    r.zone = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.zone:SetJustifyH("RIGHT")
    r.zone:SetWordWrap(false)
    CP:TrackFont(r.zone, 10)

    r:SetScript("OnEnter", ShowRowTooltip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(selfRow, mouseBtn)
        local e = selfRow.entry
        if not e then return end
        local db = GetDB()
        if IsControlKeyDown() and db then
            db.watchlist[e.key] = (not db.watchlist[e.key]) and true or nil
            CP:RefreshFriendsOverlay()
            return
        end
        if mouseBtn == "RightButton" then
            if e.unread > 0 then
                MarkEntryRead(e, true)
            elseif ShowRowMenu then
                ShowRowMenu(selfRow, e)
            end
            return
        end
        if IsShiftKeyDown() then
            if e.unread > 0 then
                MarkEntryRead(e, true)
            end
            return
        end
        OpenEntryChat(e)
    end)

    rows[i] = r
    return r
end

FormatDisplayName = function(db, e)
    if e.isBNet and db.preferBattleTag and e.tagShort then
        return e.tagShort
    end
    return e.name
end

local function FormatCharCol(db, e)
    if not e.online then return "" end
    if not e.inGame then
        if e.isOtherGame and db.showChar and e.gameName then
            return "|cff7DD3FC" .. e.gameName .. "|r"
        end
        return ""
    end
    local charPart = (e.isBNet and db.showChar) and e.charName or nil
    local lvlPart = (db.showLevel and e.level) and tostring(e.level) or nil
    if charPart and lvlPart then
        return charPart .. " |cff788496(" .. lvlPart .. ")|r"
    elseif charPart then
        return charPart
    elseif lvlPart then
        return "|cff788496Lv " .. lvlPart .. "|r"
    end
    return ""
end

local function FormatZoneCol(db, e)
    local durText = db.showDuration and FormatDuration(GetStatusDurationSec(db, e)) or nil
    if not e.online then
        if db.showDuration and durText then
            return "Offline " .. durText
        elseif db.showZone or db.showChar or db.showLevel then
            return "Offline"
        end
        return ""
    end

    local statusPrefix = nil
    if db.showDuration and durText then
        if e.busy then
            statusPrefix = "|cffF87171DND " .. durText .. "|r"
        elseif e.away then
            statusPrefix = "|cffFBBF24AFK " .. durText .. "|r"
        end
    end

    local locText = nil
    if db.showZone then
        if e.inGame then
            if e.wowFlavor and e.zone then
                locText = "|cff60A5FA" .. e.wowFlavor .. "|r · " .. e.zone
            elseif e.wowFlavor then
                locText = "|cff60A5FA" .. e.wowFlavor .. "|r"
            else
                locText = e.zone
            end
        elseif e.isOtherGame then
            -- If Game Name is already shown in the Char column, show just rich activity here
            if db.showChar and e.gameName then
                locText = e.activity or ""
            else
                locText = e.presence or e.gameName or "Battle.net"
            end
        else
            locText = e.presence or e.gameName or "Battle.net"
        end
    end

    if statusPrefix and locText and locText ~= "" then
        return statusPrefix .. " · " .. locText
    end
    return statusPrefix or locText or ""
end

local function RenderOverlay()
    if not fo.frame or not fo.frame:IsShown() then return end
    local db = GetDB()
    if not db then return end

    local showCharCol = (db.showChar or db.showLevel) and true or false
    local showZoneCol = (db.showZone or db.showDuration) and true or false
    local showAnyDetail = showCharCol or showZoneCol
    local targetW = db.width or (showAnyDetail and WIDTH or COMPACT_WIDTH)
    if not fo.isResizing then
        fo.frame:SetWidth(targetW)
    end
    local curW = fo.frame:GetWidth() or targetW

    wipe(visibleEntries)
    for _, e in ipairs(entries) do
        local wanted = IsEntryWanted(db, e)
        local isWatched = (db.watchlist[e.key] == true)
        if wanted and (e.unread > 0 or e.online or db.showOffline or (db.alwaysShowWatchlist and isWatched)) then
            visibleEntries[#visibleEntries + 1] = e
        end
    end

    local total = #visibleEntries
    local visible = math.min(total, MAX_ROWS)
    scrollOffset = math.max(0, math.min(scrollOffset, math.max(0, total - visible)))

    local t = CP:GetTheme()
    local modeTag = db.watchlistOnly and "Watch" or "Friends"
    if totalUnread > 0 then
        fo.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. modeTag .. "|r |cff94A3B8(" .. onlineCount .. ")|r |cffFF5555• " .. totalUnread .. "|r")
    else
        fo.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. modeTag .. "|r |cff94A3B8(" .. onlineCount .. ")|r")
    end

    fo.empty:SetShown(total == 0)
    if total == 0 then
        fo.empty:SetText(db.watchlistOnly and "No watched friends online." or "No friends online.")
    end

    -- Pass 1: populate text & measure natural column widths so columns align tightly with zero dead space
    local anyClassIcon = false
    local maxNameW = 0
    local maxCharW = 0

    for i = 1, math.max(visible, #rows) do
        local e = (i <= visible) and visibleEntries[i + scrollOffset] or nil
        if e then
            local r = CreateRow(i)
            r.entry = e

            local icon = "Interface\\FriendsFrame\\StatusIcon-Online"
            if not e.online then
                icon = "Interface\\FriendsFrame\\StatusIcon-Offline"
            elseif e.busy then
                icon = "Interface\\FriendsFrame\\StatusIcon-DnD"
            elseif e.away then
                icon = "Interface\\FriendsFrame\\StatusIcon-Away"
            end
            r.status:SetTexture(icon)

            local tc = db.classIcon and e.online and e.classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.classFile] or nil
            if tc then
                r.classIcon:SetTexture(CLASS_ICONS)
                r.classIcon:SetTexCoord(tc[1] + 0.02, tc[2] - 0.02, tc[3] + 0.02, tc[4] - 0.02)
                r.classIcon:Show()
                anyClassIcon = true
            elseif db.classIcon and e.online and e.clientProgram and ApplyClientIcon(r.classIcon, e.clientProgram, r, e) then
                r.classIcon:Show()
                anyClassIcon = true
            else
                r.classIcon:Hide()
            end

            local starPrefix = (not db.watchlistOnly and db.watchlist[e.key]) and STAR_ICON or ""
            local mutePrefix = db.mutedKeys[e.key] and "|cff64748B[M]|r " or ""
            r.name:SetWidth(0)
            r.name:SetText(starPrefix .. mutePrefix .. FormatDisplayName(db, e))
            local nw = r.name:GetStringWidth() or 0
            if nw > maxNameW then maxNameW = nw end

            if not e.online then
                r.name:SetTextColor(0.50, 0.54, 0.62)
            elseif e.classFile then
                local cr, cg, cb = CP:GetClassColorRGB(e.classFile)
                r.name:SetTextColor(cr, cg, cb)
            elseif e.isBNet then
                r.name:SetTextColor(0.38, 0.78, 1.00)
            else
                r.name:SetTextColor(0.95, 0.96, 0.98)
            end

            local charText = showCharCol and FormatCharCol(db, e) or ""
            r.char:SetWidth(0)
            r.char:SetText(charText)
            local cw = r.char:GetStringWidth() or 0
            if cw > maxCharW then maxCharW = cw end
            if e.hiddenOnline then
                r.char:SetTextColor(1.0, 0.68, 0.22)
            else
                r.char:SetTextColor(0.80, 0.85, 0.92)
            end

            local zoneText = FormatZoneCol(db, e)
            r.zone:SetText(zoneText)
            if e.hiddenOnline then
                r.zone:SetTextColor(1.0, 0.68, 0.22)
            elseif e.online then
                r.zone:SetTextColor(0.56, 0.63, 0.74)
            else
                r.zone:SetTextColor(0.42, 0.45, 0.52)
            end

            r:Show()
        elseif rows[i] then
            rows[i].entry = nil
            rows[i]:Hide()
        end
    end

    -- Pass 2: apply tight aligned column anchors
    local nameLeftPad = anyClassIcon and 20 or 5
    local usableW = math.max(120, curW - 12 - 18 - nameLeftPad)
    local nameColW = math.min(math.floor(usableW * 0.42), math.max(36, math.ceil(maxNameW) + 2))
    local hasCharData = showCharCol and maxCharW > 0
    local charColW = hasCharData and math.min(math.floor(usableW * 0.42), math.ceil(maxCharW) + 2) or 0

    for i = 1, visible do
        local r = rows[i]
        local e = r and r.entry
        if r and e then
            local hasUnread = e.unread > 0
            r.zebraBg:SetShown((not hasUnread) and (i % 2 == 0))

            if hasUnread then
                r.unreadBg:Show()
                r.unreadBorder:Show()
                r.ackBtn:Show()
                r.badge:SetText("|cffFF5A5A" .. tostring(e.unread) .. "|r")
            else
                r.unreadBg:Hide()
                r.unreadBorder:Hide()
                r.ackBtn:Hide()
                r.badge:SetText("")
            end

            local rightAnchor = hasUnread and r.badge or r
            local rightEdge = hasUnread and "LEFT" or "RIGHT"
            local rightOff = hasUnread and -5 or -5

            r.name:ClearAllPoints()
            r.name:SetPoint("LEFT", r.status, "RIGHT", nameLeftPad, 0)
            r.char:ClearAllPoints()
            r.zone:ClearAllPoints()

            if not showAnyDetail then
                r.name:SetWidth(0)
                r.name:SetPoint("RIGHT", rightAnchor, rightEdge, rightOff, 0)
                r.char:Hide()
                r.zone:Hide()
            elseif hasCharData and showZoneCol then
                r.name:SetWidth(nameColW)
                r.char:Show()
                r.char:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
                r.char:SetWidth(charColW)
                r.zone:Show()
                r.zone:SetPoint("LEFT", r.char, "RIGHT", 8, 0)
                r.zone:SetPoint("RIGHT", rightAnchor, rightEdge, rightOff, 0)
            elseif hasCharData then
                r.name:SetWidth(nameColW)
                r.char:Show()
                r.char:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
                r.char:SetPoint("RIGHT", rightAnchor, rightEdge, rightOff, 0)
                r.zone:Hide()
            else
                r.name:SetWidth(nameColW)
                r.char:Hide()
                r.zone:Show()
                r.zone:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
                r.zone:SetPoint("RIGHT", rightAnchor, rightEdge, rightOff, 0)
            end

            if GameTooltip:IsOwned(r) then ShowRowTooltip(r) end
        end
    end

    fo.frame:SetHeight(HEADER_H + math.max(1, visible) * ROW_H + 10)
    UpdateOverlayOnUpdateScript()
end

---------------------------------------------------------------------------- Context Menu & Watchlist Picker
local function CreateMiniCheckbox(parent, x, y, label, onToggle)
    local cb = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    cb:SetSize(14, 14)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb:SetBackdrop(CP.BACKDROP_DARK)
    cb:SetBackdropColor(0.08, 0.10, 0.15, 0.95)
    cb:SetBackdropBorderColor(0.35, 0.42, 0.55, 0.85)

    cb.check = cb:CreateTexture(nil, "OVERLAY")
    cb.check:SetPoint("TOPLEFT", 2.5, -2.5)
    cb.check:SetPoint("BOTTOMRIGHT", -2.5, 2.5)
    cb.check:SetColorTexture(0.22, 0.74, 0.97, 0.95)
    cb.check:Hide()

    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 6, 0)
    cb.text:SetText(label)
    cb.text:SetTextColor(0.88, 0.92, 0.97)
    CP:TrackFont(cb.text, 10)

    function cb:SetValue(v)
        self._val = v and true or false
        self.check:SetShown(self._val)
    end

    cb:SetScript("OnClick", function(selfBtn)
        selfBtn:SetValue(not selfBtn._val)
        if onToggle then onToggle(selfBtn._val) end
    end)
    return cb
end

local function HideContextMenu()
    if mn.frame then mn.frame:Hide() end
    if mn.catcher then mn.catcher:Hide() end
end

local function RefreshContextMenu()
    if not mn.frame or not mn.frame:IsShown() then return end
    local db = GetDB()
    if not db then return end
    local t = CP:GetTheme()

    CP:ApplyCardSkin(mn.frame, t.bg[1] * 1.15, t.bg[2] * 1.15, t.bg[3] * 1.15, 0.98, t.accent[1], t.accent[2], t.accent[3], t.borderless and 0.18 or 0.68)
    if mn.solidBg then
        mn.solidBg:SetColorTexture(t.bg[1], t.bg[2], t.bg[3], 0.97)
    end
    if mn.div then
        mn.div:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.35)
    end

    for _, item in ipairs(mn.toggles or {}) do
        local on = item.get(db) and true or false
        item.dot:SetShown(on)
        item.dot:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1.0)
        item.box:SetColorTexture(t.surface[1], t.surface[2], t.surface[3], 0.95)
        item.boxBorder:SetColorTexture(on and t.accent[1] or 0.42, on and t.accent[2] or 0.48, on and t.accent[3] or 0.58, on and 0.90 or 0.65)
        item.label:SetTextColor(on and 0.98 or 0.78, on and 0.99 or 0.82, on and 1.00 or 0.88)
    end
    if mn.vipSoundLbl then
        local info = VIP_SOUNDS[db.vipSound or "ready"] or VIP_SOUNDS.ready
        mn.vipSoundLbl:SetText("VIP Sound: |cff" .. (t.accentHex or "38BDF8") .. info.label .. "|r")
    end
end

local function BuildContextMenu()
    if mn.frame then return end

    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("DIALOG")
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catcher:SetScript("OnClick", HideContextMenu)
    catcher:Hide()
    mn.catcher = catcher

    local m = CreateFrame("Frame", "SocialPulseFriendsMenu", UIParent, "BackdropTemplate")
    m:SetSize(184, 224)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m:SetScript("OnHide", function()
        if mn.catcher then mn.catcher:Hide() end
    end)
    m:Hide()
    table.insert(UISpecialFrames, "SocialPulseFriendsMenu")
    CP:RegisterFontRoot(m)
    mn.frame = m

    local solid = m:CreateTexture(nil, "BACKGROUND", nil, -6)
    solid:SetPoint("TOPLEFT", 2, -2)
    solid:SetPoint("BOTTOMRIGHT", -2, 2)
    solid:SetColorTexture(0.05, 0.07, 0.12, 0.97)
    mn.solidBg = solid

    local function AttachMenuTip(btn, title, tipText)
        if not tipText then return end
        btn:SetScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_NONE")
            GameTooltip:ClearAllPoints()
            local cx = m:GetCenter()
            if cx and cx < (UIParent:GetWidth() / 2) then
                GameTooltip:SetPoint("TOPLEFT", m, "TOPRIGHT", 6, 0)
            else
                GameTooltip:SetPoint("TOPRIGHT", m, "TOPLEFT", -6, 0)
            end
            GameTooltip:AddLine(title:gsub("^%s+", ""), 1, 1, 1)
            GameTooltip:AddLine(tipText, 0.78, 0.84, 0.92, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    mn.toggles = {}
    local toggleDefs = {
        { header = "VIEW" },
        { label = "Watchlist Only",        tip = "Only display friends and characters you have checked on your Watchlist.", get = function(d) return d.watchlistOnly end,       set = function(d, v) d.watchlistOnly = v; CP:RefreshFriendsOverlay() end },
        { label = "Always Show Watchlist", tip = "Keep watchlisted friends visible even when offline (while Show Offline is off).", get = function(d) return d.alwaysShowWatchlist end, set = function(d, v) d.alwaysShowWatchlist = v; CP:RefreshFriendsOverlay() end },
        { label = "Show Offline",          tip = "Show all offline friends dimmed at the bottom of the overlay.", get = function(d) return d.showOffline end,         set = function(d, v) d.showOffline = v; CP:RefreshFriendsOverlay() end },
        { label = "In-Game Friends",       tip = "Include non-Battle.net WoW character friends in the overlay.", get = function(d) return d.showGameFriends end,     set = function(d, v) d.showGameFriends = v; CP:RefreshFriendsOverlay() end },
        { label = "Transparent Mode",      tip = "Hide the overlay background, header, and buttons until you hover over it.", get = function(d) return d.transparent end,         set = function(d, v) d.transparent = v; CP:ApplyFriendsOverlayTheme() end },
        { label = "Fade in Combat",        tip = "Dim the overlay to 35% opacity in combat. Snaps back to 100% on hover or unread whispers.", get = function(d) return d.fadeInCombat end,        set = function(d, v) d.fadeInCombat = v; UpdateOverlayOnUpdateScript() end },
        { label = "Lock Position & Size",  tip = "Prevent accidentally dragging or resizing the overlay.", get = function(d) return d.locked end,              set = function(d, v) d.locked = v; CP:ApplyFriendsOverlayTheme() end },
        { header = "ALERTS" },
        { label = "Enable Alerts",         tip = "Master switch for whisper notifications. Uncheck to silence all alerts (None).", get = function(d) return d.notifyEnabled end,       set = function(d, v) d.notifyEnabled = v; if CP.UpdateWidget then CP:UpdateWidget() end; if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end; CP:RefreshFriendsOverlay() end },
        { label = "  Battle.net Friends",  tip = "Show sounds, popups, and badges for whispers from Battle.net friends.", get = function(d) return d.notifyBNet end,          set = function(d, v) d.notifyBNet = v; if CP.UpdateWidget then CP:UpdateWidget() end; if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end; CP:RefreshFriendsOverlay() end },
        { label = "  Watchlist & Added",   tip = "Show sounds, popups, and badges for watchlisted friends and manually added characters.", get = function(d) return d.notifyListed end,        set = function(d, v) d.notifyListed = v; if CP.UpdateWidget then CP:UpdateWidget() end; if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end; CP:RefreshFriendsOverlay() end },
        { label = "  Everyone Else",       tip = "Show sounds, popups, and badges for whispers from non-friends and other players.", get = function(d) return d.notifyOthers end,        set = function(d, v) d.notifyOthers = v; if CP.UpdateWidget then CP:UpdateWidget() end; if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end; CP:RefreshFriendsOverlay() end },
        { label = "VIP Alert in Combat",   tip = "Play your VIP sound and flash the taskbar immediately if a watchlisted friend whispers you during combat (others stay queued).", get = function(d) return d.vipInCombat end,         set = function(d, v) d.vipInCombat = v end },
        { label = "Online Sound",          tip = "Play a subtle Battle.net toast sound when a tracked friend comes online.", get = function(d) return d.onlineSound end,         set = function(d, v) d.onlineSound = v end },
        { header = "ROW DISPLAY" },
        { label = "Class Icons",           tip = "Show WoW class icons (or Blizzard game icons for friends in other games).", get = function(d) return d.classIcon end,       set = function(d, v) d.classIcon = v; RenderOverlay() end },
        { label = "Character Name",        tip = "Show the active character name (or Blizzard game name) in the middle column.", get = function(d) return d.showChar end,        set = function(d, v) d.showChar = v; RenderOverlay() end },
        { label = "Level",                 tip = "Show the character's current level next to their character name.", get = function(d) return d.showLevel end,       set = function(d, v) d.showLevel = v; RenderOverlay() end },
        { label = "Location / Zone",       tip = "Show current WoW zone or Battle.net game activity right-aligned.", get = function(d) return d.showZone end,        set = function(d, v) d.showZone = v; RenderOverlay() end },
        { label = "Status Duration",       tip = "Show how long friends have been Offline, AFK, or DND.", get = function(d) return d.showDuration end,    set = function(d, v) d.showDuration = v; RenderOverlay() end },
        { label = "Prefer BattleTag",      tip = "Display Battle.net friends by their BattleTag instead of their RealID name.", get = function(d) return d.preferBattleTag end, set = function(d, v) d.preferBattleTag = v; RenderOverlay() end },
    }

    local y = -8
    for _, def in ipairs(toggleDefs) do
        if def.header then
            if y < -10 then y = y - 4 end
            local hdr = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            hdr:SetPoint("TOPLEFT", m, "TOPLEFT", 12, y)
            hdr:SetText(def.header)
            hdr:SetTextColor(0.55, 0.62, 0.72)
            CP:TrackFont(hdr, 9)
            y = y - 16
        else
            local btn = CreateFrame("Button", nil, m)
            btn:SetHeight(21)
            btn:SetPoint("TOPLEFT", m, "TOPLEFT", 6, y)
            btn:SetPoint("TOPRIGHT", m, "TOPRIGHT", -6, y)

            local hl = btn:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.10)

            local boxBorder = btn:CreateTexture(nil, "BACKGROUND")
            boxBorder:SetSize(12, 12)
            boxBorder:SetPoint("LEFT", btn, "LEFT", 6, 0)
            boxBorder:SetColorTexture(0.45, 0.52, 0.62, 0.70)

            local box = btn:CreateTexture(nil, "ARTWORK")
            box:SetSize(10, 10)
            box:SetPoint("CENTER", boxBorder, "CENTER", 0, 0)
            box:SetColorTexture(0.08, 0.10, 0.14, 0.95)

            local dot = btn:CreateTexture(nil, "OVERLAY")
            dot:SetSize(6, 6)
            dot:SetPoint("CENTER", boxBorder, "CENTER", 0, 0)
            dot:SetTexture(CP.TEX.CIRCLE_DOT)
            dot:Hide()

            local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", boxBorder, "RIGHT", 8, 0)
            lbl:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
            lbl:SetJustifyH("LEFT")
            lbl:SetText(def.label)
            CP:TrackFont(lbl, 10)

            btn:SetScript("OnClick", function()
                local db = GetDB()
                if not db then return end
                def.set(db, not def.get(db))
                RefreshContextMenu()
            end)
            AttachMenuTip(btn, def.label, def.tip)

            mn.toggles[#mn.toggles + 1] = { get = def.get, box = box, boxBorder = boxBorder, dot = dot, label = lbl }
            y = y - 21
        end
    end

    y = y - 4
    mn.div = CP:CreateGlowDivider(m)
    mn.div:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    mn.div:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, y)
    y = y - 6

    local actionDefs = {
        { label = "VIP Sound: Ready Check", tip = "Click to cycle and preview the distinct alert sound played when a watchlisted friend whispers you.", isVipSound = true, fn = function()
            local db = GetDB()
            local cur = db.vipSound or "ready"
            local idx = 1
            for i, k in ipairs(VIP_SOUND_ORDER) do
                if k == cur then idx = i break end
            end
            local nxt = VIP_SOUND_ORDER[(idx % #VIP_SOUND_ORDER) + 1]
            db.vipSound = nxt
            local info = VIP_SOUNDS[nxt]
            if info and info.id and PlaySound then
                pcall(PlaySound, info.id, "Master")
            end
            RefreshContextMenu()
        end },
        { label = "Manage Watchlist...", tip = "Open the searchable picker to check/uncheck watched friends or manually add character names.", fn = function() HideContextMenu(); CP:ToggleFriendsPicker() end },
        { label = "Manage Muted...",     tip = "View everyone you've muted alerts for, manually mute any Battle.net friend or character, or unmute them.", fn = function() HideContextMenu(); CP:ToggleMutedManager() end },
        { label = "Mark All Read",       tip = "Clear all unread indicators across the overlay, floating bubble, minimap badge, and chat windows.", fn = function()
            HideContextMenu()
            if CP.MarkAllRead then
                CP:MarkAllRead()
            else
                for _, e in ipairs(entries) do
                    if e.unread > 0 then MarkEntryRead(e, true) end
                end
            end
        end },
        { label = "Reset Pos & Size",    tip = "Move the overlay back to its default position and reset any custom width.", fn = function()
            HideContextMenu()
            local db = GetDB()
            db.pos = nil
            db.width = nil
            if fo.frame then
                fo.frame:ClearAllPoints()
                fo.frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -200)
                RenderOverlay()
            end
        end },
    }

    for _, act in ipairs(actionDefs) do
        local btn = CreateFrame("Button", nil, m)
        btn:SetHeight(21)
        btn:SetPoint("TOPLEFT", m, "TOPLEFT", 6, y)
        btn:SetPoint("TOPRIGHT", m, "TOPRIGHT", -6, y)

        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.10)

        local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", btn, "LEFT", 8, 0)
        lbl:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
        lbl:SetJustifyH("LEFT")
        lbl:SetText(act.label)
        lbl:SetTextColor(0.88, 0.93, 0.99)
        CP:TrackFont(lbl, 10)
        if act.isVipSound then mn.vipSoundLbl = lbl end

        btn:SetScript("OnClick", act.fn)
        AttachMenuTip(btn, act.isVipSound and "VIP Alert Sound" or act.label, act.tip)
        y = y - 21
    end

    m:SetHeight(math.abs(y) + 8)
end

local function HideRowMenu()
    if rm.frame then rm.frame:Hide() end
    if rm.catcher then rm.catcher:Hide() end
end

local function BuildRowMenu()
    if rm.frame then return end

    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("DIALOG")
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catcher:SetScript("OnClick", HideRowMenu)
    catcher:Hide()
    rm.catcher = catcher

    local m = CreateFrame("Frame", "SocialPulseFriendRowMenu", UIParent, "BackdropTemplate")
    m:SetSize(164, 114)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m:SetScript("OnHide", function()
        if rm.catcher then rm.catcher:Hide() end
    end)
    m:Hide()
    table.insert(UISpecialFrames, "SocialPulseFriendRowMenu")
    CP:RegisterFontRoot(m)
    rm.frame = m

    local solid = m:CreateTexture(nil, "BACKGROUND", nil, -6)
    solid:SetPoint("TOPLEFT", 2, -2)
    solid:SetPoint("BOTTOMRIGHT", -2, 2)
    solid:SetColorTexture(0.05, 0.07, 0.12, 0.97)
    rm.solidBg = solid

    rm.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rm.title:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
    rm.title:SetPoint("TOPRIGHT", m, "TOPRIGHT", -10, -8)
    rm.title:SetJustifyH("LEFT")
    rm.title:SetWordWrap(false)
    CP:TrackFont(rm.title, 10)

    local function MakeItem(label, onClick)
        local btn = CreateFrame("Button", nil, m)
        btn:SetHeight(21)
        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.10)
        btn.lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.lbl:SetPoint("LEFT", btn, "LEFT", 8, 0)
        btn.lbl:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
        btn.lbl:SetJustifyH("LEFT")
        btn.lbl:SetText(label)
        btn.lbl:SetTextColor(0.90, 0.94, 0.99)
        CP:TrackFont(btn.lbl, 10)
        btn:SetScript("OnClick", onClick)
        return btn
    end

    rm.btnChat = MakeItem("Open Chat", function()
        local e = rm.entry
        HideRowMenu()
        if e then OpenEntryChat(e) end
    end)
    rm.btnChars = MakeItem("View Characters", function()
        local e = rm.entry
        HideRowMenu()
        if e and e.isBNet then
            CP:ShowBNetCharsPopup({
                isBNet = true,
                bnetID = e.bnetID,
                name = e.bnName or e.name,
                shortName = e.name,
            })
        end
    end)
    rm.btnInvite = MakeItem("Invite to Group", function()
        local e = rm.entry
        HideRowMenu()
        if not e then return end
        if e.isBNet and e.bnetID and BNInviteFriend then
            pcall(BNInviteFriend, e.bnetID)
        elseif e.whisper then
            local invFn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
            if invFn then pcall(invFn, e.whisper) end
        end
    end)
    rm.btnWatch = MakeItem("Add to Watchlist", function()
        local e = rm.entry
        HideRowMenu()
        if not e then return end
        local db = GetDB()
        db.watchlist[e.key] = (not db.watchlist[e.key]) and true or nil
        CP:RefreshFriendsOverlay()
    end)
    rm.btnMute = MakeItem("Mute Alerts", function()
        local e = rm.entry
        HideRowMenu()
        if not e then return end
        local db = GetDB()
        local muted = not (db.mutedKeys[e.key] == true)
        db.mutedKeys[e.key] = muted and true or nil
        db.mutedLabels[e.key] = muted and (e.name .. (e.tag and (" (" .. e.tag .. ")") or "")) or nil
        for _, conv in ipairs(GetMatchingConversations(e)) do
            conv.muted = muted
        end
        if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end
        if CP.UpdateWidget then CP:UpdateWidget() end
        if CP.RefreshUI then CP:RefreshUI() end
        if mm.frame and mm.frame:IsShown() and mm.render then mm.render() end
        CP:RefreshFriendsOverlay()
    end)
end

ShowRowMenu = function(anchorRow, e)
    if not e then return end
    HideContextMenu()
    BuildRowMenu()
    rm.entry = e

    local db = GetDB()
    local t = CP:GetTheme()
    CP:ApplyCardSkin(rm.frame, t.bg[1] * 1.15, t.bg[2] * 1.15, t.bg[3] * 1.15, 0.98, t.accent[1], t.accent[2], t.accent[3], t.borderless and 0.18 or 0.68)
    if rm.solidBg then rm.solidBg:SetColorTexture(t.bg[1], t.bg[2], t.bg[3], 0.97) end

    rm.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. FormatDisplayName(db, e) .. "|r")
    local isWatched = db.watchlist[e.key] == true
    rm.btnWatch.lbl:SetText(isWatched and "Remove from Watchlist" or "Add to Watchlist")
    local isMuted = db.mutedKeys[e.key] == true
    rm.btnMute.lbl:SetText(isMuted and "Unmute Alerts" or "Mute Alerts")

    local canInvite = e.online and e.inGame and (not e.wowFlavor)
    local items = { rm.btnChat }
    if e.isBNet then items[#items + 1] = rm.btnChars end
    if canInvite then items[#items + 1] = rm.btnInvite end
    items[#items + 1] = rm.btnWatch
    items[#items + 1] = rm.btnMute

    for _, b in ipairs({ rm.btnChat, rm.btnChars, rm.btnInvite, rm.btnWatch, rm.btnMute }) do
        b:Hide()
    end

    local y = -24
    for _, b in ipairs(items) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", rm.frame, "TOPLEFT", 6, y)
        b:SetPoint("TOPRIGHT", rm.frame, "TOPRIGHT", -6, y)
        b:Show()
        y = y - 21
    end
    rm.frame:SetHeight(math.abs(y) + 8)

    rm.frame:ClearAllPoints()
    local cx = fo.frame and fo.frame:GetCenter()
    if cx and cx < (UIParent:GetWidth() / 2) then
        rm.frame:SetPoint("TOPLEFT", anchorRow, "TOPRIGHT", 4, 0)
    else
        rm.frame:SetPoint("TOPRIGHT", anchorRow, "TOPLEFT", -4, 0)
    end
    rm.catcher:Show()
    rm.frame:Show()
end

function CP:ToggleFriendsMenu(anchor)
    HideRowMenu()
    BuildContextMenu()
    if mn.frame:IsShown() then
        HideContextMenu()
        return
    end
    mn.frame:ClearAllPoints()
    local target = anchor or fo.pickBtn or fo.frame
    local cx = fo.frame and fo.frame:GetCenter()
    if target then
        if cx and cx < (UIParent:GetWidth() / 2) then
            mn.frame:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, -4)
        else
            mn.frame:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", 0, -4)
        end
    else
        mn.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    mn.catcher:Show()
    mn.frame:Show()
    RefreshContextMenu()
end

local function RenderPicker()
    if not pk.frame or not pk.frame:IsShown() then return end
    local db = GetDB()
    if not db then return end
    local t = CP:GetTheme()

    local q = pk.searchQuery and string.lower(pk.searchQuery) or ""
    local sorted = {}
    for _, e in ipairs(entries) do
        if q == ""
            or string.find(string.lower(e.name or ""), q, 1, true)
            or (e.tag and string.find(string.lower(e.tag), q, 1, true))
            or (e.charName and string.find(string.lower(e.charName), q, 1, true)) then
            sorted[#sorted + 1] = e
        end
    end
    table.sort(sorted, function(a, b)
        if (a.online and true or false) ~= (b.online and true or false) then
            return a.online == true
        end
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end
        return a.key < b.key
    end)
    pk.list = sorted

    local maxOff = math.max(0, #sorted - PICK_ROWS)
    pk.offset = math.max(0, math.min(pk.offset or 0, maxOff))

    for i = 1, PICK_ROWS do
        local row = pk.rows[i]
        local e = sorted[i + pk.offset]
        if e then
            row.entry = e
            local watched = db.watchlist[e.key] == true
            row.cb:SetValue(watched)
            row.cb.check:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
            local suffix = e.tag and (" |cff788496" .. e.tag .. "|r") or (e.isManual and " |cff788496(manual)|r" or " |cff788496(char)|r")
            row.label:SetText(e.name .. suffix)
            row.delBtn:SetShown(e.isManual == true)
            row:Show()
        else
            row.entry = nil
            row:Hide()
        end
    end
    pk.scrollHint:SetShown(#sorted > PICK_ROWS)
end

local function BuildPicker()
    if pk.frame then return end
    local f = CreateFrame("Frame", "SocialPulseFriendsPicker", UIParent, "BackdropTemplate")
    f:SetSize(296, 334)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulseFriendsPicker")
    pk.frame = f
    pk.offset = 0
    pk.searchQuery = ""
    pk.rows = {}
    CP:RegisterFontRoot(f)

    pk.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pk.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
    pk.title:SetText("Watchlist")
    CP:TrackFont(pk.title, 12)

    local closeBtn = CP:CreateModernBtn(f, 20, 18, "X", function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -8)

    local btnWatchNone = CP:CreateModernBtn(f, 44, 18, "None", function()
        wipe(GetDB().watchlist)
        CP:RefreshFriendsOverlay()
    end)
    btnWatchNone:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)

    local btnWatchAll = CP:CreateModernBtn(f, 38, 18, "All", function()
        local db = GetDB()
        for _, e in ipairs(pk.list or {}) do db.watchlist[e.key] = true end
        CP:RefreshFriendsOverlay()
    end)
    btnWatchAll:SetPoint("RIGHT", btnWatchNone, "LEFT", -4, 0)

    -- Live search filter box
    local searchBox = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    searchBox:SetHeight(22)
    searchBox:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -32)
    searchBox:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -32)
    searchBox:SetFontObject("GameFontHighlightSmall")
    searchBox:SetTextInsets(8, 8, 0, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(48)
    CP:RegisterThemedInput(searchBox)
    pk.searchBox = searchBox

    local searchPH = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchPH:SetPoint("LEFT", searchBox, "LEFT", 9, 0)
    searchPH:SetText("Search friends...")
    CP:TrackFont(searchPH, 10)
    searchBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        searchPH:SetShown(txt == "")
        pk.searchQuery = txt
        pk.offset = 0
        RenderPicker()
    end)
    searchBox:SetScript("OnEscapePressed", function(selfBox)
        if (selfBox:GetText() or "") ~= "" then
            selfBox:SetText("")
        else
            selfBox:ClearFocus()
        end
    end)

    -- Scrollable checklist rows
    for i = 1, PICK_ROWS do
        local row = CreateFrame("Frame", nil, f)
        row:SetHeight(PICK_ROW_H)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -60 - (i - 1) * PICK_ROW_H)
        row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -60 - (i - 1) * PICK_ROW_H)

        row.cb = CreateMiniCheckbox(row, 2, -4, "", function(v)
            local e = row.entry
            if not e then return end
            local db = GetDB()
            db.watchlist[e.key] = v and true or nil
            CP:RefreshFriendsOverlay()
        end)

        row.delBtn = CP:CreateModernBtn(row, 20, 18, "X", function()
            local e = row.entry
            if not e then return end
            local db = GetDB()
            db.manualChars[e.key] = nil
            db.watchlist[e.key] = nil
            CP:RefreshFriendsOverlay()
        end)
        row.delBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.delBtn:Hide()

        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", row.cb, "RIGHT", 8, 0)
        row.label:SetPoint("RIGHT", row.delBtn, "LEFT", -4, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        CP:TrackFont(row.label, 10)

        row:Hide()
        pk.rows[i] = row
    end

    pk.scrollHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    pk.scrollHint:SetPoint("BOTTOM", f, "BOTTOM", 0, 38)
    pk.scrollHint:SetText("Scroll wheel for more friends")
    CP:TrackFont(pk.scrollHint, 9)
    pk.scrollHint:Hide()

    -- Manual character add bar
    local addBox = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    addBox:SetSize(196, 22)
    addBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    addBox:SetFontObject("GameFontHighlightSmall")
    addBox:SetTextInsets(8, 8, 0, 0)
    addBox:SetAutoFocus(false)
    addBox:SetMaxLetters(48)
    CP:RegisterThemedInput(addBox)
    pk.addBox = addBox

    local addPlaceholder = addBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    addPlaceholder:SetPoint("LEFT", addBox, "LEFT", 9, 0)
    addPlaceholder:SetText("Add character name...")
    CP:TrackFont(addPlaceholder, 10)

    addBox:SetScript("OnTextChanged", function(selfBox)
        addPlaceholder:SetShown((selfBox:GetText() or "") == "")
    end)
    addBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)

    local function DoAddChar()
        local raw = (addBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" then return end
        local ck = CharKey(raw)
        if not ck then return end
        local db = GetDB()
        db.manualChars[ck] = raw
        db.watchlist[ck] = true
        if not gameFriends[ck] and C_FriendList and C_FriendList.AddFriend then
            pcall(C_FriendList.AddFriend, raw)
        end
        addBox:SetText("")
        addBox:ClearFocus()
        CP:RefreshFriendsOverlay()
    end
    addBox:SetScript("OnEnterPressed", DoAddChar)

    local addBtn = CP:CreateModernBtn(f, 68, 22, "+ Add", DoAddChar)
    addBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

    f:SetScript("OnMouseWheel", function(_, delta)
        pk.offset = (pk.offset or 0) - delta * 3
        RenderPicker()
    end)
end

function CP:ToggleFriendsPicker()
    BuildPicker()
    if pk.frame:IsShown() then
        pk.frame:Hide()
    else
        pk.frame:ClearAllPoints()
        local cx = fo.frame and fo.frame:GetCenter()
        if fo.frame and fo.frame:IsShown() then
            if cx and cx < (UIParent:GetWidth() / 2) then
                pk.frame:SetPoint("TOPLEFT", fo.frame, "TOPRIGHT", 8, 0)
            else
                pk.frame:SetPoint("TOPRIGHT", fo.frame, "TOPLEFT", -8, 0)
            end
        else
            pk.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
        CP:ApplyFrameTheme(pk.frame, true)
        pk.frame:Show()
        RenderPicker()
    end
end

---------------------------------------------------------------------------- Muted Alerts Manager
local MM_ROWS = 10
local MM_ROW_H = 22

local function SetMuteStateByKey(key, muted, label)
    local db = GetDB()
    if not (db and key) then return end
    db.mutedKeys[key] = muted and true or nil
    db.mutedLabels[key] = muted and (label or db.mutedLabels[key] or key:sub(3)) or nil

    -- Sync with any matching entry & SocialPulse conversations
    local matchedEntry = byKey[key]
    if not matchedEntry then
        for _, e in ipairs(entries) do
            if e.key == key then matchedEntry = e break end
        end
    end
    if matchedEntry then
        for _, conv in ipairs(GetMatchingConversations(matchedEntry)) do
            conv.muted = muted and true or false
        end
    elseif SocialPulseDB and SocialPulseDB.conversations then
        if key:sub(1, 2) == "c:" then
            local wantLow = key:sub(3)
            for _, conv in pairs(SocialPulseDB.conversations) do
                if conv and (not conv.isBNet) and conv.name and string.lower(CP:StripRealm(conv.name)) == wantLow then
                    conv.muted = muted and true or false
                end
            end
        elseif key:sub(1, 5) == "conv:" then
            local conv = SocialPulseDB.conversations[key:sub(6)]
            if conv then conv.muted = muted and true or false end
        end
    end

    if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end
    if CP.UpdateWidget then CP:UpdateWidget() end
    if CP.RefreshUI then CP:RefreshUI() end
    CP:RefreshFriendsOverlay()
end

local function RenderMutedManager()
    if not (mm.frame and mm.frame:IsShown()) then return end
    local db = GetDB()
    if not db then return end
    local t = CP:GetTheme()

    local list, seenKeys = {}, {}

    -- 1. All keys in db.mutedKeys (both B.net and characters)
    for k, on in pairs(db.mutedKeys) do
        if on then
            seenKeys[k] = true
            local e = byKey[k]
            local label = nil
            local kindTag = (k:sub(1, 2) == "b:") and "|cff00B4FF[BNet]|r " or "|cff94A3B8[Char]|r "
            if e then
                label = e.name .. (e.tag and (" |cff788496" .. e.tag .. "|r") or "")
            else
                label = db.mutedLabels[k] or k:sub(3)
            end
            list[#list + 1] = { key = k, text = kindTag .. label, sort = string.lower(e and e.name or db.mutedLabels[k] or k) }
        end
    end

    -- 2. Any muted conversations in SocialPulseDB not already covered by db.mutedKeys
    if SocialPulseDB and SocialPulseDB.conversations then
        for convKey, conv in pairs(SocialPulseDB.conversations) do
            if conv and conv.muted then
                local covered = false
                if conv.isBNet then
                    local me = FindBNetEntryForConv(conv)
                    if me and seenKeys[me.key] then covered = true end
                else
                    local sl = conv.name and string.lower(CP:StripRealm(conv.name)) or nil
                    if sl and seenKeys["c:" .. sl] then covered = true end
                end
                if not covered then
                    local mk = "conv:" .. convKey
                    local kindTag = conv.isBNet and "|cff00B4FF[BNet]|r " or "|cff94A3B8[Char]|r "
                    local nm = conv.shortName or conv.name or convKey
                    list[#list + 1] = { key = mk, text = kindTag .. nm, sort = string.lower(nm) }
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.sort < b.sort end)
    mm.list = list
    mm.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. "Muted Alerts|r |cff94A3B8(" .. #list .. ")|r")
    mm.empty:SetShown(#list == 0)

    local maxOff = math.max(0, #list - MM_ROWS)
    mm.offset = math.max(0, math.min(mm.offset or 0, maxOff))
    mm.scrollHint:SetShown(#list > MM_ROWS)

    for i = 1, MM_ROWS do
        local row = mm.rows[i]
        local item = list[i + mm.offset]
        if item then
            row.muteKey = item.key
            row.zebra:SetShown(i % 2 == 0)
            row.label:SetText(item.text)
            row:Show()
        else
            row.muteKey = nil
            row:Hide()
        end
    end
end

local function BuildMutedManager()
    if mm.frame then return end
    local f = CreateFrame("Frame", "SocialPulseMutedManager", UIParent, "BackdropTemplate")
    f:SetSize(316, 314)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    table.insert(UISpecialFrames, "SocialPulseMutedManager")
    CP:RegisterFontRoot(f)
    mm.frame = f
    mm.rows = {}
    mm.offset = 0
    mm.render = RenderMutedManager

    mm.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mm.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
    mm.title:SetText("Muted Alerts")
    CP:TrackFont(mm.title, 12)

    local closeBtn = CP:CreateModernBtn(f, 20, 18, "X", function() f:Hide() end)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -8)

    local clearAllBtn = CP:CreateModernBtn(f, 70, 18, "Unmute All", function()
        local db = GetDB()
        wipe(db.mutedKeys)
        wipe(db.mutedLabels)
        if SocialPulseDB and SocialPulseDB.conversations then
            for _, conv in pairs(SocialPulseDB.conversations) do
                if conv then conv.muted = false end
            end
        end
        if CP.UpdateMinimapBadge then CP:UpdateMinimapBadge() end
        if CP.UpdateWidget then CP:UpdateWidget() end
        if CP.RefreshUI then CP:RefreshUI() end
        CP:RefreshFriendsOverlay()
        RenderMutedManager()
    end)
    clearAllBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)

    mm.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    mm.empty:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -44)
    mm.empty:SetWidth(286)
    mm.empty:SetJustifyH("LEFT")
    mm.empty:SetText("No muted people or characters. Right-click anyone on the overlay or type a name / BattleTag below.")
    CP:TrackFont(mm.empty, 10)
    mm.empty:Hide()

    for i = 1, MM_ROWS do
        local row = CreateFrame("Frame", nil, f)
        row:SetHeight(MM_ROW_H)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -36 - (i - 1) * MM_ROW_H)
        row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -36 - (i - 1) * MM_ROW_H)

        row.zebra = row:CreateTexture(nil, "BACKGROUND")
        row.zebra:SetAllPoints()
        row.zebra:SetColorTexture(1, 1, 1, 0.035)
        row.zebra:Hide()

        row.unmuteBtn = CP:CreateModernBtn(row, 54, 18, "Unmute", function()
            if row.muteKey then
                SetMuteStateByKey(row.muteKey, false)
                RenderMutedManager()
            end
        end)
        row.unmuteBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)

        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.label:SetPoint("RIGHT", row.unmuteBtn, "LEFT", -6, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        CP:TrackFont(row.label, 10)

        row:Hide()
        mm.rows[i] = row
    end

    mm.scrollHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    mm.scrollHint:SetPoint("BOTTOM", f, "BOTTOM", 0, 38)
    mm.scrollHint:SetText("Scroll wheel for more")
    CP:TrackFont(mm.scrollHint, 9)
    mm.scrollHint:Hide()

    local addBox = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    addBox:SetSize(214, 22)
    addBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    addBox:SetFontObject("GameFontHighlightSmall")
    addBox:SetTextInsets(8, 8, 0, 0)
    addBox:SetAutoFocus(false)
    addBox:SetMaxLetters(48)
    CP:RegisterThemedInput(addBox)

    local ph = addBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", addBox, "LEFT", 9, 0)
    ph:SetText("Mute character or BattleTag...")
    CP:TrackFont(ph, 10)
    addBox:SetScript("OnTextChanged", function(selfBox) ph:SetShown((selfBox:GetText() or "") == "") end)
    addBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)

    local function DoAddMute()
        local raw = (addBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" then return end
        local low = string.lower(raw)

        -- Match Battle.net friend by BattleTag, tag prefix, accountName, or active/linked character first
        local foundBNet = nil
        for _, e in ipairs(entries) do
            if e.isBNet then
                if (e.tag and string.lower(e.tag) == low)
                    or (e.tagShort and string.lower(e.tagShort) == low)
                    or (e.bnName and string.lower(e.bnName) == low)
                    or (e.name and string.lower(e.name) == low)
                    or (e.charShortLower and e.charShortLower == low) then
                    foundBNet = e
                    break
                end
            end
        end

        if foundBNet then
            SetMuteStateByKey(foundBNet.key, true, foundBNet.name .. (foundBNet.tag and (" (" .. foundBNet.tag .. ")") or ""))
        elseif raw:find("#", 1, true) then
            -- Explicit BattleTag not currently matched in entries
            SetMuteStateByKey("b:" .. raw, true, raw)
        else
            local ck, short = CharKey(raw)
            if ck then
                SetMuteStateByKey(ck, true, short or raw)
            end
        end

        addBox:SetText("")
        addBox:ClearFocus()
        RenderMutedManager()
    end
    addBox:SetScript("OnEnterPressed", DoAddMute)

    local addBtn = CP:CreateModernBtn(f, 70, 22, "+ Mute", DoAddMute)
    addBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

    f:SetScript("OnMouseWheel", function(_, delta)
        mm.offset = (mm.offset or 0) - delta * 2
        RenderMutedManager()
    end)
end

function CP:ToggleMutedManager()
    BuildMutedManager()
    if mm.frame:IsShown() then
        mm.frame:Hide()
    else
        mm.frame:ClearAllPoints()
        local cx = fo.frame and fo.frame:GetCenter()
        if fo.frame and fo.frame:IsShown() then
            if cx and cx < (UIParent:GetWidth() / 2) then
                mm.frame:SetPoint("TOPLEFT", fo.frame, "TOPRIGHT", 8, 0)
            else
                mm.frame:SetPoint("TOPRIGHT", fo.frame, "TOPLEFT", -8, 0)
            end
        else
            mm.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
        CP:ApplyFrameTheme(mm.frame, true)
        mm.frame:Show()
        RenderMutedManager()
    end
end

function CP:UpdateFriendsOverlayVisibility()
    if not fo.frame then return end
    local show = (SocialPulseDB == nil) or (SocialPulseDB.showFriendsOverlay ~= false)
    fo.frame:SetShown(show)
    if show then
        self:RefreshFriendsOverlay()
    end
end

function CP:ToggleFriendsOverlay()
    if not SocialPulseDB then return end
    SocialPulseDB.showFriendsOverlay = not (SocialPulseDB.showFriendsOverlay ~= false)
    self:UpdateFriendsOverlayVisibility()
    if self.RefreshSettingsUI then self:RefreshSettingsUI() end
end

function CP:ApplyFriendsOverlayTheme()
    if not fo.frame then return end
    local t = self:GetTheme()
    local db = GetDB()
    self:ApplyFrameTheme(fo.frame, false)
    fo.frame:SetScale((SocialPulseDB and SocialPulseDB.scale) or 1.0)
    if fo.divider then
        fo.divider:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], t.borderless and 0.12 or 0.42)
    end
    if pk.frame then
        self:ApplyFrameTheme(pk.frame, true)
        pk.title:SetText("|cff" .. (t.accentHex or "38BDF8") .. "Watchlist|r")
    end
    if mm.frame then
        self:ApplyFrameTheme(mm.frame, true)
        if mm.frame:IsShown() then RenderMutedManager() end
    end
    if bc.frame then
        self:ApplyFrameTheme(bc.frame, true)
        if bc.div then
            bc.div:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], t.borderless and 0.12 or 0.42)
        end
        if bc.frame:IsShown() then RenderBNetCharsPopup() end
    end
    RefreshContextMenu()

    fo.frame._isHover = nil
    if db and db.transparent then
        ApplyChromeVisibility(fo.frame:IsMouseOver() and true or false)
    else
        ApplyChromeVisibility(true)
    end
    UpdateOverlayOnUpdateScript()
    RenderOverlay()
    RenderPicker()
end

function CP:RefreshFriendsOverlay()
    if not fo.frame then return end
    ScanFriends()
    RenderOverlay()
    RenderPicker()
end

local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, function()
            refreshQueued = false
            CP:RefreshFriendsOverlay()
        end)
    else
        refreshQueued = false
        CP:RefreshFriendsOverlay()
    end
end

function CP:InitFriendsOverlay()
    if fo.frame then return end
    local db = GetDB()

    local f = CreateFrame("Frame", "SocialPulseFriendsOverlay", UIParent, "BackdropTemplate")
    f:SetSize((db and db.width) or WIDTH, HEADER_H + ROW_H + 10)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(160, 40, 560, 600)
    else
        if f.SetMinResize then f:SetMinResize(160, 40) end
        if f.SetMaxResize then f:SetMaxResize(560, 600) end
    end
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:RegisterForDrag("LeftButton")
    if db and db.pos then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.pos[1], db.pos[2])
    else
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -200)
    end
    f:SetScript("OnDragStart", function(selfFrame)
        local d = GetDB()
        if d and d.locked then return end
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local x, y = selfFrame:GetLeft(), selfFrame:GetTop()
        if x and y then
            GetDB().pos = { x, y }
            selfFrame:ClearAllPoints()
            selfFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
    end)
    f:SetScript("OnSizeChanged", function()
        if fo.isResizing then
            RenderOverlay()
        end
    end)
    f:SetScript("OnMouseWheel", function(_, delta)
        scrollOffset = scrollOffset - delta
        RenderOverlay()
    end)
    f:SetScript("OnMouseUp", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            CP:ToggleFriendsMenu(fo.pickBtn)
        end
    end)

    fo.frame = f
    self:RegisterFontRoot(f)

    fo.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fo.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    fo.title:SetJustifyH("LEFT")
    self:TrackFont(fo.title, 11)

    fo.pickBtn = self:CreateModernBtn(f, 22, 18, "...", function(selfBtn)
        CP:ToggleFriendsMenu(selfBtn)
    end)
    fo.pickBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -4)
    fo.pickBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Overlay Menu", 1, 1, 1)
        GameTooltip:Show()
    end)
    fo.pickBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    fo.chatBtn = self:CreateModernBtn(f, 36, 18, "Chat", function()
        if CP.ToggleMainWindow then CP:ToggleMainWindow() end
    end)
    fo.chatBtn:SetPoint("RIGHT", fo.pickBtn, "LEFT", -4, 0)
    fo.chatBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Open SocialPulse Main Chat", 1, 1, 1)
        GameTooltip:Show()
    end)
    fo.chatBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    fo.divider = self:CreateGlowDivider(f)
    fo.divider:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -HEADER_H)
    fo.divider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -HEADER_H)

    fo.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fo.empty:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -HEADER_H - 7)
    fo.empty:SetText("No friends online.")
    self:TrackFont(fo.empty, 10)
    fo.empty:Hide()

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetAlpha(0.65)
    grip:SetScript("OnMouseDown", function()
        local d = GetDB()
        if d and d.locked then return end
        -- Anchor TOPLEFT before right-edge sizing so left edge stays pinned
        local x, y = f:GetLeft(), f:GetTop()
        if x and y then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        end
        fo.isResizing = true
        f:StartSizing("RIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        fo.isResizing = false
        local d = GetDB()
        d.width = math.floor((f:GetWidth() or WIDTH) + 0.5)
        local x, y = f:GetLeft(), f:GetTop()
        if x and y then
            d.pos = { x, y }
        end
        RenderOverlay()
    end)
    fo.resizeGrip = grip

    -- Friend list & presence events
    local ev = CreateFrame("Frame")
    for _, eventName in ipairs({
        "FRIENDLIST_UPDATE",
        "BN_FRIEND_INFO_CHANGED",
        "BN_FRIEND_ACCOUNT_ONLINE",
        "BN_FRIEND_ACCOUNT_OFFLINE",
        "BN_FRIEND_LIST_SIZE_CHANGED",
        "BN_CONNECTED",
        "BN_DISCONNECTED",
        "GUILD_ROSTER_UPDATE",
        "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
    }) do
        pcall(ev.RegisterEvent, ev, eventName)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            UpdateOverlayOnUpdateScript()
            return
        end
        if event == "PLAYER_ENTERING_WORLD" and C_FriendList and C_FriendList.ShowFriends then
            pcall(C_FriendList.ShowFriends)
        end
        QueueRefresh()
    end)

    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(30, function()
            if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
            QueueRefresh()
        end)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(6, function()
            CP:RefreshFriendsOverlay()
            readyForOnlineAlerts = true
        end)
    end

    self:ApplyFriendsOverlayTheme()
    self:UpdateFriendsOverlayVisibility()
end
