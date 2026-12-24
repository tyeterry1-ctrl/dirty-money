-- The controller, for every prompt of Dirty Money. The same file is in each of its mods: require("controller") comes first.
-- It looks at what is on the screen: a prompt like "[E] Take" makes X press E, and says "[X] Take" once a controller is in use.
-- Fixed: E = X, Q and Backspace = B, Y and Enter = A, X = Y, left and right = the d-pad.
-- With a person in front (hand over, pay, talk...) E = A and Y = d-pad up: X is also the game's punch, and that cannot be kept from the game, A and the d-pad can.
-- One more key on the screen = d-pad up. Several = a list: d-pad left and right choose, A picks.
-- Both sticks held in for 1.5 s: the test key when no job runs, else the job is called off, like U. A short press is the game's Focus. View is the map, so not that one. Typing a name still needs the keyboard.
-- LB and RB held in for 1.5 s: back to the checkpoint, like Alt+R (vh.pad_restart, once for each time they are held)
local FIX={E="x",Q="b",Y="a",Enter="a",Backspace="b",X="y",["Left / Right"]="lr"}
local KEY={Enter="RETURN",Backspace="BACK"}
local NAME={xbox={a="A",b="B",x="X",y="Y"},playstation={a="Cross",b="Circle",x="Square",y="Triangle"}}
local BUTTONS={"a","b","x","y","up","down","left","right","back","start","lb","rb","ls","rs"}
local pressed,down,write,notify,readPad=vh.key_pressed,vh.key_down,vh.draw.text,vh.notify,vh.pad
local on,names,held=false,NAME.xbox,{} -- on: the controller was used last
local now,seen={},{} -- the keys on the screen: in this frame, in the last one
local fire,hold,sel,list={},false,nil,{}
local skip,skipped,typing,typed=false,false,false,false
local again,since -- the d-pad held down on an amount
local step=0
local PEOPLE={"%[E%] Hand over","%[E%] Pay ","%[E%] Bribe","%[E%] Talk to","%[E%] Show the tow order","%[E%] Collect the","%[E%] Take the keys","%[E%] Take the money","%[E%] Steal the tow order","%[E%] Steal the high-vis"}
local man=false -- such a prompt is on the screen
local function button(k) return man and (k=="E" and "a" or k=="Y" and "up") or FIX[k] end
local sticks,own=false,false -- both are in; a job ran when they went in, so holding them is about that one
local bump,redo=false,false
local function known(k) return FIX[k] or #k==1 and k:find("^[A-Z0-9]$") end
vh.on_key(function(k,d)
    local n=tonumber(k) or type(k)=="string" and k:match("^0[xX]%x+$") and tonumber(k)
    if d and not (n and n>=0xC3 and n<=0xDA) then on=false end
end)
vh.on_frame(function()
    seen,now,skipped,skip,typed,typing=now,{},skip,false,typing,false
    fire,hold,step,redo={},false,0,false
    local p=readPad()
    if not p then on,held,sticks,bump=false,{},false,false return end
    local hit,first={},not on -- the first press after the keyboard only changes what the prompts say, where there are several
    for _,b in ipairs(BUTTONS) do hit[b]=p[b] and not held[b] held[b]=p[b] if hit[b] then on=true end end
    if math.max(math.abs(p.lx or 0),math.abs(p.ly or 0),math.abs(p.rx or 0),math.abs(p.ry or 0),p.lt or 0,p.rt or 0)>0.5 then on=true end
    names=p.kind=="playstation" and NAME.playstation or NAME.xbox
    list={} for _,k in ipairs(seen) do if not FIX[k] then list[#list+1]=k end end
    man=seen.person==true and not seen.Enter and (#list==0 or #list==1 and not seen.Y)
    if not on then return end
    local both=p.ls==true and p.rs==true
    if both and not sticks then sticks,own=vh.ticks(),vh.pad_busy and vh.pad_busy() or false elseif not both then sticks=false end
    if both then hold=own if not own and sticks~=0 and vh.ticks()-sticks>1500 then fire.DELETE,sticks=true,0 end return end -- a short press is the game's own Focus
    if not (p.lb==true and p.rb==true) then bump=false elseif not bump then bump=vh.ticks() elseif bump~=0 and vh.ticks()-bump>1500 then bump,redo=0,true end
    if skipped then return end
    local block=typed
    for k,b in pairs(FIX) do
        b=button(k)
        if seen[k] then
            if b=="lr" then block=true if hit.left then fire.LEFT=true elseif hit.right then fire.RIGHT=true end
            else if b~="x" and b~="y" then block=true end if hit[b] then fire[KEY[k] or k]=true end end
        end
    end
    if typed then -- an amount: up and down 1,000, left and right 100, ten times as much when held
        local d=p.up and 1000 or p.down and -1000 or p.right and 100 or p.left and -100 or 0
        if d==0 then again,since=nil,nil
        elseif not since then since,again,step=vh.ticks(),vh.ticks()+400,d
        elseif vh.ticks()>=again then again=vh.ticks()+90 step=vh.ticks()-since>2000 and d*10 or d end
    elseif #list==1 then block=true if hit.up then fire[list[1]]=true end
    elseif #list>1 then
        block=true
        local at=1 for i,k in ipairs(list) do if k==sel then at=i end end
        if hit.right then at=at%#list+1 elseif hit.left then at=(at-2)%#list+1 end
        sel=list[at]
        if hit.a and not first then fire[sel]=true end
    end
    if block then vh.block_input("pad") end
end)
function vh.key_pressed(k,...) return pressed(k,...) or fire[k]==true end
function vh.key_down(k,...) return down(k,...) or k=="U" and hold end
function vh.draw.text(s,...)
    if type(s)~="string" or skip or not s:find("[",1,true) then return write(s,...) end
    for k in s:gmatch("%[([^%]]+)%]") do if known(k) and not now[k] then now[k]=true now[#now+1]=k end end
    if vh.game_ui and now.E and s:find("%$%d*_") then now.person=true end
    if now.E and not now.person then for _,t in ipairs(PEOPLE) do if s:find(t) then now.person=true break end end end
    if on then
        if typed then s=s:gsub("%[R%] Erase%s*",""):gsub("_   ","_   [D-pad] Change   ",1) end
        local many=#list>1 and not typed
        s=s:gsub("%[([A-Z0-9])%] ([^%[]*)",function(k,t)
            if FIX[k] then return end
            if typed then return end if not many then return "[D-pad up] "..t end
            local a,b=t:match("^(.-)(%s*)$") return (k==sel and "> "..a.." <" or a)..b
        end)
        if many then s=s:gsub("%[Q%] Close","[A] Pick   [Q] Close") end
        s=s:gsub("%[([^%]]+)%]",function(k)
            if k=="A" and many then return "["..names.a.."]" end
            local b=button(k) if b=="lr" then return "[D-pad]" elseif b=="up" then return "[D-pad up]" end return b and "["..names[b].."]" or nil
        end)
    end
    return write(s,...)
end
function vh.notify(s,...) if on and type(s)=="string" then s=s:gsub("Hold U",function() return "Hold both sticks in" end):gsub("Alt%+R",function() return names==NAME.playstation and "Holding L1 and R1" or "Holding LB and RB" end) end return notify(s,...) end
-- For the amounts that are typed: the digits, changed with the d-pad. Call it every frame the amount is on the screen
function vh.pad_amount(s)
    typing=true
    if step==0 then return s end
    local n=math.max(0,(tonumber(s) or 0)+step) step=0
    return n>0 and ("%d"):format(n) or ""
end
function vh.pad_skip() skip=true end -- this window reads the controller itself
function vh.pad_on() return on end
function vh.pad_restart() return redo end
return true
