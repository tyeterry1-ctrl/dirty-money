-- A setup for the loud cash truck heist, not needed: a dirty cop, so that fewer police come.
-- Pay him, or do him a favour: a car full of evidence has to go. Hurt him or bring police along and he is gone.
-- h: the same helpers as the yard, and area, site (a place at a kerb, KIND.cop and KIND.proof in main.lua), spend (real dirty money)
return function(h,Y)
    local C={price=15000,reach=2.4,near=45,late=105,gun=50} -- dollars, metres: near: police this close to him and he is off
    local K,native,me,there,at,far,aboard=Y.kit,h.native,h.me,h.there,h.at,h.far,h.aboard
    local function dollars(n) return "$"..tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    local function sunk(e) return native("ENTITY::IS_ENTITY_IN_WATER",e)==true and (tonumber((native("ENTITY::GET_ENTITY_SUBMERGED_LEVEL",e))) or 0)>0.7 end
    local function go(r,kind,name) -- the next place, a drive away
        r.looking_=true
        h.guard(r,name,function()
            local a=h.area(at(me())) if h.now()~=r then return end
            if not a then return h.finish(r,"Setup failed: no road found") end
            r.kind,r.area,r.step,r.looking_=kind,a,"find",nil h.pin(r,function() return vh.marker_add(a,"objective") end)
        end)
    end
    function C.start(free)
        local r={setup="cop",yard=true,mod=C,free=free,step="look",foes={},old={},blacks={},alert={},health={}}
        go(r,"cop","dirty cop")
        vh.notify("A dirty cop can keep most of the police away. Meet him.")
        return r
    end
    local function won(r,how) r.won=how vh.log("Dirty cop: "..how) h.finish(r,"Setup complete: Pay off a cop") end
    local function lost(r,why,text) vh.log("Dirty cop: "..why) h.finish(r,"Setup failed: "..text) end
    function C.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="clear" then if stars()==0 then won(r,"favour done") end return end
        if r.step~="find" and r.step~="talk" then return end
        if r.kind=="cop" then
            if not (r.taken or r.goal and there(r.goal) and far(p,at(r.goal))<35) and far(p,r.area)<C.late then h.site(r) end
            local g=r.goal if not g then return end
            if K.dead(g) then return lost(r,"he is down","the cop was hurt") end
            local hp=native("ENTITY::GET_ENTITY_HEALTH",g)
            if r.who~=g then r.who,r.hp=g,nil r.since=vh.ticks() elseif not r.hp and vh.ticks()-r.since>1500 then r.hp=hp elseif r.hp and hp and hp<r.hp then return lost(r,"he was hurt","the cop was hurt") end
            if stars()>0 and far(p,at(g))<C.near then return lost(r,"police came along","you brought the police") end
        else
            if not r.touched and far(p,r.area)<C.late then h.site(r) end
            local e=r.goal if not e then return end
            if not there(e) then return lost(r,"the car is gone","the evidence car is gone") end
            if K.dead(e) or sunk(e) then h.pin(r) r.step="clear" vh.notify("The evidence is gone.") return end
            if aboard(e) or far(p,at(e))<30 then r.touched=true end -- from now on it is his to move: nobody looks for a better place
        end
    end
    local function offer(r) return r.kind=="cop" and r.step=="find" and r.goal and there(r.goal) and not K.dead(r.goal) and onFoot() and far(at(me()),at(r.goal))<C.reach and stars()==0 end
    local function pay(r)
        if not r.free then
            local ok,why=h.spend(C.price,"Paid off a cop")
            if not ok then return vh.notify(why=="cash" and "You need "..dollars(C.price).." dirty cash. Or do him a favour." or "Your cash is busy. Try again in a moment.") end
        end
        won(r,"paid")
    end
    local function favour(r)
        r.step="talk" vh.log("Dirty cop: a favour instead") h.pin(r)
        native("TASK::TASK_TURN_PED_TO_FACE_COORD",r.goal,at(me()),2500)
        h.guard(r,"favour",function()
            vh.wait(1500) if h.now()~=r then return end
            for _,x in ipairs(r.site or {}) do r.old[#r.old+1]=x end -- he and his car go once the player is away
            r.site,r.goal,r.pickup,r.man,r.looking,r.checked,r.moves,r.bad=nil,nil,nil,nil,nil,nil,nil,nil
            r.step="look" vh.notify("There is a car full of evidence. Destroy it.") go(r,"proof","evidence")
        end)
    end
    function C.frame(r)
        if r.kind=="cop" and r.goal and there(r.goal) and (r.step=="find" or r.step=="talk") and native("PED::IS_PED_SHOOTING",me())==true and far(at(me()),at(r.goal))<C.gun then return lost(r,"a shot was heard","you scared the cop off") end
        if offer(r) and vh.key_pressed("Y") then favour(r) end -- E is the other choice, see ask
    end
    function C.ask(r)
        if offer(r) then return (r.free and "[E] Pay him, free test" or "[E] Pay him "..dollars(C.price)).."      [Y] Do him a favour",pay end
    end
    function C.line(r)
        if r.step=="clear" then return "Lose the police" end
        if r.step~="find" then return "" end
        if r.kind=="cop" then return stars()>0 and "Lose the police" or "Meet the cop" end
        return r.goal and "Destroy the evidence" or "Find the evidence car"
    end
    return C
end
