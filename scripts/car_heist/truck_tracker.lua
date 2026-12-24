-- A setup for the quiet cash truck heist, not needed: the bank truck's tracker, switched off at the security office.
-- Quiet or loud, like the yard, whose guards see and walk the same way (Y.kit). It takes a while at the box, and they walk around.
return function(h,Y)
    local B={build=350,reach=1.6,work=9000,clear=110,stars=2} -- metres, ms at the box
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    local E,N,W,S=-math.pi/2,0,math.pi/2,math.pi
    -- two cabins at the back of a car park by the railway. box: on their north wall, x, y, facing, height; a fifth number is the floor itself, for a wall under a roof
    B.places={{name="cabins",gates={},x=-1545,y=-1066,z=3.0,box={-1543.5,-1071.6,N,0},
        posts={{-1556,-1054,W},{-1533.5,-1052,N},{-1546,-1068.8,W,walk={{-1562,-1066},{-1562,-1082},{-1546,-1083}}},{-1536,-1058,W,walk={{-1551,-1050}}}},
        zones={{-1568,-1086,-1526,-1046}},
        props={{"prop_am_sign_restrictedarea_01a",-1567,-1062,W},{"prop_am_roadcone_01a",-1566,-1058,0},{"prop_am_roadcone_01a",-1566,-1067,0}}},
        {name="substation",gates={},x=-957,y=-637,z=3.0,box={-959.6,-644.66,-0.171,0,2.15}, -- on the north wall of the Leonida Power and Light building
        posts={{-966,-635,W},{-948,-631,N},{-952,-641,W,walk={{-969,-639},{-969,-627},{-950,-628}}},{-938,-636,W,walk={{-945,-624}}}},
        zones={{-976,-646,-932,-622}},
        props={{"prop_am_sign_restrictedarea_01a",-960,-621.5,N},{"prop_am_roadcone_01a",-955,-622,0},{"prop_am_roadcone_01a",-965,-622,0}}},
        {name="Grime Fighters",gates={},x=-1365,y=-1082,z=2.7,box={-1363.86,-1088.74,-0.171,0}, -- the narrow yard behind the pipe racks
        posts={{-1374,-1079,N},{-1366,-1081.5,W,walk={{-1355,-1083}}},{-1356.5,-1085.3,N+0.5}},
        zones={{-1382,-1089,-1352,-1077.5}},
        props={{"prop_am_sign_restrictedarea_01a",-1378,-1077,N},{"prop_am_roadcone_01a",-1373,-1076.5,0},{"prop_am_roadcone_01a",-1360,-1080,0}}},
        {name="Diablo Roofing",gates={},x=-1346,y=-387,z=2.8,box={-1355.25,-376.3,-1.137,0}, -- at the closed end of the alley
        posts={{-1349,-385,S+0.4},{-1344,-394,S,walk={{-1334.5,-389}}},{-1353,-390,E}},
        zones={{-1356,-398,-1333,-374.5}},
        props={{"prop_am_sign_restrictedarea_01a",-1340,-397,S},{"prop_am_roadcone_01a",-1346,-398,0},{"prop_am_roadcone_01a",-1336,-396,0}}}}
    -- The same offices for the quiet bank job: the list of who works that night lies on a workbench at the wall
    B.tracker={on="Switch off the truck's tracker at the security office.",off="The tracker is off.",ask="[E] Switch off the tracker",busy="Switching it off",line="Switch off the tracker",stay="Stay at the box",done="Kill the tracker"}
    B.shift={on="Change the bank's shift list at the security office. Then fewer guards are there.",off="Fewer guards will be at the bank.",ask="[E] Change the shift list",busy="Changing the shift list",line="Change the shift list",stay="Stay at the list",done="Change the shift list",
        bench={"prop_am_workbench_metal_01a",0.9},list="prop_am_clipboard_01a"} -- the height of its top: measured
    local last
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function caught(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Tracker: alarm, "..why) K.told(why)
        if stars()<B.stars then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),B.stars) end
        K.fight(r)
    end
    function B.start(free,n,o) -- n: which office, for tests. o: B.shift, or none for the tracker
        local p,from=at(me()),{} for i,q in ipairs(B.places) do if far(p,q)>=150 then from[#from+1]=i end end
        if #from>1 then for k,i in ipairs(from) do if i==last then table.remove(from,k) break end end end
        n=B.places[n] and n or from[math.random(math.max(1,#from))]
        local s=n and B.places[n]
        if not s or far(p,s)<150 then vh.notify("You are at the office already. Come back from further away.") return end
        last=n
        local r={setup="tracker",yard=true,mod=B,free=free,step="go",s=s,lot=n,foes={},site={},blacks={},alert={},health={},caught=caught,done=0,o=o or B.tracker}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        vh.notify(r.o.on)
        return r
    end
    -- Everything is put there from far away, before the game has the ground: so once more when the player is near. A bench needs
    -- even ground, away from the ledge at the wall
    local function low(q,z) return h.land({x=q.x,y=q.y,z=z-1}) end -- not the roof over it
    local function lay(r) -- the list lies on the bench
        local q=r.lies if not q or not there(r.box) then return end
        native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",r.box,q,false,false,false,0.0) native("ENTITY::SET_ENTITY_ROTATION",r.box,{x=math.pi/2,y=0.0,z=r.s.box[3]},2,true) native("ENTITY::FREEZE_ENTITY_POSITION",r.box,true)
    end
    local function settle(r)
        local s,b,t=r.s,r.s.box,r.o.bench local fx,fy,sx,sy=-math.sin(b[3]),math.cos(b[3]),math.cos(b[3]),math.sin(b[3])
        for _,x in ipairs(r.site) do if x.q and there(x.e) then
            local z=low(x.q,s.z) if not z then return end -- not loaded yet
            native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",x.e,{x=x.q.x,y=x.q.y,z=z+x.q.up},false,false,false,0.0)
        end end
        if not t then r.settled=true return end
        local best
        for o=7,16 do o=o*0.05 -- how far off the wall its middle is
            local lo,hi,sum=1e9,-1e9,0
            for _,side in ipairs({-0.75,0.75}) do for _,d in ipairs({-0.28,0.28}) do
                local z=b[5] or low({x=b[1]+fx*(o+d)+sx*side,y=b[2]+fy*(o+d)+sy*side},s.z) if not z then return end
                lo,hi,sum=math.min(lo,z),math.max(hi,z),sum+z/4
            end end
            if not best or hi-lo<best.gap-0.02 then best={o=o,gap=hi-lo,z=(sum*4-hi)/3} end -- on three legs: one stone under a leg does not lift it
            if hi-lo<0.1 then break end
        end
        local x,y=b[1]+fx*best.o,b[2]+fy*best.o
        native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",r.bench,{x=x,y=y,z=best.z},false,false,false,0.0)
        r.lies={x=x+fx*0.12,y=y+fy*0.12,z=best.z+t[2]+0.01} if not r.pen then lay(r) end
        local out=best.o+0.95 r.spot={x=b[1]+fx*out,y=b[2]+fy*out,z=b[5] or low({x=b[1]+fx*out,y=b[2]+fy*out},s.z) or best.z}
        r.settled=true vh.log(("Tracker: the bench stands %.2f off the wall, ground %.2f, uneven by %.2f"):format(best.o,best.z,best.gap))
    end
    -- He takes the list off the bench and writes in it, until he is done or walks off
    local WRITE="ambient@scenarios@stand@clipboard@inventory@male_a@average@base"
    local function write(r)
        if r.pen then return end r.pen=true
        h.guard(r,"writing",function()
            local who,box=me(),r.box local function on() return h.now()==r and r.step=="work" end
            native("WEAPON::SET_CURRENT_PED_WEAPON",who,vh.joaat("weapon_unarmed"),true,0,false,false,0)
            local c=at(box) native("TASK::TASK_TURN_PED_TO_FACE_COORD",who,{x=c.x,y=c.y,z=c.z},500) vh.wait(500)
            local up for _=1,40 do if not on() then break end up=vh.anim.play(who,WRITE,"base",{loop=true,blend_in=0.25}) if up then break end vh.wait(50) end
            if up and on() and there(box) then
                local bone=-1 for _,name in ipairs({"PH_L_Hand","SKEL_L_Hand"}) do if bone<0 then bone=native("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME",who,vh.joaat(name)) or -1 end end
                native("ENTITY::ATTACH_ENTITY_TO_ENTITY",box,who,bone,{x=0,y=0,z=0},{x=0,y=0,z=0},false,false,false,false,2) native("ENTITY::SET_ENTITY_COLLISION",box,false,false,false)
            end
            while on() do vh.wait(100) end
            vh.anim.stop(who,WRITE,"base",0.25)
            if there(box) then native("ENTITY::DETACH_ENTITY",box,false,false) lay(r) end
            r.pen=nil
        end)
    end
    local function build(r)
        r.building=true
        h.guard(r,"office",function()
            local s=r.s
            local function mine() return h.now()==r end
            local function ground(x,y)
                local q={x=x+0.0,y=y+0.0,z=s.z}
                for _=1,40 do local z=h.land(q) if z then return z end native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if not mine() then return s.z end end
                return s.z
            end
            local function put(q) local k=vh.find_model(q[1]) local e=k and vh.spawn_object(k,{x=q[2]+0.0,y=q[3]+0.0,z=(q[6] or ground(q[2],q[3]))+(q[5] or 0)})
                if e then if not mine() then return h.drop(e) end r.site[#r.site+1]={e=e,q=not q[6] and {x=q[2]+0.0,y=q[3]+0.0,up=(q[5] or 0)+0.0} or nil} native("ENTITY::SET_ENTITY_HEADING",e,q[4]) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end return e end
            local b,t=s.box,r.o.bench
            if t then local x,y=b[1]-math.sin(b[3])*0.35,b[2]+math.cos(b[3])*0.35 -- a little off the wall
                r.bench=put({t[1],x,y,b[3],0,b[5]}) if r.bench and mine() then r.site[#r.site].q=nil r.box=put({r.o.list,x,y,b[3],t[2],b[5]}) if r.box and mine() then r.site[#r.site].q=nil end end
            else r.box=put({"prop_am_electricbox_01a",b[1],b[2],b[3],b[4],b[5]}) end
            if not mine() then return end
            if not r.box then return h.finish(r,"Setup failed: no box") end
            local out=t and 1.3 or 0.9 r.spot={x=b[1]-math.sin(b[3])*out,y=b[2]+math.cos(b[3])*out,z=b[5] or ground(b[1]-math.sin(b[3])*out,b[2]+math.cos(b[3])*out)}
            for _,q in ipairs(s.props) do put(q) if not mine() then return end end
            K.enemies()
            for _,q in ipairs(s.posts) do
                local k=vh.find_model("s_m_x_aa_securityguard_00") local ped=k and vh.spawn_ped(k,{x=q[1]+0.0,y=q[2]+0.0,z=ground(q[1],q[2])},q[3])
                if ped then
                    if not mine() then return h.drop(ped) end
                    r.foes[#r.foes+1]=ped native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true) vh.wait(150)
                    r.health[ped]=native("ENTITY::GET_ENTITY_HEALTH",ped)
                    if q.walk then local way={{x=q[1]+0.0,y=q[2]+0.0,z=s.z}} for _,w in ipairs(q.walk) do way[#way+1]={x=w[1]+0.0,y=w[2]+0.0,z=s.z} end h.guard(r,"patrol",function() K.patrol(r,ped,way) end)
                    else h.clip(ped,"ambient@scenarios@stand@guard@unarmed@male_a@average@base") end
                end
            end
            if not mine() then return end
            if #r.foes==0 then return h.finish(r,"Setup failed: nobody there") end
            vh.log(("Tracker: %d guards"):format(#r.foes)) r.step="yard" h.pin(r,function() return vh.marker_add_for(r.box,"objective") end)
        end)
    end
    function B.look(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="go" then if not r.building and far(p,r.s)<B.build then build(r) end return end
        if not r.settled and r.step=="yard" and far(p,r.spot)<60 then settle(r) end
        if not r.alarm then K.look(r,p) end
        if r.step=="clear" and far(p,r.s)>B.clear and stars()==0 then h.finish(r,"Setup complete: "..r.o.done) end
    end
    function B.frame(r)
        Y.frame(r)
        if r.step~="work" then return end
        if not r.alarm and K.heard() then for _,g in ipairs(r.foes) do if not K.dead(g) then caught(r,"a shot was heard") break end end end -- the yard only listens in its own steps
        local now=vh.ticks() r.done=math.min(1,r.done+(now-(r.at or now))/B.work) r.at=now
        if far(at(me()),r.spot)>B.reach+0.4 or r.o.bench and now-r.since>700 and h.moves() then r.step,r.at="yard",nil return end -- walked off: it stays as far as it was
        if r.done>=1 then r.step="clear" vh.log("Tracker: off, "..(r.alarm and "loud" or "quiet")) vh.notify(r.o.off) h.pin(r) end
    end
    function B.ask(r)
        if r.step=="work" then return r.o.busy.."   "..math.floor(r.done*100).."%" end
        if r.step~="yard" or not r.spot or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true then return end
        local p=at(me()) if far(p,r.spot)<B.reach and math.abs(p.z-r.spot.z)<2.5 then return r.o.ask,function() r.step,r.at,r.since="work",nil,vh.ticks() if r.o.bench then write(r) end end end
    end
    function B.line(r)
        if r.step=="go" then return "Go to the security office" end
        if r.step=="clear" then return far(at(me()),r.s)<=B.clear and "Leave the area" or "Lose the police" end
        if r.seen and not r.alarm then return r.seen end
        return r.step=="work" and r.o.stay or r.o.line
    end
    return B
end
