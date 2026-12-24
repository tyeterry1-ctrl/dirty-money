local UI=require("hud")
-- A setup for the loud cash truck heist: explosives for the back doors of the truck, out of a building site.
-- Quiet or loud, like the yard, whose guards see and walk the same way (Y.kit). They stand in a van: that has to be driven
-- to the hiding place with care. Every knock makes them worse, and at nothing they go off.
return function(h,Y)
    local X={build=350,clear=120,stars=2,hide=10,fuse=3500, -- metres, stars, ms from the last knock to the bang
        hard=4.0,worst=20.0,dent=3.0} -- a stop: m/s lost in a quarter second that brakes can't do, and what costs everything; dent: how much a dent of the body counts
    local K,native,me,there,at,far,aboard=Y.kit,h.native,h.me,h.there,h.at,h.far,h.aboard
    local E,N,W,S=-math.pi/2,0,math.pi/2,math.pi
    -- One site: x,y is the building firm's own spot on the map; everything else is metres from there and NOT MEASURED in the game yet.
    -- vans: {x,y,facing}, the first that is free is used. posts and zones as in the yard
    -- Schlott Construction: the dirt yard between the front of the building and the street, two palms by the pavement
    X.lots={{name="Schlott Construction",x=-2042,y=-2033,z=4.2,gates={},
        vans={{-2037,-2037,-0.37},{-2043,-2037,-0.37},{-2040,-2025,-0.37}},
        posts={{-2033.6,-2031,W},{-2041,-2044,S,walk={{-2047,-2027}}},{-2052,-2038,W},{-2038,-2018,N,walk={{-2047,-2021}}}},
        props={{"prop_am_roadcone_01a",-2039.5,-2042.5,0},{"prop_am_roadcone_01a",-2034.8,-2041.5,0},{"prop_am_toolbox_01a",-2034.2,-2034,1.1},{"prop_am_sign_restrictedarea_01a",-2053,-2035,W}},
        zones={{-2054,-2049,-2029,-2012}}},
        {name="Frank's Freight",x=-1589,y=631,z=3.3,gates={}, -- the open ground in front of the halls, between the rails and the loading doors
        vans={{-1590,634.5,-0.785},{-1594.5,639,-0.785},{-1585,629.5,-0.785}},
        posts={{-1592.5,629,2.356},{-1602,641,W,walk={{-1597,645}}},{-1580,622,S,walk={{-1590,619}}},{-1584,625.5,E+0.6}},
        props={{"prop_am_roadcone_01a",-1596,631.5,0},{"prop_am_roadcone_01a",-1588,625,0},{"prop_am_toolbox_01a",-1586.8,633.2,1.1},{"prop_am_sign_restrictedarea_01a",-1594,619,S}},
        zones={{-1604,616,-1573,650}}},
        {name="C.S. Shipping",x=-1498,y=728,z=3.3,gates={}, -- behind the big hall, under the train line
        vans={{-1501.3,727,W},{-1501.3,733,W},{-1498,721,W}},
        posts={{-1495.5,730.5,E},{-1498,741,N,walk={{-1505,746}}},{-1494,718,S,walk={{-1492,713}}},{-1503.5,722.5,E+0.4}},
        props={{"prop_am_roadcone_01a",-1497,724,0},{"prop_am_roadcone_01a",-1497,736.5,0},{"prop_am_toolbox_01a",-1503.8,729.6,2.0},{"prop_am_sign_restrictedarea_01a",-1489,714,S}},
        zones={{-1506,711,-1485,750}}},
        {name="Cooper Shipping",x=-1963,y=760,z=2.1,gates={}, -- the walled dock yard, in through the gateway on the street side
        vans={{-1964,758,0.785},{-1960.5,753,0.785},{-1961,765,0.785}},
        posts={{-1959.5,760.5,E+0.7},{-1976,767,0.785,walk={{-1972,762.5}}},{-1952,766,E,walk={{-1944,765}}},{-1964,751.5,S}},
        props={{"prop_am_roadcone_01a",-1967.5,762.5,0},{"prop_am_roadcone_01a",-1959,756,0},{"prop_am_toolbox_01a",-1966.8,755.6,2.4},{"prop_am_sign_restrictedarea_01a",-1977.5,764.5,0.785}},
        zones={{-1979,745,-1938,771}}}}
    local last
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function caught(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Explosives: alarm, "..why) K.told(why)
        if stars()<X.stars then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),X.stars) end
        K.fight(r)
    end
    -- o.done: called once when the setup is complete. o.lot: which site, for tests
    function X.start(free,o)
        o=o or {}
        local p,from=at(me()),{} for i,s in ipairs(X.lots) do if far(p,s)>=150 then from[#from+1]=i end end
        if #from>1 then for k,i in ipairs(from) do if i==last then table.remove(from,k) break end end end
        local n=o.lot or from[math.random(math.max(1,#from))]
        if not n or far(p,X.lots[n])<150 then vh.notify("You are at the site already. Come back from further away.") return end
        last=n local s=X.lots[n]
        local r={setup="bombs",yard=true,mod=X,free=free,done=o.done,step="go",s=s,foes={},site={},blacks={},alert={},health={},caught=caught,cond=1}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        vh.notify("Steal the explosives from the building site.")
        return r
    end
    local function build(r)
        r.building=true
        h.guard(r,"building site",function()
            local s=r.s
            local function mine() return h.now()==r end
            local function ground(x,y)
                local q={x=x+0.0,y=y+0.0,z=s.z}
                for _=1,40 do local z=h.land(q) if z then return z end native("STREAMING::REQUEST_COLLISION_AT_COORD",q) vh.wait(0) if not mine() then return s.z end end
                return s.z
            end
            local function keep(e,drives) if not e then return end if mine() then r.site[#r.site+1]={e=e,drives=drives} return e end h.drop(e,drives) end
            K.calm({x=s.x-25.0,y=s.y-25.0,z=s.z-5},{x=s.x+25.0,y=s.y+25.0,z=s.z+12})
            local k=vh.find_model("speedo") local van,v
            for _,q in ipairs(s.vans) do -- the first place where it stands on its wheels
                local fx,fy=-math.sin(q[3]),math.cos(q[3]) local z=ground(q[1],q[2]) if not mine() then return end
                if k and K.room({x=q[1]-fx*2.6,y=q[2]-fy*2.6,z=z+1.1},{x=q[1]+fx*2.6,y=q[2]+fy*2.6,z=z+1.1}) then
                    if not mine() then return end
                    local w={x=q[1]+0.0,y=q[2]+0.0,z=z+0.7} local e=keep(vh.spawn_vehicle(k,w,q[3]),true) if not mine() then return end
                    if e then
                        native("PHYSICS::ACTIVATE_PHYSICS",e) vh.wait(1000) if not mine() then return end
                        if there(e) and far(at(e),w)<=0.8 and native("ENTITY::GET_ENTITY_UPRIGHT_VALUE",e)>=0.95 then van,v=e,q break end
                        h.delete(e) table.remove(r.site)
                    end
                end
            end
            if not van then return mine() and h.finish(r,"Setup failed: the site is blocked") end
            native("VEHICLE::SET_VEHICLE_DOORS_LOCKED",van,1) native("VEHICLE::SET_VEHICLE_DOOR_OPEN",van,3,false,true) -- the right one at the back, as at the lockup
            k=vh.find_model("prop_am_cs_heist_bomb_bag_01a") local bag=k and keep(vh.spawn_object(k,{x=v[1]+0.0,y=v[2]+0.0,z=s.z+5}))
            if not mine() then return end
            if bag then native("ENTITY::ATTACH_ENTITY_TO_ENTITY",bag,van,0,{x=0.4,y=-2.4,z=0.18},{x=0,y=0,z=0},false,false,false,false,2) native("ENTITY::SET_ENTITY_COLLISION",bag,false,false,false) end
            for _,q in ipairs(s.props) do
                k=vh.find_model(q[1]) local e=k and keep(vh.spawn_object(k,{x=q[2]+0.0,y=q[3]+0.0,z=ground(q[2],q[3])})) if not mine() then return end
                if e then native("ENTITY::SET_ENTITY_HEADING",e,q[4]) native("ENTITY::FREEZE_ENTITY_POSITION",e,true) end
            end
            K.enemies()
            for _,q in ipairs(s.posts) do
                k=vh.find_model("s_m_x_aa_securityguard_00") local ped=k and vh.spawn_ped(k,{x=q[1]+0.0,y=q[2]+0.0,z=ground(q[1],q[2])},q[3])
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
            r.van,r.bag=van,bag r.step="yard" vh.log(("Explosives: %s, %d guards"):format(s.name,#r.foes))
            h.pin(r,function() return vh.marker_add_for(van,"objective") end)
        end)
    end
    -- What the last quarter second did to them: a dent in the van, or a stop that no brakes make. The worse of the two
    local function knock(r)
        local body,v=native("VEHICLE::GET_VEHICLE_BODY_HEALTH",r.van) or 1,native("ENTITY::GET_ENTITY_SPEED",r.van) or 0
        local now=vh.ticks() local gap=r.when and (now-r.when)/250 or 1
        local dent=r.body and math.max(0,r.body-body)*X.dent or 0
        local lost=r.speed and (r.speed-v)/math.max(1,gap) or 0 -- a hitch of the PC makes the gap longer, not the stop harder
        local stop=lost>X.hard and (lost-X.hard)/(X.worst-X.hard) or 0
        r.body,r.speed,r.when=body,v,now
        local worse=math.max(dent,stop) if worse<=0.002 then return end
        local was=r.cond r.cond=math.max(0,was-worse)
        if r.cond<=0 then
            r.step,r.fire="fuse",now+X.fuse h.pin(r) vh.log("Explosives: too many knocks") vh.notify("They are going off. Get out!")
        elseif was>0.5 and r.cond<=0.5 then vh.notify("Careful. One more bad crash and they go off.") end
    end
    local function away(r) -- the site goes once the player is far from it, the van stays
        r.away=true
        for _,x in ipairs(r.site) do if not h.same(x.e,r.van) and not h.same(x.e,r.bag) then h.drop(x.e,x.drives) end end r.site={{e=r.van,drives=true}} if r.bag then r.site[2]={e=r.bag} end
        for _,g in ipairs(r.foes) do h.drop(g) end r.foes={}
    end
    local function wet(e) return native("ENTITY::IS_ENTITY_IN_WATER",e)==true and (native("ENTITY::GET_ENTITY_SUBMERGED_LEVEL",e) or 0)>0.7 end
    -- Moved far in one go (a menu) is no crash: nothing counts and nothing hurts the van until the ground is there again.
    -- Left far behind it stands still, or it falls through ground that is not loaded any more
    local function steady(r,p)
        local q,now=at(r.van),vh.ticks()
        if r.last and (far(q,r.last.van)>60 or far(p,r.last.me)>60) then
            if not r.calm then native("ENTITY::SET_ENTITY_INVINCIBLE",r.van,true) end r.calm=now+4000
            vh.log("Explosives: moved in one go, knocks don't count for a moment")
        end
        r.last={van=q,me=p}
        local d=far(p,q) local still=not aboard(r.van) and d>(r.still and 100 or 150)
        if still~=(r.still or false) then r.still=still native("ENTITY::FREEZE_ENTITY_POSITION",r.van,still) end
        if r.calm and now>r.calm and not still then r.calm=nil r.body,r.speed,r.when=nil,nil,nil native("ENTITY::SET_ENTITY_INVINCIBLE",r.van,false) end
        return r.calm~=nil or still
    end
    function X.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: "..(r.step=="fuse" and "the explosives went off" or "you died")) end
        if r.step=="go" then if not r.building and far(p,r.s)<X.build then build(r) end return end
        if r.step=="fuse" then
            if vh.ticks()<r.fire and not K.dead(r.van) then return end
            if there(r.van) and native("ENTITY::IS_ENTITY_DEAD",r.van)~=true then native("VEHICLE::EXPLODE_VEHICLE",r.van,true,false,me()) end
            return h.finish(r,"Setup failed: the explosives went off")
        end
        if not there(r.van) then return h.finish(r,"Setup failed: the van is gone") end
        if K.dead(r.van) then return h.finish(r,"Setup failed: the explosives went off") end
        local calm=(r.step=="out" or r.step=="drive") and steady(r,p)
        if wet(r.van) then return h.finish(r,"Setup failed: the explosives got wet") end
        local on=aboard(r.van)
        if r.bag then h.stow(r.bag,r.van,{x=0.4,y=-2.4,z=0.18}) end
        if r.step=="yard" or r.step=="out" then
            if not r.alarm then K.look(r,p) end
            if r.step=="yard" and on then r.step="out" native("VEHICLE::SET_VEHICLE_DOOR_SHUT",r.van,3,false) h.pin(r) vh.notify("Drive carefully. Crash too much and they go off.") end
            if r.step=="out" and far(at(r.van),r.s)>40 then r.step="drive" vh.log("Explosives: off the site, "..(r.alarm and "loud" or "quiet")) end
        end
        if not calm and (r.step=="out" or r.step=="drive") then knock(r) if r.step=="fuse" then return end end
        if not r.away and r.step=="drive" and far(p,r.s)>X.clear then away(r) end
        if r.step=="drive" and on~=r.on then r.on=on h.pin(r,function() if on then return vh.marker_add(Y.hiding,"objective") end return vh.marker_add_for(r.van,"objective") end) end
        if r.step=="walk" and not on and far(p,at(r.van))>15 then
            vh.log(("Explosives: hidden, %d%% left"):format(math.floor(r.cond*100+0.5)))
            local done=r.done h.finish(r,"Setup complete: Get the explosives") if done then done() end
        end
    end
    function X.frame(r)
        if r.step=="yard" or r.step=="out" then Y.frame(r) end
        if r.step~="out" and r.step~="drive" then return end
        UI.bar(r.cond,r.cond<=0.5 and 0xFF6168FF or 0x78F1BDFF) UI.box(0.42,0.118,0.16,0.008,0x000000A0) UI.box(0.42,0.118,0.16*r.cond,0.008,r.cond<=0.5 and 0xFF6168FF or 0x78F1BDFF)
    end
    function X.ask(r)
        if r.step~="drive" or not aboard(r.van) then return end
        local q=at(r.van) if far(q,Y.hiding)>X.hide or math.abs(q.z-Y.hiding.z)>6 then return end
        if stars()>0 then return "Lose the police first" end
        if native("ENTITY::GET_ENTITY_SPEED",r.van)>0.6 then return "Stop to park" end
        return "[E] Hide the explosives",function() r.step="walk" h.pin(r) end
    end
    function X.line(r)
        if r.step=="go" then return "Go to the building site" end
        if r.step=="fuse" then return aboard(r.van) and "Get out" or "Get away from the van" end
        if r.step=="walk" then return "Leave the van" end
        if r.step=="yard" then return not r.alarm and r.seen or "Steal the explosives" end
        if not aboard(r.van) then return "Get back in the van" end
        if r.step=="out" then return not r.alarm and r.seen or "Get off the site" end
        return stars()>0 and "Lose the police" or ("Hide the explosives   %d%%"):format(math.floor(r.cond*100+0.5))
    end
    return X
end
