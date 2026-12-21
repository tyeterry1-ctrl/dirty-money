-- The Sunset Holdings app on the phone's own screen (512 x 1024). Needs ViceHook 0.26; older ones keep the old panel.
-- c: home() -> totals and rows, shops() -> listings, pin(i), release(i), slot(), pinShop(s), busy(), dollars, note
return function(c)
    local P={}
    local api=vh.phone
    if type(api)~="table" or type(api.show)~="function" or type(api.selected_app)~="function" or type(vh.layer_begin)~="function" then return nil end
    local dollars=c.dollars
    local app,layer,last,shown=0,nil,nil,false
    local screen,row,top,armed,ask=nil,1,1,false,nil
    local held={}
    -- Read only when opening the app. Keep the current list stable during navigation.
    local update
    local function releaseNotice()
        local tag=(vh.read_file("update.txt") or ""):match("^%d+%s+(%d+%.%d+%.%d+)%s*$")
        if not tag or #tag>17 then return end
        local current=(vh.read_file("manifest.ini") or ""):match("version%s*=%s*(%d+%.%d+%.%d+)")
        if not current then return end
        local installed=current:gmatch("%d+")
        for n in tag:gmatch("%d+") do
            local a,b=tonumber(n),tonumber(installed())
            if a>b then return tag end
            if a<b then return end
        end
    end
    local INK,SOFT,WHITE,PINK,LINE,PAPER,RED=0x21143AFF,0x73668AFF,0xFFFFFFFF,0xC2267FFF,0xEAE2F1FF,0xF8F4FBFF,0xC9351EFF
    local function box(x,y,w,h,colour,r) vh.draw.gradient(x,y,w,h,colour,colour,false,r or 0.018) end
    local function fit(s,n) return utf8.len(s) and utf8.len(s)>n and s:sub(1,(utf8.offset(s,n) or n+1)-1).."..." or s end
    local function open(name) screen,row,top,ask=name,1,1,nil end
    local function close()
        screen,ask,last=nil,nil,nil
        if shown then api.hide() shown=false end
    end
    P.close=close
    function P.active() return screen~=nil end
    -- Rows from the mod: a press runs one, opens a gang, or asks first
    local function add(out,list)
        for _,s in ipairs(list) do
            out[#out+1]={title=s.title,sub=s.sub,right=s.right,red=s.red,go=s.gang and function() P.gang=s.gang open("gang") end
                or s.page and function() if s.page=="stashes" then P.stashes=c.stashes() end open(s.page) end
                or s.ask and function() ask={text=s.ask.text,detail=s.ask.detail,yes=s.ask.yes,red=not s.ask.calm,run=s.go} end or s.go}
        end
    end
    local function items()
        local h=c.home()
        local out={}
        if screen=="home" then
            local g=c.goal and c.goal()
            if g then out[1]={title=g.title,sub=g.sub,right=g.right,dot=0x78C850FF,go=function() open("goals") end} end
            if update then
                out[#out+1]={title="Dirty Money update",sub="Available on GitHub",right="v"..update,dot=PINK,
                    go=function() c.note("Dirty Money v"..update.."  |  github.com/tyeterry1-ctrl/dirty-money/releases/latest") end}
            end
            for i,p in ipairs(h.rows) do out[#out+1]={title=p.name,sub=p.role,right=dollars(p.balance),dot=p.colour,go=function() P.place=p.id open("place") end} end
            if h.slot then out[#out+1]={title="Buy another slot",sub="Own up to "..(h.slots+1).." places",right=dollars(h.slot),dot=0xD9A520FF,
                go=function() ask={text="Buy a property slot?",detail=dollars(h.slot).." from BuckMe, or bag and wallet",yes="Buy",run=c.slot} end} end
            if c.gangs then out[#out+1]={title="Gangs",sub="Reputation, jobs and heat",right=">",dot=0xE0388FFF,go=function() open("gangs") end} end
            out[#out+1]={title="Find a property",sub="Businesses and luxury homes",right=">",dot=PINK,go=function() open("shops") end}
            out[#out+1]={title="Stash houses",sub="Safe places to drop your cash",right=">",dot=0xFF6168FF,go=function() P.stashes=c.stashes() open("stashes") end}
            out[#out+1]={title="Settings",sub="Map, payments, sounds and resets",right=">",dot=0x5A1FA6FF,go=function() open("settings") end}
        elseif screen=="place" then
            local at
            for i,p in ipairs(h.rows) do if p.id==P.place then at=p at.i=i end end
            if not at then open("home") return items() end
            out={{title=at.pinned and "Remove map pin" or "Show on map",sub=at.range.." away",go=function() c.pin(at.i) end}}
            add(out,c.upgrades(at.i))
            out[#out+1]={title="Release this property",sub="Frees the slot, no payout",red=true,go=function()
                    ask={text="Release "..fit(at.name,20).."?",detail="You lose "..dollars(at.balance).." for good",yes="Release",red=true,run=function() c.release(at.i,at.id,at.balance) open("home") end}
                end}
            return out,h,at
        elseif screen=="pickup" or screen=="delivery" then
            local list
            list,h.head=c.pickup(P.gang,screen=="delivery")
            add(out,list)
        elseif screen=="gangs" or screen=="gang" then
            local list
            list,h.head=c.gangs(screen=="gang" and P.gang or nil)
            add(out,list)
        elseif screen=="goals" then
            local list
            list,h.head=c.goals()
            add(out,list)
        elseif screen=="settings" then
            for _,s in ipairs(c.settings()) do out[#out+1]={title=s.title,sub=s.sub,right=s.right,red=s.red,go=s.ask and function()
                ask={text=s.ask.text,detail=s.ask.detail,yes=s.ask.yes,red=true,run=s.go} end or s.go} end
        elseif screen=="shops" or screen=="stashes" then
            for _,s in ipairs(screen=="shops" and c.shops() or P.stashes) do out[#out+1]={title=s.name,sub=s.info,right=s.owned and "Owned" or dollars(s.price),dot=s.colour,
                go=function() if screen=="shops" then P.shop=s open("shop") else c.pinStash(s.key) end end} end
        elseif screen=="shop" then
            local s=P.shop
            h.head={title=fit(s.name,22),sub=s.info}
            if not s.owned then
                out[#out+1]={title="Buy with BuckMe",sub="Clean money pays, from anywhere",right=dollars(s.price),dot=PINK,go=function()
                    ask={text="Buy "..fit(s.name,20).."?",detail=dollars(s.price).." from BuckMe",yes="Buy",run=function() open("home") c.buyShop(s.key) end} end}
            end
            out[#out+1]={title="Show on map",sub="Go there to pay with cash or loot",go=function() c.pinShop(s.key) end}
        end
        return out,h
    end
    local function draw(list,h,at)
        local d=vh.draw
        d.rect(0,0,1,1,PAPER)
        d.gradient(0,0,1,screen=="home" and 0.335 or 0.215,0x5A1FA6FF,0xE0388FFF)
        d.text("Sunset Holdings",0.07,0.062,0.026,0xFFE2F2FF)
        if screen=="home" then
            d.text(dollars(h.total),0.07,0.098,0.066,WHITE)
            d.text("stored in your properties   |   Heat "..(h.heat or 0).." of 100",0.07,0.172,0.021,0xFFE2F2FF)
            box(0.07,0.222,0.41,0.082,0xFFFFFF26)
            box(0.52,0.222,0.41,0.082,0xFFFFFF26)
            d.text("Carrying",0.10,0.231,0.019,0xFFE2F2FF) d.text(dollars(h.carry),0.10,0.256,0.030,WHITE)
            d.text(h.held>0 and "From BuckMe" or "Slots used",0.55,0.231,0.019,0xFFE2F2FF)
            d.text(h.held>0 and dollars(h.held) or (h.used or #h.rows).." of "..h.slots,0.55,0.256,0.030,WHITE)
        elseif at then
            d.text(fit(at.name,22),0.07,0.100,0.038,WHITE)
            d.text(at.role,0.07,0.156,0.022,0xFFE2F2FF)
        else
            local set=screen=="settings"
            d.text(h.head and h.head.title or set and "Settings" or screen=="stashes" and "Stash houses" or "Find a property",0.07,0.100,0.040,WHITE)
            d.text(h.head and h.head.sub or set and "Changes save straight away" or "Pick one to pin it on the map",0.07,0.156,0.022,0xFFE2F2FF)
        end
        local y=screen=="home" and 0.358 or 0.240
        if at then
            box(0.05,y,0.90,0.150,WHITE)
            d.text("Stored here",0.10,y+0.018,0.022,SOFT)
            d.text(dollars(at.balance),0.10,y+0.044,0.052,INK)
            if at.capacity then
                d.rect(0.10,y+0.118,0.80,0.010,LINE)
                d.rect(0.10,y+0.118,0.80*math.min(1,at.balance/at.capacity),0.010,PINK)
                d.text("holds "..dollars(at.capacity),0.90,y+0.020,0.020,SOFT,2)
            end
            y=y+0.172
        end
        if screen=="home" and #h.rows==0 then
            d.text("You don't own anything yet.",0.5,y+0.012,0.024,SOFT,1)
            y=y+0.055
        end
        local room=math.floor((0.925-y)/0.094)
        if row<top then top=row elseif row>=top+room then top=row-room+1 end
        for k=top,math.min(#list,top+room-1) do
            local it=list[k]
            if k==row then box(0.035,y-0.004,0.93,0.092,PINK,0.020) end
            box(0.045,y,0.91,0.084,WHITE)
            if it.dot then d.rect(0.075,y+0.018,0.014,0.048,it.dot) end
            local x=it.dot and 0.115 or 0.085
            d.text(fit(it.title,it.right and 21 or 30),x,y+0.012,0.027,it.red and RED or INK)
            d.text(fit(it.sub,38),x,y+0.047,0.020,SOFT)
            if it.right then d.text(it.right,0.925,y+0.012,0.026,(it.right=="Owned" or it.right=="Off" or it.right=="Done" or it.right=="Later" or it.right=="Hidden") and SOFT or PINK,2) end
            y=y+0.094
        end
        if #list>room then d.text(row.." / "..#list,0.93,screen=="home" and 0.062 or 0.062,0.021,0xFFE2F2FF,2) end
        d.text("Enter  select        Backspace  back",0.5,0.950,0.020,SOFT,1)
        if ask then
            d.rect(0,0,1,1,0x000000A0)
            box(0.07,0.36,0.86,0.270,WHITE,0.026)
            d.text(fit(ask.text,30),0.5,0.388,0.031,INK,1)
            d.text(ask.detail,0.5,0.437,0.022,SOFT,1)
            local a,b=ask.red and RED or PINK,0xE6DDEEFF
            box(0.12,0.525,0.36,0.070,ask.pick~=2 and INK or b) box(0.52,0.525,0.36,0.070,ask.pick==2 and a or b)
            d.text("Cancel",0.30,0.544,0.027,ask.pick~=2 and WHITE or INK,1)
            d.text(ask.yes,0.70,0.544,0.027,ask.pick==2 and WHITE or INK,1)
        end
    end
    local names={up={"0x26"},down={"0x28"},left={"0x25"},right={"0x27"},a={"0x0D"},b={"0x08","0x1B"}}
    local function input()
        local pad,hit=vh.pad() or {},{}
        for k,keys in pairs(names) do
            local press=pad[k] and not held[k]
            held[k]=pad[k]
            for _,n in ipairs(keys) do if vh.key_pressed(n) then press=true end end
            hit[k]=press or false
        end
        return hit,pad
    end
    local function launch()
        if screen then return end
        if c.busy() then return c.note("The stash is busy. Try again in a moment.") end
        local ok,tag=pcall(releaseNotice)
        update=ok and tag or nil
        open("home")
        armed=false
        vh.after(250,function() armed=true end)
    end
    -- VISE keeps taps on its own tiles to itself, so the script that made the tile counts them.
    local taps
    vh.on("hardmode:phone:app",function(_,v)
        if type(v)~="table" or math.type(v[1])~="integer" then return end
        app=v[1]
        local n=math.type(v[2])=="integer" and v[2] or 0
        if taps and n>taps and api.is_open() then vh.log("Phone icon tapped, opening Sunset Holdings") launch() end
        taps=n
    end)
    api.selected_app() -- starts ViceHook's phone watchers
    -- The tile comes from scripts/hardmode_phone.luau. The older tile of HardmodePhone.asi still works if it is put back.
    local TILE=2598148658
    local stash,pulse=false,0
    vh.on("hardmode:phone:focus",function(_,state)
        stash=state==1
        pulse=pulse+1
        local mine=pulse
        if stash then vh.after(1500,function() if mine==pulse then stash=false end end) end
    end)
    local function stock(id)
        for _,k in ipairs(api.home_apps and api.home_apps() or {}) do if k==id then return true end end
        return false
    end
    vh.on("phone_select",function(_,v)
        if type(v)~="table" or screen then return end
        local ours=v.home and ((app~=0 and v.focused==app) or v.focused==TILE or (stash and not stock(v.focused)))
        if v.home then vh.log("Phone tile "..tostring(v.focused).." chosen"..(ours and ", opening Sunset Holdings" or "")) end
        if ours then launch() end
    end)
    local closedFor=0
    -- Called every frame. True while the app has the phone.
    local drawn,frames,logged=0,0,0
    local stick=false
    function P.frame()
        if not screen then
            if frames>0 then vh.log(("Phone app closed: %d redraws in %d frames"):format(drawn,frames)) end
            drawn,frames,logged=0,0,0
            -- Without VISE there is no icon, so O or a click of the right stick opens the app while the phone is out.
            if app==0 and api.is_open() then
                local rs=(vh.pad() or {}).rs==true
                if vh.key_pressed("O") or rs and not stick then launch() end
                stick=rs
            end
            return screen~=nil
        end
        frames=frames+1
        if frames%300==0 then vh.log(("Phone app: %d redraws in %d frames"):format(drawn,frames)) end
        if api.is_open() then closedFor=0 else
            closedFor=closedFor+1
            if closedFor>20 then close() return false end
        end
        if c.busy() then close() return false end
        vh.block_input("pad")
        for _,n in ipairs({"0x26","0x28","0x25","0x27","0x0D","0x08","0x1B"}) do vh.block_input(n) end
        local list,h,at=items()
        row=math.max(1,math.min(row,#list))
        local hit=input()
        if armed and ask then
            if hit.left or hit.right then ask.pick=ask.pick==2 and 1 or 2
            elseif hit.b then ask=nil
            elseif hit.a then
                local run=ask.pick==2 and ask.run
                ask=nil
                if run then run() end
            end
        elseif armed then
            if hit.up then row=(row-2)%#list+1
            elseif hit.down then row=row%#list+1
            elseif hit.b then
                if screen=="home" then close() return true end
                open((screen=="pickup" or screen=="delivery") and "gang" or screen=="gang" and "gangs" or screen=="shop" and "shops" or "home")
            elseif hit.a and list[row] then list[row].go() end
        end
        if not screen then return false end -- a row closed the app
        if c.busy() then close() return false end
        list,h,at=items()
        row=math.max(1,math.min(row,#list))
        -- Redrawn only when something on it changed.
        local sum={screen,row,ask and ask.text..tostring(ask.pick) or "",h.total,h.carry,h.held,h.heat or 0,h.slots,h.head and h.head.sub or ""}
        for _,it in ipairs(list) do sum[#sum+1]=it.title..it.sub..(it.right or "") end
        sum=table.concat(sum,"|")
        if sum~=last then
            local why
            layer,why=vh.layer_begin(layer)
            if not layer then c.note("The phone app could not be drawn.") vh.log("Phone app: "..tostring(why)) close() return false end
            draw(list,h,at)
            vh.layer_end()
            local ok
            ok,why=api.show(layer)
            if not ok then c.note("The phone app could not be shown.") vh.log("Phone app: "..tostring(why)) close() return false end
            drawn=drawn+1
            if logged<25 and last then
                logged=logged+1
                local i=1
                while i<=#sum and sum:byte(i)==last:byte(i) do i=i+1 end
                vh.log("Phone app redraw: "..last:sub(math.max(1,i-12),i+24).." -> "..sum:sub(math.max(1,i-12),i+24))
            end
            last,shown=sum,true
        end
        return true
    end
    return P
end
