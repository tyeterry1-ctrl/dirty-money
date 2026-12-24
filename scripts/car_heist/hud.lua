-- The game's own HUD for Dirty Money: objective line, button prompts, info box and messages instead of drawn boxes.
-- The same file is in heists and dirty_money. require it right after controller.lua. Without vh.hud (an older ViceHook) U.native is false and
-- everything is drawn as before: box, text and old only draw then.
-- Say every frame what has to be there; what is not said again goes away. "[E] Take the money" becomes a prompt, and picking it counts as a press of E.
-- Not vh.hud.hint: it darkens the whole screen.
local H=vh.hud
local U={native=type(H)=="table" and type(H.choices)=="function" and type(H.tip)=="function" and type(H.objective)=="function"}
local write,rect=vh.draw.text,vh.draw.rect
local function trim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
local function pieces(s,out) -- "a   |   b   c" are three things to know
    out=out or {}
    for p in (s:gsub("%s%s%s+","|").."|"):gmatch("([^|]*)|") do p=trim(p):gsub("%s%s+/%s%s+",", ") if p~="" then out[#out+1]=p end end
    return out
end
-- The keys in a text, in order, and what else it says
function U.parse(s)
    local keys,rest={}, s:match("^([^%[]*)") or ""
    for k,t in s:gmatch("%[([^%]]+)%]([^%[]*)") do
        local label,more=t:match("^([^|]*)|(.*)$") label=label or t
        keys[#keys+1]={key=k,label=table.concat(pieces(label),", ")}
        if more then rest=rest.."|"..more end
    end
    return keys,pieces(rest)
end
-- An objective marker is named after the place, person or car it is on, never after what to do: "Go to the lockup" is "Lockup".
-- Its name is our own text label, which follows the objective line. A line without a place ("Lose the police") leaves the name as it was.
local LABEL
local said
local NAMES={["Deliver the van"]="Drop-off",["Bring the boat back"]="Drop-off",["Drop off the crew"]="Drop-off",["Drive the supplies home"]="Your business",["Hide the explosives"]="Hiding place",
    ["Steal the keys from behind"]="Guard",["Take him down"]="Guard",["Get your bag back"]="Your bag",["Go and collect the debt"]="Debtor",["They're coming"]="Enemies",["Finish them off"]="Enemies",["Deal with the crew"]="Enemies",["Lose them"]="Enemies"}
local VERBS={"Go and get ","Go to ","Get to ","Get back in ","Get back to ","Get in ","Get into ","Drive to ","Drive between ","Park by ","Pick up ","Talk to ","Look at ","Look for ","Raid at ",
    "Meet ","Find ","Steal ","Take ","Join ","Stop ","Follow ","Destroy ","Bribe ","Cut ","Pay ","Guard ","Catch ","Get "}
local function target(s) -- the words that say where or what, without the article
    for _,no in ipairs({"^Get out","^Get off","^Get away","^Get through","^Stop to "}) do if s:find(no) then return end end
    local to=s:match("^Take .- to (.+)$") or s:match("^Bring .- to (.+)$") or s:match("^Deliver .- to (.+)$") or s:match("^Drive the .- to (.+)$")
    for _,v in ipairs(VERBS) do if not to and s:sub(1,#v)==v then to=s:sub(#v+1) end end
    if not to then return end
    to=to:gsub(",.*$",""):gsub("^the ",""):gsub("^an? ",""):gsub("^any ","")
    return to~="" and to or nil
end
function U.place(s)
    if NAMES[s] then return NAMES[s] end
    if s:find(" left$") or s:find("^Next wave") then return "Enemies" end
    if s:find("^Drop %d") then return "Drop-off" end
    local to=target(s) if not to or s:find("^Deliver ") and not s:find("^Deliver .- to ") then return s:find("^Deliver ") and "Drop-off" or nil end
    return to:sub(1,1):upper()..to:sub(2)
end
-- The words of the objective line in the game's own colours, as its missions write them: "Go to the ~o~bank~s~", enemies in ~e~
local WORDS={["Drive the supplies home"]="home",["Steal the keys from behind"]="keys",["Get your bag back"]="bag",["Go and collect the debt"]="debt",["Deal with the crew"]="crew"}
function U.colour(s)
    if s:find("~") then return s end
    local bad=s=="Deal with the crew" and "crew" or s:match("^%d+ (.+) left$")
    local to=bad or WORDS[s] or not NAMES[s] and (target(s) or s:match("^Load the (.+)$"))
    if not to then return s end
    to=to:gsub("^back of the ",""):gsub("^your ",""):gsub(" from .*$",""):gsub(" at .*$",""):gsub("%s+back%s*$",""):gsub(" first$",""):gsub("^.*'s ","") if to=="them" then return s end
    local from=1 local i,j repeat local a,b=s:find(to,from,true) if a then i,j,from=a,b,a+1 end until not a -- where it is said last
    return i and to~="" and s:sub(1,i-1)..(bad and "~e~" or "~o~")..to.."~s~"..s:sub(j+1) or s
end
local function tell(s) if LABEL and s~=said then said=s pcall(vh.text_label,LABEL,s:sub(1,200)) end end
function U.mark(id) if LABEL and id and id~=0 then pcall(vh.marker_name,id,LABEL) end return id end
function U.markers(label)
    if type(vh.text_label)~="function" then return end
    LABEL=label tell("Dirty Money")
    for _,n in ipairs({"marker_add","marker_add_for"}) do local make=vh[n] vh[n]=function(at,style) local id=make(at,style) return style=="objective" and U.mark(id) or id end end
end
local function name(goal) local n=U.place(goal) if n then tell(n) end end
local function goalText(s) local p=pieces(s)[1] return p and p:gsub("%s+%d+%%$","") end
function U.box(...) if not U.native then rect(...) end end
function U.old(...) if not U.native then write(...) end end -- only worth showing the old way
if not U.native then
    function U.text(s,...) write(s,...) end
    U.title=U.text
    function U.goal(s) local g=goalText(s) if g then name(g) end end
    function U.extra() end U.bar,U.status,U.ask,U.talk=U.extra,U.extra,U.extra,U.extra
    return U
end
local native=vh.native
vh.game_ui=true -- for controller.lua: E is A here, as in the prompts
local want,shown,fired={keys={},info={}},{},{}
local firedAt,rawAt,frames,page,held={},{},0,0,{}
local clock,moved,was
local SLOTS={"a","b","x","y"} -- as vh.hud.choices puts them
local function clean(s,x,y,size,al) write(s,x+0.0012,y+0.002,size,0x000000B0,al) write(s,x,y,size,0xFFFFFFFF,al) end
local function add(list) for _,p in ipairs(list) do want.info[#want.info+1]=p end end
function U.text(s) -- part of a panel: its keys and what it says
    if s:find("%$%d*_") then want.amount=s return end -- typing an amount, see controller.lua
    local keys,info=U.parse(s)
    for _,k in ipairs(keys) do want.keys[#want.keys+1]=k end add(info)
end
function U.title(s) local keys,info=U.parse(s) for _,k in ipairs(keys) do want.keys[#want.keys+1]=k end want.title=table.concat(info,", ") end
function U.talk(s) want.talk=s end -- what a person says
local function extra(s) want.extra=want.extra and want.extra.."   "..s or s end
U.extra=extra
function U.goal(s)
    local g=goalText(s) if not g then return end
    local p=pieces(s) local n=p[1]:match("(%d+)%%$") if n then want.bar=want.bar or tonumber(n)/100 end
    want.goal=g name(g) if p[2] then extra(table.concat(p,"   ",2)) end
end
function U.bar(v,colour) want.bar,want.colour=v,colour end
function U.status(s,ms) want.status,want.ms=s,ms end -- shown for a moment (6 s, or ms) when it changes
function U.ask(s) -- the prompt of a job. Without a key it is what to do first, or how far something is
    if s:find("%$%d*_") then want.amount=s return end
    local keys,info=U.parse(s)
    if keys[1] then for _,k in ipairs(keys) do want.keys[#want.keys+1]=k end add(info) return end
    local head,n=s:match("^(.-)%s+(%d+)%%$")
    if n then want.goal,want.bar,want.colour,want.extra=head,tonumber(n)/100,nil,nil else want.goal=table.concat(info,", ") end
end
-- At most four at once: Q is always B, the rest A, X and Y in order. More than fit: Y goes on to the others
function U.layout(keys,at)
    local back,rest=nil,{}
    for _,k in ipairs(keys) do if k.key=="Q" and not back then back=k else rest[#rest+1]=k end end
    if not back and #rest<=1 then return rest end
    local room=back and 3 or 4
    if #rest>room then
        local per=room-1 local n=math.ceil(#rest/per) local from=(at%n)*per
        local part={} for i=from+1,math.min(#rest,from+per) do part[#part+1]=rest[i] end
        part[#part+1]={more=true,label="More"} rest=part
    end
    if not back then return rest end
    if #rest==0 then return {back} end
    table.insert(rest,2,back) return rest
end
local function clear(kind) if shown[kind] then pcall(H.clear,shown[kind],kind) shown[kind]=nil end end
local function fire(k)
    if not k then return end
    if k.more then page=page+1 return end
    local t=vh.ticks()
    if t-(firedAt[k.key] or -9999)<250 or t-(rawAt[k.key] or -9999)<250 then return end
    fired[k.key],firedAt[k.key]=true,t
end
local pressed=vh.key_pressed
function vh.key_pressed(k,...)
    if fired[k] then return true end
    if not pressed(k,...) then return false end
    local t=vh.ticks() if t-(firedAt[k] or -9999)<250 then return false end -- the same press, which the prompt has had already
    rawAt[k]=t return true
end
-- Asking for the phone makes ViceHook hook the game's picture, which freezes the game when Steam's overlay is in it.
-- So nobody asks until HardmodeScreen has said the overlay is not there ("0", every second).
local clear_of_steam=false
vh.on("hardmode:screen",function(_,v) clear_of_steam=tonumber(v)==0 end)
local function phone() return clear_of_steam and vh.phone and vh.phone.is_open and vh.phone.is_open()==true end
local function driving() local me=native("PLAYER::PLAYER_PED_ID") return me and native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true end
vh.on_frame(function()
    local w,t=want,vh.ticks()
    want,fired,frames={keys={},info={}},{},frames+1
    local g=vh.game_time and vh.game_time() -- it stands still on the pause map: leave everything as it is
    if g and g~=clock then clock,moved=g,t end
    if g and t-(moved or t)>150 then was=true return end
    if was then was=nil return end -- back: nothing has been said again yet
    local away=phone()
    -- what to do. Never over one of the game's own: then it is tried again a second later
    local goal=w.goal and w.goal~="" and U.colour(w.goal) or nil
    if not goal then
        if shown.goal then if H.objective_text()==shown.goal then H.objective_clear() end shown.goal=nil end
    elseif goal~=shown.goal or t>=(shown.look or 0) then
        if goal~=shown.goal or H.objective_text()~=goal then H.objective(goal:sub(1,250)) end
        shown.goal,shown.look=goal,t+1000
    end
    -- the prompts: the game's own on a controller. On the keyboard the game can show another key than ours (Space for E, 2026-12-24),
    -- so there each is written out, in the same corner. The same in a car, where X does it, see controller.lua
    local keys=not away and w.keys or {}
    if keys[1] and (driving() or not vh.pad_on()) then
        for i,k in ipairs(keys) do clean("["..k.key.."]  "..k.label,0.965,0.935-0.036*(#keys-i),0.022,2) end
        keys={}
    end
    local all={} for i,k in ipairs(keys) do all[i]=k.key end all=table.concat(all,"|")
    if all~=shown.all then shown.all,page=all,0 end
    local list=U.layout(keys,page)
    local sig={} for i,k in ipairs(list) do sig[i]=(k.key or "+")..k.label end sig=table.concat(sig,"|")
    local new=sig~=shown.sig
    if new then
        clear("choices") shown.sig,shown.list=sig,list
        if list[1] then local labels={} for i,k in ipairs(list) do labels[i]=k.label:sub(1,120) end shown.choices=H.choices(labels) end
    end
    local pad=vh.pad() or {}
    local hit for i,b in ipairs(SLOTS) do if pad[b] and not held[b] then hit=hit or i end held[b]=pad[b] end
    if shown.choices then
        if #shown.list>1 then vh.block_input("pad") end -- these buttons do nothing else now
        if not new then fire(shown.list[H.chosen(shown.choices) or hit or 0]) end -- nobody has seen new ones yet
    end
    -- what there is to know, on the left
    local info=w.title and (#w.info>0 and w.title.."  -  "..table.concat(w.info,", ") or w.title) or w.info[1] and table.concat(w.info,", ") or nil
    if not info and w.status then
        if w.status~=shown.status then shown.status,shown.till=w.status,t+(w.ms or 6000) end
        if t<(shown.till or 0) then info=w.status end
    elseif not w.status then shown.status=nil end
    if away then info=nil end
    if info~=shown.info and (not info or not shown.info or t-(shown.since or 0)>700) or info and t-(shown.since or 0)>55000 then
        clear("tip") shown.info,shown.since=info,t
        if info then shown.tip=H.tip(info:sub(1,250),60) end
    end
    if w.talk~=shown.talk then clear("subtitle") shown.talk=w.talk if w.talk then shown.subtitle=H.subtitle(w.talk:sub(1,500),20) end end
    -- drawn, as the game has nothing of its own for it, but without a box
    if w.extra then clean(w.extra,0.5,0.905,0.022,1) end
    if w.bar then rect(0.44,0.940,0.12,0.006,0x00000090) rect(0.44,0.940,0.12*math.max(0,math.min(1,w.bar)),0.006,w.colour or 0xFFFFFFFF) end
    if w.amount then clean(w.amount,0.5,0.872,0.024,1) end
end)
local notify=vh.notify
function vh.notify(s,...)
    if type(s)~="string" or s=="" or #s>250 or s:find("%c") then return notify(s,...) end
    local ok,id=pcall(H.toast,s,math.max(4,math.min(9,#s*0.075)))
    if not ok or not id then return notify(s,...) end
    vh.log("Note: "..s)
end
vh.on_unload(function() clear("choices") clear("tip") clear("subtitle") if shown.goal and H.objective_text()==shown.goal then H.objective_clear() end end)
return U
