-- Goals and ranks for a career. One goal at a time, each pays a reward and only ever moves forward.
-- Progress lives in data.goals: n (goals finished), jobs, fights, took (cash collected from businesses).
-- c: get, earn(apply,amount,text), idle(), dollars, isBusiness(p), slots()
return function(c)
    local G={}
    local dollars=c.dollars
    local function int(n) return math.type(n)=="integer" and n or 0 end
    local function state(d) local g=type(d.goals)=="table" and d.goals or {} d.goals=g return g end
    local function read(k) local g=c.get().goals return type(g)=="table" and math.max(0,int(g[k])) or 0 end
    -- Adds to a counter inside a change that is about to be saved
    function G.bump(d,k,n) local g=state(d) g[k]=math.max(0,int(g[k]))+(n or 1) end
    local function count(test) local n=0 for _,p in ipairs(c.get().properties) do if test(p) then n=n+1 end end return n end
    local function businesses() return count(c.isBusiness) end
    local function world(k) local w=c.get().world local t=type(w)=="table" and w[k] return type(t)=="table" and t or {} end
    local function bestRep() local n=0 for _,v in pairs(world("rep")) do n=math.max(n,int(v)) end return n end
    local function upgrades()
        return count(function(p)
            local u=world("up")[p.id]
            return c.isBusiness(p) and type(u)=="table" and int(u.income)+int(u.storage)+int(u.security)>0
        end)
    end
    local function jobs() return read("jobs") end
    -- title (21 letters at most), hint (38), reward, what is counted, how many, the app page that helps, shown as money
    local list={
        {"Do a job for a gang","Open a gang and pick any job",1500,jobs,1,"gangs"},
        {"Own a stash house","Somewhere safe to drop your cash",500,function() return count(function(p) return p.garage end) end,1,"stashes"},
        {"Do 4 gang jobs","Gangs that like you pay more",2500,jobs,4,"gangs"},
        {"Buy a business","They earn while you do other things",2500,businesses,1,"shops"},
        {"Collect $5,000","Go and pick up what a business earned",2500,function() return read("took") end,5000,"home",true},
        {"Upgrade a business","Pick your business, then an upgrade",2500,upgrades,1,"home"},
        {"Win a gang fight","Guard a stash or join a gang war",5000,function() return read("fights") end,1,"gangs"},
        {"Own 2 businesses","Your stash houses don't use slots",5000,businesses,2,"shops"},
        {"Make a gang friendly","Reach 40 reputation with any gang",5000,bestRep,40,"gangs"},
        {"Buy an extra slot","Room for a third business",5000,function() return c.slots()-2 end,1,"home"},
        {"Own 4 businesses","Each one needs its own slot",10000,businesses,4,"shops"},
        {"Make a gang your ally","Reach 60 reputation with any gang",10000,bestRep,60,"gangs"},
        {"Own 6 businesses","Run half the city",20000,businesses,6,"shops"},
        {"Own the Borough","The Borough Condos, top of the city",50000,function() return count(function(p) return p.id=="site:borough" end) end,1,"shops"}}
    local ranks={{0,"Nobody"},{2,"Runner"},{5,"Hustler"},{8,"Operator"},{11,"Boss"},{#list,"Kingpin"}}
    local function finished() return math.min(read("n"),#list) end
    local function rankAt(n) local r for _,x in ipairs(ranks) do if n>=x[1] then r=x[2] end end return r end
    function G.rank() return rankAt(finished()) end
    local function progress(g) return math.max(0,math.min(g[4](),g[5])) end
    local function shown(g) return g[7] and dollars(progress(g)) or progress(g).."/"..g[5] end
    -- The goal for the top of the home page
    function G.current()
        local g=list[finished()+1]
        if not g then return {title="You run Vice City",sub="Every goal is done, Kingpin",right=">"} end
        return {title=g[1],sub="Your goal, pays "..dollars(g[3]),right=shown(g)}
    end
    function G.rows()
        local n,out=finished(),{}
        for i=n+1,#list do
            local g=list[i]
            out[#out+1]=i==n+1 and {title=g[1],sub=g[2],right=shown(g),page=g[6]} or {title=g[1],sub="Pays "..dollars(g[3]),right="Later",go=function() end}
        end
        for i=n,1,-1 do out[#out+1]={title=list[i][1],sub="Done, paid "..dollars(list[i][3]),right="Done",go=function() end} end
        local nextUp
        for _,x in ipairs(ranks) do if x[1]>n and not nextUp then nextUp=x end end
        return out,{title=G.rank(),sub=nextUp and (nextUp[1]-n)..(nextUp[1]-n==1 and " goal" or " goals").." to "..nextUp[2] or "All "..#list.." goals done"}
    end
    -- Once a second: pays for the current goal when it is reached. A refused payment is tried again later.
    local waitUntil=0
    function G.tick()
        if not c.get().career or not c.idle() or vh.ticks()<waitUntil then return end
        local n=finished()
        local g=list[n+1]
        if not g or g[4]()<g[5] then return end
        waitUntil=vh.ticks()+8000
        local up=rankAt(n+1)
        local follow=list[n+2]
        c.earn(function(d) state(d).n=n+1 end,g[3],"Goal done: "..g[1]..", +"..dollars(g[3])..
            (up~=rankAt(n) and ". You're now a "..up or "")..(follow and ". Next: "..follow[1] or ""))
    end
    return G
end
