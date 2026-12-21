-- Pure calculation, no game calls. Picks the loot that covers a price with the least change,
-- then the fewest units. Change is kept as loot credit; credit is always used first.
return function(stacks,prices,credit,price)
    if math.type(price)~="integer" or price<=0 then return nil,"Enter a whole dollar amount." end
    if math.type(credit)~="integer" or credit<0 then return nil,"Loot credit is not valid." end
    local total,chunks=0,{}
    for i,s in ipairs(stacks) do
        local each=prices[s.id]
        if math.type(each)~="integer" or each<=0 then
            return nil,string.format("Unknown loot %08X x%d: no price yet.",s.id,s.qty)
        end
        if math.type(s.qty)~="integer" or s.qty<=0 or s.qty>9999 then return nil,"A loot count looks wrong." end
        total=total+each*s.qty
        local left,size=s.qty,1
        while left>0 do
            local n=math.min(size,left)
            chunks[#chunks+1]={stack=i,units=n,value=n*each}
            left,size=left-n,size*2
        end
    end
    local due=math.max(0,price-credit)
    if total<due then return nil,string.format("Short by $%d.",due-total) end
    local best,took={[0]=0},{}
    if due>0 then
        for c,chunk in ipairs(chunks) do
            local after,mark={},{}
            for sum,units in pairs(best) do after[sum]=units end
            for sum,units in pairs(best) do
                -- Nothing is added to a sum that already covers the price.
                if sum<due then
                    local to,n=sum+chunk.value,units+chunk.units
                    if not after[to] or n<after[to] then after[to]=n mark[to]=true end
                end
            end
            best,took[c]=after,mark
        end
    end
    local pick
    for sum in pairs(best) do if sum>=due and (not pick or sum<pick) then pick=sum end end
    local take,sum={},pick
    for c=#chunks,1,-1 do
        if took[c] and took[c][sum] then
            local x=chunks[c]
            take[x.stack]=(take[x.stack] or 0)+x.units
            sum=sum-x.value
        end
    end
    assert(sum==0)
    local out={price=price,bag=total,loot=pick,creditBefore=credit,creditAfter=credit+pick-price,bagAfter=total-pick,take={}}
    for i,s in ipairs(stacks) do
        if take[i] then out.take[#out.take+1]={id=s.id,qty=take[i],of=s.qty,each=prices[s.id]} end
    end
    return out
end
