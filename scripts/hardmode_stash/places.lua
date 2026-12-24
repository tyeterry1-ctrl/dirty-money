-- Every location Dirty Money knows: what can be seen on the map, what is for sale, and the stash garages. Data only.
local P={}
-- GTA VI Explorer map points, not verified entrances. See README for sources.
-- The first two can't be bought, so they are never shown. They stay because the others go by their number.
P.sites={
    {"Neo Paloma Apts","luxury",-853.8,-802.9,4.5},
    {"Grime Fighters","stash",-1376.3,-1090.6,3.7},
    {"FUPO Auto Parts","business",-1374.3,-1230.8,3.7},
    {"Southside Storage","stash",-1410.8,-1281.1,3.0},
    {"Frank's Waffles","business",-1210.6,-1228.1,4.3},
    {"Eternity Apts","luxury",-1179.2,-1438.0,3.5},
    {"The Borough Condos","luxury",-861.0,-1535.8,8.6}
}
-- Stable key, name, map point, price, earnings/minute (zero for homes), capacity.
P.listings={
    {"spin-t","Spin-itch Tequesta",-1067.2,-1239.9,3.2,2000,10,5000},
    {"spin-d","Spin-itch Downtown",-299.3,115.8,9.2,3000,15,7500},
    {"waffle","Frank's Waffles",-1210.6,-1228.1,4.3,4000,20,10000},
    {"cafe-t","Mamma Cita Tequesta",-937.3,-988.6,2.6,5500,30,12000},
    {"cafe-w","Mamma Cita West",-723.5,-206.1,3.2,6500,35,14000},
    {"cafe-e","Mamma Cita East",-531.1,-447.9,5.7,7500,40,16000},
    {"cafe-o","Mamma Cita Oldby",1683.6,1343.7,3.3,9000,50,18000},
    {"boats","Gran Calidad Boats",-1312.3,-615.5,3.6,11000,65,20000},
    {"marine","Compass Marine",-1165.0,-596.9,3.6,15000,90,30000},
    {"eternity","Eternity Apts",-1179.2,-1438.0,3.5,17500,0,75000},
    {"borough","The Borough Condos",-861.0,-1535.8,8.6,20000,0,125000},
    -- The point is the front door. The heists are planned here, for the top rank only. The vault is always in the kitchen
    {"villa","Island Villa",632.8,1140.2,2.8,50000,0,200000,rank="Kingpin",vault={641.5,1149.0,2.8}}
}
-- Fixed catalogue keys keep different garages separate even when they share
-- an exterior or a recycled interior ID. Coordinates are approximate map pins.
P.garages={
    {"southside","Southside Storage",-1410.8,-1281.1},
    {"seventh","7th Avenue",-1407,-701},
    {"mitchell","Mitchell Auto",-5448,3598},
    {"persistence","Persistence Rd",-1710,2634},
    {"bolt","Store n' Bolt",-2919.3,4216.1},
    {"wyatt","Wyatt Motors",-2680,4033},
    {"vela","Vela Rota Drive",-6836,15},
    {"bonita","Bonita Court",1510,2053},
    {"atlantic","Atlantic Court",1825,1022},
    {"station","Port Gellhorn Station",-6627,3655},
    {"thompson","Thompson Court",1656,442},
    {"fifteenth","NE 15th Street",-345,1706},
    {"pegassi","Pegassi Residences",-3,-1000},
    {"timbers","Domestic Timbers",-1825,439},
    {"delrio","Del Rio Boulevard",-978,1369},
    {"caledonia","Caledonia Blvd",-673,1377},
    {"paradise","Paradise Garage",-4088,-2424},
    {"shore","Shore Court",1949,860}
}
return P
