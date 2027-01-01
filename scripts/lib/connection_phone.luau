-- Optional VISE bridge. Connection owns its own history and roster.
-- Sync never sends a message. Incoming and outgoing take only fresh events.
-- API references: sdk/luau/vise.d.luau and scripts/lib/phone_comms.luau.
local Phone = {}
local MAX_CONTACTS = 32
local POLL_BATCH = 4

local function api()
    local ui = vise and vise.gameui
    return ui and ui.phone
end

local function native()
    local n = vise and vise.native
    if not n or type(n.call) ~= "function" then return nil end
    if type(n.available) == "function" then
        local ok, ready = pcall(n.available)
        if not ok or not ready then return nil end
    end
    return n.call
end

local function clean(text, limit, characters)
    if type(text) ~= "string" then return nil end
    text = text:gsub("%c", " "):match("^%s*(.-)%s*$")
    -- VISE may omit the utf8 library. Validate the entire input and remember
    -- the last complete character. Names use bytes, chat uses code points.
    local i, last, count = 1, 0, 0
    while i <= #text do
        local b = string.byte(text, i)
        local width = 1
        if b >= 0x80 then
            if b < 0xC2 or b > 0xF4 then return nil end
            width = if b < 0xE0 then 2 elseif b < 0xF0 then 3 else 4
            for j = i + 1, i + width - 1 do
                local c = string.byte(text, j)
                if not c or c < 0x80 or c > 0xBF then return nil end
                if j == i + 1 then
                    -- Exclude overlong encodings, surrogates and values above U+10FFFF.
                    if (b == 0xE0 and c < 0xA0) or (b == 0xED and c > 0x9F)
                        or (b == 0xF0 and c < 0x90) or (b == 0xF4 and c > 0x8F) then return nil end
                end
            end
        end
        i += width
        count += 1
        if (if characters then count else i - 1) <= limit then last = i - 1 end
    end
    return if last > 0 then text:sub(1, last) else nil
end

-- Keep at most eight live portraits plus one temporary replacement.
-- The sync loop normally runs every five seconds, but a text can force an
-- immediate sync. Load at most one file per second, even during a burst.
local MAX_PICTURES = 8
local PICTURE_DIR = "vise_exports/connection/photos/"

function Phone.new()
    return {rows = {}, order = {}, cursor = 0, pendingRemove = {}, threads = {},
        pictures = {}, retry = {}, nextLoad = 0}
end

local function portraitName(file)
    if type(file) == "string" and #file <= 48 and file:match("^p%d+_%d+%.png$") then
        return file
    end
    return nil
end

-- Picture keys are temporary VISE resources. Release only after the owning
-- contact was removed or successfully updated. Retry a failed release later.
local function releaseUnused(s)
    if not next(s.pictures) then return end
    local ui = vise and vise.gameui
    if not ui or type(ui.picture_release) ~= "function" then return end
    local used = {}
    for _, row in s.rows do
        if row.picture then used[row.picture] = true end
    end
    for key in s.pictures do
        if not used[key] then
            local ok, released = pcall(ui.picture_release, key)
            if ok and released == true then s.pictures[key] = nil end
        end
    end
end

local function pictureFor(s, id, file, prev)
    if not file then return nil, nil end
    local oldFile, oldKey = prev and prev.portrait, prev and prev.picture
    if file == oldFile then return oldFile, oldKey end
    local ui, clock = vise.gameui, vise.time and vise.time.clock
    if type(ui.picture_load) ~= "function" or type(ui.picture_release) ~= "function"
        or type(clock) ~= "function" then return oldFile, oldKey end
    local ok, now = pcall(clock)
    if not ok or type(now) ~= "number" or not (now >= s.nextLoad and now < math.huge) then
        return oldFile, oldKey
    end
    local retry = s.retry[id]
    if retry and retry.file == file and now < retry.at then return oldFile, oldKey end
    local count = 0
    for _ in s.pictures do count += 1 end
    if count > MAX_PICTURES or (count == MAX_PICTURES and not oldKey) then
        return oldFile, oldKey
    end
    s.nextLoad = now + 1
    s.retry[id] = {file = file, at = now + 30}
    local loaded, key = pcall(ui.picture_load, PICTURE_DIR .. file, "connection_" .. file:sub(1, -5))
    if loaded and type(key) == "string" and key ~= "" and not s.pictures[key] then
        s.pictures[key] = true
        return file, key
    end
    return oldFile, oldKey
end

-- A failed removal must never turn into a second row on the next sync.
-- The SDK limits contact_remove to contacts registered by this script.
local function retire(s, phone)
    if phone and type(phone.contact_remove) == "function" then
        for key in s.pendingRemove do
            local ok, removed = pcall(phone.contact_remove, key)
            if ok and removed == true then s.pendingRemove[key] = nil end
        end
    end
    if next(s.pendingRemove) then return false end
    releaseUnused(s)
    return true
end

function Phone.reset(s)
    for _, row in s.rows do s.pendingRemove[row.key] = true end
    s.player, s.rows, s.order, s.cursor, s.retry = nil, {}, {}, 0, {}
    return retire(s, api())
end

function Phone.sync(s, contacts, playerModel)
    if type(playerModel) ~= "string" or playerModel == "" or playerModel:match("^0[xX]0+$")
        or type(contacts) ~= "table" then
        Phone.reset(s)
        return false
    end
    if s.player ~= playerModel then
        Phone.reset(s)
        s.player = playerModel
    end
    local phone = api()
    local wanted, order, files = {}, {}, {}
    for _, c in ipairs(contacts) do
        if #order >= MAX_CONTACTS then break end
        if type(c) == "table" and type(c.id) == "string" and c.id ~= "" and not wanted[c.id] then
            local name = clean(c.name, 96)
            if name then
                wanted[c.id] = name
                files[c.id] = portraitName(c.portrait)
                table.insert(order, c.id)
            end
        end
    end
    local inUse = {}
    for id, row in s.rows do
        if not wanted[id] then
            s.pendingRemove[row.key] = true
            s.rows[id] = nil
        else
            inUse[row.key] = id
        end
    end
    for id, wait in s.retry do
        if files[id] ~= wait.file then s.retry[id] = nil end
    end
    s.order = order
    if not retire(s, phone) or not phone or type(phone.contact_add) ~= "function"
        or type(phone.contact_remove) ~= "function" then return false end
    local complete = true
    for _, id in ipairs(order) do
        local prev, name = s.rows[id], wanted[id]
        local file, picture = pictureFor(s, id, files[id], prev)
        if not prev or name ~= prev.name or picture ~= prev.picture then
            -- Do not arm the stock call screen. Selection queues a Connection thread.
            local ok, key = pcall(phone.contact_add, name, "Connection", picture, nil, false, prev and prev.key)
            if ok and type(key) == "number" and key > 0 and key <= 0xFFFFFFFF and key % 1 == 0
                and (not inUse[key] or inUse[key] == id) then
                if prev and prev.key ~= key then s.pendingRemove[prev.key] = true end
                s.rows[id] = {key = key, name = name, portrait = file, picture = picture}
                if file == files[id] then s.retry[id] = nil end
                inUse[key] = id
            else
                complete = false
            end
        end
    end
    return retire(s, phone) and complete
end

local function send(s, id, text, direction)
    local row = s.rows[id]
    if not row or not s.player then return false end
    -- Don't append to another character's thread if a native slot gets recycled.
    local owner = s.threads[row.key]
    if owner and (owner.player ~= s.player or owner.id ~= id) then return false end
    -- Keep one message in Connection. The installed phone helper and its
    -- buffer contract use 240 bytes. Mirror longer bodies in ordered parts.
    local message, call = clean(text, 255, true), native()
    if not message or not call then return false end
    local start = 1
    while start <= #message do
        local last = math.min(#message, start + 239)
        if last < #message then
            -- Don't split a UTF-8 code point. Prefer a sentence boundary, then
            -- a space, and avoid a tiny final fragment when splitting prose.
            while last >= start do
                local b = string.byte(message, last + 1)
                if b < 128 or b >= 192 then break end
                last -= 1
            end
            local space = nil
            for i = math.min(last, #message-20), start + 100, -1 do
                if message:sub(i,i) == " " then
                    space = space or i
                    if message:sub(i-1,i-1):find("[.!?]") then space = i; break end
                end
            end
            last = space or last
        end
        if last < start then return false end
        local body = message:sub(start,last)
        local bytes = buffer.create(#body + 1)
        buffer.writestring(bytes, 0, body)
        local ok, slot = pcall(call, "VISE::_SMS_SEND", "u32,buf,i32,u32->u32", row.key, bytes, direction, 0)
        if not ok or type(slot) ~= "number" or slot < 0 or slot >= 0xFFFFFFFF then return false end
        s.threads[row.key] = {player = s.player, id = id}
        start = last + 1
    end
    return true
end

function Phone.incoming(s, id, text)
    return send(s, id, text, 0)
end

function Phone.outgoing(s, id, text)
    return send(s, id, text, 1)
end

function Phone.poll(s)
    local phone, count = api(), #s.order
    if not phone or not s.player or count == 0 then return nil end
    local call = native()
    for _ = 1, math.min(count, POLL_BATCH) do
        s.cursor = (s.cursor % count) + 1
        local id = s.order[s.cursor]
        local row = s.rows[id]
        if not row then continue end
        if type(phone.contact_poll) == "function" then
            local ok, event = pcall(phone.contact_poll, row.key)
            if ok and type(event) == "table" and event.contact_id == row.key
                and (event.kind == "select" or event.kind == "call") then return id end
        end
        local owner = s.threads[row.key]
        if call and owner and owner.player == s.player and owner.id == id then
            -- -2 polls the open event only. No reply, choice or score is generated.
            local ok, opened = pcall(call, "VISE::_SMS_POLL_REPLY", "u32,i32->i32,u32", row.key, -2)
            if ok and opened == 1 then return id end
        end
    end
    return nil
end

return Phone
