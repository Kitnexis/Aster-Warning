-- AstWarn window. Players see their own warnings. Staff pick a player, read and give warnings.
-- A Settings tab sets when warnings expire, the automatic steps ("Aster Warning Settings")
-- and the saved reasons for the ▼ list ("Aster Warning Reasons", or Aster's "Edit reasons").
local c={ink=Color(17,21,30),panel=Color(26,32,44),tile=Color(43,53,70),accent=Color(111,220,207),
    muted=Color(165,180,201),white=Color(239,244,251),red=Color(255,154,149),selected=Color(31,67,73)}
for key,size in pairs({Title=22,Body=16,Small=14}) do
    surface.CreateFont("AstWarn_"..key,{font="Roboto",size=size,weight=key=="Small" and 500 or 650,extended=true})
end
local function text(value,x,y,color,font,align)
    draw.SimpleText(tostring(value),"AstWarn_"..(font or "Body"),x,y,color or c.white,align or TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
end
local function fill(color,w,h) draw.RoundedBox(5,0,0,w,h,color) end
local function widget(kind,parent,x,y,w,h)
    local o=vgui.Create(kind,parent)
    o:SetPos(x,y)
    o:SetSize(w,h)
    return o
end
local function input(parent,x,y,w,hint)
    local o=widget("DTextEntry",parent,x,y,w,34)
    o:SetFont("AstWarn_Body")
    o:SetPlaceholderText("")
    o.Paint=function(self,cw,ch)
        fill(c.ink,cw,ch)
        if self:GetValue()=="" and not self:HasFocus() then text(hint,8,ch/2,c.muted,"Small") end
        self:DrawTextEntryText(c.white,c.selected,c.white)
    end
    return o
end
local function button(parent,x,y,w,h,caption,color,click)
    local b=widget("DButton",parent,x,y,w,h)
    b:SetText("")
    b.Paint=function(self,cw,ch)
        fill(self:IsHovered() and c.selected or c.tile,cw,ch)
        text(caption,cw/2,ch/2,color,"Body",TEXT_ALIGN_CENTER)
    end
    b.DoClick=click
    return b
end
local function line(parent,height,paint,click)
    local row=vgui.Create(click and "DButton" or "DPanel",parent)
    row:Dock(TOP)
    row:SetTall(height)
    row:DockMargin(6,4,6,0)
    if click then row:SetText("") row.DoClick=click end
    row.Paint=paint
    return row
end
local function request(op,steam,value)
    net.Start("astwarn_data")
    net.WriteString(op)
    net.WriteString(steam or "")
    net.WriteString(value or "")
    net.SendToServer()
end
net.Receive("astwarn_chat",function()
    chat.AddText(c.accent,"[Aster Warning] ",c.white,net.ReadString())
end)

local frame,showList,showConfig,redrawSettings
-- Saved reasons (shared with Aster when it runs). The server sends them when the window opens
-- and after every change.
local reasons={}
local presetTitle=""
net.Receive("astwarn_reasons",function()
    reasons=net.ReadTable()
    if redrawSettings then redrawSettings() end
end)
-- A ▼ button next to a reason box: pick a saved reason to fill it in.
local function reasonPicker(parent,entry,x,y)
    local b=button(parent,x,y,34,34,"▼",c.white,function()
        local menu=DermaMenu()
        if #reasons==0 then menu:AddOption("No saved reasons yet"):SetEnabled(false) end
        for _,r in ipairs(reasons) do
            menu:AddOption(r,function() entry:SetText(r) entry:SetCaretPos(#r) end)
        end
        menu:Open()
    end)
    b:SetTooltip("Pick a saved reason")
    return b
end
-- Settings tab, Reasons part: add with the box, click a reason to remove it.
local function drawReasons(root)
    line(root,40,function()
        text("Saved reasons",8,14)
        text("They show in the ▼ list next to the reason box.",
            8,32,c.muted,"Small")
    end)
    local add=line(root,54,function(_,cw,ch) fill(c.panel,cw,ch) end)
    local typed=input(add,10,10,300,"New reason, e.g. RDM")
    local function save() request("addreason","",typed:GetValue()) end
    local b=button(add,0,10,90,34,"Add",c.accent,save)
    typed.OnEnter=save
    add.PerformLayout=function(_,cw) typed:SetWide(cw-122) b:SetPos(cw-102,10) end
    -- Ready-made warning reasons for this gamemode. Only adds the ones that are missing.
    local ready=line(root,50,function(_,cw,ch)
        fill(c.panel,cw,ch)
        text("Ready-made reasons. Only adds the ones you do not have.",12,25,c.muted,"Small")
    end)
    local readyButton=button(ready,0,8,220,34,"Add "..(presetTitle~="" and presetTitle or "general").." reasons",c.accent,
        function() request("presetreasons") end)
    ready.PerformLayout=function(_,cw) readyButton:SetPos(cw-232,8) end
    for _,r in ipairs(reasons) do
        line(root,40,function(self,cw,ch)
            fill(self:IsHovered() and c.tile or c.panel,cw,ch)
            text(r,12,20)
            if self:IsHovered() then text("Remove",cw-12,20,c.red,"Small",TEXT_ALIGN_RIGHT) end
        end,function() request("removereason","",r) end)
    end
end
-- Same habits as Aster: ESC closes it, and it only takes the keyboard while you type.
hook.Add("OnPauseMenuShow","AstWarn",function()
    if IsValid(frame) then frame:Remove() return false end
end)
hook.Add("OnTextEntryGetFocus","AstWarn",function(panel)
    if IsValid(frame) and IsValid(panel) and panel:HasParent(frame) then frame:SetKeyboardInputEnabled(true) end
end)
hook.Add("OnTextEntryLoseFocus","AstWarn",function(panel)
    if IsValid(frame) and IsValid(panel) and panel:HasParent(frame) then frame:SetKeyboardInputEnabled(false) end
end)
net.Receive("astwarn_data",function()
    local kind,steam,data,message=net.ReadString(),net.ReadString(),net.ReadTable(),net.ReadString()
    if kind=="config" and showConfig then showConfig(data,message)
    elseif kind=="list" and showList then showList(steam,data,message) end
end)

-- The Settings view: expire days and automatic steps, plus the reasons list when AstWarn runs alone.
-- Used in AstWarn's own window, and with Aster as a tab in Aster's Settings.
local views={}
local function settingsView(page,canSettings,canReasons,asterFound)
    local data={expireDays=0,steps={}}
    local note=""
    local function draw()
        page:Clear()
        if canSettings then
            local exp=line(page,54,function(_,cw,ch)
                fill(c.panel,cw,ch)
                text("Warnings stop counting after this many days (0 = never)",14,27)
            end)
            local days=input(exp,0,10,90,"0")
            days:SetText(tostring(data.expireDays))
            days.OnChange=function(self) data.expireDays=tonumber(self:GetValue()) or 0 end
            exp.PerformLayout=function(_,cw) days:SetPos(cw-102,10) end
            line(page,30,function()
                text("Automatic steps: what happens when a player reaches a number of active warnings.",8,15,c.muted,"Small")
            end)
            for i,s in ipairs(data.steps) do
                local row=line(page,54,function(_,cw,ch)
                    fill(c.panel,cw,ch)
                    text("At",14,27)
                    text("warnings:",120,27)
                    if s.action=="ban" then text("minutes (0 = permanent)",402,27,c.muted,"Small") end
                end)
                local count=input(row,40,10,74,"3")
                count:SetText(tostring(s.count))
                count.OnChange=function(self) s.count=tonumber(self:GetValue()) or s.count end
                local action=widget("DComboBox",row,200,10,100,34)
                action:AddChoice("Kick","kick",s.action=="kick")
                action:AddChoice("Ban","ban",s.action=="ban")
                action.OnSelect=function(_,_,_,value) s.action=value draw() end
                if s.action=="ban" then
                    local minutes=input(row,308,10,88,"1440")
                    minutes:SetText(tostring(s.minutes or 0))
                    minutes.OnChange=function(self) s.minutes=tonumber(self:GetValue()) or 0 end
                end
                local remove=button(row,0,10,90,34,"Remove",c.red,function() table.remove(data.steps,i) draw() end)
                row.PerformLayout=function(_,cw) remove:SetPos(cw-102,10) end
            end
            local bar=line(page,50,function(_,cw) text(note,cw-12,25,c.accent,"Small",TEXT_ALIGN_RIGHT) end)
            button(bar,4,8,130,34,"Add a step",c.white,function()
                local last=data.steps[#data.steps]
                data.steps[#data.steps+1]={count=last and last.count+1 or 3,action="kick",minutes=0}
                draw()
            end)
            button(bar,142,8,130,34,"Save",c.accent,function() request("saveconfig","",util.TableToJSON(data)) end)
        end
        if canReasons then drawReasons(page)
        elseif asterFound then
            -- With Aster, reasons are shared and edited in the Aster menu.
            line(page,54,function(_,cw,ch)
                fill(c.panel,cw,ch)
                text("Aster found: add reasons in the Aster menu (Settings, Reasons).",14,18,c.accent)
                text("Reasons tagged \"Warn\" there show in the ▼ list here.",14,38,c.muted,"Small")
            end)
        end
    end
    views[page]={draw=draw,set=function(config,message) data,note=config,message draw() end}
    draw()
    return draw
end
showConfig=function(config,message)
    for page,view in pairs(views) do
        if IsValid(page) then view.set(config,message) else views[page]=nil end
    end
end
redrawSettings=function()
    for page,view in pairs(views) do
        if IsValid(page) and page:IsVisible() then view.draw() end
    end
end
-- With Aster, the rules are a tab in Aster's Settings ("Aster Warning Settings" permission),
-- and the reasons are Aster's Reasons tab.
timer.Simple(0,function()
    if not (Aster and Aster.AddSettingsTab) then return end
    Aster.AddSettingsTab({id="astwarn",title="Warnings",permissions={"Aster Warning Settings"},scroll=true,
        build=function(page)
            settingsView(page,true,false,false)
            request("config")
            return function() request("config") end
        end})
end)

-- Remembered while the game runs: the last tab and player.
local lastTab,lastPlayer="Warnings",nil

net.Receive("astwarn_open",function()
    local staff,canRemove,canSettings,canReasons=net.ReadBool(),net.ReadBool(),net.ReadBool(),net.ReadBool()
    local asterFound=net.ReadBool()
    presetTitle=net.ReadString()
    if IsValid(frame) then frame:Remove() end
    local me=LocalPlayer():SteamID64()
    local w,h=math.min(staff and 900 or 580,ScrW()-40),math.min(600,ScrH()-40)
    frame=vgui.Create("EditablePanel")
    frame:SetSize(w,h)
    frame:Center()
    frame:MakePopup()
    frame:SetKeyboardInputEnabled(false)
    frame.Paint=function(_,cw,ch)
        fill(c.ink,cw,ch)
        text("ASTER WARNING",16,25,c.accent,"Title")
    end
    button(frame,w-46,9,34,30,"×",c.white,function() frame:Remove() end)

    -- Tabs: Warnings, and Settings for those who may change the rules.
    local pages,names,active={},{},nil
    local function page(name)
        local p=widget(name=="Settings" and "DScrollPanel" or "DPanel",frame,0,50,w,h-50)
        p.Paint=function() end
        pages[name]=p
        names[#names+1]=name
        return p
    end
    local function switch(name)
        if not pages[name] then name=names[1] end
        active,lastTab=name,name
        for key,p in pairs(pages) do p:SetVisible(key==name) end
        if name=="Settings" then if canSettings then request("config") elseif redrawSettings then redrawSettings() end end
    end
    local list=page("Warnings")
    -- With Aster the rules are in Aster's Settings (Warnings tab), so the window only shows warnings.
    local settings=(canSettings or canReasons) and not asterFound and page("Settings")
    if #names>1 then
        for i,name in ipairs(names) do
            local b=button(frame,130+(i-1)*124,9,120,32,name,c.white,function() switch(name) end)
            b.Paint=function(self,cw,ch)
                if active==name or self:IsHovered() then fill(c.tile,cw,ch) end
                if active==name then draw.RoundedBox(1,6,ch-3,cw-12,3,c.accent) end
                text(name,cw/2,16,active==name and c.accent or c.white,"Body",TEXT_ALIGN_CENTER)
            end
        end
    end

    ------------------------------------------------ Warnings tab
    local current=staff and lastPlayer or me
    local left=staff and 226 or 10
    local rows=widget("DScrollPanel",list,left,4,w-left-10,h-(staff and 104 or 64))
    rows.Paint=function(_,cw,ch) fill(c.panel,cw,ch) end
    if staff then
        local side=widget("DPanel",list,10,4,208,h-64)
        side.Paint=function(_,cw,ch) fill(c.panel,cw,ch) end
        local search=input(side,6,6,196,"Search name or SteamID")
        local people=widget("DScrollPanel",side,0,46,208,h-116)
        local function fillPeople()
            people:Clear()
            local raw=string.Trim(search:GetValue())
            local term=raw:lower()
            -- A SteamID in the search box opens that player, also when they are offline.
            local id=raw:upper():match("^STEAM_%d:%d:%d+$") and util.SteamIDTo64(raw:upper())
                or #raw==17 and raw:match("^7656119%d+$") and raw
            if id then
                line(people,40,function(self,cw,ch)
                    if self:IsHovered() then fill(c.tile,cw,ch) end
                    text("Open this SteamID",10,13,c.accent)
                    text(id,10,29,c.muted,"Small")
                end,function() current=id request("list",id) end)
                return
            end
            local all=player.GetAll()
            table.sort(all,function(a,b) return a:Nick():lower()<b:Nick():lower() end)
            for _,p in ipairs(all) do
                if not p:IsBot() and p:Nick():lower():find(term,1,true) then
                    local id=p:SteamID64()
                    line(people,40,function(self,cw,ch)
                        if not IsValid(p) then return end
                        local on=current==id
                        if on or self:IsHovered() then fill(on and c.selected or c.tile,cw,ch) end
                        text(p:Nick(),10,13,on and c.accent or c.white)
                        text(Aster and Aster.GetRankLabel and Aster.GetRankLabel(p) or p:GetUserGroup(),10,29,c.muted,"Small")
                    end,function() current=id request("list",id) end)
                end
            end
        end
        search.OnChange=fillPeople
        fillPeople()
        local reason=input(list,left,h-94,w-left-170,"Reason for the warning")
        reasonPicker(list,reason,w-156,h-94)
        local function warn()
            if not current or current==me then return end
            request("add",current,reason:GetValue())
            reason:SetText("")
        end
        reason.OnEnter=warn
        button(list,w-120,h-94,110,34,"Warn",c.accent,warn)
    end
    showList=function(steam,data,message)
        if not IsValid(rows) then return end
        current=steam
        if staff then lastPlayer=steam end
        rows:Clear()
        local active=0
        for _,r in ipairs(data.warnings) do if r.state=="active" then active=active+1 end end
        local who=steam==me and "Your warnings" or data.name
        line(rows,46,function()
            text(who.."  -  "..active.." active",8,14,c.white)
            text(message,8,34,c.accent,"Small")
        end)
        if #data.warnings==0 then line(rows,36,function() text("No warnings.",8,18,c.muted,"Small") end) end
        for _,r in ipairs(data.warnings) do
            local removable=canRemove and steam~=me and r.state~="removed"
            local row=line(rows,60,function(self,cw,ch)
                fill(self:IsHovered() and c.tile or c.ink,cw,ch)
                text(r.reason,12,18,r.state=="active" and c.white or c.muted)
                text("By "..r.admin.."   ·   "..os.date("%d %b %Y  %H:%M",r.time),12,41,c.muted,"Small")
                local tag=r.state=="active" and "Active" or r.state=="expired" and "Expired" or "Removed"
                text(tag,cw-12,18,r.state=="active" and c.red or c.muted,"Small",TEXT_ALIGN_RIGHT)
            end,removable and function()
                local menu=DermaMenu()
                menu:AddOption("Remove this warning",function() request("remove",steam,tostring(r.id)) end):SetIcon("icon16/delete.png")
                menu:Open()
            end or nil)
            if removable then row:SetTooltip("Click to remove this warning") end
        end
    end
    if staff and not current then
        line(rows,40,function() text("Pick a player on the left.",8,20,c.muted,"Small") end)
    else
        request("list",current)
    end

    if settings then settingsView(settings,canSettings,canReasons,asterFound) end
    switch(lastTab)
end)
