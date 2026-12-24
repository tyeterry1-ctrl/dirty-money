local UI=require("hud")
-- Gangs: reputation, rivals, heat, ambushes, raids, protection, payback, business upgrades and supplies.
-- Everything lives in data.world, so a save without it works as before. Each feature has its own switch.
-- c: get, copy, commit, pay(d,cost,text), busy(), note, dollars, places (pickup points), turf(p,list), name(i), close()
return function(c)
    local G={}
    local native,note,dollars=vh.native,c.note,c.dollars
    local random,floor=math.random,math.floor
    -- The order decides whose turf a place is on, so new gangs would move everyone's.
    local gangs={{"guardia","Guardia"},{"polillanegra","Polilla Negra"},{"m7mara","M7 Mara"},{"san4san","San 4 San"},
        {"kingfishers","Kingfishers"},{"koltandassoc","Kolt & Associates"},{"finalchapter","Final Chapter"}}
    local sms={} -- messages and job texts: one table, as this function is close to Lua's limit of 200 locals
    local byKey={}
    for _,g in ipairs(gangs) do
        local v=require("gang_texts")[g[1]]
        byKey[g[1]]=g
        g[3],g.friend,g.about,g.work,g.v=v.rival,v.friend,v.about,v.work,v
        g.jobs={}
        for i,k in ipairs(v.jobs) do g.jobs[k]=v.need and v.need[i] or 0 end -- the reputation it takes
    end
    -- Others who text: no work, no reputation
    sms.people={buyer={"buyer","Anonymous",about="No caller ID",v={tag="?",colour=0x4A4F57FF,
        pay={"cars good. %s coming to your buckme in %s","just looked it over, its clean. sending %s, give it %s","ok im happy w it. %s in %s, buckme"}}}}
    function sms.who(k) return byKey[k] or sms.people[k] end
    local function gname(k) local w=sms.who(k) return w and w[2] or "A gang" end
    local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
    local function int(n) return math.type(n)=="integer" and n or 0 end
    local function world(d)
        local w=type(d.world)=="table" and d.world or {}
        d.world=w
        for _,k in ipairs({"rep","up","stock","due","guard","boost"}) do if type(w[k])~="table" then w[k]={} end end
        w.heat=clamp(int(w.heat),0,100)
        return w
    end
    local function read(k,id)
        local w=c.get().world
        local t=type(w)=="table" and w[k]
        if type(t)=="table" then return t[id] end
    end
    local function heatNow() local w=c.get().world return type(w)=="table" and clamp(int(w.heat),0,100) or 0 end
    local function rep(k) return clamp(int(read("rep",k)),-100,100) end
    -- What a gang pays for a job: the base when neutral, half at worst, half as much again at best. About what robbing pays.
    local base={getaway=9000,job=3500,debt=5000,drugs=6000,defend=8000,steal=8500,hit=9000,war=10000,rob=15000}
    local function jobPay(k,kind,amount) return (amount or base[kind or "job"] or sms.spec.list[kind].pay)*(200+rep(k))//200//50*50 end
    local function setRep(d,k,n) local w=world(d) w.rep[k]=clamp(int(w.rep[k])+n,-100,100) end
    -- Partners hear about it too
    function sms.setPals(d,k,n) local f=byKey[k] and byKey[k].friend if f and n~=0 then setRep(d,f,n) end end
    -- Messages: data.world.msgs, oldest first. g: gang, t: text, n: not read yet, me: the player's own answer.
    function sms.inbox() local w=c.get().world local m=type(w)=="table" and w.msgs return type(m)=="table" and m or {} end
    function sms.say(d,k,t,me)
        local w=world(d)
        if type(w.msgs)~="table" then w.msgs={} end
        w.msgs[#w.msgs+1]={g=k,t=t,n=not me and c.chat()~=k or nil,me=me}
        -- An offer still open stays last in its chat, right above the answers to it
        local o=w.offer
        if type(o)=="table" and o.g==k and byKey[k] and int(o.till)>os.time() then
            for i=#w.msgs-1,1,-1 do
                local m=w.msgs[i]
                if m.g==k and not m.me and m.t==byKey[k].v.ask[o.kind] then table.remove(w.msgs,i) table.insert(w.msgs,m) break end
            end
        end
        while #w.msgs>40 do table.remove(w.msgs,1) end
    end
    function sms.lastText(k)
        local o=sms.offerNow()
        for i=#sms.inbox(),1,-1 do
            local m=sms.inbox()[i]
            if m.g==k and not (o and o.g==k and m.t==byKey[k].v.ask[o.kind]) then return m.t end
        end
    end
    function sms.one(k,list) -- one of a few ways to say it, not the one they said last
        local last,out=sms.lastText(k),{}
        for _,t in ipairs(list) do if t~=last then out[#out+1]=t end end
        return out[random(1,#out)]
    end
    function sms.offerNow()
        local w=c.get().world
        local o=type(w)=="table" and w.offer
        if type(o)=="table" and byKey[o.g] and byKey[o.g].v.ask[o.kind] and int(o.till)>os.time() then return o end
    end
    local function up(id,k) local u=read("up",id) return type(u)=="table" and clamp(int(u[k]),0,3) or 0 end
    local function stock(id) local s=read("stock",id) return s==nil and 100 or clamp(int(s),0,100) end
    local function standing(n) return n>=60 and "Allies" or n>=40 and "Friendly" or n>=0 and "Neutral" or n>-40 and "Unfriendly" or "Hostile" end

    -- Switches. Fights start off until the test fight has been seen to work.
    local names={ambush=false,raids=false,police=true,supplies=true,manual=false,texts=true}
    local on={}
    for k,v in pairs(names) do on[k]=vh.store.get("gang_"..k,v)==true end
    local function flip(k) on[k]=not on[k] vh.store.set("gang_"..k,on[k]) end
    function G.jobMode(toggle)
        if toggle then flip("manual") end
        return on.manual and "Choose" or "Random"
    end

    -- Changes made by events wait until no money is moving.
    local queue={}
    local function change(f,text) queue[#queue+1]={f,text} end
    local dues={}
    local function flush()
        if c.busy() then return end
        if #dues>0 then
            local x=table.remove(dues,1)
            return c.earn(function(d) x[1](d,world(d)) end,x[2],x[3])
        end
        if #queue==0 then return end
        local list=queue
        queue={}
        local d=c.copy()
        for _,q in ipairs(list) do q[1](d,world(d)) end
        if c.commit(d) then for _,q in ipairs(list) do if q[2] then note(q[2]) end end end
    end

    -- Businesses ---------------------------------------------------------------
    local kinds={{"income","More income","Earns 25% more"},{"storage","More storage","Holds 50% more"},{"security","Security","Fewer raids"}}
    function G.rate(p,base)
        local r=floor(base*(1+0.25*up(p.id,"income")))
        if on.supplies and stock(p.id)==0 then r=r//2 end
        if int(read("boost",p.id))>os.time() then r=r+r//2 end
        return r
    end
    function G.cap(p,cap) return cap and floor(cap*(1+0.5*up(p.id,"storage"))) end
    -- One minute of earnings: what goes into the stash. Uses up supplies in d.
    function G.earn(d,p,base)
        local r=G.rate(p,base)
        local w=world(d)
        if on.supplies then w.stock[p.id]=math.max(0,stock(p.id)-1) end
        if w.guard[p.id] then r=r-r//10 end
        return r
    end
    local function worth(p) return math.max(int(p.paid),5000) end
    local function upCost(p,k) local n=up(p.id,k) return n<3 and floor(worth(p)*({0.3,0.6,1})[n+1]) or nil end

    -- People -------------------------------------------------------------------
    local fight,run,raid,owed,lastFoe
    local seeking=false
    -- Mission event listeners make ViceHook scan the heaps continuously.
    -- Query only for a winning roll, once per tick, and skip uncertain events.
    local freeRoam
    local function canInterrupt()
        if freeRoam==nil then
            local ok,s=pcall(vh.flow_state)
            freeRoam=ok and type(s)=="table" and s.running==true and s.ticking==true and s.busy==false
        end
        return freeRoam
    end
    local FOE,ALLY=vh.joaat("HM_FOE"),vh.joaat("HM_ALLY")
    local function exists(e) return native("ENTITY::DOES_ENTITY_EXIST",e)==true end
    -- Down for good counts as dead: the yellow hit marker, on the ground and bleeding out. One who only stumbles gets up
    -- again and is not "fatally injured". Not for cars, and never for the player
    function sms.down(e)
        return native("ENTITY::IS_ENTITY_A_PED",e)==true and native("PED::IS_PED_FATALLY_INJURED",e)==true and e~=native("PLAYER::PLAYER_PED_ID")
    end
    local function alive(e) return exists(e) and native("ENTITY::IS_ENTITY_DEAD",e)~=true and not sms.down(e) end
    -- The game's delete call wants the address of the 16-byte handle.
    local function remove(e,letGo)
        if not exists(e) then return end
        local ref=vh.buffer(16)
        if not c.handle(e,ref) then return vh.log("Gang member not removed: "..tostring(e)) end
        native(letGo or "ENTITY::DELETE_ENTITY",ref)
    end
    local function unpin(x)
        if not x then return end
        if x.pin then vh.marker_remove(x.pin) x.pin=nil end
        if x.edge then vh.marker_remove(x.edge) x.edge=nil end
    end
    -- An enemy stays on the minimap however far off: at its edge, by the game's own setting if it has it.
    -- (A made-up name is tried as well: a game that says yes to that one says yes to anything.)
    function sms.keep(x)
        if not x.pin then return end
        local function add(name) local ok,got=pcall(native,"MAP::BLIP_ADD_MODIFIER",x.pin,vh.joaat(name)) return ok and got==true end
        if sms.edge==nil then
            local fake=add("blip_modifier_dirty_money_none")
            local real=add("blip_modifier_radar_edge_always")
            sms.edge=real and not fake
            vh.log(("Enemy markers: edge setting %s, made-up one %s, so %s"):format(tostring(real),tostring(fake),sms.edge and "the game's own" or "our own"))
        elseif sms.edge then add("blip_modifier_radar_edge_always") end
    end
    -- Without that setting: a second marker on the way to anyone too far off for the minimap
    -- x: whose marker (x.pin, x.edge), e: the person or van it follows
    function sms.toward(x,e,here,far,colour)
        local p=x.pin and alive(e) and native("ENTITY::GET_ENTITY_COORDS",e,false)
        local d=p and math.sqrt((p.x-here.x)^2+(p.y-here.y)^2) or 0
        if d>far then
            local at={x=here.x+(p.x-here.x)*far/d,y=here.y+(p.y-here.y)*far/d,z=here.z}
            if x.edge then vh.marker_move(x.edge,at)
            else
                x.edge=vh.marker_add(at,"objective")
                if x.edge then vh.marker_colour(x.edge,colour) end
            end
        elseif x.edge then vh.marker_remove(x.edge) x.edge=nil end
    end
    function sms.edges(f)
        if f and sms.edge~=false then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        local here=me and native("ENTITY::GET_ENTITY_COORDS",me,false)
        if not here then return end
        local far=native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true and 80 or 45
        if not f then return sms.spec.pins(function(x,e,colour) sms.toward(x,e,here,far,colour) end) end
        for _,x in ipairs(f.foes) do sms.toward(x,x.ped,here,far,f.boss==x and "yellow" or "red") end
    end
    local function inVan(me,van) return native("PED::IS_PED_IN_VEHICLE",me,van,false,false,false)==true end
    -- keep: let them wander off instead of deleting them. stay: friends are still needed for the next wave.
    local function finish(f,keep,stay)
        if fight==f then fight=nil end
        f.over=true
        for _,car in ipairs(f.cars or {}) do pcall(remove,car.van,"ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED") end
        for _,list in ipairs(stay and {f.foes} or {f.foes,f.allies}) do
            for _,x in ipairs(list) do unpin(x) pcall(remove,x.ped,keep and "ENTITY::SET_PED_AS_NO_LONGER_NEEDED" or nil) end
        end
    end
    -- The game wants a 16-byte aligned address here. A buffer's bytes start 8 after the address its text shows.
    local ref,refAt,refOff=vh.buffer(48),nil,nil
    local function aligned()
        if refAt==nil then
            refAt=false
            local base=(function(p) return p and (ref.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(ref):match("(%x+)%s*$") or ""),16))
            if base then
                base=base+8
                local at=(base+15)&~15
                native("PED::ADD_RELATIONSHIP_GROUP",FOE,at)
                if ref:u32(at-base)==FOE&0xFFFFFFFF then refAt,refOff=at,at-base end
            end
            vh.log(refAt and "Gang kills are counted" or "Gang kills cannot be counted here")
        end
        return refAt
    end
    local function relations(me)
        local mine=native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me)
        local at=aligned()
        for _,g in ipairs({FOE,ALLY}) do native("PED::ADD_RELATIONSHIP_GROUP",g,at or vh.buffer(16)) end
        local function both(n,a,b) native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",n,a,b) native("PED::SET_RELATIONSHIP_BETWEEN_GROUPS",n,b,a) end
        both(5,FOE,mine) both(5,FOE,ALLY) both(0,ALLY,mine)
    end
    local function attack(ped,target) native("TASK::TASK_COMBAT_PED",ped,target,0,16,0,0) end
    -- A spot r metres from at in direction a, or the nearest direction the player can see. Anyone put behind a wall gets stuck there.
    local function clearSpot(me,at,r,a)
        for _,part in ipairs({1,0.65,0.4}) do
            for _,turn in ipairs({0,0.5,-0.5,1,-1,1.6,-1.6,2.3,-2.3,3.1}) do
                local s={x=at.x+math.cos(a+turn)*r*part,y=at.y+math.sin(a+turn)*r*part,z=at.z+0.5}
                if native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_COORD",me,s,true,false)==true then return s,true end
            end
        end
        return {x=at.x+math.cos(a)*r,y=at.y+math.sin(a)*r,z=at.z+0.5},false
    end
    -- Better guns for harder enemies, if this game has them. Everyone gets a pistol first.
    local guns={}
    -- The last one is a rifle whose name is unknown; the number was read from the player's hands.
    for _,n in ipairs({"weapon_smg_micro","weapon_smg_compact","weapon_shotgun_auto",0x298D4E30}) do
        local h=type(n)=="number" and n or vh.joaat(n)
        if native("WEAPON::IS_WEAPON_VALID",h)==true then guns[#guns+1]=h end
    end
    vh.log("Guns for tough enemies: "..#guns)
    local function spawn(gang,guard,at,friend,me,hard,seated,calm)
        local key=vh.find_model("g_m_m_"..gang..(guard and "_grd_00" or "_00")) or vh.find_model("g_m_m_"..gang.."_00")
        local ped=key and vh.spawn_ped(key,at,0.0)
        if not ped then return nil end
        local x={ped=ped,at=vh.ticks(),tries=0}
        local ok,why=pcall(function()
            native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",ped,true,true)
            -- Friends join the player's own side, so they can never take the player for an enemy. The enemy hates that side too.
            local mine=friend and native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me)
            if friend or not calm then native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",ped,friend and (math.type(mine)=="integer" and mine or ALLY) or FOE) end
            for _,n in ipairs({6,7,43,107}) do native("PED::SET_PED_COMBAT_ATTRIBUTES",ped,n,true) end
            native("PED::SET_PED_ACCURACY",ped,friend and 45 or math.min(50,25+5*(hard or 0)))
            native("PED::SET_PED_COMBAT_ABILITY",ped,2)
            vh.give_weapon(ped,"weapon_pistol")
            native("WEAPON::SET_CURRENT_PED_WEAPON",ped,vh.joaat("weapon_pistol"),true,0,false,false,0)
            local gun=(hard or 0)>1 and guns[math.min(#guns,random(1,hard-1))]
            if gun then
                vh.give_weapon(ped,gun)
                native("WEAPON::SET_CURRENT_PED_WEAPON",ped,gun,true,0,false,false,0)
            end
            native("PED::SET_PED_KEEP_TASK",ped,true)
            if friend then
                -- Your side: no grudge when one of your bullets hits them, and they only do what they are told
                native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
                native("ENTITY::SET_ENTITY_CAN_BE_DAMAGED_BY_RELATIONSHIP_GROUP",ped,false,native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me))
                local side=native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",ped)
                if math.type(side)=="integer" and math.type(mine)=="integer" and side&0xFFFFFFFF~=mine&0xFFFFFFFF then vh.log("Gang fight: a friend is on another side") end
            elseif not seated then attack(ped,me) end
            x.pin=vh.marker_add_for(ped,friend and "friendly" or "objective")
            if x.pin then vh.marker_colour(x.pin,friend and "green" or "red") end
            if not friend then sms.keep(x) end
        end)
        if not ok then vh.log("Gang member set up partly: "..tostring(why)) end
        return x
    end
    -- Cars. A gang drives up from a real road nearby, chases a car, and gets out when the player is on foot or has stopped.
    local carKeys={}
    for _,n in ipairs({"baller2","granger","stanier","primo","buccaneer","speedo"}) do carKeys[#carKeys+1]=vh.find_model(n) end
    local road=vh.buffer(64)
    local roadAt
    local function driving(me) return native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true end
    local function metres(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
    -- A point on a road 40 to 130 m away, behind the player and out of sight if there is one. Also the direction to face.
    -- pause: called between the looks, so the search is spread over a few frames
    local function roadSpot(me,pause,far)
        if roadAt==nil then
            local base=(function(p) return p and (road.set_entity and ((p+31)&~15)-8 or p) end)(tonumber((tostring(road):match("(%x+)%s*$") or ""),16))
            roadAt=base and ((base+8+15)&~15) or false
        end
        local pos=roadAt and native("ENTITY::GET_ENTITY_COORDS",me,false)
        if not pos then return nil end
        local off=roadAt-(function(p) return p and (road.set_entity and ((p+31)&~15)-8 or p) end)(tonumber(tostring(road):match("(%x+)%s*$"),16))-8
        local look=native("ENTITY::GET_ENTITY_FORWARD_VECTOR",me) or {x=1,y=0}
        local back,best=math.atan(-look.y,-look.x),nil
        for _,away in ipairs(far==1 and {45,60,80} or far and {60,45,85,110,140} or {75,100,55}) do
            for _,turn in ipairs({0,0.6,-0.6,1.2,-1.2,2,-2,3.1}) do
                if pause then pause() end
                local want={x=pos.x+math.cos(back+turn)*away,y=pos.y+math.sin(back+turn)*away,z=pos.z}
                if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",want,roadAt,roadAt+32,1,3.0,false)==true then
                    local s=road:vector(off)
                    local d=s and metres(s,pos) or 0
                    local free=true
                    for _,car in ipairs(s and fight and fight.cars or {}) do
                        local p=exists(car.van) and native("ENTITY::GET_ENTITY_COORDS",car.van,false)
                        if p and metres(p,s)<15 then free=false end
                    end
                    if free and s then free=select(2,pcall(native,"MISC::IS_POSITION_OCCUPIED",{x=s.x,y=s.y,z=s.z+1},3.0,false,true,true,false,false,me,false))~=true end
                    if free and d>40 and d<(far and 150 or 130) and math.abs(s.z-pos.z)<12 then
                        local h=road:f32(off+32) or 0
                        -- Roads run both ways: face the way that leads to the player
                        if -math.sin(h)*(pos.x-s.x)+math.cos(h)*(pos.y-s.y)<0 then h=h+math.pi end
                        local spot={x=s.x,y=s.y,z=s.z,heading=h}
                        if native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_COORD",me,{x=s.x,y=s.y,z=s.z+1},true,false)~=true then return spot end
                        best=best or spot
                    end
                end
            end
        end
        return best
    end
    -- The road nearest to a point, for a car to stop on instead of driving at a spot it can't reach
    local function nodeNear(p)
        if not roadAt or not p then return nil end
        local off=roadAt-(function(p) return p and (road.set_entity and ((p+31)&~15)-8 or p) end)(tonumber(tostring(road):match("(%x+)%s*$"),16))-8
        if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",p,roadAt,roadAt+32,1,3.0,false)~=true then return nil end
        local s=road:vector(off)
        if s and math.abs(s.z-p.z)<10 and metres(s,p)<60 then return s,road:f32(off+32) or 0 end
    end
    local function driver(car) local x=car.crew[1] return x and alive(x.ped) and inVan(x.ped,car.van) and x.ped or nil end
    -- Way 1 is the game's own chase, way 2 drives to where the player is now. When one gets nowhere the other is tried.
    local function drive(car,me)
        local who=driver(car)
        if not who then return end
        local chase=driving(me)
        car.chase,car.ordered=chase,vh.ticks()
        local prey=car.prey and alive(car.prey) and car.prey or me
        if chase and car.way~=2 then native("TASK::TASK_VEHICLE_CHASE",who,prey,0)
        else
            local p=native("ENTITY::GET_ENTITY_COORDS",me,false)
            -- A job: to the road next to the player, where they get out
            if car.job and not chase and p then car.dest=car.dest or nodeNear(p) or p p=car.dest end
            native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",who,car.van,p,chase and 45.0 or 27.0,0,car.key,786468,chase and 5.0 or 8.0,-1.0)
        end
    end
    local function shootFrom(car,me)
        for i=2,#car.crew do
            local x=car.crew[i]
            if x.riding and alive(x.ped) and vh.ticks()-(x.shootAt or -1e9)>8000 then
                x.shootAt=vh.ticks()
                native("TASK::TASK_DRIVE_BY",x.ped,car.prey and i%2==0 and alive(car.prey) and car.prey or me,nil,{x=0,y=0,z=0},60.0,60,false,0xC6EE6B4C)
            end
        end
    end
    -- friend: the car brings people on your side
    local function carLoad(f,spot,seats,gang,me,hard,friend)
        if #carKeys==0 then return 0 end
        local key=carKeys[random(1,#carKeys)]
        local van=vh.spawn_vehicle(key,{x=spot.x,y=spot.y,z=spot.z+0.5},spot.heading)
        if not van then return 0 end
        local car={van=van,key=native("ENTITY::GET_ENTITY_MODEL",van) or 0,crew={},born=vh.ticks(),job=f.home~=nil or friend,friend=friend,prey=not friend and f.run and f.run.prey or nil}
        f.cars[#f.cars+1]=car
        if f.over then remove(van) return 0 end
        native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",van,true,true)
        native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",van,false,0,false)
        for i=1,seats do
            local x=spawn(gang,i%3==0,{x=spot.x+2.5,y=spot.y+i,z=spot.z+0.5},friend or false,me,hard,true)
            if x then
                if f.over then unpin(x) remove(x.ped) return #car.crew end
                x.riding=true
                local list=friend and f.allies or f.foes
                list[#list+1]=x
                car.crew[#car.crew+1]=x
                native("PED::SET_PED_INTO_VEHICLE",x.ped,van,#car.crew-2)
            end
            vh.wait(100)
        end
        if car.crew[1] then
            native("PED::SET_DRIVER_ABILITY",car.crew[1].ped,1.0)
            native("PED::SET_DRIVER_AGGRESSIVENESS",car.crew[1].ped,0.9)
            native("VEHICLE::SET_VEHICLE_ENGINE_ON",van,true,true,false)
            car.ready=true
            drive(car,me)
        end
        return #car.crew
    end
    local function getOut(f,car,me,why)
        car.out=true
        for _,x in ipairs(car.crew) do
            if x.riding then
                x.riding=false
                if alive(x.ped) then
                    if inVan(x.ped,car.van) then native("TASK::TASK_LEAVE_ANY_VEHICLE",x.ped,0,0) end
                    x.at,x.tries,x.awake,x.seen=vh.ticks()+1200,0,nil,vh.ticks()
                    if f.home and not car.friend then pcall(native,"PED::SET_PED_COMBAT_MOVEMENT",x.ped,2) end -- they come to you
                end
            end
        end
        f.at=native("ENTITY::GET_ENTITY_COORDS",me,false)
        vh.log(("Gang car: out after %d s, %s"):format((vh.ticks()-car.born)//1000,why))
    end
    local function carTick(f,car,me)
        local now=vh.ticks()
        if not car.ready or now<(car.next or 0) then return end
        car.next=now+500
        if not exists(car.van) then if not car.out then getOut(f,car,me,"no car") end return end
        local here,at=native("ENTITY::GET_ENTITY_COORDS",me,false),native("ENTITY::GET_ENTITY_COORDS",car.van,false)
        if not here or not at then return end
        local d,inCar=metres(here,at),driving(me)
        local mySpeed=inCar and native("ENTITY::GET_ENTITY_SPEED",me) or 0
        if car.out then
            -- The player drove off again: back in the car, if nobody can see them do it
            if car.friend or not inCar or mySpeed<8 or not alive(car.van) or (car.back or 0)>=3 then return end
            local left={}
            for _,x in ipairs(car.crew) do
                if alive(x.ped) then
                    local p=native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
                    if metres(here,p)<45 or native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",me,x.ped,true,false)==true then return end
                    left[#left+1]=x
                end
            end
            if #left==0 then return end
            car.crew,car.out,car.way,car.fails,car.back=left,false,nil,0,(car.back or 0)+1
            for i,x in ipairs(left) do x.riding=true native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",x.ped,true,false) native("PED::SET_PED_INTO_VEHICLE",x.ped,car.van,i-2) end
            vh.log("Gang car: back in to chase")
            return drive(car,me)
        end
        if not alive(car.van) then return getOut(f,car,me,"car wrecked") end
        for _,x in ipairs(car.crew) do
            if x.riding and alive(x.ped) and not inVan(x.ped,car.van) then
                x.outside=(x.outside or 0)+1
                if x.outside>=4 then x.riding=false x.at,x.tries,x.awake,x.seen,x.outside=now,0,nil,now,nil end
            else x.outside=nil end
        end
        if not driver(car) then return getOut(f,car,me,"no driver") end
        if f.home and now-car.born>14000 then
            local s=d>50 and roadSpot(me,nil,1)
            if s then native("ENTITY::SET_ENTITY_COORDS",car.van,s,false,false,false,false,0.0) end
            return getOut(f,car,me,"took too long")
        end
        local speed=native("ENTITY::GET_ENTITY_SPEED",car.van) or 0
        local close=d<22 and mySpeed<4
        -- At a job they get out near the player or at the road they were sent to
        if car.job and (not inCar or car.friend) then close=close or d<45 and speed<3 or car.dest and metres(at,car.dest)<12 end
        car.close=close and (car.close or now) or nil
        if close and now-car.close>=1000 then return getOut(f,car,me,"caught up") end
        if not car.moved and speed>4 then car.moved=true vh.log(("Gang car: driving, way %d"):format(car.way or 1)) end
        car.still=speed<1.5 and (car.still or now) or nil
        if car.still and now-car.still>(f.home and 4000 or 5000) then
            car.still,car.fails=nil,(car.fails or 0)+1
            if d<50 or car.fails>=4 then return getOut(f,car,me,"stuck") end
            if car.fails==3 then
                -- Both ways failed here: start again from another road
                local s=roadSpot(me)
                if s then
                    native("ENTITY::SET_ENTITY_COORDS",car.van,s,false,false,false,false,0.0)
                    native("ENTITY::SET_ENTITY_HEADING",car.van,s.heading)
                    vh.log("Gang car: stuck, moved to another road")
                end
            end
            car.way=car.way==2 and 1 or 2
            return drive(car,me)
        end
        if inCar~=car.chase or not (inCar and car.way~=2) and now-car.ordered>2500 then drive(car,me) end
        if not car.friend then shootFrom(car,me) end
    end
    local fade -- the black screen, see fadeTo
    local function dark() return fade~=nil and not fade.open end
    local function behindCamera()
        local look=native("CAM::GET_GAMEPLAY_CAM_ROT",2)
        return look and look.z-1.5708
    end
    -- Cars of four, one behind the other on the road. Returns how many people came in them.
    local function loadCars(f,spot,count,gang,me,hard,friend)
        local came=0
        for n=1,(count+3)//4 do
            if f.over then break end
            local back=(n-1)*9
            local s={x=spot.x+math.sin(spot.heading)*back,y=spot.y-math.cos(spot.heading)*back,z=spot.z,heading=spot.heading}
            came=came+carLoad(f,s,math.min(4,count-(n-1)*4),gang,me,hard,friend)
        end
        return came
    end
    local function driveUp(f,count,gang,me,hard,friend)
        if #carKeys==0 then return 0 end
        local spot=roadSpot(me,function() vh.wait(15) end,true)
        if not spot or f.over then return 0 end
        return loadCars(f,spot,count,gang,me,hard,friend)
    end
    local function crown(f,x,me)
        f.boss=x
        native("ENTITY::SET_ENTITY_MAX_HEALTH",x.ped,800)
        native("ENTITY::SET_ENTITY_HEALTH",x.ped,800,me,false,false)
        pcall(native,"PED::_SET_PED_HEADSHOT_DAMAGE_MULTIPLIER",x.ped,0.25) -- one good shot is not enough
        if #guns>0 then
            vh.give_weapon(x.ped,guns[#guns])
            native("WEAPON::SET_CURRENT_PED_WEAPON",x.ped,guns[#guns],true,0,false,false,0)
        end
        vh.log("Boss: health "..tostring(native("ENTITY::GET_ENTITY_HEALTH",x.ped)))
        if x.pin then vh.marker_colour(x.pin,"yellow") sms.keep(x) end
        if x.edge then vh.marker_colour(x.edge,"yellow") end
    end
    -- o: gang, kind, count, at, away (metres), ally (gang), done(won,friends). won: true, false, or nil when nobody came.
    -- cars: they drive up from a road. Without it they were there already, which is for behind a black screen.
    -- For jobs also: allies (how many, 3), friends (left from the last wave), more (another wave follows), run.
    local function start(o)
        if fight then return false end
        local f={gang=o.gang,kind=o.kind,foes={},allies={},done=o.done,born=vh.ticks(),more=o.more,run=o.run,at=o.at,cars={}}
        if not o.behind then f.home=o.at end
        if o.boss then f.wantsBoss=true end
        for _,x in ipairs(o.friends or {}) do if alive(x.ped) then x.foe=nil f.allies[#f.allies+1]=x else unpin(x) end end
        f.held=dark() or nil
        fight=f
        lastFoe={gang=o.gang,at=f.born}
        vh.after(0,function()
            local ok,why=pcall(function()
                local me=native("PLAYER::PLAYER_PED_ID")
                if not me then return end
                relations(me)
                local turn=random()*6.28
                -- Anyone who was waiting a floor or more above or below (put there in a jump) comes down to the street
                local here=native("ENTITY::GET_ENTITY_COORDS",me,false)
                local function level(x)
                    local p=here and alive(x.ped) and native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
                    if p and math.abs(p.z-here.z)>5 then
                        native("ENTITY::SET_ENTITY_COORDS",x.ped,(clearSpot(me,here,6,random()*6.28)),false,false,false,false,0.0)
                        vh.log("Gang fight: moved someone down to the player's level")
                    end
                end
                for _,x in ipairs(f.allies) do level(x) end
                -- Guards who were waiting there
                for _,x in ipairs(o.guards or {}) do
                    if alive(x.ped) then
                        level(x)
                        native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",x.ped,FOE)
                        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,false)
                        x.at,x.tries=vh.ticks(),0
                        attack(x.ped,me)
                        f.foes[#f.foes+1]=x
                    else unpin(x) end
                end
                local have=#f.foes
                -- Your side first, so the black screen can open before the cars are there
                for i=1,o.ally and (o.allies or 3) or 0 do
                    if f.over then return end
                    local x=spawn(o.ally,true,(clearSpot(me,o.at,5,turn+3.1+i*0.35)),true,me,o.hard)
                    if x then
                        if f.over then unpin(x) remove(x.ped) return end
                        f.allies[#f.allies+1]=x
                    end
                    vh.wait(f.held and 50 or 150)
                end
                if o.cars then f.shown=true end
                local came=0
                if o.spot then
                    o.count=math.min(8,o.count)
                    came=loadCars(f,o.spot,o.count,o.gang,me,o.hard)
                elseif o.cars and o.count>have then came=driveUp(f,o.count-have,o.gang,me,o.hard) end
                if f.over or o.behind and came<o.count and driving(me) then return end
                -- Whoever has no car comes on foot, from behind the player's back
                local behind=(o.behind or o.cars) and behindCamera()
                for i=have+came+1,o.count do
                    if f.over then return end
                    local r,a=o.away,turn+i*0.35
                    if behind then a=behind+(i/o.count-0.5)*2 r=r+i%3*3 end
                    -- The boss comes last and stays further back, behind the guards
                    if f.wantsBoss and i==o.count then r=r+12 end
                    local x=spawn(o.gang,i%3==0,(clearSpot(me,o.at,r,a)),false,me,o.hard,f.held)
                    if x then
                        if f.over then unpin(x) remove(x.ped) return end
                        if f.held then x.held=true native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true) end
                        f.foes[#f.foes+1]=x
                        if o.run and (o.run.kind=="hit" or o.run.spec) then pcall(native,"PED::SET_PED_COMBAT_MOVEMENT",x.ped,2) end -- they come at you
                    end
                    vh.wait(f.held and 50 or 150)
                end
                if f.wantsBoss and #f.foes>0 then crown(f,f.foes[#f.foes],me) end
                -- Help from a friendly gang drives in too
                if o.helpers and o.helperGang and not f.over then driveUp(f,o.helpers,o.helperGang,me,o.hard,true) end
                for i,x in ipairs(f.allies) do
                    local e=f.foes[(i-1)%math.max(1,#f.foes)+1]
                    if e and not e.riding and not x.riding and not x.foe then x.foe=e.ped attack(x.ped,x.foe) end
                end
                -- In a job every second enemy goes for your friends, so it is a fight between gangs
                if o.run and #f.allies>0 then
                    for i=2,#f.foes,2 do
                        local x=f.foes[i]
                        x.target=f.allies[i//2%#f.allies+1].ped
                        if not x.riding and not x.held then attack(x.ped,x.target) end
                    end
                end
            end)
            if not ok then vh.log("Gang fight: "..tostring(why)) end
            vh.log(("Gang fight %s by %s: %d of %d there, %d cars, %d friends"):format(f.kind,f.gang,#f.foes,o.count,#f.cars,#f.allies))
            f.ready,f.shown=true,true
            if #f.foes==0 and not f.over then finish(f) if f.done then f.done(nil) end end
        end)
        return true
    end
    -- More of them join a fight that is still going
    local function reinforce(f,count,at,away,hard)
        vh.after(0,function()
            local ok,why=pcall(function()
                local me=native("PLAYER::PLAYER_PED_ID")
                if not me or f.over then return end
                -- Cars nobody sits in any more are left to the game, so the street doesn't fill up
                for i=#f.cars,1,-1 do
                    if #f.cars>3 and f.cars[i].out then pcall(remove,table.remove(f.cars,i).van,"ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED") end
                end
                local came=driveUp(f,count,f.gang,me,hard)
                local cars=came
                local turn=behindCamera() or random()*6.28
                for i=came+1,count do
                    if f.over then return end
                    local x=spawn(f.gang,i%3==0,(clearSpot(me,at,away,turn+(i/count-0.5)*2)),false,me,hard)
                    if x then
                        if f.over then unpin(x) remove(x.ped) return end
                        f.foes[#f.foes+1]=x
                        came=came+1
                    end
                    vh.wait(150)
                end
                vh.log(("Gang fight: %d of %d more came, %d by car"):format(came,count,cars))
            end)
            if not ok then vh.log("Gang fight, more: "..tostring(why)) end
        end)
    end
    -- Someone who hasn't fired or been seen for 12 seconds is stuck somewhere: they are put where they can fight.
    local function unstick(f,me,x)
        local now=vh.ticks()
        if now<(x.look or 0) then return end
        x.look=now+1000
        local here,p=native("ENTITY::GET_ENTITY_COORDS",me,false),native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
        if not here or not p then return end
        local d=math.sqrt((here.x-p.x)^2+(here.y-p.y)^2)
        if x.target and alive(x.target) or d<8 or native("PED::IS_PED_SHOOTING",x.ped)==true or native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",me,x.ped,true,false)==true then x.seen=now return end
        if now-(x.seen or x.at)<12000 or (x.moved or 0)>=4 then return end
        if f.at and (here.x-f.at.x)^2+(here.y-f.at.y)^2>70^2 then return end
        local s,clear=clearSpot(me,here,24,behindCamera() or random()*6.28)
        x.seen=now
        if not clear then return end
        x.moved=(x.moved or 0)+1
        native("ENTITY::SET_ENTITY_COORDS",x.ped,s,false,false,false,false,0.0)
        attack(x.ped,me)
        vh.log("Gang fight: someone was stuck, moved")
    end
    -- An order given the moment someone appears can get lost, and they then stand there until shot at.
    -- So it is given again until they fight: after 0.7 seconds, then 2.5 and 5 with a clean start.
    local waits={700,2500,5000}
    local function wake()
        local f=fight
        if not f or f.over then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if not me then return end
        if f.held then
            if dark() then return end
            f.held=nil
            for _,x in ipairs(f.foes) do
                if x.held then
                    x.held,x.at,x.tries=nil,vh.ticks(),0
                    native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,false)
                    attack(x.ped,x.target and alive(x.target) and x.target or me)
                end
            end
        end
        for _,x in ipairs(f.foes) do if f.ready and not x.riding and alive(x.ped) then unstick(f,me,x) end end
        for _,car in ipairs(f.cars) do carTick(f,car,me) end
        sms.edges(f)
        -- A friend who turns on you is stopped and sent back at the enemy
        for _,x in ipairs(f.allies) do
            if vh.ticks()-(x.calmed or 0)>1000 and alive(x.ped) and native("PED::IS_PED_IN_COMBAT",x.ped,me)==true then
                x.calmed=vh.ticks()
                if not f.turned then f.turned=true vh.log("Gang fight: a friend turned on the player, stopped") end
                native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",x.ped,true,false)
                x.foe=nil
                for _,e in ipairs(f.foes) do if not x.foe and not e.riding and alive(e.ped) then x.foe=e.ped attack(x.ped,x.foe) end end
            end
        end
        for _,x in ipairs(f.foes) do
            if not x.awake and not x.riding and alive(x.ped) then
                if native("PED::IS_PED_SHOOTING",x.ped)==true then
                    x.awake=true
                    if not f.shot then f.shot=true vh.log(("Gang fight: first shot by them after %d ms, %d extra orders"):format(vh.ticks()-x.at,x.tries)) end
                elseif waits[x.tries+1] and vh.ticks()-x.at>=waits[x.tries+1] then
                    x.tries=x.tries+1
                    local target=x.target and alive(x.target) and x.target or me
                    local fighting=native("PED::IS_PED_IN_COMBAT",x.ped,target)==true
                    if x.tries>1 or not fighting then
                        if x.tries>1 and not fighting then native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",x.ped,true,false) end
                        attack(x.ped,target)
                    end
                end
            end
        end
    end
    -- No police while you fight a gang, and for 8 seconds after, which covers the time between two waves. Stars you
    -- had before it began stay. A robbery and a getaway have police of their own, and so do jobs that call them.
    function sms.peaceful()
        local p=sms.peace
        local r=p and p.run
        return p~=nil and p.clean and not (r and (r.kind=="rob" or r.kind=="getaway" or r.cops or r.called))
    end
    function sms.noPolice()
        local now=vh.ticks()
        if fight and not fight.over then
            sms.peace=sms.peace or {}
            sms.peace.till,sms.peace.run=now+8000,fight.run
        end
        if not sms.peace then return end
        if now>sms.peace.till then sms.peace=nil return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if not me then return end
        if (native("PLAYER::GET_PLAYER_WANTED_LEVEL",me) or 0)==0 then sms.peace.clean=true
        elseif sms.peaceful() then
            native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me)
            if not sms.peace.told then sms.peace.told=true vh.log("Gang fight: police sent away") end
        end
    end
    vh.every(250,function()
        local good,err=pcall(sms.noPolice)
        if not good and not sms.peaceError then sms.peaceError=true vh.log("Gang fight, police: "..tostring(err)) end
        pcall(sms.edges) -- a van to follow, see gang_jobs.lua
        local ok,why=pcall(wake)
        if not ok then vh.log("Gang fight orders: "..tostring(why)) if fight then for _,x in ipairs(fight.foes) do x.awake=true end end end
    end)
    local function watch(pos)
        local f=fight
        if not f or not f.ready then return end
        local left,near,standing=0,false,{}
        local here=f.home and metres(f.home,pos)<150
        for _,x in ipairs(f.foes) do
            if alive(x.ped) then
                left=left+1
                if not x.riding then standing[#standing+1]=x elseif here then near=true end -- still on their way
                if x.target and not alive(x.target) then x.target=nil attack(x.ped,native("PLAYER::PLAYER_PED_ID")) end
                local p=native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
                if p and (p.x-pos.x)^2+(p.y-pos.y)^2<(f.kind=="chase" and 300 or 180)^2 then near=true end
            else unpin(x) end
        end
        if f.boss and not alive(f.boss.ped) then
            if not f.bossDown then
                f.bossDown=true
                local ok,head=pcall(native,"PED::_PED_WAS_KILLED_BY_HEADSHOT",f.boss.ped)
                vh.log(("Boss: down after %d s, headshot: %s, %d guards left"):format((vh.ticks()-f.boss.at)//1000,tostring(ok and head),left))
                if left>2 then note("The boss is down! Now deal with the guards.") end
            end
            if left<=2 then -- the last ones run
                left=0
                for _,x in ipairs(f.foes) do if alive(x.ped) then native("TASK::TASK_FLEE_PED",x.ped,native("PLAYER::PLAYER_PED_ID"),3,0) end end
            end
        end
        f.left=left
        -- Friends get a new enemy when theirs is down
        for i,x in ipairs(f.allies) do
            if not alive(x.ped) then unpin(x)
            elseif #standing>0 and not x.riding and not (x.foe and alive(x.foe)) then x.foe=standing[i%#standing+1].ped attack(x.ped,x.foe) end
        end
        if left==0 then finish(f,true,f.more) if f.done then f.done(true,f.allies) end
        elseif not near or vh.ticks()-f.born>300000 then finish(f) if f.done then f.done(false) end end
    end
    local function beat(gang)
        local rival=byKey[gang] and byKey[gang][3]
        change(function(d) c.count(d,"fights") setRep(d,gang,-4) sms.setPals(d,gang,-2) if rival then setRep(d,rival,8) end end,
            rival and gname(rival).." liked that. +8 reputation" or nil)
    end
    local function heatUp(n) change(function(_,w) w.heat=clamp(w.heat+n,0,100) end) end
    local function flat(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end

    -- Gang members of the game itself, story missions included. Whoever the player aims at is remembered,
    -- and counts against their gang when the player kills them.
    local marks,kills,lastKill={},{},0
    local function gangOf(ped)
        local model=vh.model_name(vh.model_key(ped))
        if type(model)~="string" then return nil end
        for _,g in ipairs(gangs) do if model:find(g[1],1,true) then return g[1],model end end
    end
    local function ours(e)
        if run and run.courier==e then return true end
        if fight then for _,l in ipairs({fight.foes,fight.allies}) do for _,x in ipairs(l) do if x.ped==e then return true end end end end
        return false
    end
    local function hunt()
        local at=aligned()
        local me=at and native("PLAYER::PLAYER_PED_ID")
        if not me then return end
        if native("PLAYER::GET_ENTITY_PLAYER_IS_FREE_AIMING_AT",native("PLAYER::GET_PLAYER_INDEX"),at)==true then
            local e=ref:entity(refOff)
            local known=not e
            for _,m in ipairs(marks) do if m.ped==e then known=true m.at=vh.ticks() end end
            if not known and alive(e) and not ours(e) then
                marks[#marks+1]={ped=e,at=vh.ticks(),gang=gangOf(e)}
                if #marks>30 then table.remove(marks,1) end
            end
        end
        for i=#marks,1,-1 do
            local m=marks[i]
            if not exists(m.ped) or vh.ticks()-m.at>120000 then table.remove(marks,i)
            elseif m.gang and native("ENTITY::IS_ENTITY_DEAD",m.ped)==true then
                table.remove(marks,i)
                if native("PED::GET_PED_SOURCE_OF_DEATH",m.ped)==me then
                    kills[m.gang]=(kills[m.gang] or 0)+1
                    lastKill=vh.ticks()
                end
            end
        end
        if next(kills) and vh.ticks()-lastKill>4000 then
            for k,n in pairs(kills) do
                local rival=byKey[k][3]
                vh.log(("Gang kills: %d %s"):format(n,k))
                change(function(d) setRep(d,k,-2*n) sms.setPals(d,k,-n) if rival then setRep(d,rival,n) end end,
                    ("%s: -%d reputation for %d %s"):format(gname(k),2*n,n,n==1 and "kill" or "kills"))
            end
            kills={}
        end
    end
    local hunting=true
    vh.every(150,function()
        if not hunting then return end
        local ok,why=pcall(hunt)
        if not ok then hunting=false vh.log("Gang kills stopped: "..tostring(why)) end
    end)

    -- Runs ---------------------------------------------------------------------
    -- Both ends happen behind a black screen: you take a van at the pickup and hand it over at the end.
    local function fadeTo(f)
        if fade then return false end
        fade={at=vh.ticks()}
        local mine=fade
        vh.after(600,function()
            local ok,why=pcall(f)
            if not ok then vh.log("Van run: "..tostring(why)) end
            vh.wait(700)
            mine.open=mine.open or vh.ticks()
        end)
        return true
    end
    -- Draws the black screen. It always opens again by itself, even if the job behind it never ends.
    local function drawFade()
        local now=vh.ticks()
        if not fade.open and now-fade.at>8000 then fade.open=now end
        local a=math.min(1,(now-fade.at)/500)
        if fade.open then a=math.min(a,1-(now-fade.open)/800) end
        if a<=0 and fade.open then fade=nil return end
        vh.draw.rect(0,0,1,1,clamp(floor(a*255),0,255))
        vh.block_input("keyboard")
    end
    -- People who were there before the player: put near the place while the player is on the way, where they can't be seen
    -- Where the player was a second ago. A big jump is a teleport: the game drops the player from high up, so wait.
    local lastAt,jumpedAt
    local function hidden(me,pos,cam,s)
        if native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_COORD",me,{x=s.x,y=s.y,z=s.z+0.5},true,false)~=true then return true end
        if not cam then return false end
        local turn=(math.atan(s.y-pos.y,s.x-pos.x)-cam+math.pi)%(2*math.pi)-math.pi
        return math.abs(turn)>1.25
    end
    local function clearPre(h)
        local p=h and h.pre
        if not p then return end
        h.pre=nil
        local me=native("PLAYER::PLAYER_PED_ID")
        for _,l in ipairs({p.foes,p.allies}) do
            for _,x in ipairs(l) do
                unpin(x)
                local seen=me and exists(x.ped) and native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",me,x.ped,true,false)==true
                pcall(remove,x.ped,seen and "ENTITY::SET_PED_AS_NO_LONGER_NEEDED" or nil)
            end
        end
    end
    -- spec: foes (gang, hard, away) and allies (ally). Closer than near (40 m) they appear even where they could be seen.
    local function prep(h,at,pos,spec)
        if h.prepping then return end
        local d=flat(at,pos)
        if d>110 or vh.ticks()-(jumpedAt or -1e9)<2000 then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if native("ENTITY::IS_ENTITY_IN_AIR",me)==true or native("PED::IS_PED_FALLING",me)==true then return end
        local p=h.pre or {foes={},allies={},turn=random()*6.28}
        h.pre=p
        local back=behindCamera()
        local cam=back and back+math.pi
        local force=d<(spec.near or 40)
        local todo={}
        for _,side in ipairs({"foes","allies"}) do
            local want=side=="foes" and (spec.foes or 0) or (spec.allies or 0)
            local r=side=="foes" and (spec.away or 20) or 5
            for i=#p[side]+1,want do
                for k=0,7 do -- somewhere round the place that can't be seen
                    local a=p.turn+(side=="allies" and 3.1 or 0)+i*0.6+k*0.8
                    local s={x=at.x+math.cos(a)*r,y=at.y+math.sin(a)*r,z=pos.z+0.8}
                    if force or hidden(me,pos,cam,s) then todo[#todo+1]={side,s} break end
                end
            end
        end
        if #todo==0 then return end
        h.prepping=true
        relations(me)
        vh.after(0,function()
            local ok,why=pcall(function()
                for _,t in ipairs(todo) do
                    if h.pre~=p then return end
                    local friend=t[1]=="allies"
                    local x=spawn(friend and spec.ally or spec.gang,not friend and #p.foes%3==2,t[2],friend,me,spec.hard,true,not friend)
                    if x then
                        if h.pre~=p then unpin(x) remove(x.ped) return end
                        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true)
                        local l=p[t[1]]
                        l[#l+1]=x
                    end
                    vh.wait(100)
                end
            end)
            h.prepping=nil
            if not ok then vh.log("Waiting there: "..tostring(why)) end
            vh.log(("Waiting there: %d of them, %d friends%s"):format(#p.foes,#p.allies,force and ", close by" or ""))
        end)
    end
    local leaving={} -- people who walk or drive off, released a little later
    local function sendVanAway(r)
        local target=native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",r.van,{x=0,y=350,z=0})
        local model=native("ENTITY::GET_ENTITY_MODEL",r.van) or 0
        native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",r.courier,r.van,target,16.0,0,model,786468,10.0,-1.0)
    end
    local function stopRun()
        local r=run
        if r then vh.log("Job over: "..tostring(r.kind)) end
        unpin(r) run=nil
        if r and r.kind=="pickup" and r.van and exists(r.van) then
            pcall(native,"VEHICLE::SET_VEHICLE_HANDBRAKE",r.van,false)
            if r.ready and r.courier then
                if alive(r.van) and alive(r.courier) and inVan(r.courier,r.van) then
                    local ok,why=pcall(sendVanAway,r)
                    if not ok then vh.log("Courier departure failed: "..tostring(why)) end
                end
                -- Keep the pair together, then let traffic cleanup handle both, even in sight.
                leaving[#leaving+1]={at=vh.ticks()+30000,foes={{ped=r.courier}},cars={{van=r.van}},courier=true}
                return
            end
        end
        if r and r.courier then pcall(remove,r.courier) end
        if r and fight and fight.run==r then finish(fight) end
        clearPre(r)
        for _,x in ipairs(r and r.friends or {}) do unpin(x) pcall(remove,x.ped,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED") end
        if not (r and r.van) then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        pcall(remove,r.van,(not me or inVan(me,r.van)) and "ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED" or nil)
    end
    -- A place between near and far metres away. Not one of the last few, and not one of the player's own.
    local recent={}
    -- street: only places whose height is known (shops and homes, not garages, which may be the player's own in the game)
    local function pickPlace(from,near,far,skip,street)
        local own={}
        for _,p in ipairs(c.get().properties) do own[#own+1]={x=p.coords[1],y=p.coords[2]} end
        local function usable(p)
            if p==skip or street and not tonumber(p[5]) then return false end
            for _,o in ipairs(own) do if flat(o,{x=p[3],y=p[4]})<60 then return false end end
            return true
        end
        local all={}
        for _,p in ipairs(c.places) do if usable(p) then all[#all+1]={p,flat(from,{x=p[3],y=p[4]}),recent[p] or 0} end end
        local list={}
        for _,x in ipairs(all) do if x[2]>=near and x[2]<=far then list[#list+1]=x end end
        if #list<5 then -- far from town: the closest ones, however far that is
            table.sort(all,function(a,b) return a[2]<b[2] end)
            list={}
            for _,x in ipairs(all) do if x[2]>=near and #list<6 then list[#list+1]=x end end
            if #list==0 then list=all end
        end
        table.sort(list,function(a,b) return a[3]<b[3] end) -- longest unused first
        local p=list[random(1,math.max(1,(#list+1)//2))][1]
        recent.n=(recent.n or 0)+1
        recent[p]=recent.n
        return p
    end
    local function aim(x,y,z,text)
        unpin(run)
        run.to={x=x,y=y,z=z or 0}
        run.pin=vh.marker_add(run.to,"objective")
        note(text)
    end
    local function startRun(kind,gang,p,pos)
        if run then return note("You're already on a job.") end
        local from=pickPlace(p and {x=p.coords[1],y=p.coords[2]} or pos,300,2200)
        run={kind=kind,gang=gang,id=p and p.id,from=from,stage=1,home=p and {p.coords[1],p.coords[2],p.coords[3]}}
        aim(from[3],from[4],0,(kind=="job" and gname(gang).." job: get the van at " or "Get the supply van at ")..from[2])
    end
    local vans={"speedo","burrito","rumpo","boxville","youga2"}
    for _,n in ipairs(vans) do if vh.find_model(n) then vh.log("Van for runs: "..n) break end end
    -- A clear spot about 5 m from the player, away from the car they came in
    local function parkingSpot(me,pos)
        local car=native("PLAYER::GET_PLAYERS_LAST_VEHICLE")
        local at=car and exists(car) and native("ENTITY::GET_ENTITY_COORDS",car,false) or nil
        local best
        for i=0,7 do
            local a=i*0.785
            local s={x=pos.x+math.cos(a)*5.5,y=pos.y+math.sin(a)*5.5,z=pos.z+0.4}
            if not at or flat(s,at)>6 then
                best=best or s
                if native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_COORD",me,s,true,false)==true then return s end
            end
        end
        return best or {x=pos.x+5.5,y=pos.y,z=pos.z+0.4}
    end
    local function nextStop(r)
        if r.kind~="supply" then
            local to=pickPlace(r.to,r.near or 900,3500,r.from)
            r.stop={to[3],to[4],0,"Deliver the van to "..to[2]}
        else r.stop={r.home[1],r.home[2],r.home[3],"Drive the supplies back to your business."} end
        r.stage=2
        aim(table.unpack(r.stop))
    end
    local function takeVan(r)
        local me=native("PLAYER::PLAYER_PED_ID")
        if run~=r or not me then return end
        local key
        for _,n in ipairs(vans) do key=key or vh.find_model(n) end
        local spot=parkingSpot(me,native("ENTITY::GET_ENTITY_COORDS",me,false))
        local van=key and vh.spawn_vehicle(key,spot,native("ENTITY::GET_ENTITY_HEADING",me))
        if van then
            if run~=r then return remove(van) end
            r.van=van
            native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",van,true,true)
            native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",van,false,0,false)
            native("PED::SET_PED_INTO_VEHICLE",me,van,-1)
            vh.wait(300)
            vh.log("Van run: van there, player inside: "..tostring(inVan(me,van)))
        else
            vh.log("Van run: no van could be made")
            note("No van was free. Use your own car.")
        end
        if run==r then nextStop(r) end
    end
    -- Pays for a finished job. won: it was a fight, which counts for the goals too.
    -- What a rise in reputation opens
    function sms.opened(k,was,now)
        local out={}
        for _,j in ipairs(byKey[k].v.jobs) do local n=byKey[k].jobs[j] if n>was and n<=now then out[#out+1]=sms.title(j) end end
        return out
    end
    local function payJob(r,gain,hit,won,pals)
        local rival,pay=r.foe or byKey[r.gang][3],jobPay(r.gang,r.kind,r.loot)
        if r.part then pay,gain=pay//2,gain//2 end
        dues[#dues+1]={function(d)
            c.count(d,"jobs")
            if won then c.count(d,"fights") end
            local was,g=rep(r.gang),byKey[r.gang]
            setRep(d,r.gang,gain)
            sms.setPals(d,r.gang,pals or gain//4)
            if rival then setRep(d,rival,-hit) end
            local now=d.world.rep[r.gang]
            sms.say(d,r.gang,was<60 and now>=60 and g.v.ally or was<40 and now>=40 and g.v.friendly or sms.one(r.gang,g.v.done))
            if sms.opened(r.gang,was,now)[1] then sms.say(d,r.gang,g.v.new) end
            if rival and rival==g[3] and sms.lastText(rival)~=byKey[rival].v.threat then sms.say(d,rival,byKey[rival].v.threat) end
        end,pay,gname(r.gang).." paid you "..dollars(pay)..", +"..gain.." reputation"..(sms.opened(r.gang,rep(r.gang),rep(r.gang)+gain)[1] and ". New job unlocked!" or "")}
    end
    local function failJob(r,why)
        stopRun()
        if not r.gang then return note(why) end -- your own business, nobody to let down
        change(function(d) setRep(d,r.gang,-5) sms.say(d,r.gang,sms.one(r.gang,byKey[r.gang].v.fail)) end,why.." "..gname(r.gang)..": -5 reputation")
    end
    -- Stash defence and gang wars: waves of enemies at one spot, with some of the gang beside you.
    local plans={defend={cars=true,waves={4,5,6},allies=2,away=30,gain=14,hit=5},war={cars=true,waves={7,9},allies=4,away=26,gain=15,hit=10},
        hit={waves={5,7},allies=0,away=24,hard=2,gain=14,hit=12,boss=true},steal={waves={5},allies=0,away=20},own={cars=true,waves={5,7},allies=0,away=28}}
    local function wave(r)
        local p=plans[r.kind]
        local n=r.wave+1
        r.next=nil
        local more=n<#p.waves
        local ok=start({gang=r.foe,kind=r.kind,cars=true,count=p.waves[n],guards=n==1 and r.pre and r.pre.foes,at=r.at,away=p.away,ally=r.gang,allies=n==1 and math.max(0,p.allies-(r.pre and #r.pre.allies or 0)) or 0,
            friends=n==1 and r.pre and r.pre.allies or r.friends,more=more,run=r,boss=p.boss and not more,hard=p.hard and p.hard*n,done=function(won,friends)
                if run~=r then return end
                r.friends=friends
                if won==nil then stopRun() note("Nobody turned up. The job is off.")
                elseif not won then failJob(r,"You left the fight.")
                elseif more then
                    r.next=vh.ticks()+6000
                    note(p.boss and "The guards are down. Here comes the boss, in yellow!" or ("Wave %d of %d beaten. More are coming."):format(n,#p.waves))
                elseif r.kind=="steal" then r.stage=3 note("They're down. Take the van!")
                elseif r.kind=="own" then
                    stopRun()
                    change(function(d,w) c.count(d,"fights") w.boost[r.id]=os.time()+1800 setRep(d,r.foe,-6) end,r.name.." earns half as much again for 30 minutes.")
                else stopRun() payJob(r,p.gain,p.hit,true) end
            end})
        if ok then r.wave=n r.friends=nil if n==1 then r.pre=nil end else r.next=vh.ticks()+3000 end
    end
    local function freeNow() freeRoam=nil return canInterrupt() end
    local robWave
    local function openFight(r)
        if not freeNow() then return note("Finish what you're doing in the story first.") end
        local pos=native("ENTITY::GET_ENTITY_COORDS",native("PLAYER::PLAYER_PED_ID"),false)
        unpin(r)
        r.stage,r.wave,r.at=2,0,{x=pos.x,y=pos.y,z=pos.z}
        if r.kind=="rob" then
            r.loot,r.n=0,0
            note("Stay close to fill your bag.")
            return robWave(r)
        end
        note(r.kind=="hit" and "Get through the guards to reach the boss!" or r.kind=="steal" and "They won't give it up without a fight."
            or r.kind=="own" and gname(r.foe).." are here for "..r.name..". See them off!" or r.kind=="war" and gname(r.foe).." are here. Win it for "..gname(r.gang).."!" or gname(r.foe).." are coming for the stash. Hold them off!")
        -- Guards and friends were there all along. Rivals who come for you drive up, so there is nothing to hide.
        wave(r)
    end
    local function caught() return native("PLAYER::IS_PLAYER_BEING_ARRESTED",native("PLAYER::PLAYER_PED_ID"),true)==true end
    -- Robbing a rival: money comes in while you stay, and so do more of them.
    local LOOT,FILL=15000,300
    local EVERY=9000
    function robWave(r)
        local n=r.n
        r.next=vh.ticks()+EVERY
        local count,hard=math.min(6,3+n//2),n
        if fight and fight.run==r then
            local up=0
            for _,x in ipairs(fight.foes) do if alive(x.ped) then up=up+1 end end
            count=math.min(count,12-up)
            if count<1 then return end
            reinforce(fight,count,r.at,28,hard)
            if n==2 or n==4 then note(n==2 and "More are coming!" or "They're sending everyone!") end
        elseif not start({gang=r.foe,kind="rob",cars=true,guards=r.pre and r.pre.foes,count=count,at=r.at,away=28,run=r,hard=hard,done=function() end}) then
            r.next=vh.ticks()+3000
            return
        end
        r.pre=nil
        r.n=n+1
    end
    -- Police stay out of it while the bag fills, unless they were after the player already. They come for the getaway.
    local function robLaw(r,d)
        if not on.police then return false end
        local me=native("PLAYER::PLAYER_PED_ID")
        local stars=native("PLAYER::GET_PLAYER_WANTED_LEVEL",me) or 0
        if r.clean==nil then r.clean=stars==0 end
        if r.cops then
            if not r.seen and vh.ticks()-r.cops>3000 then r.seen=true vh.log("Robbery police: "..stars.." stars after 3 s") end
            return stars>0 or vh.ticks()-r.cops<5000
        end
        if r.loot>0 and (d>25 or r.loot>=LOOT) then
            r.cops=vh.ticks()
            local want=r.loot<7500 and 2 or 3
            if stars<want then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me,want) end
            note("Police called. Lose them!")
            return true
        end
        if r.clean and stars>0 then native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me) end
        return false
    end
    local function robTick(r,pos)
        local d=flat(r.at,pos)
        r.hot=robLaw(r,d)
        if d<15 and r.loot<LOOT then
            r.loot=math.min(LOOT,r.loot+FILL)
            if r.loot==LOOT then note("Your bag is full. Get out of there!") end
        elseif d>150 and not r.hot then
            if r.loot==0 then return failJob(r,"You left with nothing.") end
            stopRun()
            return payJob(r,12,12,true)
        end
        if r.next and vh.ticks()>=r.next and d<60 then robWave(r) end
    end
    -- Debts: someone is waiting at the place. What they are like decides how each way of asking goes, and their first words give it away.
    local debtors={{"Ray","a_m_x_aa_genpopshabby_casual_mixed_low_00"},{"Dale","s_m_x_aa_factoryworker_00"},{"Luis","a_m_x_aa_daywear_casual_mixed_mid_00"},
        {"Benny","a_m_y_aa_nightlife_casual_mixed_mid_00"},{"Carla","a_f_x_aa_daywear_casual_mixed_mid_00"},{"Tasha","a_f_x_aa_genpop_casual_mixed_mid_00"},{"Nina","a_f_y_aa_nightlife_casual_mixed_mid_00"}}
    local asks={"Just give me the money and we're good.","Pay up, or this gets ugly.","Give me half and I never found you."}
    -- For each way of asking: what may happen and how likely. The last one is what is left.
    local moods={
        {"Oh no. Please, I just need a few more days.","I don't have it on me, I swear!",last="pay",{{"pay",0.5},{"again"}},{{"pay",0.5},{"run"}},{{"half"}}},
        {"I don't owe those clowns anything.","Did you not hear me? Get lost.",last="fight",{{"again"}},{{"pay",0.4},{"fight"}},{{"half",0.5},{"fight"}}},
        {"I've got some of it. Not all of it.","That's my rent money. Come on.",last="half",{{"half",0.6},{"again"}},{{"pay",0.3},{"run"}},{{"half"}}},
        {"Debt? You've got the wrong person.","Never heard of them. Honest.",last="run",{{"again",0.5},{"run"}},{{"pay",0.7},{"run"}},{{"again",0.6},{"run"}}}}
    local answers={pay="Okay, okay! It's all here. Take it.",half="Half? Deal. Here, take it and go.",run="Not today!",fight="Wrong move. Get over here, everyone!"}
    local function paidUp(r,text,fought) stopRun() note(text) payJob(r,11,0,fought) end
    local function health(x) return native("ENTITY::GET_ENTITY_HEALTH",x.ped) or 0 end
    -- Puts the debtor near the place once the player can see a spot there
    local function debtNear(r,pos)
        if r.making or fight or raid or flat(r.to,pos)>45 then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        local near=flat(r.to,pos)<16
        local spot,seen=clearSpot(me,{x=r.to.x,y=r.to.y,z=pos.z},4,random()*6.28)
        if not seen and near then spot,seen=clearSpot(me,pos,9,random()*6.28) end
        if not seen and not near then return end
        r.making=true
        vh.after(0,function()
            local who=debtors[random(1,#debtors)]
            local key=vh.find_model(who[2]) or vh.find_model("g_m_m_"..r.foe.."_00")
            local ped=key and vh.spawn_ped(key,spot,0.0)
            r.making=nil
            if not ped then
                if run==r and near then failJob(r,"Nobody was there.") end
                return
            end
            if run~=r then return remove(ped) end
            local x={ped=ped,name=who[1],mood=moods[random(1,#moods)]}
            r.friends,r.debtor,r.stage={x},x,2
            unpin(r)
            native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",ped,true,true)
            native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
            native("PED::SET_PED_KEEP_TASK",ped,true)
            x.hp=health(x)
            x.pin=vh.marker_add_for(ped,"objective")
            vh.log("Debt: "..x.name.." is there")
            note(x.name.." owes "..gname(r.gang).." money.")
        end)
    end
    local function say(x,lines,after) x.lines,x.line,x.till,x.after=lines,1,vh.ticks()+3200,after end
    local function quiet(x) x.lines,x.line,x.after,x.asking=nil,nil,nil,nil end
    local function escape(r,x)
        quiet(x)
        x.at=vh.ticks()
        x.hp=health(x)
        native("TASK::CLEAR_PED_TASKS",x.ped,true,false)
        native("TASK::TASK_FLEE_PED",x.ped,native("PLAYER::PLAYER_PED_ID"),3,0)
        native("PED::SET_PED_KEEP_TASK",x.ped,true)
        note(x.name.." is running! Catch them, but don't kill them.")
    end
    local function standOff(r,x)
        local pos=native("ENTITY::GET_ENTITY_COORDS",native("PLAYER::PLAYER_PED_ID"),false)
        quiet(x)
        r.at={x=pos.x,y=pos.y,z=pos.z}
        r.debtor,r.friends=nil,nil
        if not start({gang=r.foe,kind="debt",cars=true,count=4,at=r.at,away=18,run=r,done=function(won)
            if run~=r then return end
            if won==false then failJob(r,"They got away.") else paidUp(r,"You took what they owed.",won) end
        end}) then
            r.debtor,r.friends=x,{x}
            return escape(r,x)
        end
        -- They leave the fighting to their friends
        unpin(x)
        native("TASK::TASK_FLEE_PED",x.ped,native("PLAYER::PLAYER_PED_ID"),3,0)
        pcall(remove,x.ped,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED")
    end
    local function ask(r,x,way)
        local roll,got=random(),nil
        for _,o in ipairs(x.mood[2+way]) do if not got and (not o[2] or roll<o[2]) then got=o[1] end end
        if got=="again" and x.asked then got=x.mood.last end
        x.asking=nil
        x.asked=true
        vh.log("Debt: asked way "..way..", "..got)
        say(x,{{"You",asks[way]},{x.name,got=="again" and x.mood[2] or answers[got]}},function()
            if got=="again" then x.asking=true
            elseif got=="run" then escape(r,x)
            elseif got=="fight" then standOff(r,x)
            else
                r.part=got=="half"
                paidUp(r,got=="half" and "You took half of it." or x.name.." paid up.")
            end
        end)
    end
    local choiceHeld
    local function talk(r)
        local x=r.debtor
        if not x or x.at or x.lines or x.asking then return end
        if not freeNow() then return note("Finish what you're doing in the story first.") end
        local me=native("PLAYER::PLAYER_PED_ID")
        native("TASK::TASK_TURN_PED_TO_FACE_ENTITY",x.ped,me,-1,0.0,0.0,0.0)
        choiceHeld=true -- the A that began it does not skip the first line
        say(x,{{"You",gname(r.gang).." sent me. You owe them money."},{x.name,x.asked and x.mood[2] or x.mood[1]}},function() x.asking=true end)
    end
    -- The conversation box. Says whether it was drawn.
    local function talkFrame(r)
        local x=r.debtor
        if not x or not (x.lines or x.asking) then return false end
        local title,text,colour
        local pad=vh.pad() or {}
        local held=pad.left or pad.up or pad.right or pad.a or false
        local fresh=held and not choiceHeld
        choiceHeld=held
        for k=1,3 do vh.block_input(tostring(k)) end if vh.pad_on() then vh.block_input("pad") end -- A, not X: X would hit them
        if x.lines then
            local l=x.lines[x.line]
            title,text,colour=l[1],l[2],l[1]=="You" and 0xFF8FC8FF or 0xFFD05AFF
            if vh.ticks()>=x.till or vh.key_pressed("E") or fresh and pad.a then
                x.line,x.till=x.line+1,vh.ticks()+3200
                if not x.lines[x.line] then
                    local after=x.after
                    x.lines,x.line,x.after=nil,nil,nil
                    after()
                end
            end
        else
            title,text,colour=x.name..":  "..(x.asked and x.mood[2] or x.mood[1]),not UI.native and vh.pad_on() and "D-pad:   Left  Ask nicely      Up  Threaten      Right  Take half" or "[1] Ask nicely      [2] Threaten      [3] Take half",0xFFD05AFF
            for k,b in ipairs({"left","up","right"}) do
                if vh.key_pressed(tostring(k)) or fresh and pad[b] then ask(r,x,k) break end
            end
        end
        if UI.native then UI.talk(x.lines and title..": "..text or title) if not x.lines then UI.text(text) end return true end
        UI.box(0.22,0.80,0.56,0.093,0x101A21ED)
        UI.old(title,0.23,0.811,0.020,colour)
        UI.old(text,0.23,0.846,0.023,0xFFFFFFFF)
        return true
    end
    local function debtTick(r,pos)
        local x=r.debtor
        if not x then return end
        if not alive(x.ped) then return failJob(r,"Dead people don't pay.") end
        r.to=native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
        local far=flat(r.to,pos)
        if far>(x.at and 160 or 300) then return failJob(r,x.at and "They got away." or "You left without the money.") end
        if not x.at then
            if health(x)<x.hp then return escape(r,x) end -- you hit them first
            if far>8 and (x.lines or x.asking) then quiet(x) note("Go back and finish talking to "..x.name..".") end
        elseif not x.tired and (vh.ticks()-x.at>25000 or health(x)<x.hp) then
            x.tired=true
            native("TASK::CLEAR_PED_TASKS",x.ped,true,false)
            native("TASK::TASK_HANDS_UP",x.ped,120000,native("PLAYER::PLAYER_PED_ID"),-1,0)
            note(x.name.." gives up.")
        end
    end
    -- Drug runs: one pickup, three buyers against the clock. One buyer may be a trap, and people call the police.
    local DROPS=3
    local function nextDrop(r)
        r.drop=r.drop+1
        local from,to=r.to,pickPlace(r.to,300,1600)
        r.till=vh.ticks()+90000+floor(flat(from,{x=to[3],y=to[4]})*85)
        aim(to[3],to[4],0,("Drop %d of %d: %s"):format(r.drop,DROPS,to[2]))
    end
    local function takeDrugs(r) r.stage,r.drop=2,0 nextDrop(r) end
    local function sold(r)
        if r.drop>=DROPS then stopRun() return payJob(r,12,5) end
        nextDrop(r)
        if on.police and random()<0.35 and freeNow() then
            sms.peace=nil note("Someone saw the deal and called the police.")
            native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",native("PLAYER::PLAYER_PED_ID"),1)
        end
    end
    local function sell(r)
        if r.drop==r.trap and not fight and not raid and freeNow() then
            r.trap=nil
            local pos=native("ENTITY::GET_ENTITY_COORDS",native("PLAYER::PLAYER_PED_ID"),false)
            note("It's a trap! "..gname(r.foe).." want the drugs.")
            if start({gang=r.foe,kind="trap",cars=true,count=5,at={x=pos.x,y=pos.y,z=pos.z},away=22,run=r,done=function(won)
                if run~=r then return end
                if won==false then return failJob(r,"They got the drugs.") end
                r.till=vh.ticks()+120000
                note("Now hand it over.")
            end}) then return end
        end
        sold(r)
    end
    local jobText={drugs="pick up the drugs at ",defend="guard their stash at ",war="join their war at ",hit="a rival boss is at ",
        steal="steal the van at ",debt="collect a debt at ",rob="rob the stash at "}
    -- The getaway --------------------------------------------------------------
    -- A car waits near a side street. Once you're in it an alarm goes off somewhere. Three of the gang run out
    -- and get in, the police come, you lose them, then drop the crew off.
    -- Four seats or more; a different one each time. The van only if none of the cars exist.
    local getawayCars={}
    for _,n in ipairs({"stanier","primo","granger","baller2","tailgater","schafter2","fugitive","washington","asea","oracle","cavalcade","dubsta"}) do
        if vh.find_model(n) then getawayCars[#getawayCars+1]=n end
    end
    if #getawayCars==0 then getawayCars={"speedo"} end
    vh.log("Getaway cars: "..table.concat(getawayCars,", "))
    local lastGetaway
    local function crewAlive(r) local n=0 for _,x in ipairs(r.crew or {}) do if alive(x.ped) then n=n+1 end end return n end
    local function crewIn(r) local n=0 for _,x in ipairs(r.crew or {}) do if alive(x.ped) and inVan(x.ped,r.van) then n=n+1 end end return n end
    local function startGetaway(gang,pos)
        if run then return note("You're already on a job.") end
        local from=pickPlace(pos,300,1800,nil,true)
        run={kind="getaway",gang=gang,from=from,stage=1,crew={},ground=tonumber(from[5])}
        aim(from[3],from[4],0,gname(gang).." job: a getaway car is waiting near "..from[2]..".")
    end
    -- The car appears where it can't be seen, or close by if there's no such spot
    local function parkGetaway(r,me,pos)
        local d=flat(r.to,pos)
        if r.van or r.making or d>110 then return end
        -- The car goes at street level by the place. Without its height known, wait until the player is close (not up on a highway)
        local level=r.ground or pos.z
        if not r.ground and d>45 then return end
        local back=behindCamera()
        local cam=back and back+math.pi
        local spot,roads
        -- On the nearest road, never beside the building: places can sit inside or up against one
        if roadAt==nil then roadSpot(me) end
        if roadAt then
            local off=roadAt-(function(p) return p and (road.set_entity and ((p+31)&~15)-8 or p) end)(tonumber(tostring(road):match("(%x+)%s*$"),16))-8
            for k=0,7 do
                local a=(r.turn or 0)+k*0.8
                local want={x=r.to.x+math.cos(a)*15,y=r.to.y+math.sin(a)*15,z=level}
                if native("PATHFIND::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING",want,roadAt,roadAt+32,1,3.0,false)==true then
                    local s=road:vector(off)
                    -- Same level as the player (not an overpass), and nothing standing there already
                    local onLevel=s and math.abs(s.z-level)<3 and metres(s,r.to)<70
                    if onLevel then roads=true end
                    local taken=onLevel and select(2,pcall(native,"MISC::IS_POSITION_OCCUPIED",{x=s.x,y=s.y,z=s.z+1},3.0,false,true,true,false,false,me,false))==true
                    if onLevel and not taken and (d<40 or hidden(me,pos,cam,s)) then
                        spot,r.heading=s,road:f32(off+32) or 0.0
                        break
                    end
                end
            end
        end
        if not spot and not roads then -- no road close by: beside the place, as before
            for k=0,7 do
                local a=(r.turn or 0)+k*0.8
                local s={x=r.to.x+math.cos(a)*7,y=r.to.y+math.sin(a)*7,z=level+0.6}
                if d<40 or hidden(me,pos,cam,s) then spot,r.heading=s,math.deg(a)+90 break end
            end
        end
        if not spot then return end
        r.making=true
        vh.after(0,function()
            local ok,why=pcall(function()
                local name=getawayCars[random(1,#getawayCars)]
                if #getawayCars>1 and name==lastGetaway then name=getawayCars[random(1,#getawayCars)] end
                lastGetaway=name
                local key=vh.find_model(name)
                local car=key and vh.spawn_vehicle(key,{x=spot.x,y=spot.y,z=spot.z+0.5},r.heading or 0.0)
                if not car then return end
                if run~=r then return remove(car) end
                r.van,r.spot,r.placed=car,spot,vh.ticks()
                native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",car,true,true)
                native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",car,false,0,false)
                unpin(r)
                r.pin=vh.marker_add_for(car,"objective")
                vh.log("Getaway: car there, "..name.." "..tostring(native("ENTITY::GET_ENTITY_MODEL",car))..", "..tostring(native("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS",car)).." passenger seats")
            end)
            r.making=nil
            if not ok then vh.log("Getaway car: "..tostring(why)) end
        end)
    end
    local function alarm(r,pos)
        local bank=pickPlace(pos,500,1500,r.from,true)
        r.stage,r.bank=2,bank
        aim(bank[3],bank[4],0,"Pager: crew pickup at "..bank[2]..".")
        pcall(vh.audio.play,"pager.wav")
    end
    -- Direct seating is only a fallback for stuck or displaced passengers.
    local function seatPassenger(r,x)
        for offset=0,2 do
            local seat=(x.seat+offset)%3
            if native("VEHICLE::IS_VEHICLE_SEAT_FREE",r.van,seat)==true then
                native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",x.ped,true,false)
                native("PED::SET_PED_INTO_VEHICLE",x.ped,r.van,seat)
                x.seat=seat
                return
            end
        end
    end
    local function enterPassenger(r,x)
        if native("VEHICLE::IS_VEHICLE_SEAT_FREE",r.van,x.seat)~=true then return end
        local ok,why=pcall(native,"TASK::TASK_ENTER_VEHICLE",x.ped,r.van,10000,x.seat,2.0,0)
        if not ok then vh.log("Getaway: entry failed: "..tostring(why)) end
    end
    local function guardDriver(r)
        if run~=r or r.stage~=3 or not alive(r.van) then return end
        for _,x in ipairs(r.crew) do
            local ped=x.ped
            if alive(ped) and not inVan(ped,r.van) then
                local jacking=native("PED::IS_PED_JACKING",ped)==true
                local driver=native("PED::IS_PED_GETTING_INTO_A_VEHICLE",ped)==true
                    and native("PED::GET_SEAT_PED_IS_TRYING_TO_ENTER",ped)==-1
                if jacking or driver then
                    native("TASK::CLEAR_PED_TASKS_IMMEDIATELY",ped,true,false)
                    vh.log("Getaway: interrupted driver takeover, passenger "..x.seat)
                    if not x.retried then
                        x.retried=true
                        enterPassenger(r,x)
                    else seatPassenger(r,x) end
                end
            end
        end
        if vh.ticks()-r.boarding<16000 then vh.after(60,function() guardDriver(r) end) end
    end
    local function board(r,me)
        r.stage,r.boarding=3,vh.ticks()
        local pre=r.pre
        r.pre=nil
        r.crew=pre and pre.allies or {}
        r.friends=r.crew -- so a cancelled or failed job lets them go
        unpin(r)
        -- They waited out of sight, sometimes inside. Each comes running from somewhere you can't see, about 10 m off.
        local pos=native("ENTITY::GET_ENTITY_COORDS",me,false)
        local carAt=native("ENTITY::GET_ENTITY_COORDS",r.van,false) or pos
        local back=behindCamera()
        local cam=back and back+math.pi
        for i,x in ipairs(r.crew) do
            unpin(x)
            native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true)
            local spot
            for k=0,7 do
                local a=(back or 0)+(i-2)*0.35+(k%2==0 and 1 or -1)*(k//2)*0.4
                local s={x=carAt.x+math.cos(a)*10,y=carAt.y+math.sin(a)*10,z=carAt.z+0.3}
                if hidden(me,pos,cam,s) then spot=s break end
            end
            if spot then native("ENTITY::SET_ENTITY_COORDS",x.ped,spot,false,false,false,false,0.0) r.moved=(r.moved or 0)+1 end
            x.seat=i-1
            enterPassenger(r,x)
        end
        vh.after(60,function() guardDriver(r) end)
        vh.log(("Getaway: %d of %d crew moved to a hidden spot by the car"):format(r.moved or 0,#r.crew))
        r.far=nil
        note("Stop and wait for them to get in.")
    end
    local function seated(r,me)
        r.stage=4
        -- They keep ignoring what goes on outside: shot at, they would jump out
        if on.police then
            local stars=native("PLAYER::GET_PLAYER_WANTED_LEVEL",me) or 0
            if stars<3 then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me,3) end
            r.cops=vh.ticks()
        end
        note("Go! Lose the police.")
    end
    local function dropOffCrew(r)
        local n=crewAlive(r)
        local walk={}
        for _,x in ipairs(r.crew) do
            unpin(x)
            if alive(x.ped) then
                native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true)
                native("TASK::TASK_LEAVE_ANY_VEHICLE",x.ped,0,0)
                walk[#walk+1]=x
            else pcall(remove,x.ped,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED") end
        end
        vh.after(2500,function() for _,x in ipairs(walk) do if alive(x.ped) then pcall(native,"TASK::TASK_WANDER_STANDARD",x.ped,10.0,10) end end end)
        leaving[#leaving+1]={at=vh.ticks()+20000,foes=walk,cars={},patient=true}
        r.crew,r.friends={},nil
        stopRun()
        if n<3 then r.part=true end
        payJob(r,n==3 and 12 or 6,0)
        if n<3 then note(n.." of 3 made it. Half pay.") end
    end
    local function getawayTick(r,pos)
        local me=native("PLAYER::PLAYER_PED_ID")
        if not me then return end
        if caught() then return failJob(r,"You got arrested.") end
        if r.stage==1 then
            if not r.van then return parkGetaway(r,me,pos) end
            -- A car that landed badly (thrown, flipped, fell) is taken away and put somewhere else
            if r.placed and vh.ticks()-r.placed>2500 then
                local at=exists(r.van) and native("ENTITY::GET_ENTITY_COORDS",r.van,false)
                local bad=not alive(r.van) or not at or metres(at,r.spot)>5 or native("ENTITY::IS_ENTITY_UPSIDEDOWN",r.van)==true
                r.placed=nil
                if bad and not inVan(me,r.van) and (r.tries or 0)<4 then
                    r.tries=(r.tries or 0)+1
                    vh.log("Getaway: the car landed badly, placing it again")
                    unpin(r) pcall(remove,r.van) r.van=nil
                    r.turn=(r.turn or 0)+1.3
                    r.pin=vh.marker_add(r.to,"objective")
                    return
                end
            end
            if not alive(r.van) then return failJob(r,"The getaway car is wrecked.") end
            if inVan(me,r.van) then alarm(r,pos) end
            return
        end
        if not alive(r.van) then return failJob(r,"The getaway car is wrecked.") end
        if flat(native("ENTITY::GET_ENTITY_COORDS",r.van,false) or pos,pos)>300 then return failJob(r,"You left the getaway car behind.") end
        if r.stage==2 then
            if not r.rang and flat(r.to,pos)<90 then r.rang=true pcall(vh.audio.play,"alarm.wav") note("Alarm! Here they come.") end
            prep(r,r.to,pos,{allies=3,ally=r.gang,near=40})
            if r.pre and #r.pre.allies>=3 and flat(r.to,pos)<30 and inVan(me,r.van) and (native("ENTITY::GET_ENTITY_SPEED",r.van) or 0)<4 then board(r,me) end
            return
        end
        if crewAlive(r)==0 then return failJob(r,"The whole crew is down.") end
        if r.stage==3 then
            -- Whoever reaches the car gets in
            local carAt=native("ENTITY::GET_ENTITY_COORDS",r.van,false)
            for _,x in ipairs(r.crew) do
                if alive(x.ped) and not inVan(x.ped,r.van) and carAt then
                    local p=native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
                    local d=p and metres(p,carAt)
                    -- Give the door animation time to finish before recovering a stuck passenger.
                    local now=vh.ticks()
                    if d and now-r.boarding>1000 and not x.from then x.from=d end
                    if d and d<4.5 then x.door=x.door or now else x.door=nil end
                    if d and (x.door and now-x.door>4000 or not x.door and x.from and now-r.boarding>6000 and d>x.from-2 or now-r.boarding>15000) then
                        seatPassenger(r,x)
                    end
                end
            end
            if crewIn(r)>=crewAlive(r) then vh.log(("Getaway: crew seated as passengers after %.1f s"):format((vh.ticks()-r.boarding)/1000)) return seated(r,me) end
            if not r.far and vh.ticks()-r.boarding>4000 and carAt then
                r.far={}
                for _,x in ipairs(r.crew) do local p=alive(x.ped) and native("ENTITY::GET_ENTITY_COORDS",x.ped,false) r.far[#r.far+1]=p and ("%.0f"):format(metres(p,carAt)) or "-" end
                vh.log("Getaway: crew metres from the car after 4 s: "..table.concat(r.far," "))
            end
            if vh.ticks()-r.boarding>15000 and not r.seatWarning then
                r.seatWarning=true
                note("Waiting for free passenger seats. Keep the car stopped.")
            end
            return
        end
        -- stage 4: lose the police, 5: drive them to the drop-off
        -- Anyone who ended up outside, right by the car, gets back in
        local carAt=native("ENTITY::GET_ENTITY_COORDS",r.van,false)
        for _,x in ipairs(r.crew) do
            if carAt and alive(x.ped) and not inVan(x.ped,r.van) then
                local p=native("ENTITY::GET_ENTITY_COORDS",x.ped,false)
                if p and metres(p,carAt)<8 and (native("ENTITY::GET_ENTITY_SPEED",r.van) or 0)<6 then
                    seatPassenger(r,x)
                    if not r.back then r.back=true vh.log("Getaway: put someone back in the car") end
                end
            end
        end
        local stars=native("PLAYER::GET_PLAYER_WANTED_LEVEL",me) or 0
        if r.stage==4 then
            if not r.seen and r.cops and vh.ticks()-r.cops>3000 then
                r.seen=true vh.log("Getaway police: "..stars.." stars after 3 s")
                if stars==0 then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me,3) r.cops=vh.ticks() vh.log("Getaway police: asked again") end
            end
            if stars>0 or r.cops and vh.ticks()-r.cops<4000 then r.calm=nil return end
            r.calm=r.calm or vh.ticks()
            if vh.ticks()-r.calm<2000 then return end
            local to=pickPlace(pos,800,2500,r.bank,true)
            r.stage,r.stop=5,{to[3],to[4],0,"You lost them. Drop the crew at "..to[2].."."}
            return aim(table.unpack(r.stop))
        end
        if stars>0 then
            if not r.hot then r.hot=true unpin(r) note("The police are back on you. Lose them first.") end
            return
        elseif r.hot then r.hot=nil aim(table.unpack(r.stop)) end
        if flat(r.to,pos)<25 and inVan(me,r.van) and (native("ENTITY::GET_ENTITY_SPEED",r.van) or 0)<3 then dropOffCrew(r) end
    end
    local function startJob(kind,gang,pos)
        if kind=="getaway" then return startGetaway(gang,pos) end
        if kind=="job" then return startRun(kind,gang,nil,pos) end
        if run then return note("You're already on a job.") end
        local foe=byKey[gang][3]
        if not foe then -- nobody in particular, but never themselves or their partner
            local list={}
            for _,g in ipairs(gangs) do if g[1]~=gang and g[1]~=byKey[gang].friend then list[#list+1]=g[1] end end
            foe=list[random(1,#list)]
        end
        if sms.spec.list[kind] then return sms.spec.start(kind,gang,foe) end
        local from=pickPlace(pos,300,2500)
        run={kind=kind,gang=gang,foe=foe,from=from,stage=1}
        if kind=="drugs" and random()<0.5 then run.trap=random(1,DROPS) end
        aim(from[3],from[4],0,gname(gang).." job: "..jobText[kind]..from[2])
    end
    -- The player's own business: no pay, but it earns more for a while
    local function startOwn(p,i)
        if run then return note("You're already on a job.") end
        run={kind="own",foe=c.turf(p,gangs),id=p.id,name=c.name(i),stage=1}
        aim(p.coords[1],p.coords[2],p.coords[3],gname(run.foe).." want "..run.name..".")
    end
    -- A stolen van on its way: the same as any van run, apart from who may be waiting at the end
    local function hauling(r) return r.kind=="steal" and r.stage==2 and r.wave==nil end
    -- The gang whose van it is comes after it on the road, and gives up near the drop-off.
    local ambush
    local CHASE,BACKOFF=450,200
    local function gone(now)
        local me=native("PLAYER::PLAYER_PED_ID")
        for i=#leaving,1,-1 do
            local l=leaving[i]
            if now or vh.ticks()>=l.at then
                if l.first then l.at=l.first end
                table.remove(leaving,i)
                for _,x in ipairs(l.foes) do
                    local seen=not now and me and exists(x.ped) and native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",me,x.ped,true,false)==true
                    -- The getaway crew is never let go where it can be seen: they'd come back for the car
                    if seen and l.patient and vh.ticks()<l.at+60000 then leaving[#leaving+1]={at=vh.ticks()+3000,foes={x},cars={},patient=true,first=l.at}
                    else pcall(remove,x.ped,(seen or l.courier) and "ENTITY::SET_PED_AS_NO_LONGER_NEEDED" or nil) end
                end
                for _,car in ipairs(l.cars) do pcall(remove,car.van,"ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED") end
            end
        end
    end
    -- They turn round and drive off. A little later they are gone for good.
    local function backOff(f)
        local me=native("PLAYER::PLAYER_PED_ID")
        local here=native("ENTITY::GET_ENTITY_COORDS",me,false)
        fight,f.over,f.off=nil,true,true
        for _,x in ipairs(f.foes) do
            unpin(x)
            if alive(x.ped) then
                native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",x.ped,true)
                native("TASK::CLEAR_PED_TASKS",x.ped,true,false)
            end
        end
        for _,car in ipairs(f.cars) do
            local who=driver(car)
            local at=who and native("ENTITY::GET_ENTITY_COORDS",car.van,false)
            if at then
                local d=math.max(1,metres(at,here))
                local to={x=at.x+(at.x-here.x)/d*400,y=at.y+(at.y-here.y)/d*400,z=at.z}
                native("TASK::TASK_VEHICLE_DRIVE_TO_COORD",who,car.van,to,22.0,0,car.key,786468,10.0,-1.0)
            end
        end
        for _,x in ipairs(f.foes) do if alive(x.ped) and not x.riding then native("TASK::TASK_FLEE_PED",x.ped,me,3,0) end end
        leaving[#leaving+1]={at=vh.ticks()+15000,foes=f.foes,cars=f.cars}
        vh.log("Van chase: they backed off")
        if f.done then f.done(false,{}) end
    end
    local function vanChase(r,pos)
        local left=flat(r.to,pos)
        if fight then
            if #fight.cars>0 and fight.ready and left<BACKOFF then backOff(fight) end
            return
        end
        r.began=r.began or {x=pos.x,y=pos.y}
        if r.chased or raid or left<CHASE or flat(r.began,pos)<150 or vh.ticks()<(r.again or 0) then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if not inVan(me,r.van) or not freeNow() then return end
        r.again=vh.ticks()+8000
        ambush(r.foe,6,"chase",function(won)
            if run~=r then return end
            local f=r.chase
            note(won and "That's the last of them. Deliver the van." or f and f.off and "They're backing off. Deliver the van." or "You lost them. Deliver the van.")
        end,function(yes)
            if not yes then return end
            r.chased=true
            note(gname(r.foe)..(r.spec and " want the van!" or " want their van back!").." Lose them or make it to the drop-off.")
        end,r)
    end
    local function jobTick(r,pos)
        if caught() then return failJob(r,"You got arrested.") end
        if r.kind=="debt" and r.stage==1 then return debtNear(r,pos) end
        if r.stage==1 and not fight then
            local s=({defend={allies=2},war={allies=4},hit={foes=5,hard=2,away=24},steal={foes=5,away=20},rob={foes=3,away=28}})[r.kind]
            if s then s.gang,s.ally=r.foe,r.gang prep(r,r.to,pos,s) end
        end
        if r.stage~=2 then return end
        if r.kind=="rob" then return robTick(r,pos) end
        if r.kind=="debt" then return debtTick(r,pos) end
        if r.kind=="drugs" then
            if not fight and vh.ticks()>r.till then failJob(r,"Too slow. The buyer left.") end
        elseif flat(r.at,pos)>120 then failJob(r,"You left them to it.")
        elseif r.next and vh.ticks()>=r.next then wave(r) end
    end
    -- What the prompt of such a job says, and what a press does
    local function jobPrompt(r,me,pos)
        if r.debtor then
            local x=r.debtor
            if flat(r.to,pos)>(x.at and 4 or 5) or not alive(x.ped) then return end
            if native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true then return "Get out of your car" end
            if x.at and not x.tired and vh.ticks()-x.at<4000 then return end -- a head start
            if x.at then return "[E] Take the money",function() paidUp(r,x.name.." paid up.") end end
            return "[E] Talk to "..x.name,talk
        end
        if fight or r.kind=="debt" or r.stage==2 and r.kind~="drugs" or flat(r.to,pos)>25 then return end
        if native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true then return "Get out of your car" end
        if r.kind~="drugs" then
            if raid then return "Your own place is being raided" end
            if r.stage==3 then return "[E] Take the van",function() fadeTo(function() if run==r then r.wave=nil takeVan(r) end end) end end
            return ({war="[E] Start the gang war",hit="[E] Go after the boss",steal="[E] Take on the guards",rob="[E] Rob the stash",own="[E] Call them out"})[r.kind]
                or "[E] Guard the stash",openFight
        end
        if r.stage==1 then return "[E] Take the drugs",takeDrugs end
        if native("PLAYER::GET_PLAYER_WANTED_LEVEL",me)>0 then return "Lose the police first" end
        return "[E] Hand over the drugs",sell
    end
    local function handOver(r)
        if run~=r then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if r.van and me then
            for _=1,6 do
                if not inVan(me,r.van) then break end
                native("PED::_WARP_PED_OUT_OF_VEHICLE",me)
                vh.wait(250)
            end
            if run~=r then return end
        end
        stopRun() -- takes the van away, or only lets go of it if the player is somehow still inside
        if r.kind~="supply" then
            payJob(r,12,r.foe and 10 or 5,r.foe~=nil)
        else change(function(_,w) w.stock[r.id]=100 end,"Supplies delivered. Back to full.") end
    end
    -- The courier is a temporary job. No cash is held by a spawned entity.
    local pickup={}
    function pickup.fee(k) return rep(k)>=40 and 5 or 10 end
    function pickup.room(p,delivery)
        if p.rate or p.id=="345857" or p.kind=="business" then return end
        if delivery then return p.balance end
        return math.max(0,(c.capacity(p) or 1000000000)-p.balance)
    end
    function pickup.space(d,id,delivery)
        local total,slots=0,{}
        for _,p in ipairs(d.properties) do
            local room=pickup.room(p,delivery)
            if room and room>0 and (not id or p.id==id) then
                slots[#slots+1]={p=p,room=room}
                total=total+room
            end
        end
        return total,slots
    end
    function pickup.net(r,value) return value-value*r.fee//100 end
    function pickup.limit(r)
        return pickup.space(c.get(),r.id)*100//(100-r.fee)
    end
    -- Divide across the eligible balances (delivery) or spare capacity (pickup).
    -- Work on a copy so the fee, all debits and the bag credit commit together.
    function pickup.move(r,d,gross)
        local room,slots=pickup.space(d,r.id,r.delivery)
        local net=pickup.net(r,gross)
        local left=r.delivery and gross or net
        if left<=0 or left>room then return false end
        table.sort(slots,function(a,b)
            if a.room==b.room then return a.p.id<b.p.id end
            return a.room<b.room
        end)
        for i,s in ipairs(slots) do
            local count=#slots-i+1
            local n=math.min(s.room,(left+count-1)//count)
            s.p.balance=s.p.balance+(r.delivery and -n or n)
            left=left-n
        end
        assert(left==0)
        if r.delivery then d.carry=(d.carry or 0)+net end
        return true
    end
    function pickup.add(r,d,gross)
        assert(pickup.move(r,d,gross),"pickup capacity changed")
    end
    function pickup.receipt(r,gross)
        local net=pickup.net(r,gross)
        return dollars(net).." to "..r.label.."  |  "..gname(r.gang).." fee "..dollars(gross-net)
    end
    function pickup.arrive(r,me)
        local spot=roadSpot(me,function() vh.wait(15) end)
        if not spot or run~=r then return end
        local model=vh.find_model("speedo")
        local person=vh.find_model("g_m_m_"..r.gang.."_00")
        if not model or not person then return end
        local van=vh.spawn_vehicle(model,{x=spot.x,y=spot.y,z=spot.z+0.5},spot.heading)
        if not van then return end
        if run~=r then remove(van) return end
        r.van=van
        native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",van,true,true)
        native("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",van,false,0,false)
        native("VEHICLE::SET_VEHICLE_HANDBRAKE",van,true)
        local ped=vh.spawn_ped(person,{x=spot.x+2,y=spot.y,z=spot.z+0.5},spot.heading)
        if not ped then return end
        if run~=r then remove(ped) return end
        r.courier=ped
        native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY",ped,true,true)
        native("PED::SET_PED_RELATIONSHIP_GROUP_HASH",ped,native("PED::GET_PED_RELATIONSHIP_GROUP_HASH",me) or ALLY)
        native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
        native("PED::SET_PED_INTO_VEHICLE",ped,van,-1)
        vh.wait(300)
        if run~=r or not inVan(ped,van) then return end
        r.pin=vh.marker_add_for(van,"objective")
        if not r.pin then return end
        r.ready=true
        note(gname(r.gang)..(r.delivery and " delivery" or " pickup").." marked. Go to the back of the van. Fee "..r.fee.."%.")
    end
    function pickup.order(k,id,label,fee,delivery,offered)
        if run or fight or raid or seeking or c.busy() then return note("Finish your current activity first.") end
        local available=pickup.space(c.get(),id,delivery)
        if available<=0 then return note(delivery and "No stash cash available." or "No stash space available.") end
        if fee~=pickup.fee(k) then return note("The fee changed. Request again.") end
        local me=native("PLAYER::PLAYER_PED_ID")
        if not me or not c.fit(me) or caught() then return note("Pickup unavailable right now.") end
        local interior=native("INTERIOR::GET_INTERIOR_FROM_ENTITY",me)
        if tostring(interior)~="0" and tostring(interior)~="-1" then return note("Go outside near a road to request a van.") end
        local r={kind="pickup",gang=k,id=id,label=label,fee=fee,till=vh.ticks()+300000,
            delivery=delivery,limit=delivery and math.min(offered,available) or nil}
        run=r
        c.close()
        vh.after(0,function()
            if run~=r then return end
            local ok,why=pcall(pickup.arrive,r,me)
            if not ok then vh.log("Pickup: "..tostring(why)) end
            if run==r and not r.ready then stopRun() note("No pickup available. Try another road. No fee charged.") end
        end)
    end
    function G.pickupRows(k,delivery)
        local fee=pickup.fee(k)
        local out={}
        local function add(id,label,room)
            if delivery then
                if room>0 then
                    out[#out+1]={title=label,sub=id and "Collect from this stash" or "Draw evenly from funded stashes",right=dollars(room),
                        ask={text="Request cash delivery?",detail=fee.."% fee. Pick an amount at the van.",yes="Order",calm=true},
                        go=function() pickup.order(k,id,label,fee,true,room) end}
                end
                return
            end
            out[#out+1]={title=label,sub=not id and "Split evenly where space allows" or "Deliver to this stash",right=room>0 and ">" or "Full",
                ask=room>0 and {text="Send a pickup van?",detail=fee.."% fee on deposits only",yes="Order",calm=true} or nil,
                go=function() pickup.order(k,id,label,fee) end}
        end
        local d=c.get()
        local total,slots=pickup.space(d,nil,delivery)
        if #slots==0 then
            if delivery then
                return {{title="No stash cash",sub="Deposit cash in a stash first",right="",go=function() note("No stash cash available.") end}},
                    {title="Delivery source",sub="No fee charged"}
            end
            return {{title="No space available",sub="Free space or claim a stash first",right="",go=function() note("No stash space available.") end}},
                {title="Pickup destination",sub="No fee charged"}
        end
        add(nil,"All stashes",total)
        for i,p in ipairs(d.properties) do
            local room=pickup.room(p,delivery)
            if room then add(p.id,c.name(i),room) end
        end
        return out,{title=delivery and "Delivery source" or "Pickup destination",sub=gname(k).."  /  "..fee.."% fee  /  5 minutes"}
    end
    function pickup.live(r)
        return run==r and r.ready and vh.ticks()<r.till and alive(r.van) and alive(r.courier) and inVan(r.courier,r.van)
    end
    function pickup.rear(r,me,pos)
        if not pos or not pickup.live(r) or driving(me) or native("ENTITY::GET_ENTITY_SPEED",r.van)>1 then return false end
        local back=native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",r.van,{x=0,y=-3.2,z=0})
        return back and metres(pos,back)<2.0 and math.abs(pos.z-back.z)<2
    end
    function pickup.collect(r,me)
        local balance=pickup.space(c.get(),r.id,true)
        local available=math.min(r.limit,balance)
        local fit=c.fit(me) and not caught()
        if not fit or r.quote and (r.quote>available or vh.ticks()>r.quoteUntil) then
            r.quote,r.input=nil,nil
        end
        local msg
        if not fit then msg="Delivery locked   [Q] Dismiss van"
        elseif r.quote then
            local net=pickup.net(r,r.quote)
            msg="Take "..dollars(r.quote).."   Fee "..dollars(r.quote-net).."   Bag +"..dollars(net).."   [Y] Collect   [Q] Cancel"
        elseif available==0 then msg="No stash cash left   [Q] Dismiss van"
        else
            msg="Amount $"..(r.input or "").."_   [E] "..(r.input and "Review" or "All "..dollars(available)).."   [R] Erase   [Q] Cancel"
        end
        UI.box(0.19,0.86,0.62,0.05,0x3A1030DC)
        UI.text(msg,0.5,0.872,0.022,0xFFFFFFFF,1)
        if vh.key_pressed("Q") then
            if r.quote or r.input then r.quote,r.input=nil,nil else stopRun() note("Delivery cancelled. No fee charged.") end
        elseif fit and r.quote then
            if vh.key_pressed("Y") then
                local gross,d=r.quote,c.copy()
                r.quote,r.input=nil,nil
                if not pickup.move(r,d,gross) then note("Stash balance changed. Nothing taken.")
                elseif c.commit(d) then
                    local net=pickup.net(r,gross)
                    stopRun()
                    note(dollars(net).." added to your bag. "..gname(r.gang).." kept "..dollars(gross-net)..".")
                end
            end
        elseif fit and available>0 then
            for n=0,9 do
                if vh.key_pressed(tostring(n)) and #(r.input or "")<10 then r.input=(r.input or "")..n end
            end
            if vh.key_pressed("R") and r.input then r.input=#r.input>1 and r.input:sub(1,-2) or nil end
            r.input=vh.pad_amount(r.input or "") if r.input=="" then r.input=nil end
            if vh.key_pressed("E") then
                local amount=tonumber(r.input) or available
                if amount>0 and amount<=available then r.quote=amount r.quoteUntil=vh.ticks()+15000
                else note("Enter an amount from $1 to "..dollars(available)..".") end
            end
        end
        return true
    end
    function pickup.frame(r,me,pos)
        if not pickup.rear(r,me,pos) then r.quote,r.input=nil,nil return false end
        if r.delivery then return pickup.collect(r,me) end
        local amount=math.min(c.get().carry or 0,pickup.limit(r))
        if amount~=r.quote or r.quote and vh.ticks()>r.quoteUntil then r.quote=nil end
        local fit=c.fit(me) and not caught()
        if not fit then r.quote=nil end
        local msg=r.quote and pickup.receipt(r,amount).."   [Y] Send   [Q] Cancel"
            or "[E] Cash "..dollars(amount).."   [L] Backpack loot   [Q] Dismiss van"
        if not fit then msg="Pickup locked   [Q] Dismiss van" end
        UI.box(0.19,0.86,0.62,0.05,0x3A1030DC)
        UI.text(msg,0.5,0.872,0.022,0xFFFFFFFF,1)
        if vh.key_pressed("Q") then
            if r.quote then r.quote=nil else stopRun() note("Pickup finished.") end
        elseif not fit then return true
        elseif r.quote then
            if vh.key_pressed("Y") then
                r.quote=nil
                local d=c.copy()
                pickup.add(r,d,amount)
                d.carry=d.carry-amount
                if c.commit(d) then note("Sent. "..pickup.receipt(r,amount)) end
            end
        elseif vh.key_pressed("E") then
            if amount>0 then r.quote=amount r.quoteUntil=vh.ticks()+15000 else note("No carried cash or no room left.") end
        elseif vh.key_pressed("L") then
            local room=pickup.limit(r)
            if room==0 then note("No room left.") return true end
            c.loot({name=r.label,room=room,add=function(d,n) pickup.add(r,d,n) end,
                receipt=function(n) return pickup.receipt(r,n) end,
                valid=function() return pickup.rear(r,me,native("ENTITY::GET_ENTITY_COORDS",me,false)) and c.fit(me) and not caught() end},pos)
        end
        return true
    end
    local function runTick(pos)
        local r=run
        if r and not r.logged then r.logged=true vh.log("Job running: "..r.kind..(r.gang and " for "..r.gang or "")) end
        if r and r.kind=="pickup" then
            if vh.ticks()>=r.till or caught() or r.ready and not pickup.live(r) then
                stopRun() note(r.delivery and "Delivery ended." or "Pickup ended.")
            end
            return
        end
        if r and r.kind=="getaway" then return getawayTick(r,pos) end
        if r and r.spec then return sms.spec.tick(r,pos) end
        if r and r.foe then
            if not hauling(r) then return jobTick(r,pos) end
            if caught() then return failJob(r,"You got arrested.") end
            if r.van and r.stage==2 and not fade then vanChase(r,pos) end
        end
        if not r or not r.van or r.stage~=2 or fade then return end
        local me=native("PLAYER::PLAYER_PED_ID")
        if not alive(r.van) then stopRun() return note("The van is wrecked. The run is off.") end
        if flat(native("ENTITY::GET_ENTITY_COORDS",r.van,false),pos)>400 then stopRun() return note("You left the van behind. The run is off.") end
        local out=not inVan(me,r.van)
        if out~=(r.out or false) then
            r.out=out
            unpin(r)
            if out then r.pin=vh.marker_add_for(r.van,"objective") note("Get back in the van.")
            else aim(table.unpack(r.stop)) end
        end
    end
    -- Every frame. True while it has the screen or the button, so nothing else reacts to the same press.
    function G.busy() return run~=nil or fight~=nil end
    function G.frame()
        if fade then drawFade() return true end
        local r=run
        if r and r.spec then sms.spec.frame(r) end
        if not r or c.busy() or c.phoneOpen() then return false end
        local me=native("PLAYER::PLAYER_PED_ID")
        local pos=me and native("ENTITY::GET_ENTITY_COORDS",me,false)
        if not pos then return false end
        local text,act
        if r.kind=="pickup" then return pickup.frame(r,me,pos) end
        local haul=hauling(r)
        if haul and fight then return false end
        if r.kind=="getaway" then return false end
        if talkFrame(r) then return true end
        if r.spec then
            text,act=sms.spec.prompt(r,me,pos)
            if not text then return false end
        elseif r.foe and not haul then
            text,act=jobPrompt(r,me,pos)
            if not text then return false end
        elseif r.stage==1 then
            if flat(r.to,pos)>14 then return false end
            if native("PED::IS_PED_IN_ANY_VEHICLE",me,false,false,false)==true then text="Get out of your car to take the van"
            else text,act="[E] Take the van",takeVan end
        else
            if flat(r.to,pos)>30 then return false end
            if not r.van then text,act="[E] Deliver",handOver
            elseif not inVan(me,r.van) then return false
            elseif native("ENTITY::GET_ENTITY_SPEED",r.van)>3 then text="Stop to deliver"
            else text,act="[E] Deliver the van",handOver end
        end
        UI.ask(text)
        UI.box(0.34,0.86,0.32,0.05,0x3A1030DC)
        UI.old(text,0.5,0.872,0.024,0xFFFFFFFF,1)
        local press=vh.key_pressed("E") -- X too, see controller.lua
        if act and press then if r.foe and not haul then act(r) else fadeTo(function() act(r) end) end end
        return act~=nil
    end

    sms.spec=require("gang_jobs")({note=note,gname=gname,flat=flat,pickPlace=pickPlace,aim=aim,start=start,prep=prep,stopRun=stopRun,failJob=failJob,payJob=payJob,
        freeNow=freeNow,caught=caught,inVan=inVan,driving=driving,alive=alive,exists=exists,remove=remove,unpin=unpin,fadeTo=fadeTo,takeVan=takeVan,vanChase=vanChase,
        run=function() return run end,setRun=function(r) run=r end,fighting=function() return fight~=nil end,fading=function() return fade~=nil end,
        raiding=function() return raid~=nil end,police=function() return on.police end,
        -- For moving vans, holding out and the boat
        roadSpot=roadSpot,nodeNear=nodeNear,spawn=spawn,relations=relations,nextStop=nextStop,places=c.places,base=function(kind) return sms.spec.list[kind].pay end,
        ambush=function(...) return ambush(...) end,left=function() return fight and fight.ready and fight.left end,
        reinforce=function(...) if fight then reinforce(fight,...) end end,
        mine=function(p) for _,o in ipairs(c.get().properties) do if flat({x=o.coords[1],y=o.coords[2]},{x=p[3],y=p[4]})<60 then return true end end return false end})
    -- Raids --------------------------------------------------------------------
    -- Kept across mod reloads, so an update doesn't reset the waits
    local function since(k) local t=vh.kept(k) if math.type(t)~="integer" or t>vh.ticks() then return nil end return t end
    local lastRaid,lastAmbush=since("lastRaid") or -1e9,since("lastAmbush") or -1e9
    local function owned(id) for i,p in ipairs(c.get().properties) do if p.id==id then return p,i end end end
    local function dropRaid() unpin(raid) clearPre(raid) raid=nil end
    local function lose(r)
        local p=owned(r.id)
        if not p then return end
        local gone=p.balance*(30-8*up(r.id,"security"))//100
        change(function(d) for _,x in ipairs(d.properties) do if x.id==r.id then x.balance=math.max(0,x.balance-gone) end end end,
            gname(r.gang).." raided "..r.name.." and took "..dollars(gone)..".")
    end
    local function callRaid(p,i,gang)
        raid={id=p.id,gang=gang,name=c.name(i),guard=read("guard",p.id),at={x=p.coords[1],y=p.coords[2],z=p.coords[3]},till=vh.ticks()+300000}
        raid.pin=vh.marker_add(raid.at,"objective")
        if raid.pin then vh.marker_colour(raid.pin,"red") end
        lastRaid=vh.ticks() vh.keep("lastRaid",lastRaid)
        note(gname(gang).." are raiding "..raid.name.."! Get there within 5 minutes.")
        pcall(vh.audio.play,"stash.wav")
    end
    local function raidTick(pos)
        local r=raid
        if not r or r.fighting then return end
        if not owned(r.id) then return dropRaid() end
        if vh.ticks()>r.till then
            dropRaid()
            local def=r.guard or r.friend
            if def and random()<(r.guard and 0.7 or 0.5) then note(gname(def).." fought off the raid on "..r.name..".") else lose(r) end
        elseif flat(r.at,pos)>=60 then
            if r.guard and not fight then prep(r,r.at,pos,{allies=3,ally=r.guard,near=75}) end
        elseif not fight and not run then
            r.fighting=true
            local pre=r.pre
            r.pre=nil
            if r.friend then note(gname(r.friend).." are driving over to help.") end
            start({gang=r.gang,kind="raid",cars=true,count=7,at=r.at,away=9,ally=r.guard,helpers=r.friend and 4,helperGang=r.friend,friends=pre and pre.allies,allies=3-(pre and #pre.allies or 0),done=function(won)
                dropRaid()
                if won then note("You saved "..r.name..". Nothing was taken.") beat(r.gang)
                elseif won==false then lose(r) end
            end})
        end
    end
    local function anger(k) return clamp((40-rep(k))/100,0,1.4) end

    -- Ambush and payback -------------------------------------------------------
    -- began(true or false) tells whether it starts
    -- Road searches share the flag declared with the current job.
    function ambush(gang,count,kind,done,began,job)
        local pos=G.pos
        local me=native("PLAYER::PLAYER_PED_ID")
        if not pos or not me or fight or seeking then return false end
        seeking=true
        vh.after(0,function()
        local ok,spot=pcall(roadSpot,me,function() vh.wait(15) end)
        seeking=false
        if not ok then vh.log("Gang car, road: "..tostring(spot)) spot=nil end
        -- None while driving: they have nowhere to drive up from
        if fight or not exists(me) or job and run~=job or not spot and driving(me) then if began then began(false) end return end
        pos=native("ENTITY::GET_ENTITY_COORDS",me,false) or pos
        if began then began(true) end
        start({gang=gang,kind=kind or "ambush",count=count,at={x=pos.x,y=pos.y,z=pos.z},away=24,behind=true,spot=spot,run=job,done=done or function(won)
            if won then note("You fought off "..gname(gang)..".") beat(gang)
            elseif won==false then
                local you=native("PLAYER::PLAYER_PED_ID")
                note(you and alive(you) and "You got away from "..gname(gang).."." or "The fight with "..gname(gang).." is over.")
            end
        end})
        if job then job.chase=fight end
        end)
        return true
    end
    local function hostile()
        local total,list=0,{}
        for _,g in ipairs(gangs) do local a=anger(g[1]) if a>0 then total=total+a list[#list+1]={g[1],a} end end
        if total==0 then return nil,0 end
        local r=random()*total
        for _,x in ipairs(list) do r=r-x[2] if r<=0 then return x[1],x[2] end end
        return list[#list][1],list[#list][2]
    end
    -- The carried bag was lost. If a gang did it, there is a chance to take it back.
    function G.lost(bag,pos,arrested)
        local foe=lastFoe
        if arrested or not foe or not pos or not (fight or vh.ticks()-foe.at<60000) then return end
        unpin(owed)
        owed={gang=foe.gang,amount=bag,at={x=pos.x,y=pos.y,z=pos.z},from=vh.ticks()+20000,till=vh.ticks()+600000}
        owed.pin=vh.marker_add(owed.at,"objective")
        note(gname(foe.gang).." have your bag. You have 10 minutes to take back "..dollars(bag)..".")
    end
    local function owedTick(pos)
        local o=owed
        if not o or o.fighting then return end
        if vh.ticks()>o.till then
            unpin(o) clearPre(o) owed=nil
            return note(gname(o.gang).." got away with your bag.")
        end
        if not fight and vh.ticks()>=o.from then prep(o,o.at,pos,{foes=6,gang=o.gang,away=6,near=60}) end
        if vh.ticks()<o.from or fight or flat(o.at,pos)>50 then return end
        o.fighting=true
        local pre=o.pre
        o.pre=nil
        start({gang=o.gang,kind="payback",guards=pre and pre.foes,count=6,at=o.at,away=6,done=function(won)
            o.fighting,o.from=nil,vh.ticks()+30000
            if not won then return end
            unpin(o) owed=nil
            change(function(d) d.carry=(d.carry or 0)+o.amount end,"You got your bag back: "..dollars(o.amount)..".")
            beat(o.gang)
        end})
    end

    -- Clock --------------------------------------------------------------------
    local second,born=0,since("born")
    if not born then born=vh.ticks() vh.keep("born",born) end
    -- Job texts: one at a time, at least 15 minutes apart, also when the mod reloads
    sms.gap,sms.lasts=900000,600
    sms.asked=since("lastAsk") or born
    function sms.offerJob()
        local list={}
        for _,g in ipairs(gangs) do
            local n=rep(g[1])
            for _=1,n>=40 and 3 or n>=0 and 1 or 0 do list[#list+1]=g end
        end
        if #list==0 then return end
        sms.asked=vh.ticks()
        vh.keep("lastAsk",sms.asked)
        sms.offer(list[random(1,#list)])
    end
    function sms.offer(g)
        local kind=sms.pickJob(g[1])
        local t=g.v.ask[kind]
        change(function(d,w) sms.say(d,g[1],t) w.offer={g=g[1],kind=kind,till=os.time()+sms.lasts} end,c.chat()~=g[1] and g[2]..": "..t or nil)
    end
    -- The player asks for work in the chat, and the offer comes back a moment later. False: not now.
    function sms.request(k)
        if run or raid or fight or c.busy() then note("Finish your current activity first.") return false end
        local o=sms.offerNow()
        if o and o.g==k or sms.waiting==k then return true end
        if sms.waiting then note("Wait for "..gname(sms.waiting).." to answer first.") return false end
        local d=c.copy()
        world(d).offer=nil -- one offer at a time
        sms.say(d,k,"yo got any work?",true)
        if not c.commit(d) then return false end
        sms.waiting,sms.asked=k,vh.ticks()
        vh.keep("lastAsk",sms.asked)
        vh.after(1200,function()
            if sms.waiting~=k then return end -- another save was loaded
            sms.waiting=nil
            if not run then sms.offer(byKey[k]) end
        end)
        return true
    end
    -- Tip-offs: rare, at least 20 minutes apart, also when the mod reloads
    local TIPGAP=1200000
    local lastTip=vh.kept("lastTip")
    if math.type(lastTip)~="integer" or lastTip>vh.ticks() then lastTip=nil end
    local function minute(me,pos,outside,wanted)
        local d=c.get()
        local w=type(d.world)=="table" and d.world or {}
        local heat,carry=heatNow(),d.carry or 0
        local n=carry>=5000 and math.min(6,1+carry//15000) or -2
        if clamp(heat+n,0,100)~=heat then heatUp(n) end
        for id,at in pairs(type(w.due)=="table" and w.due or {}) do
            local _,i=owned(id)
            if os.time()>=int(at) then change(function(_,x) x.due[id]=nil x.stock[id]=100 end,i and "Supplies have arrived at "..c.name(i).."." or nil) end
        end
        for id,g in pairs(type(w.guard)=="table" and w.guard or {}) do
            if rep(g)<40 or not owned(id) then change(function(_,x) x.guard[id]=nil end,gname(g).." stopped protecting one of your places.") end
        end
        if on.police and not fight and wanted==0 and outside and carry>=10000 and heat>=60 and (not lastTip or vh.ticks()-lastTip>=TIPGAP) and random()<0.05 and canInterrupt() then
            lastTip=vh.ticks()
            vh.keep("lastTip",lastTip)
            note("Someone tipped off the police about your bag.")
            native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me,1)
        end
        if on.raids and not raid and not fight and not run and vh.ticks()-born>600000 and vh.ticks()-lastRaid>1200000 then
            local list={}
            for i,p in ipairs(d.properties) do
                if p.balance>=2000 and flat({x=p.coords[1],y=p.coords[2]},pos)>150 then list[#list+1]={p,i} end
            end
            if #list>0 then
                local x=list[random(1,#list)]
                local gang,odds=c.turf(x[1],gangs),1
                -- Turf of a gang that likes you: another gang may still try, less often
                local friend
                if anger(gang)<=0 then friend,gang=gang,hostile() odds=0.5 end
                if gang and random()<anger(gang)*0.05*odds*(1+heat/100)*(1-0.25*up(x[1].id,"security")) and canInterrupt() then callRaid(x[1],x[2],gang) raid.friend=friend end
            end
        end
        if on.texts and not sms.offerNow() and not run and not fight and not raid and not owed and wanted==0
            and not sms.waiting and vh.ticks()-sms.asked>=sms.gap and random()<0.2 and canInterrupt() then sms.offerJob() end
    end
    function G.tick()
        local me=native("PLAYER::PLAYER_PED_ID")
        if not me then return end
        local pos=native("ENTITY::GET_ENTITY_COORDS",me,false)
        G.pos=pos
        if pos and lastAt and flat(lastAt,pos)>80 then jumpedAt=vh.ticks() end
        lastAt=pos
        flush()
        gone()
        watch(pos) raidTick(pos) owedTick(pos) runTick(pos)
        second=second+1
        if second%30~=0 then return end
        freeRoam=nil
        local inside=tostring(native("INTERIOR::GET_INTERIOR_FROM_ENTITY",me))
        local outside=inside=="0" or inside=="-1"
        local wanted=native("PLAYER::GET_PLAYER_WANTED_LEVEL",me)
        local carry=c.get().carry or 0
        if on.ambush and not (run and (hauling(run) or run.kind=="getaway" or run.kind=="pickup" or run.spec)) and carry>=2000 and outside and wanted==0 and not fight and not raid
            and vh.ticks()-lastAmbush>900000 then
            local gang,a=hostile()
            if gang and random()<math.min(0.25,carry/120000)*a*(0.5+heatNow()/100) and canInterrupt() then
                ambush(gang,math.min(10,5+carry//15000),nil,nil,function(yes)
                    if not yes then return end
                    lastAmbush=vh.ticks() vh.keep("lastAmbush",lastAmbush)
                    note(gname(gang).." want your bag!")
                end)
            end
        end
        if second%60==0 then minute(me,pos,outside,wanted) end
    end
    local function clock(t) local s=math.max(0,t-vh.ticks())//1000 return ("%d:%02d"):format(s//60,s%60) end
    function G.line()
        if run and run.kind=="pickup" then return run.ready and (run.delivery and "Collect from " or "Rear of van  /  ")..run.label.."  /  "..run.fee.."%  /  "..clock(run.till) or "Finding a van..." end
        if run and run.chase and fight==run.chase then return "Lose them   "..("%.1f km to go"):format(flat(run.to,G.pos or run.to)/1000) end
        local bag=run and run.loot and "Loot "..dollars(run.loot).."   " or ""
        if fight and fight.ready then if fight.boss and fight.bossDown then return (fight.left or 0).." guards left" end if fight.boss then return "The boss and "..math.max(0,(fight.left or #fight.foes)-1).." guards left" end return bag..(run and fight.run==run and run.wave and plans[run.kind] and #plans[run.kind].waves>1 and "Wave "..run.wave.." of "..#plans[run.kind].waves.."   " or "")..(fight.left or #fight.foes).." "..gname(fight.gang).." left" end
        if raid then return "Raid at "..raid.name.."   "..clock(raid.till) end
        if owed then return "Get your bag back   "..clock(owed.till) end
        if run and run.spec then return sms.spec.line(run,clock) end
        if run and run.kind=="getaway" then
            local r=run
            if r.stage==1 then return r.van and "Get in the getaway car" or "Find the getaway car" end
            if r.stage==2 then return "Pick up the crew" end
            if r.stage==3 then return "Wait for the crew" end
            if r.stage==4 then return "Lose the police   "..crewAlive(r).." of 3 in the car" end
            return r.hot and "Lose the police" or "Drop off the crew   "..crewAlive(r).." of 3"
        end
        if run and run.foe and not hauling(run) then
            if run.kind=="rob" and run.stage==2 then return bag..(flat(run.at,G.pos or run.at)<15 and run.loot<15000 and "Filling your bag" or run.hot and "Lose the police" or "Get away with it") end
            if run.kind=="debt" then return run.stage==1 and "Go and collect the debt" or run.debtor and (run.debtor.tired and "Take the money" or run.debtor.at and "Catch "..run.debtor.name or "Talk to "..run.debtor.name) or "They want a fight" end
            if run.kind=="steal" and run.stage==3 then return "Take the van" end
            if run.stage==1 and run.kind~="drugs" and run.kind~="war" and run.kind~="defend" then
                return ({hit="Find the rival boss",steal="Find the rival van",rob="Get to the rival stash",own="Get to your business"})[run.kind]
            end
            if run.kind=="drugs" then return run.stage==1 and "Go and get the drugs" or "Drop "..run.drop.." of "..DROPS.."   "..clock(run.till) end
            return run.stage==1 and (run.kind=="war" and "Join the gang war" or "Get to their stash") or run.next and "Next wave   "..clock(run.next) or "They're coming"
        end
        if run then
            if run.kind~="supply" then return run.stage==1 and "Go and get the van" or run.out and "Get back in the van" or "Deliver the van" end
            return run.stage==1 and "Go and get the supply van" or run.out and "Get back in the van" or "Drive the supplies home"
        end
    end
    -- Clears everyone away, for when the features stop or the mod closes.
    function G.clear() fade=nil if fight then finish(fight) end dropRaid() unpin(owed) clearPre(owed) owed=nil stopRun() gone(true) end
    function G.forget() sms.waiting=nil queue,dues,kills,marks,lastFoe={},{},{},{},nil G.clear() end -- another save was loaded
    vh.on_unload(function() pcall(G.clear) end)
    vh.on("wanted_changed",function(_,v)
        if sms.peaceful() then return end -- taken away again too
        if run and run.kind=="rob" and run.stage==2 and run.clean and not run.cops then return end -- these stars are taken away again
        if lastTip and vh.ticks()-lastTip<5000 then return end -- a tip-off must not lead to the next one
        if type(v)=="table" and int(v.level)>int(v.was) then heatUp(8*(int(v.level)-int(v.was))) end
    end)
    vh.on("player_died",function()
        local f,r=fight,run
        if f and r and f.run==r then lastFoe,f={gang=f.gang,at=vh.ticks()},nil end
        if r and r.foe then failJob(r,"You didn't make it.") else stopRun() end
        if f then lastFoe={gang=f.gang,at=vh.ticks()} finish(f) if f.done then f.done(false) end end
    end)

    -- The phone app ------------------------------------------------------------
    local LAWYER={10000,25} -- price, heat taken off
    -- how: nil pays from the bag, then wallet. "clean": BuckMe first. "only": BuckMe or nothing.
    local function payRow(title,sub,cost,apply,text,how)
        local from=how=="only" and " from BuckMe" or how=="clean" and " from BuckMe, or bag and wallet" or " from your bag, then wallet"
        return {title=title,sub=sub,right=dollars(cost),ask={text=title.."?",detail=dollars(cost)..from,yes="Pay",calm=true},go=function()
            if c.busy() then return note("The stash is busy. Try again in a moment.") end
            local d=c.copy()
            if apply(d,world(d))==false then return note("That changed. Look again.") end
            if how=="only" then c.buckOnly(d,cost,text) elseif how=="clean" then c.buck(d,cost,text) else c.pay(d,cost,text) end
        end}
    end
    local lastJob={}
    -- Only what this gang does. The same job twice in a row only when there is nothing else.
    function sms.pickJob(k,again)
        local n=rep(k)
        local options={}
        -- What they trust you with, the bigger work more often once it's open
        for _,kind in ipairs(byKey[k].v.jobs) do
            local need=byKey[k].jobs[kind]
            if (need==0 or n>=need) and (again or kind~=lastJob[k]) then
                for _=1,need>=40 and 4 or need>0 and 3 or n>=40 and 1 or 3 do options[#options+1]=kind end
            end
        end
        if #options==0 then return sms.pickJob(k,true) end
        return options[random(1,#options)]
    end
    local function assign(k,kind)
        if run or raid or fight or c.busy() then return note("Finish your current activity first.") end
        kind=kind or sms.pickJob(k)
        c.close()
        startJob(kind,k,G.pos or {x=0,y=0})
        if run then lastJob[k]=kind end
        return run~=nil
    end
    sms.jobs={{"job","Deliver a van","Pick it up and drive it over"},{"getaway","Drive the getaway","Pick up 3 robbers, lose the police"},{"drugs","Run drugs","3 buyers, against the clock"},
        {"debt","Collect a debt","Find them, talk, get the money"},
        {"defend","Guard their stash","Hold off 3 waves with their people"},{"steal","Steal a rival's van","Beat the guards, then drive it home"},
        {"hit","Hit a rival boss","Fight past the guards to the boss"},{"rob","Rob a rival stash","Longer stay, more money, more enemies"},
        {"war","Fight their war","A big fight on their side"}}
    function sms.title(kind)
        local s=sms.spec.list[kind]
        if s then return s.title,s.sub end
        for _,j in ipairs(sms.jobs) do if j[1]==kind then return j[2],j[3] end end
    end
    function sms.price(k,kind) return (kind=="rob" and "max " or "")..dollars(jobPay(k,kind)) end
    -- The buyer of a heist car says what he pays and when: x.tell is when, on the game's clock (see heist_money.lua)
    vh.every(2000,function()
        if #queue>0 or c.busy() then return end
        local now
        for i,x in ipairs(c.get().payouts or {}) do
            if x.tell then
                now=now or c.clock()
                if not now then return end
                if now>=x.tell and now<x.ready then
                    local hours=math.ceil((x.ready-now)/3600)
                    local t=sms.one("buyer",sms.people.buyer.v.pay):format(dollars(x.pay),hours==1 and "an hour" or hours.." hours")
                    return change(function(d)
                        local y=d.payouts and d.payouts[i]
                        if y and y.tell==x.tell then y.tell=nil sms.say(d,"buyer",t) end
                    end,c.chat()~="buyer" and sms.people.buyer[2]..": "..t or nil)
                elseif x.tell-now>86400 then return change(function(d) local y=d.payouts and d.payouts[i] if y then y.tell=now end end) end -- the clock was set back
            end
        end
    end)
    -- The Messages pages: every gang that wrote, newest first, or the talk with one of them
    function G.unread() local n=0 for _,m in ipairs(sms.inbox()) do if m.n then n=n+1 end end return n end
    function G.markRead(k)
        for _,m in ipairs(sms.inbox()) do
            if m.g==k and m.n then
                return change(function(_,w) for _,x in ipairs(type(w.msgs)=="table" and w.msgs or {}) do if x.g==k then x.n=nil end end end)
            end
        end
    end
    function G.messages(k)
        local out,list,o={},sms.inbox(),sms.offerNow()
        if k then
            local fresh=0
            for _,m in ipairs(list) do if m.g==k then
                out[#out+1]={title="",sub="",text=tostring(m.t),me=m.me,go=function() end}
                if m.n or fresh>0 then fresh=fresh+1 end -- all from the first new one on
            end end
            if o and o.g==k then
                out[#out+1]={title="omw",sub=sms.title(o.kind).."  "..sms.price(k,o.kind),reply=true,go=function()
                    local now=sms.offerNow()
                    if not now or now.g~=k or now.kind~=o.kind then return note("That job is gone.") end
                    if not assign(k,o.kind) then return end
                    change(function(d,w) w.offer=nil sms.say(d,k,"omw",true) end)
                end}
                out[#out+1]={title="cant rn",sub="",reply=true,go=function()
                    lastJob[k]=o.kind -- ask again and they have something else
                    change(function(d,w) if w.offer then w.offer=nil sms.say(d,k,"cant rn",true) end end)
                end}
            end
            local w=sms.who(k)
            return out,{title=w[2],sub=w.about,tag=w.v.tag,colour=w.v.colour,fresh=fresh}
        end
        local seen,new={},{}
        for _,m in ipairs(list) do if m.n then new[m.g]=(new[m.g] or 0)+1 end end
        for i=#list,1,-1 do
            local m=list[i]
            local w=sms.who(m.g)
            if w and not seen[m.g] then
                seen[m.g]=true
                out[#out+1]={title=gname(m.g),sub=(m.me and "You: " or "")..tostring(m.t),right=o and o.g==m.g and "Job" or new[m.g] and new[m.g].." new" or nil,
                    tag=w.v.tag,colour=w.v.colour,thread=m.g}
            end
        end
        if #out==0 then out[1]={title="No messages yet",sub="Gangs text you here when they need you",go=function() end} end
        return out,{title="Messages",sub=on.texts and "Gangs text you with work" or "Job texts are switched off"}
    end
    -- For the heist mods: who is there and how they feel, and a change of it
    vh.exports.gang_list=function() local l={} for _,g in ipairs(gangs) do l[#l+1]={id=g[1],name=g[2],rep=rep(g[1])} end return l end
    vh.exports.gang_mark=function(k,n)
        if not byKey[k] or math.type(n)~="integer" or math.abs(n)>100 or c.busy() then return false end
        local d=c.copy() setRep(d,k,n) return c.commit(d)~=false
    end
    -- The outfits for a heist, while car_heist looks for them. A friendly gang only
    function sms.outfits(k)
        local ok,m=pcall(vh.import,"car_heist") if not ok or not m or not m.outfit_deal then return end
        local fine,deal=pcall(m.outfit_deal) if not fine or not deal or deal.price>0 and rep(k)<40 then return end -- a free test: any gang sells
        return {title="Buy the heist outfits",sub="Pick them up at the lockup",right=deal.price>0 and dollars(deal.price) or "Free test",
            ask={text="Buy the heist outfits?",detail=deal.price>0 and dollars(deal.price).." dirty, from your bag, wallet, then villa" or "Test: no money is taken",yes="Buy",calm=true},go=function()
                local now=m.outfit_deal() if not now or now.price~=deal.price then return note("That changed. Look again.") end
                if now.price>0 then
                    local paid,why=vh.exports.heist_spend(now.price,"Heist outfits paid")
                    if not paid then return note(why=="cash" and "You need "..dollars(now.price).." in dirty money." or "The stash is busy. Try again in a moment.") end
                end
                m.outfit_buy(k,gname(k)) c.close()
            end}
    end
    function G.rows(k)
        local out={}
        if k then
            local g=byKey[k]
            -- Money makes up for trouble, but trust has to be earned
            if rep(k)<30 then out[1]=payRow("Pay them off","+10 reputation",1000,function(d) setRep(d,k,10) sms.setPals(d,k,3) if g[3] then setRep(d,g[3],-3) end end,g[2]..": +10 reputation") end
            out[#out+1]=sms.outfits(k)
            out[#out+1]={title="Request pickup",sub="Van for cash and backpack loot",right=pickup.fee(k).."%",page="pickup"}
            out[#out+1]={title="Request delivery",sub="Bring stash cash to your bag",right=pickup.fee(k).."%",page="delivery"}
            if not on.manual then
                out[#out+1]={title="Request a job",sub=g.work,right=">",thread=k,first=function() return sms.request(k) end}
            end
            -- Everything they do, locked work too, so there is something to aim for
            for _,j in ipairs(g.v.jobs) do
                local title,sub=sms.title(j)
                local need=g.jobs[j]
                local open=need==0 or rep(k)>=need
                out[#out+1]={title=title,sub=open and sub or "Locked. "..(need>=60 and "Allies only" or need>=40 and "Friends only" or "Do more jobs for them"),
                    right=open and sms.price(k,j) or rep(k).." / "..need,soft=not open,go=function()
                        if not open then return note(title.." needs "..need.." reputation with "..g[2]..". You have "..rep(k)..".") end
                        if not on.manual then return note("Request a job, and they may offer this one.") end
                        c.close() startJob(j,k,G.pos or {x=0,y=0})
                    end}
            end
            return out,{title=g[2],sub=standing(rep(k)).." "..rep(k)..(g[3] and "   Rival: "..gname(g[3]) or g.friend and "   Partner: "..gname(g.friend) or "")}
        end
        for _,g in ipairs(gangs) do
            out[#out+1]={title=g[2],sub=g.about,right=standing(rep(g[1])).." "..rep(g[1]),gang=g[1]}
        end
        if run then out[#out+1]={title=run.kind=="pickup" and "Dismiss van" or "Cancel the job",sub="You can start another one",red=true,go=function() stopRun() note("Job cancelled.") end} end
        -- A lawyer makes the police lose interest. Only clean money pays a lawyer.
        local heat=heatNow()
        if heat>0 then
            out[#out+1]=payRow("Hire a lawyer","Heat "..heat.." down to "..math.max(0,heat-LAWYER[2]).." (clean money)",LAWYER[1],function(_,w)
                if clamp(int(w.heat),0,100)<=0 then return false end
                w.heat=math.max(0,clamp(int(w.heat),0,100)-LAWYER[2])
            end,"Your lawyer made some calls. Heat down "..LAWYER[2]..".","only")
        end
        return out,{title="Gangs",sub="Heat "..heatNow().." of 100"}
    end
    -- The gangs' part of the Settings tab
    function G.settings()
        local out={}
        local function switch(t,s,key) out[#out+1]={title=t,sub=s,right=on[key] and "On" or "Off",go=function() flip(key) end} end
        switch("Ambushes","Gangs jump you for your bag","ambush")
        switch("Raids","Gangs rob places while you're away","raids")
        switch("Police tip-offs","A big bag can get you a star","police")
        switch("Job texts","Gangs message you with work","texts")
        switch("Supplies","Businesses slow down without them","supplies")
        out[#out+1]={title="Test fight",sub="7 armed enemies, right now",right=">",ask={text="Start a test fight?",detail="They really shoot. Save first.",yes="Start"},go=function()
            c.close()
            note("Seven enemies on their way!")
            vh.after(5000,function()
                local ok=ambush("guardia",7,"test",function(won)
                    note(won and "Test won. Gang fights work." or won==nil and "Nobody could be spawned. Check ViceHook.log." or "Test over. They were cleared away.")
                end,function(yes) if not yes then note("No road nearby for their cars. Try again somewhere else.") end end)
                if not ok then note("The test fight could not start.") end
            end)
        end}
        return out
    end
    -- Rows for one place. base: what it earns before upgrades, nil for homes and stashes.
    function G.place(p,base)
        local out={}
        if base and on.supplies then
            local due=read("due",p.id)
            if due then out[1]={title="Supplies on the way",sub="About "..math.max(1,(int(due)-os.time()+59)//60).." min",right=stock(p.id).."%",go=function() end}
            elseif stock(p.id)<100 then
                out[1]=payRow("Buy supplies","Now "..stock(p.id).."%, takes 5 minutes",base*25,function(_,w) w.due[p.id]=os.time()+300 end,"Supplies ordered. 5 minutes.","clean")
                out[2]={title="Fetch supplies",sub="Free, but you do the driving",right=">",go=function() c.close() startRun("supply",nil,p,G.pos) end}
            end
        end
        if base then
            local left=int(read("boost",p.id))-os.time()
            if left>0 then out[#out+1]={title="Business is booming",sub="Half as much again, "..(left+59)//60 .." min left",right="On",go=function() end}
            else out[#out+1]={title="See off a rival",sub="Win: +50% earnings for 30 minutes",right=">",go=function()
                local _,i=owned(p.id)
                if i then c.close() startOwn(p,i) end
            end} end
        end
        for _,k in ipairs(kinds) do
            local cost,n=upCost(p,k[1]),up(p.id,k[1])
            if cost and (base or k[1]=="security" or k[1]=="storage" and (p.capacity or p.garage)) then
                out[#out+1]=payRow(k[2],k[3]..", level "..n.." of 3",cost,function(_,w)
                    local u=type(w.up[p.id])=="table" and w.up[p.id] or {}
                    if int(u[k[1]])~=n then return false end
                    u[k[1]]=n+1 w.up[p.id]=u
                end,k[2].." is now level "..(n+1)..".")
            end
        end
        local guard,cut=read("guard",p.id),base and ", takes 10%" or ""
        if guard then out[#out+1]={title="End protection",sub=gname(guard)..cut,right="On",go=function() change(function(_,w) w.guard[p.id]=nil end,"Protection ended.") end}
        else
            local best
            for _,g in ipairs(gangs) do if rep(g[1])>=60 and g[1]~=c.turf(p,gangs) and (not best or rep(g[1])>rep(best)) then best=g[1] end end
            if best then out[#out+1]={title="Ask for protection",sub=gname(best)..cut,right="Off",go=function() change(function(_,w) w.guard[p.id]=best end,gname(best).." are protecting this place.") end} end
        end
        return out
    end
    return G
end
