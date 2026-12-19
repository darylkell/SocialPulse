local _, CP = ...

-- 2027 Textured Rounded 9-Slice Skin Engine for SocialPulse
-- Supports independent fill + crisp 1px luminous glass borders, true full-capsule pills, and circular class avatars.

local TEX_DIR = "Interface\\AddOns\\SocialPulse\\Textures\\"

CP.TEX = {
    PANEL_OBSIDIAN    = TEX_DIR .. "panel_obsidian.tga",
    PANEL_CARBON      = TEX_DIR .. "panel_carbon.tga",
    PANEL_ARCANE      = TEX_DIR .. "panel_arcane.tga",
    TILE_OBSIDIAN     = TEX_DIR .. "tex_obsidian_grain.tga",
    TILE_CARBON       = TEX_DIR .. "tex_carbon_mesh.tga",
    TILE_ARCANE       = TEX_DIR .. "tex_arcane_mist.tga",
    CAPSULE_FILL      = TEX_DIR .. "capsule_fill.tga",
    CAPSULE_BORDER    = TEX_DIR .. "capsule_border.tga",
    GLASS_CARD_FILL   = TEX_DIR .. "glass_card_fill.tga",
    GLASS_CARD_BORDER = TEX_DIR .. "glass_card_border.tga",
    LOGO_PULSE        = TEX_DIR .. "logo_pulse.tga",
    CIRCLE_DOT        = TEX_DIR .. "circle_dot.tga",
    DIVIDER_GLOW      = TEX_DIR .. "divider_glow.tga",
    ICON_SCROLL_DOWN  = TEX_DIR .. "icon_scroll_down.tga",
}

local function CreateNineSlice(parent, layer, sublevel, pad)
    local holder = CreateFrame("Frame", nil, parent)
    pad = pad or 0
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", -pad, pad)
    holder:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", pad, -pad)
    holder:SetFrameLevel(math.max(0, parent:GetFrameLevel()))

    local probe = holder:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -6)
    if probe.SetTextureSliceMargins then
        probe:SetAllPoints(holder)
        holder._single = probe
        function holder:SetSkinTexture(path, marginL, marginT, marginR, marginB)
            self._single:SetTexture(path)
            self._single:SetTextureSliceMargins(marginL, marginT, marginR, marginB)
            if self._single.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
                self._single:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
            end
        end
        function holder:SetSkinColor(r, g, b, a)
            self._single:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
        end
        return holder
    end

    -- Pure Lua 9-piece fallback
    probe:Hide()
    local parts = {}
    local names = { "TL", "T", "TR", "L", "C", "R", "BL", "B", "BR" }
    for _, n in ipairs(names) do
        parts[n] = holder:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -6)
    end
    holder._parts = parts

    function holder:SetSkinTexture(path, mL, mT, mR, mB, texW, texH)
        texW = texW or 128
        texH = texH or 128
        local u1, u2 = mL / texW, 1 - (mR / texW)
        local v1, v2 = mT / texH, 1 - (mB / texH)

        for _, tex in pairs(self._parts) do
            tex:SetTexture(path)
            tex:ClearAllPoints()
        end

        local p = self._parts
        p.TL:SetSize(mL, mT); p.TL:SetPoint("TOPLEFT", self, "TOPLEFT"); p.TL:SetTexCoord(0, u1, 0, v1)
        p.TR:SetSize(mR, mT); p.TR:SetPoint("TOPRIGHT", self, "TOPRIGHT"); p.TR:SetTexCoord(u2, 1, 0, v1)
        p.BL:SetSize(mL, mB); p.BL:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT"); p.BL:SetTexCoord(0, u1, v2, 1)
        p.BR:SetSize(mR, mB); p.BR:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT"); p.BR:SetTexCoord(u2, 1, v2, 1)

        p.T:SetPoint("TOPLEFT", p.TL, "TOPRIGHT"); p.T:SetPoint("BOTTOMRIGHT", p.TR, "BOTTOMLEFT"); p.T:SetTexCoord(u1, u2, 0, v1)
        p.B:SetPoint("TOPLEFT", p.BL, "TOPRIGHT"); p.B:SetPoint("BOTTOMRIGHT", p.BR, "BOTTOMLEFT"); p.B:SetTexCoord(u1, u2, v2, 1)
        p.L:SetPoint("TOPLEFT", p.TL, "BOTTOMLEFT"); p.L:SetPoint("BOTTOMRIGHT", p.BL, "TOPRIGHT"); p.L:SetTexCoord(0, u1, v1, v2)
        p.R:SetPoint("TOPLEFT", p.TR, "BOTTOMLEFT"); p.R:SetPoint("BOTTOMRIGHT", p.BR, "TOPRIGHT"); p.R:SetTexCoord(u2, 1, v1, v2)
        p.C:SetPoint("TOPLEFT", p.TL, "BOTTOMRIGHT"); p.C:SetPoint("BOTTOMRIGHT", p.BR, "TOPLEFT"); p.C:SetTexCoord(u1, u2, v1, v2)
    end

    function holder:SetSkinColor(r, g, b, a)
        for _, tex in pairs(self._parts) do
            tex:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
        end
    end
    return holder
end

-- Main window / modal / toast / settings panel with baked outer drop shadow + micro-texture overlay
function CP:ApplyPanelSkin(frame, isSub)
    if not frame then return end
    if frame.SetBackdrop then frame:SetBackdrop(nil) end

    local t = self:GetTheme()
    local alpha = (SocialPulseDB and SocialPulseDB.alpha) or 0.70
    local panelAlpha = isSub and math.min(0.96, alpha + 0.14) or alpha

    if not frame._cpPanelBg then
        frame._cpPanelBg = CreateNineSlice(frame, "BACKGROUND", -7, 12)
    end
    frame._cpPanelBg:SetSkinTexture(t.panelTex, 36, 36, 36, 36, 256, 256)
    frame._cpPanelBg:SetSkinColor(1, 1, 1, panelAlpha)

    if not frame._cpTileTex then
        local tile = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
        tile:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6)
        tile:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
        frame._cpTileTex = tile
    end
    if t.tileTex then
        frame._cpTileTex:SetTexture(t.tileTex, "REPEAT", "REPEAT")
        if frame._cpTileTex.SetHorizTile then
            frame._cpTileTex:SetHorizTile(true)
            frame._cpTileTex:SetVertTile(true)
        end
        frame._cpTileTex:SetVertexColor(1, 1, 1, math.min(0.45, panelAlpha * 0.45))
        frame._cpTileTex:Show()
    else
        frame._cpTileTex:Hide()
    end
end

-- Rounded glass card with independent fill & crisp 1px rim (contact cards, header, bubbles, dropdowns)
function CP:ApplyCardSkin(frame, fr, fg, fb, fa, br, bg, bb, ba)
    if not frame then return end
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    if not frame._cpCardFill then
        frame._cpCardFill = CreateNineSlice(frame, "BACKGROUND", -4, 0)
        frame._cpCardFill:SetSkinTexture(self.TEX.GLASS_CARD_FILL, 15, 15, 15, 15, 128, 128)
        frame._cpCardBorder = CreateNineSlice(frame, "BORDER", 0, 0)
        frame._cpCardBorder:SetSkinTexture(self.TEX.GLASS_CARD_BORDER, 15, 15, 15, 15, 128, 128)
    end
    frame._cpCardFill:SetSkinColor(fr or 0.12, fg or 0.15, fb or 0.22, fa or 0.72)
    if br ~= nil then
        frame._cpCardBorder:SetSkinColor(br, bg, bb, ba or 0.45)
    else
        frame._cpCardBorder:SetSkinColor(0.85, 0.92, 1.00, (fa or 0.72) > 0 and 0.18 or 0)
    end
end

-- True full-capsule stadium pill button (auto-switches to crisp anti-aliased circle on narrow <= 32px buttons like X)
function CP:ApplyPillButtonSkin(btn, fr, fg, fb, fa, br, bg, bb, ba)
    if not btn then return end
    if btn.SetBackdrop then btn:SetBackdrop(nil) end

    local w = btn:GetWidth() or 40
    if w <= 32 then
        if btn._cpPillFill then btn._cpPillFill:Hide() end
        if btn._cpPillBorder then btn._cpPillBorder:Hide() end
        if not btn._cpCircleBorder then
            btn._cpCircleBorder = btn:CreateTexture(nil, "BACKGROUND", nil, -4)
            btn._cpCircleBorder:SetAllPoints(btn)
            btn._cpCircleBorder:SetTexture(self.TEX.CIRCLE_DOT)
            btn._cpCircleFill = btn:CreateTexture(nil, "BACKGROUND", nil, -3)
            btn._cpCircleFill:SetPoint("TOPLEFT", btn, "TOPLEFT", 1.2, -1.2)
            btn._cpCircleFill:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1.2, 1.2)
            btn._cpCircleFill:SetTexture(self.TEX.CIRCLE_DOT)
        end
        btn._cpCircleBorder:Show()
        btn._cpCircleFill:Show()
        btn._cpCircleFill:SetVertexColor(fr or 0.14, fg or 0.18, fb or 0.25, fa or 0.85)
        if br ~= nil then
            btn._cpCircleBorder:SetVertexColor(br, bg, bb, ba or 0.55)
        else
            btn._cpCircleBorder:SetVertexColor(0.85, 0.92, 1.00, 0.28)
        end
        return
    end

    if btn._cpCircleBorder then btn._cpCircleBorder:Hide() end
    if btn._cpCircleFill then btn._cpCircleFill:Hide() end
    if not btn._cpPillFill then
        btn._cpPillFill = CreateNineSlice(btn, "BACKGROUND", -3, 0)
        btn._cpPillFill:SetSkinTexture(self.TEX.CAPSULE_FILL, 16, 10, 16, 10, 128, 32)
        btn._cpPillBorder = CreateNineSlice(btn, "BORDER", 0, 0)
        btn._cpPillBorder:SetSkinTexture(self.TEX.CAPSULE_BORDER, 16, 10, 16, 10, 128, 32)
    end
    btn._cpPillFill:Show()
    btn._cpPillBorder:Show()
    btn._cpPillFill:SetSkinColor(fr or 0.14, fg or 0.18, fb or 0.25, fa or 0.85)
    if br ~= nil then
        btn._cpPillBorder:SetSkinColor(br, bg, bb, ba or 0.55)
    else
        btn._cpPillBorder:SetSkinColor(0.85, 0.92, 1.00, 0.24)
    end
end

-- Recessed full-capsule input bar with crisp 1px glass border
function CP:ApplyPillInputSkin(box, fr, fg, fb, fa, br, bg, bb, ba)
    if not box then return end
    if box.SetBackdrop then box:SetBackdrop(nil) end
    if not box._cpInputFill then
        box._cpInputFill = CreateNineSlice(box, "BACKGROUND", -3, 0)
        box._cpInputFill:SetSkinTexture(self.TEX.CAPSULE_FILL, 16, 10, 16, 10, 128, 32)
        box._cpInputBorder = CreateNineSlice(box, "BORDER", 0, 0)
        box._cpInputBorder:SetSkinTexture(self.TEX.CAPSULE_BORDER, 16, 10, 16, 10, 128, 32)
    end
    box._cpInputFill:SetSkinColor(fr or 0.08, fg or 0.10, fb or 0.15, fa or 0.85)
    box._cpInputBorder:SetSkinColor(br or 0.78, bg or 0.86, bb or 0.96, ba or 0.22)
end

-- Circular WoW class icon avatar with subtle ring and online indicator dot
function CP:CreateClassAvatar(parent, size)
    local av = CreateFrame("Frame", nil, parent)
    av:SetSize(size, size)

    local ring = av:CreateTexture(nil, "BACKGROUND")
    ring:SetAllPoints(av)
    ring:SetTexture(self.TEX.CIRCLE_DOT)
    ring:SetVertexColor(0.85, 0.92, 1.00, 0.35)
    av.ring = ring

    local icon = av:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", av, "TOPLEFT", 1.5, -1.5)
    icon:SetPoint("BOTTOMRIGHT", av, "BOTTOMRIGHT", -1.5, 1.5)
    if av.CreateMaskTexture then
        local mask = av:CreateMaskTexture()
        mask:SetAllPoints(icon)
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        icon:AddMaskTexture(mask)
        av.mask = mask
    end
    av.icon = icon

    local dotBg = av:CreateTexture(nil, "OVERLAY", nil, 1)
    dotBg:SetSize(9, 9)
    dotBg:SetPoint("BOTTOMRIGHT", av, "BOTTOMRIGHT", 1, -1)
    dotBg:SetTexture(self.TEX.CIRCLE_DOT)
    dotBg:SetVertexColor(0.05, 0.07, 0.10, 0.95)
    av.dotBg = dotBg

    local dot = av:CreateTexture(nil, "OVERLAY", nil, 2)
    dot:SetSize(6, 6)
    dot:SetPoint("CENTER", dotBg, "CENTER", 0, 0)
    dot:SetTexture(self.TEX.CIRCLE_DOT)
    dot:SetVertexColor(0.18, 0.88, 0.45, 1.0)
    av.dot = dot

    function av:SetClass(classFile, online)
        local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
        if coords then
            self.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            self.icon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
            local r, g, b = CP:GetClassColorRGB(classFile)
            self.ring:SetVertexColor(r, g, b, 0.85)
        else
            self.icon:SetTexture("Interface\\Icons\\INV_Letter_15")
            self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local t = CP:GetTheme()
            self.ring:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.65)
        end

        if online == true then
            self.dotBg:Show()
            self.dot:Show()
            self.dot:SetVertexColor(0.18, 0.90, 0.45, 1.0)
        elseif online == false then
            self.dotBg:Show()
            self.dot:Show()
            self.dot:SetVertexColor(0.45, 0.50, 0.58, 0.90)
        else
            self.dotBg:Hide()
            self.dot:Hide()
        end
    end

    return av
end

-- Subtle glowing neon divider line
function CP:CreateGlowDivider(parent)
    local line = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    line:SetTexture(self.TEX.DIVIDER_GLOW)
    line:SetHeight(2)
    return line
end
