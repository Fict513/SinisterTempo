-- Small offline WoW model. Run the actual TOC, event loop and UI code in order.
-- It contains no game assets. Mock texture numbers only identify test spells.
local function create(class, options, addonName, configure)
    addonName=addonName or "SinisterTempo"
    local w = {
        class=class or "ROGUE", time=100, inRange=true, energy=85, cp=0, max=100, regen=10,
        target=true, alive=true, hostile=true, stealth=false, combat=false,
        learned={[1752]=true, [2098]=true, [5171]=true}, inactive={}, cooling={}, poor={},
        override={}, names={[1752]="Sinister Strike",[2098]="Eviscerate",[5171]="Slice and Dice",
            [6774]="Slice and Dice",[1329549]="Shank",[53]="Backstab",[13877]="Blade Flurry"},
        cost={[1752]=40,[2098]=35,[5171]=25}, watch={}, pending={}, timers={},
        frames={}, bars={}, labels={}, textures={}, logs={}, audit={}, queries=0, scans=0, powers=0, timersCreated=0,
        secretPowers=false, hiddenBuff=false, forbiddenCalls=0, protectedOps=0, sentToBars=0,
    }
    local secret = {}
    local denied = {}
    local function illegal()
        w.protectedOps = w.protectedOps+1
        error("attempted to use a protected test value")
    end
    setmetatable(secret, {__index=illegal,__tostring=illegal,__lt=illegal,__sub=illegal,__add=illegal})
    setmetatable(denied, {__index=illegal})
    w.secret,w.denied=secret,denied
    local function simple(v)
        if v==secret or v==denied then illegal() end
        return v
    end
    local function forbid()
        w.forbiddenCalls=w.forbiddenCalls+1
        error("unexpected API call")
    end
    local e = setmetatable({
        Enum={PowerType={Energy=3,ComboPoints=4},StatusBarInterpolation={Immediate=0,ExponentialEaseOut=1}},
        WOW_PROJECT_CAMELOT=18, WOW_PROJECT_ID=18,
        SlashCmdList={}, [addonName.."DB"]=options, STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF",
        print=function(line) w.logs[#w.logs+1]=simple(line) end,
        GetBuildInfo=function() return "1.60.1","71619","Dec 2026",16001 end,
        C_AddOns={GetAddOnMetadata=function(addon, key)
            assert(addon==addonName and key=="Version")
            return w.version
        end},
        IsLoggedIn=function() return w.logged or false end,
        IsMounted=function() return w.mounted or false end,
        UnitClass=function(u) assert(u=="player") return w.class,w.class,4 end,
        -- Enemy cast fixtures model an engaged pair independently of UI lockdown.
        UnitAffectingCombat=function(u)
            if u=="target" and w.targetEngaged~=nil then return w.targetEngaged end
            if w.engaged~=nil then return w.engaged end
            return true
        end,
        UnitExists=function(u) assert(u=="target") return w.target end,
        UnitCanAttack=function(a,b) assert(a=="player" and b=="target") return w.hostile end,
        UnitIsDeadOrGhost=function(u)
            if u=="target" then return not w.alive end
            return w.dead or false
        end,
        UnitCastingInfo=function(unit)
            if unit=="target" then return w.targetCast,nil,nil,w.castStarted,w.castEndMs,nil,"id",w.noKick,w.castID end
            return w.casting
        end,
        UnitChannelInfo=function(unit)
            if unit=="target" then return w.targetChannel,nil,nil,w.castStarted,w.castEndMs,nil,w.noKick,w.castID end
            return w.channel
        end,
        IsStealthed=function() return w.stealth end,
        InCombatLockdown=function() return w.combat end,
        IsShiftKeyDown=function() return w.shift or false end,
        GetCursorPosition=function() return w.cursorX or 0,w.cursorY or 0 end,
        GetTime=function() return w.time end,
        GetPowerRegen=function() return w.regen end,
        issecretvalue=function(v) return v==secret end,
        canaccessvalue=function(v) if v==secret then illegal() end return v~=denied end,
        canaccesstable=function(v) return v~=denied and v~=secret end,
        GetComboPoints=function(a,b)
            assert(a=="player" and b=="target")
            w.powers=w.powers+1
            if w.secretPowers or w.secretCP then return secret end
            return w.cp
        end,
        UnitPower=function(a,b)
            assert(a=="player" and b==3)
            if w.secretPowers then return secret end
            return w.energy
        end,
        UnitPowerMax=function(a,b)
            assert(a=="player" and b==3)
            if w.secretPowers then return secret end
            return w.max
        end,
        C_Secrets={
            ShouldUnitPowerBeSecret=function(u,kind)
                return w.secretPowers or (kind==4 and w.secretCP or false)
            end,
            ShouldSpellAuraBeSecret=function() return w.hiddenBuff end,
            ShouldSpellCooldownBeSecret=function(id) return w.hiddenCD or false end,
        },
        C_SpellBook={IsSpellKnown=function(id)
            w.scans=w.scans+1
            return w.learned[simple(id)] or false
        end},
        C_Spell={
            GetOverrideSpell=function(id,spec,known)
                assert(spec==0 and known)
                return w.override[id] or id
            end,
            GetSpellName=function(id) return w.names[id] or ("Skill "..simple(id)) end,
            GetSpellTexture=function(id) return 7000000+simple(id) end,
            EnableSpellRangeCheck=function(id,on) w.watch[simple(id)]=on end,
            IsSpellInRange=function(id,u) assert(u=="target") return w.inRange end,
            IsSpellUsable=function(id)
                w.queries=w.queries+1
                if w.unreadable==id then return secret,secret end
                return not w.inactive[id] and not w.poor[id],w.poor[id] or false
            end,
            GetSpellCooldown=function(id)
                if w.hiddenCD then return secret end
                if w.badCD then return w.badCD end
                return {isEnabled=true,isActive=w.cooling[id] or false,startTime=secret,duration=secret}
            end,
            GetSpellPowerCost=function(id)
                return {{type=3,requiredAuraID=0,hasRequiredAura=false,minCost=w.cost[id]}}
            end,
        },
        C_UnitAuras={GetPlayerAuraBySpellID=function(id)
            if w.hiddenBuff then return forbid() end
            if w.auraError then error("unavailable") end
            if w.auraOverride then return w.auraOverride end
            if w.expires and w.expires>w.time and id==(w.auraID or 5171) then
                return {expirationTime=w.expires}
            end
        end},
        C_AssistedCombat={
            IsAvailable=function() return w.clientAvailable or false end,
            GetNextCastSpell=function()
                if not w.clientAvailable then return forbid() end
                return w.client
            end,
        },
        C_Timer={
            After=function(d,fn)
                assert(d==0)
                w.pending[#w.pending+1]=fn
            end,
            NewTimer=function(d,fn)
                assert(d>0)
                local t={due=w.time+d,run=fn,Cancel=function(self) self.cancelled=true end}
                w.timers[#w.timers+1]=t
                w.timersCreated=w.timersCreated+1
                return t
            end,
        },
        CastSpellByID=forbid, CastSpellByName=forbid, UseAction=forbid,
        CreateMacro=forbid, EditMacro=forbid, SetBinding=forbid, RunMacroText=forbid,
    },{__index=_G})
    e._G=e
    w.env=e
    local methods={}
    local function object(kind,parent)
        return setmetatable({kind=kind,parent=parent,scripts={},events={},shown=true,
            alpha=1,scale=1,regions={},points={}}, {__index=methods})
    end
    function methods:SetScript(key,fn) self.scripts[key]=fn end
    function methods:RegisterEvent(k) self.events[k]=true end
    function methods:UnregisterEvent(k) self.events[k]=nil end
    function methods:RegisterUnitEvent(k,...) self.events[k]={...} end
    function methods:CreateTexture(_,layer,_,sublevel)
        layer=layer or "ARTWORK"
        local t=object(layer,self)
        t:SetDrawLayer(layer,sublevel)
        w.textures[#w.textures+1]=t
        self.regions[layer]=t
        return t
    end
    function methods:CreateFontString(_,layer,template)
        local t=object(template,self)
        t:SetDrawLayer(layer or "ARTWORK")
        t:SetFont(e.STANDARD_TEXT_FONT,12,"")
        w.labels[#w.labels+1]=t
        return t
    end
    function methods:SetFont(file,height,flags)
        self.fontFile,self.fontHeight,self.fontFlags=simple(file),simple(height),flags or ""
        return true
    end
    function methods:GetFont() return self.fontFile,self.fontHeight,self.fontFlags end
    function methods:SetSize(a,b) self.width=a self.height=b end
    function methods:SetWidth(v) self.width=v end
    function methods:SetHeight(v) self.height=v end
    function methods:GetWidth() return self.width end
    function methods:GetHeight() return self.height end
    function methods:SetPoint(a,relative,b,x,y)
        if type(relative)=="number" then
            relative,b,x,y=self.parent,a,relative,b
        elseif type(b)=="number" then
            b,x,y=a,b,x
        end
        self.point={a,relative or self.parent,b or a,x or 0,y or 0}
        self.points[#self.points+1]=self.point
    end
    function methods:GetPoint(index) return unpack(self.points[index or 1] or {}) end
    function methods:SetAllPoints(relative)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT",relative)
        self:SetPoint("BOTTOMRIGHT",relative)
    end
    function methods:GetCenter()
        if self==e.UIParent then return self.width/2,self.height/2 end
        return self.cx or e.UIParent.width/2+self.point[4], self.cy or e.UIParent.height/2+self.point[5]
    end
    function methods:ClearAllPoints() self.points={} self.point=nil self.cx=nil self.cy=nil end
    function methods:StartMoving() assert(self.mouse and not w.combat) self.moving=true end
    function methods:StopMovingOrSizing() self.moving=false end
    function methods:SetUserPlaced(flag) self.placed=flag end
    function methods:EnableMouse(v) self.mouse=v end
    function methods:RegisterForClicks(...) self.clicks={...} end
    function methods:RegisterForDrag(...) self.dragButtons={...} end
    function methods:SetTexture(v)
        self.texture=simple(v)
        w.paints=(w.paints or 0)+1
        return true
    end
    function methods:GetTexture() return self.texture end
    function methods:SetDrawLayer(layer,sublevel) self.layer,self.sublevel=layer,sublevel or 0 end
    function methods:SetBlendMode(mode) self.blendMode=mode end
    function methods:SetAlpha(v) self.alpha=simple(v) end
    function methods:GetAlpha() return self.alpha end
    function methods:SetScale(v) self.scale=simple(v) end
    function methods:GetScale() return self.scale end
    function methods:GetEffectiveScale()
        return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1)
    end
    function methods:SetTexCoord(...) self.texCoord={...} end
    local function color(r,g,b,a) return {simple(r),simple(g),simple(b),simple(a) or 1} end
    function methods:SetVertexColor(...) self.vertexColor=color(...) end
    function methods:SetTextColor(...) self.textColor=color(...) end
    function methods:SetShadowColor(...) self.shadowColor=color(...) end
    function methods:SetColorTexture(...) self.colorTexture=color(...) end
    function methods:SetStatusBarColor(...) self.statusBarColor=color(...) end
    function methods:SetStatusBarTexture(v)
        if type(simple(v))=="table" then
            self.fill=v
        else
            self.fill=self.fill or self:CreateTexture(nil,"ARTWORK")
            self.fill:SetTexture(v)
        end
        return true
    end
    function methods:GetStatusBarTexture() return self.fill end
    function methods:SetDesaturated(v) self.desaturated=v end
    function methods:SetJustifyH(v) self.align=v end
    function methods:SetText(v)
        self.text=simple(v)
        if self.maxLetters then self.text=self.text:sub(1,self.maxLetters) end
    end
    function methods:GetText() return self.text or "" end
    function methods:SetAutoFocus(flag) self.autoFocus=flag end
    function methods:SetMaxLetters(n) self.maxLetters=n end
    function methods:ClearFocus() self.focused=false end
    function methods:SetMinMaxValues(a,b)
        if b==secret then w.sentToBars=w.sentToBars+1 end
        self.min,self.max=a,b
    end
    function methods:SetValue(v,interpolation)
        if v==secret then w.sentToBars=w.sentToBars+1 end
        self.value,self.interpolation=v,interpolation
    end
    function methods:SetShown(flag)
        flag=not not simple(flag)
        if self.shown==flag then return end
        self.shown=flag
        local handler=self.scripts[flag and "OnShow" or "OnHide"]
        if handler then handler(self) end
    end
    function methods:Show() self:SetShown(true) end
    function methods:Hide() self:SetShown(false) end
    function methods:IsShown() return self.shown end
    function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    for _,name in ipairs({"SetFrameStrata","SetMovable","SetClampedToScreen",
        "SetShadowOffset"}) do
        methods[name]=function() end
    end
    e.UIParent=object("UIParent")
    e.UIParent:SetSize(1920,1080)
    e.Minimap=object("Minimap",e.UIParent)
    e.Minimap:SetSize(140,140)
    e.Minimap.cx,e.Minimap.cy=1810,970
    e.GameTooltip=object("GameTooltip",e.UIParent)
    e.GameTooltip:Hide()
    function e.GameTooltip:SetOwner(owner,anchor)
        self.owner,self.anchor,self.lines=owner,anchor,{}
    end
    function e.GameTooltip:IsOwned(owner) return self.owner==owner end
    function e.GameTooltip:AddLine(text) self.lines[#self.lines+1]=simple(text) end
    e.UISpecialFrames={}
    function e.CreateFrame(kind,name,parent,template)
        local f=object(kind,parent)
        if name then e[name]=f end
        w.frames[#w.frames+1]=f
        if kind=="StatusBar" then w.bars[#w.bars+1]=f end
        -- CreateDisplay builds the HUD before any optional windows.
        if parent==e.UIParent and kind=="Frame" and not w.hud then w.hud=f end
        return f
    end
    function w.fire(event,...)
        local frame=w.frames[1]
        local filter=frame.events[event]
        if not filter then return false end
        if type(filter)=="table" then
            local found=false
            for _,unit in ipairs(filter) do if unit==select(1,...) then found=true end end
            if not found then return false end
        end
        frame.scripts.OnEvent(frame,event,...)
        return true
    end
    function w.flush()
        local callbacks=w.pending
        w.pending={}
        for _,fn in ipairs(callbacks) do fn() end
        assert(#w.pending==0, "update loop")
    end
    function w.step(seconds)
        w.time=w.time+seconds
        for _,t in ipairs(w.timers) do
            if t.due<=w.time and not t.cancelled then t.cancelled=true t.run() end
        end
        w.flush()
    end
    function w.update(elapsed)
        for _,frame in ipairs(w.frames) do
            if frame.scripts.OnUpdate and frame:IsVisible() then frame.scripts.OnUpdate(frame,elapsed) end
        end
    end
    function w.event(event,...)
        assert(w.fire(event,...),"unexpected event: "..event)
        w.flush()
    end
    function w.command(s)
        e.SlashCmdList[addonName:upper()](s)
        w.flush()
    end
    function w.click(button,key)
        assert(button.kind=="Button" and button:IsVisible(),"not a visible button")
        key=key or "LeftButton"
        local accepted=not button.clicks and key=="LeftButton"
        for _,click in ipairs(button.clicks or {}) do
            if click==key.."Up" or click=="AnyUp" then accepted=true end
        end
        assert(accepted,"unregistered click: "..key)
        button.scripts.OnClick(button,key)
        w.flush()
    end
    function w.icon()
        if w.hud and w.hud.shown then return w.hud.regions.ARTWORK.texture-7000000 end
    end
    local ns={}
    w.ns=ns
    if configure then configure(w,e) end
    for line in io.lines(addonName.."/"..addonName..".toc") do
        w.version = line:match("^## Version: (.+)") or w.version
        local f=line:match("^([%w%.]+%.lua)%s*$")
        if f then setfenv(assert(loadfile(addonName.."/"..f)),e)(addonName,ns) end
    end
    function w.login()
        w.fire("ADDON_LOADED","AnotherAddon")
        assert(not ns.db)
        w.fire("ADDON_LOADED",addonName)
        w.logged=true
        w.fire("PLAYER_LOGIN")
        w.fire("PLAYER_ENTERING_WORLD",true,false)
        w.flush()
    end
    return w
end

return create
