-- AstWarn server: storage, permissions (through CAMI), automatic steps and the window's data.
-- Warnings: SQLite table astwarn_warnings. Rules: data/astwarn/config.json, set in the window.
util.AddNetworkString("astwarn_open")
util.AddNetworkString("astwarn_data")
util.AddNetworkString("astwarn_chat")
file.CreateDir("astwarn")
sql.Query([[CREATE TABLE IF NOT EXISTS astwarn_warnings (id INTEGER PRIMARY KEY AUTOINCREMENT, steam TEXT,
    name TEXT, admin TEXT, admin_steam TEXT, reason TEXT, time INTEGER, removed INTEGER DEFAULT 0)]])
local CONFIG="astwarn/config.json"
local q=sql.SQLStr
local W=AstWarn

local function chat(recipients,text)
    net.Start("astwarn_chat")
    net.WriteString(text)
    net.Send(recipients)
end
-- Asks the admin mod (through CAMI). steam: the SteamID64 being warned, also when offline.
function W.Can(p,privilege,target,steam)
    if not IsValid(p) then return true end
    local answer=false
    CAMI.PlayerHasAccess(p,privilege,function(ok) answer=ok==true end,IsValid(target) and target or nil,
        {TargetSteamID=steam})
    return answer
end

---------------------------------------------------------------- rules
-- Without a saved file: warnings never expire and nothing happens automatically.
function W.Config()
    local c=util.JSONToTable(file.Read(CONFIG,"DATA") or "") or {}
    local out={expireDays=math.Clamp(math.floor(tonumber(c.expireDays) or 0),0,3650),steps={}}
    for _,s in ipairs(istable(c.steps) and c.steps or {}) do
        local count=tonumber(s.count)
        if count and count>=1 and (s.action=="kick" or s.action=="ban") then
            out.steps[#out.steps+1]={count=math.floor(count),action=s.action,
                minutes=math.Clamp(math.floor(tonumber(s.minutes) or 0),0,5256000)}
        end
    end
    table.sort(out.steps,function(a,b) return a.count<b.count end)
    return out
end
local function since()
    local days=W.Config().expireDays
    return days>0 and os.time()-days*86400 or 0
end

---------------------------------------------------------------- warnings
-- Warnings that still count (not removed, not expired).
function W.Count(steam)
    local rows=sql.Query("SELECT COUNT(*) AS n FROM astwarn_warnings WHERE removed=0 AND steam="..q(steam)..
        " AND time>="..since())
    return rows and tonumber(rows[1].n) or 0
end
-- Every warning of one player, newest first, each with a state: active, expired or removed.
function W.List(steam)
    local rows=sql.Query("SELECT * FROM astwarn_warnings WHERE steam="..q(steam).." ORDER BY id DESC LIMIT 200") or {}
    local from=since()
    for _,r in ipairs(rows) do
        r.id,r.time=tonumber(r.id),tonumber(r.time)
        r.state=tonumber(r.removed)==1 and "removed" or r.time<from and "expired" or "active"
        r.admin_steam,r.removed=nil,nil
    end
    return rows
end
local function online(steam)
    for _,p in ipairs(player.GetAll()) do if p:SteamID64()==steam then return p end end
end
local function nameOf(steam)
    local p=online(steam)
    if IsValid(p) then return p:Nick() end
    local row=sql.Query("SELECT name FROM astwarn_warnings WHERE steam="..q(steam).." ORDER BY id DESC LIMIT 1")
    return row and row[1].name or steam
end
local function length(minutes)
    if minutes==0 then return "permanently" end
    if minutes%1440==0 then return "for "..(minutes/1440).." day"..(minutes==1440 and "" or "s") end
    if minutes%60==0 then return "for "..(minutes/60).." hour"..(minutes==60 and "" or "s") end
    return "for "..minutes.." minutes"
end
-- Ban through the admin mod: Aster, then ULib, then Garry's Mod's own banid.
local function ban(steam,minutes,reason)
    if Aster and Aster.Ban then return Aster.Ban(steam,minutes,reason,"Aster Warning") end
    local id=util.SteamIDFrom64(steam)
    if ULib and ULib.addBan then return ULib.addBan(id,minutes,reason,nameOf(steam),"Aster Warning") end
    game.ConsoleCommand("banid "..minutes.." "..id.."\n")
    game.ConsoleCommand("writeid\n")
    local p=online(steam)
    if IsValid(p) then p:Kick(reason) end
end

-- Add a warning. admin may be nil (console). Runs the automatic step for the new count.
-- Other addons can use it too: AstWarn.Add(admin, steamID64, reason)
function W.Add(admin,steam,reason)
    local by=IsValid(admin) and admin:Nick() or "(Console)"
    local name=nameOf(steam)
    sql.Query("INSERT INTO astwarn_warnings (steam,name,admin,admin_steam,reason,time) VALUES ("..q(steam)..","..
        q(name)..","..q(by)..","..q(IsValid(admin) and admin:SteamID64() or "")..","..q(reason)..","..os.time()..")")
    local count=W.Count(steam)
    hook.Run("AstWarn.Warned",steam,name,admin,reason,count)
    local target=online(steam)
    if IsValid(target) then
        chat(target,"You were warned by "..by..": "..reason.." (warning "..count..")")
        chat(target,"Type !warns to see your warnings.")
    end
    for _,step in ipairs(W.Config().steps) do
        if step.count==count then
            local why="Reached "..count.." warnings"
            if step.action=="kick" then
                if IsValid(target) then target:Kick("Kicked by Aster Warning: "..why) end
                chat(player.GetAll(),name.." reached "..count.." warnings and was kicked.")
            else
                ban(steam,step.minutes,why)
                chat(player.GetAll(),name.." reached "..count.." warnings and was banned "..length(step.minutes)..".")
            end
        end
    end
    return count
end

---------------------------------------------------------------- saved reasons
-- With Aster: Aster's reasons tagged "warn" (edited in the Aster menu, Settings, Reasons).
-- Without Aster: AstWarn's own list (data/astwarn/reasons.json), plus ULX's ban reasons if ULX runs.
local REASONS="astwarn/reasons.json"
function W.AsterReasons() return Aster~=nil and Aster.GetReasons~=nil end
local function ownReasons()
    local list=util.JSONToTable(file.Read(REASONS,"DATA") or "") or {}
    local out={}
    for _,v in ipairs(list) do if isstring(v) then out[#out+1]=v end end
    return out
end
function W.Reasons()
    if W.AsterReasons() then return Aster.GetReasons("warn") end
    local out,seen={},{}
    for _,source in ipairs({ownReasons(),ulx and ulx.common_kick_reasons or {}}) do
        for _,v in ipairs(source) do
            if isstring(v) and not seen[v:lower()] then seen[v:lower()]=true out[#out+1]=v end
        end
    end
    table.sort(out,function(a,b) return a:lower()<b:lower() end)
    return out
end
local presets=include("astwarn/presets.lua")
local function presetTexts()
    local out={}
    for _,v in ipairs(presets.entries(presets.current())) do if v.warn then out[#out+1]=v.text end end
    return out
end
-- First start without Aster (no reasons file yet): fill in ready-made warning reasons for the gamemode.
hook.Add("Initialize","AstWarn.Reasons",function()
    if not W.AsterReasons() and not file.Exists(REASONS,"DATA") then
        file.Write(REASONS,util.TableToJSON(presetTexts(),true))
    end
end)
local function changeReason(p,op,text)
    -- With Aster the reasons are edited in the Aster menu only.
    if W.AsterReasons() or not W.Can(p,"Aster Warning Reasons") then return end
    if op=="preset" then
        local list,have=ownReasons(),{}
        for _,v in ipairs(list) do have[v:lower()]=true end
        for _,v in ipairs(presetTexts()) do if not have[v:lower()] then list[#list+1]=v end end
        return file.Write(REASONS,util.TableToJSON(list,true))
    end
    text=string.Trim(text):gsub("%s+"," "):sub(1,100)
    if text=="" then return end
    local list=ownReasons()
    local found
    for i,v in ipairs(list) do if v:lower()==text:lower() then found=i end end
    if op=="add" and not found and #list<200 then list[#list+1]=text
    elseif op=="remove" and found then table.remove(list,found)
    else return end
    file.Write(REASONS,util.TableToJSON(list,true))
end
local function sendReasons(target)
    net.Start("astwarn_reasons")
    net.WriteTable(W.Reasons())
    if target then net.Send(target) else net.Broadcast() end
end
util.AddNetworkString("astwarn_reasons")
hook.Add("Aster.ReasonsChanged","AstWarn",function() sendReasons() end)

---------------------------------------------------------------- window
function W.Open(p)
    sendReasons(p)
    net.Start("astwarn_open")
    net.WriteBool(W.Can(p,"Aster Warning Warn"))
    net.WriteBool(W.Can(p,"Aster Warning Remove"))
    net.WriteBool(W.Can(p,"Aster Warning Settings"))
    net.WriteBool(not W.AsterReasons() and W.Can(p,"Aster Warning Reasons"))
    net.WriteBool(W.AsterReasons() and W.Can(p,"Aster Warning Settings"))
    local preset=presets.current()
    net.WriteString(preset and preset.title or "")
    net.Send(p)
end
local function send(p,kind,steam,data,message)
    net.Start("astwarn_data")
    net.WriteString(kind)
    net.WriteString(steam)
    net.WriteTable(data)
    net.WriteString(message or "")
    net.Send(p)
end
-- Single player: the host owns the game, so it may also remove its own warnings.
local function api_host(p) return game.SinglePlayer() or (not game.IsDedicated() and p:IsListenServerHost()) end
local wait=setmetatable({},{__mode="k"})
net.Receive("astwarn_data",function(_,p)
    if not IsValid(p) or (wait[p] or 0)>CurTime() then return end
    wait[p]=CurTime()+0.25
    local op,steam,text=net.ReadString(),net.ReadString(),net.ReadString()
    if op=="addreason" or op=="removereason" or op=="presetreasons" then
        changeReason(p,op=="addreason" and "add" or op=="presetreasons" and "preset" or "remove",text)
        return sendReasons(p)
    end
    if op=="config" or op=="saveconfig" then
        if not W.Can(p,"Aster Warning Settings") then return end
        local message
        if op=="saveconfig" then
            local c=#text<=20000 and util.JSONToTable(text) or {}
            local steps={}
            for i,s in ipairs(istable(c.steps) and c.steps or {}) do
                if i>20 then break end
                if istable(s) then steps[#steps+1]={count=tonumber(s.count),action=s.action,minutes=tonumber(s.minutes)} end
            end
            file.Write(CONFIG,util.TableToJSON({expireDays=tonumber(c.expireDays) or 0,steps=steps},true))
            -- Read back through W.Config so only clean values stay in the file.
            file.Write(CONFIG,util.TableToJSON(W.Config(),true))
            message="Saved."
        end
        return send(p,"config","",W.Config(),message)
    end
    local staff=W.Can(p,"Aster Warning Warn")
    -- Anyone may read their own warnings; staff may read anyone's.
    if not (#steam==17 and steam:match("^%d+$")) or steam~=p:SteamID64() and not staff then steam=p:SteamID64() end
    local message
    if op=="add" then
        local reason=string.Trim(text):sub(1,140)
        local target=online(steam)
        if not staff then return
        elseif steam==p:SteamID64() then message="You cannot warn yourself."
        elseif reason=="" then message="Type a reason first."
        elseif not W.Can(p,"Aster Warning Warn",target,steam) then message="You cannot warn this player."
        else
            message="Warning added. Active warnings: "..W.Add(p,steam,reason)
        end
    elseif op=="remove" then
        local id=tonumber(text)
        id=id and id>=1 and id<2^31 and math.floor(id) or nil
        if id and steam==p:SteamID64() and not api_host(p) then
            message="You cannot remove your own warnings."
        elseif id and W.Can(p,"Aster Warning Remove",online(steam),steam) then
            sql.Query("UPDATE astwarn_warnings SET removed=1 WHERE id="..id.." AND steam="..q(steam))
            hook.Run("AstWarn.Removed",steam,id,p)
            message="Warning removed."
        end
    end
    send(p,"list",steam,{name=nameOf(steam),warnings=W.List(steam)},message)
end)

---------------------------------------------------------------- chat and console
-- !warns opens the window. !warn <name> <reason> warns quickly.
local function findPlayer(text)
    text=text:lower()
    local found
    for _,p in ipairs(player.GetAll()) do
        if p:SteamID64()==text or p:SteamID():lower()==text then return p end
        if p:Nick():lower():find(text,1,true) then
            if found then return nil,"More than one player matches \""..text.."\"." end
            found=p
        end
    end
    if not found then return nil,"No player matches \""..text.."\"." end
    return found
end
local function command(p,line)
    local name,rest=line:match("^(%S+)%s*(.*)$")
    name=(name or ""):lower()
    if name~="warn" and name~="warns" and name~="astwarn" then return false end
    -- Everyone: !warn or !warns opens the window (players only see their own warnings).
    -- Staff can also warn straight from chat: !warn <player> <reason>
    -- A name with spaces goes in quotes: !warn "Big Bob" spamming
    local who,reason=rest:match('^"([^"]+)"%s+(.+)$')
    if not who then who,reason=rest:match("^(%S+)%s+(.+)$") end
    if name~="warn" or not who or not W.Can(p,"Aster Warning Warn") then W.Open(p) return true end
    local target,err=findPlayer(who)
    if not target then chat(p,err) return true end
    if target==p then chat(p,"You cannot warn yourself.") return true end
    if not W.Can(p,"Aster Warning Warn",target,target:SteamID64()) then chat(p,"You cannot warn this player.") return true end
    local count=W.Add(p,target:SteamID64(),string.Trim(reason):sub(1,140))
    chat(p,"You warned "..target:Nick()..". Active warnings: "..count)
    return true
end
hook.Add("PlayerSay","AstWarn",function(p,text)
    local first=text:sub(1,1)
    if (first=="!" or first=="/") and command(p,string.Trim(text:sub(2))) then return "" end
end)
concommand.Add("astwarn",function(p,_,_,line)
    if IsValid(p) then command(p,"warns") return end
    -- Server console: astwarn <SteamID64 or STEAM_0:X:Y> <reason>
    local who,reason=(line or ""):match("^(%S+)%s+(.+)$")
    if who and who:upper():match("^STEAM_%d:%d:%d+$") then who=util.SteamIDTo64(who:upper()) end
    if not who or not who:match("^%d+$") or #who~=17 then return MsgN("[Aster Warning] Use: astwarn <SteamID> <reason>") end
    MsgN("[Aster Warning] Warned. Active warnings: "..W.Add(nil,who,string.Trim(reason):sub(1,140)))
end)
