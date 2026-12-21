--!strict
-- Puts Sunset Holdings on the phone's home screen, with its name. The app is drawn by the Dirty Money mod
-- (phone.lua), which learns this tile's id through HardmodeBag.asi from this script's storage file.
-- The home screen has one free spot. With more than one added app VISE shares it: move off the tile and back for the
-- next app. On the home screen O, or a click of the right stick, opens Sunset Holdings whichever app has the spot.
-- The app is added once and left alone, because adding it again only moves it to the back of that line.
local g: any = vise.gameui
local id: number? = nil
local wait = 1.0
local open = 0.0
local told = false
local away = false -- another added app was opened, so the button rests until the phone closes
local taps = tonumber(vise.storage.get("taps")) or 0
vise.storage.set("app", 0)

local function hit(key: string, pad: string): boolean
    local a, k = pcall(vise.input.just_pressed, key)
    local b, p = pcall(vise.input.pad_just_pressed, pad)
    return (a and k == true) or (b and p == true)
end

local function shortcut(app: number)
    if hit("ENTER", "A") then
        local ok, s = pcall(g.phone.screen_state)
        if ok and type(s) == "table" and s.home_active and g.phone.selected_app() then
            local got, rows = pcall(g.phone.home_apps)
            if got and type(rows) == "table" then
                for _, a in rows do
                    if a.custom and a.id == s.focused_app_id and a.id ~= app then away = true end
                end
            end
        end
    end
    if away or not hit("O", "RS") then return end
    local ok, done, why = pcall(g.phone.open_app, app)
    vise.log("Sunset Holdings: button, " .. (if ok and done then "opening" else "not opened, " .. tostring(if ok then why else done)))
end

local function describe()
    local ok, s = pcall(g.phone.home_status)
    local out: { string } = {}
    if ok and type(s) == "table" then
        for k, v in s do table.insert(out, tostring(k) .. "=" .. tostring(v)) end
        table.sort(out)
    end
    local got, rows = pcall(g.phone.home_apps)
    if got and type(rows) == "table" then
        for _, a in rows do
            if a.custom then table.insert(out, "added app " .. tostring(a.display_name) .. " id " .. tostring(a.id) .. " slot " .. tostring(a.slot)) end
        end
        table.insert(out, "tiles=" .. tostring(#rows))
    end
    vise.log("Sunset Holdings: home " .. table.concat(out, " "))
end

vise.on_tick(function(dt: number)
    if type(g) ~= "table" then return end
    if id == nil then
        wait -= dt
        if wait > 0 or not g.available() then return end
        wait = 10
        local key, why = g.picture_load("sunset-holdings.png")
        if type(key) ~= "string" then vise.log("Sunset Holdings: icon " .. tostring(why)) return end
        local new, err = g.phone.app_add("hardmode_stash", "Sunset Holdings", key)
        if type(new) == "number" then
            id = new
            vise.storage.set("app", new)
            vise.log("Sunset Holdings: added as " .. tostring(new))
        else
            vise.log("Sunset Holdings: not added, " .. tostring(err))
        end
        return
    end
    local polled, hit = pcall(g.phone.app_poll, id)
    if polled and type(hit) == "number" and hit > 0 then
        taps += 1
        vise.storage.set("taps", taps)
        vise.log("Sunset Holdings: tapped")
    end
    local ok, shown = pcall(g.phone.is_open)
    if not ok or not shown then open = 0 told = false away = false return end
    shortcut(id)
    open += dt
    if open > 1.5 and not told then told = true describe() end
end)
vise.on_unload(function()
    if id ~= nil then g.phone.app_remove(id) end
    vise.storage.set("app", 0)
end)
