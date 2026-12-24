-- A setup for the quiet cash truck heist, not needed: the keys of the bank truck, from a guard who is off work.
-- Up behind him he never knows. Or put him down and take them.
return function(h,Y)
    local G={build=250,reach=1.5,see=8,time=2,clear=60,stars=1} -- metres; time: seconds in front of him until he watches you
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    G.places={{x=-833,y=-995.5,z=1.8,walk={{x=-833,y=-995.5,z=1.8},{x=-822.5,y=-983,z=1.8},{x=-833,y=-995.5,z=1.8},{x=-858,y=-990.8,z=1.8}}},
        {x=-1296,y=433,z=1.3,walk={{x=-1296,y=433,z=1.3},{x=-1310,y=433,z=1.3},{x=-1296,y=433,z=1.3},{x=-1283,y=430,z=1.3}}}, -- the car park of the shops by Rosita's
        {x=-1190,y=674,z=2.8,walk={{x=-1190,y=674,z=2.8},{x=-1200,y=671,z=2.8},{x=-1190,y=674,z=2.8},{x=-1180,y=672.5,z=2.8}}}, -- behind La Madre
        {x=-600,y=646,z=2.0,walk={{x=-600,y=646,z=2.0},{x=-588,y=646.5,z=2.0},{x=-600,y=646,z=2.0},{x=-612,y=645,z=2.0}}}} -- the lot behind Pizza Pete
    local last
    -- the first: Uncle Jack's Liquor. walk: he goes round the corner and back, and stands a while each time
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    function G.start(free,n) -- n: which place, for tests
        local p,from=at(me()),{} for i,q in ipairs(G.places) do if far(p,q)>=120 then from[#from+1]=i end end
        if #from>1 then for k,i in ipairs(from) do if i==last then table.remove(from,k) break end end end
        n=G.places[n] and n or from[math.random(math.max(1,#from))]
        local s=n and G.places[n]
        if not s or far(p,s)<120 then vh.notify("He is right here. Come back from further away.") return end
        last=n
        local r={setup="keys",yard=true,mod=G,free=free,step="go",s=s,lot=n,foes={},site={},blacks={},alert={},health={}}
        h.pin(r,function() return vh.marker_add(s,"objective") end)
        vh.notify("An off-duty guard has the truck keys. Sneak up behind him.")
        return r
    end
    local function build(r)
        r.building=true
        h.guard(r,"off-duty guard",function()
            local s=r.s local q=s.walk[1]
            native("STREAMING::REQUEST_COLLISION_AT_COORD",{x=q.x,y=q.y,z=q.z})
            local z for _=1,40 do z=h.land(q) if z then break end vh.wait(0) end
            local m=vh.find_model("s_m_x_aa_armoredtruckdriver_00") local ped=m and vh.spawn_ped(m,{x=q.x,y=q.y,z=z or q.z},0.0)
            if not ped then return h.now()==r and h.finish(r,"Setup failed: he is not there") end
            if h.now()~=r then return h.drop(ped) end
            r.man=ped r.foes[1]=ped native("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",ped,true)
            vh.wait(150) if h.now()~=r then return end r.health[ped]=native("ENTITY::GET_ENTITY_HEALTH",ped)
            r.step="find" h.pin(r,function() return vh.marker_add_for(ped,"objective") end)
            vh.log("Truck keys: he is there")
            h.guard(r,"walk",function() K.patrol(r,ped,s.walk) end)
        end)
    end
    local function angry(r,why)
        if r.alarm then return end
        r.alarm=vh.ticks() vh.log("Truck keys: "..why) vh.notify("He caught you.")
        if stars()<G.stars then native("PLAYER::VI_RAISE_PLAYER_WANTED_LEVEL",me(),G.stars) end
        K.enemies() K.fight(r)
    end
    local function ahead(r) -- is the player in front of him
        local a,b=at(r.man),at(me()) local d=far(a,b) local w=native("ENTITY::GET_ENTITY_HEADING",r.man)
        return d<0.3 or (-(b.x-a.x)*math.sin(w)+(b.y-a.y)*math.cos(w))/d>0.2,d
    end
    function G.look(r,p)
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="go" then if not r.building and far(p,r.s)<G.build then build(r) end return end
        if r.step=="find" then
            if not there(r.man) then return h.finish(r,"Setup failed: he got away") end
            if K.dead(r.man) then r.down=true return end
            local hp=native("ENTITY::GET_ENTITY_HEALTH",r.man) if hp and r.health[r.man] and hp<r.health[r.man] then return angry(r,"he was hurt") end
            if r.alarm then return end
            local front,d=ahead(r) local sees=front and d<G.see and native("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY",r.man,me(),true,false)==true
            local was=r.alert[r.man] or 0
            r.alert[r.man]=sees and math.min(G.time+1,was+0.25) or math.max(0,was-0.1)
            r.watch=r.alert[r.man]>=G.time
            if r.watch and not (was>=G.time) then native("TASK::TASK_TURN_PED_TO_FACE_COORD",r.man,p,2500) end
        elseif r.step=="clear" and far(p,r.s)>G.clear and stars()==0 then h.finish(r,"Setup complete: Steal the keys") end
    end
    function G.frame(r)
        if r.step=="find" and there(r.man) and not r.alarm and not K.dead(r.man) and native("PED::IS_PED_SHOOTING",me())==true and far(at(me()),at(r.man))<50 then angry(r,"a shot was heard") end
    end
    local function take(r)
        if not r.down and (r.watch or ahead(r)) then return angry(r,"he felt it") end
        r.step="taking"
        h.guard(r,"keys",function()
            h.grab(at(r.man),function() end)
            if h.now()==r then r.step="clear" vh.log("Truck keys: taken, "..(r.alarm and "loud" or r.down and "he is down" or "he never knew")) h.pin(r) end
        end)
    end
    function G.ask(r)
        if r.step~="find" or not there(r.man) or native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)==true then return end
        if r.alarm and not r.down or far(at(me()),at(r.man))>G.reach then return end
        return "[E] Take the keys",take
    end
    function G.line(r)
        if r.step=="go" then return "Find the off-duty guard" end
        if r.step=="taking" then return "" end
        if r.step=="find" then return r.down and "Take the keys" or r.alarm and "Take him down" or r.watch and "He is watching you" or "Steal the keys from behind" end
        return far(at(me()),r.s)<=G.clear and "Leave the area" or "Lose the police"
    end
    return G
end
