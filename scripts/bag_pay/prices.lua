-- Learns loot prices from bag totals the player reads off the HUD. Pure, no game calls.
-- Each reading is an equation: sum(count * price) = total. A price is known once the readings pin it down.
local B={}
local LIMIT=2^50
local function gcd(a,b) a,b=math.abs(a),math.abs(b) while b~=0 do a,b=b,a%b end return a end
local function tidy(r)
    local g=math.abs(r.total)
    for _,c in pairs(r.n) do g=gcd(g,c) end
    if g>1 then for k,c in pairs(r.n) do r.n[k]=c//g end r.total=r.total//g end
    for k,c in pairs(r.n) do
        if c==0 then r.n[k]=nil elseif math.abs(c)>LIMIT then error("numbers too large") end
    end
    if math.abs(r.total)>LIMIT then error("numbers too large") end
    return r
end
local function reduce(r,p,k)
    local a,b=p.n[k],r.n[k]
    if not b then return r end
    local out={n={},total=r.total*a-p.total*b}
    for i,c in pairs(r.n) do out.n[i]=c*a end
    for i,c in pairs(p.n) do out.n[i]=(out.n[i] or 0)-c*b end
    return tidy(out)
end
-- Returns {id=price}, or nil and why when readings contradict each other.
function B.solve(readings)
    local ok,prices,why=pcall(function()
        local pivots={}
        for _,o in ipairs(readings) do
            local r={n={},total=o.total}
            for id,q in pairs(o.stacks) do r.n[id]=q end
            for _,p in ipairs(pivots) do r=reduce(r,p.row,p.id) end
            local ids={}
            for id in pairs(r.n) do ids[#ids+1]=id end
            table.sort(ids)
            if #ids==0 then
                if r.total~=0 then return nil,"disagree" end
            else
                for _,p in ipairs(pivots) do p.row=reduce(p.row,r,ids[1]) end
                pivots[#pivots+1]={id=ids[1],row=r}
            end
        end
        local out={}
        for _,p in ipairs(pivots) do
            local id=next(p.row.n)
            if id and next(p.row.n,id)==nil then
                local c,t=p.row.n[id],p.row.total
                if t%c~=0 or t//c<=0 then return nil,"disagree" end
                out[id]=t//c
            end
        end
        return out
    end)
    if not ok then return nil,"too many readings to work out" end
    return prices,why
end
local function key(stacks)
    local k={}
    for id,q in pairs(stacks) do k[#k+1]=id..":"..q end
    table.sort(k)
    return table.concat(k,",")
end
function B.valid(readings)
    if type(readings)~="table" then return false end
    for i,o in pairs(readings) do
        if math.type(i)~="integer" or type(o)~="table" or math.type(o.total)~="integer" or o.total<=0
            or type(o.stacks)~="table" or next(o.stacks)==nil then return false end
        for id,q in pairs(o.stacks) do
            if type(id)~="string" or not id:match("^%x%x%x%x%x%x%x%x$") or math.type(q)~="integer" or q<=0 then return false end
        end
    end
    return B.solve(readings)~=nil
end
-- Adds a reading. Returns new readings and prices, or nil and a message. The old list is never changed.
function B.exact(readings,stacks)
    local k=key(stacks)
    for _,o in ipairs(readings) do
        if key(o.stacks)==k then return o.total end
    end
end
function B.observe(readings,stacks,total)
    if math.type(total)~="integer" or total<=0 or total>100000000 then return nil,"Enter the bag value in whole dollars." end
    if next(stacks)==nil then return nil,"The bag is empty." end
    local k,list=key(stacks),{}
    for _,o in ipairs(readings) do
        if key(o.stacks)==k then
            if o.total~=total then return nil,("This same bag was $%d before. Check the HUD, or forget that price first."):format(o.total) end
        else list[#list+1]=o end
    end
    list[#list+1]={stacks=stacks,total=total}
    local prices,why=B.solve(list)
    if not prices then
        return nil,why=="disagree" and "That doesn't fit earlier readings. Check the HUD, or forget the wrong price." or "Could not work that out."
    end
    -- Keep the list small without losing what it has taught us.
    while #list>40 do
        local dropped
        for i=1,#list-1 do
            local shorter={}
            for j,o in ipairs(list) do if j~=i then shorter[#shorter+1]=o end end
            local p=B.solve(shorter)
            local same=p~=nil
            for id,v in pairs(prices) do if same and p[id]~=v then same=false end end
            if same then list,dropped=shorter,true break end
        end
        if not dropped then return nil,"The price list is full. Forget some prices first." end
    end
    return list,prices
end
function B.forget(readings,id)
    local list={}
    for _,o in ipairs(readings) do if not o.stacks[id] then list[#list+1]=o end end
    return list
end
return B
