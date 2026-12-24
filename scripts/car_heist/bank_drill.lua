-- A setup for the quiet bank job, needed: the drill for the vault, taken from a crew at the roadside.
-- The place finds itself like the other roadside setups. One man looks after it: he looks at his pickup, then away or off on the phone.
-- Packing the drill takes a while: stop while he looks. Seen at it, or a shot, and the police come; the drill can still be taken.
-- h: the same helpers as the yard, and area, site (KIND.drill in main.lua), watch (sets r.sees) and call (one star)
return function(h,Y)
    local D={work=7000,reach=1.8,late=105,near=14,clear=100,slip=900,gun=50} -- ms to pack it, metres; slip: ms he may see it before he calls
    local K,native,me,there,at,far=Y.kit,h.native,h.me,h.there,h.at,h.far
    local function stars() return native("PLAYER::GET_PLAYER_WANTED_LEVEL",me()) or 0 end
    local function onFoot() return native("PED::IS_PED_IN_ANY_VEHICLE",me(),false,false,false)~=true end
    local function beside(r) return r.goal and there(r.goal) and onFoot() and far(at(me()),at(r.goal))<D.reach end
    local function up(r) return r.man and there(r.man) and not K.dead(r.man) end
    function D.start(free)
        local r={setup="drill",kind="drill",yard=true,mod=D,free=free,step="look",done=0,foes={},old={},blacks={},alert={},health={}}
        h.guard(r,"drill",function()
            local a=h.area(at(me())) if h.now()~=r then return end
            if not a then return h.finish(r,"Setup failed: no road found") end
            r.area,r.step=a,"find" h.pin(r,function() return vh.marker_add(a,"objective") end)
        end)
        vh.notify("A road crew has a drill that opens a vault. Steal it.")
        return r
    end
    local function caught(r,why)
        if r.told then return end
        r.told,r.busy=true,nil vh.log("Drill: "..why) h.call() vh.notify("The worker called the police.")
    end
    function D.look(r,p) -- four times a second
        if native("ENTITY::IS_ENTITY_DEAD",me())==true then return h.finish(r,"Setup failed: you died") end
        if r.step=="clear" then if far(p,r.from)>D.clear and stars()==0 then h.finish(r,"Setup complete: Get the drill") end return end
        if r.step~="find" then return end
        if not r.busy and r.done==0 and far(p,r.area)<D.late then h.site(r) end -- once he has started, nobody looks for a better place
        if not r.goal then r.was=nil return end
        if up(r) and not r.told then
            h.watch(r)
            local hp=native("ENTITY::GET_ENTITY_HEALTH",r.man)
            if r.who~=r.man then r.who,r.hp=r.man,nil r.since=vh.ticks() elseif not r.hp and vh.ticks()-r.since>1500 then r.hp=hp elseif r.hp and hp and hp<r.hp then return caught(r,"the worker was hurt") end
        end
        local now=vh.ticks() local gap=r.was and math.min(now-r.was,500) or 0 r.was=now
        if not r.busy then r.slip=0 return end
        if not beside(r) then r.busy=nil return end
        if up(r) and not r.told and r.sees then
            r.slip=(r.slip or 0)+gap if r.slip>D.slip then caught(r,"the worker saw it") end
            return
        end
        r.slip=0 r.done=r.done+gap
        if r.done>=D.work then
            r.busy=nil r.step="taking"
            h.guard(r,"take the drill",function()
                h.grab(at(r.goal),function() h.delete(r.goal) r.goal=nil end)
                if h.now()~=r then return end
                r.from=at(me()) r.step="clear" h.pin(r) vh.log("Drill: taken, "..(r.told and "loud" or "quiet"))
            end)
        end
    end
    function D.frame(r)
        if r.step=="find" and r.goal and up(r) and native("PED::IS_PED_SHOOTING",me())==true and far(at(me()),at(r.man))<D.gun then caught(r,"a shot was heard") end
    end
    function D.ask(r)
        if r.step~="find" or r.busy or not beside(r) then return end
        if r.sees and up(r) and not r.told then return "Wait until he looks away" end
        return r.done>0 and "[E] Keep packing" or "[E] Pack up the drill",function() r.busy,r.slip,r.was=true,0,vh.ticks() end
    end
    function D.hint(r)
        if r.step~="find" or not r.goal then return end
        if r.busy then return ("Packing the drill: %d%%"):format(math.min(99,math.floor(r.done*100/D.work))) end
        if up(r) and not r.told and r.sees and far(at(me()),at(r.goal))<D.near then return "The worker is looking" end
    end
    function D.line(r)
        if r.step=="find" then return r.goal and "Steal the drill" or "Find the road crew" end
        if r.step=="clear" then return far(at(me()),r.from)>D.clear and "Lose the police" or "Leave the area" end
        return ""
    end
    return D
end
