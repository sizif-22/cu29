-- While something is dragged, the pointer goes on when the finger reaches the edge of the touchpad, as in Windows.
-- How: at the edge the finger is reported a little further out each moment, so the pointer keeps moving.
-- Loaded by niri at login from ~/.config/libinput/plugins. Without that link everything is as before.

local EDGE    = 7      -- mm: how wide the edge is
local SLOW    = 25     -- mm per second where the edge begins
local FAST    = 90     -- mm per second at the very end
local TOWARDS = 2      -- mm: the finger must have come from further in; a resting thumb does not count
local TRAVEL  = 5      -- mm: and have moved at least this much
local STEP    = 8000   -- microseconds between two steps
local QUIET   = 20000  -- microseconds without a report before the timer takes the steps
local TAP     = 180000 -- microseconds: the longest tap, and the longest pause after it (as in libinput)
local STILL   = 1.5    -- mm: a tap moves less than this

if libinput:register({1}) ~= 1 then return end

local X, Y = evdev.ABS_MT_POSITION_X, evdev.ABS_MT_POSITION_Y
local SLOT, ID, LEFT = evdev.ABS_MT_SLOT, evdev.ABS_MT_TRACKING_ID, evdev.BTN_LEFT
local pad, axes                 -- the touchpad, and { [X] = { min, max, unit } }
local slots, slot = {}, 0       -- the fingers, and the one the kernel is talking about
local button, tapped, drag = false, nil, nil   -- drag: nil, "button" or "tap"
local running, before = false, 0

local function finger(n)
    slots[n] = slots[n] or { down = false, raw = {}, off = { [X] = 0, [Y] = 0 }, from = {}, path = 0 }
    return slots[n]
end
local function fingers()
    local n = 0
    for _, f in pairs(slots) do if f.down then n = n + 1 end end
    return n
end
local function anchor(f) f.from = { [X] = f.raw[X], [Y] = f.raw[Y] }; f.path = 0; f.at = {} end

local function begin(kind)
    drag = kind
    for _, f in pairs(slots) do anchor(f) end
end

-- How fast this finger goes on along one axis, in mm per second. 0: it is not at the edge.
local function speed(f, axis)
    local a, at, from = axes[axis], f.raw[axis], f.from[axis]
    if not at or not from then return 0 end
    local low, high = (at - a.min) / a.unit, (a.max - at) / a.unit
    local side, room = 1, high
    if low < high then side, room = -1, low end
    if room >= EDGE then f.at[axis] = nil; return 0 end
    if not f.at[axis] and ((at - from) * side / a.unit < TOWARDS or f.path < TRAVEL) then return 0 end
    f.at[axis] = true
    local deep = 1 - math.max(0, room) / EDGE
    return side * (SLOW + (FAST - SLOW) * deep)
end

local function whole(v) return math.floor(v + 0.5) end

-- Moves the fingers at the edge a little further and adds that to the frame. False: there are none.
local function onwards(now, out)
    if not drag then running = false; return false end
    local passed, any = running and math.max(0, math.min(now - before, 2 * QUIET)) / 1000000 or 0, false
    for n, f in pairs(slots) do
        for _, axis in ipairs({ X, Y }) do
            local v = f.down and speed(f, axis) or 0
            if v ~= 0 then
                any = true
                f.off[axis] = f.off[axis] + v * passed * axes[axis].unit
                out[#out + 1] = { usage = SLOT, value = n }
                out[#out + 1] = { usage = axis, value = f.raw[axis] + whole(f.off[axis]) }
            end
        end
    end
    if any then out[#out + 1] = { usage = SLOT, value = slot } end
    running, before = any, now
    return any
end

local function on_frame(_, frame, time)
    local out, fresh, seen = {}, {}, {}
    for _, e in ipairs(frame) do
        local u, v = e.usage, e.value
        if u == SLOT then slot = v
        elseif u == ID then
            local f = finger(slot)
            if v >= 0 then
                f.down, f.off, f.since, f.new = true, { [X] = 0, [Y] = 0 }, time, true
                fresh[slot] = true
            elseif f.down then
                f.down = false
                f.lifted = true
            end
        elseif u == X or u == Y then
            local f = finger(slot)
            if f.raw[u] and not f.new then f.path = f.path + math.abs(v - f.raw[u]) / axes[u].unit end
            f.raw[u] = v
            seen[slot * 2 + (u == X and 0 or 1)] = true
            v = v + whole(f.off[u])
        elseif u == LEFT then button = v == 1 end
        out[#out + 1] = { usage = u, value = v }
    end

    -- The kernel leaves out a position that did not change. After a drag the library knows another one, so say it.
    for n in pairs(fresh) do
        local f = slots[n]
        out[#out + 1] = { usage = SLOT, value = n }
        for i, axis in ipairs({ X, Y }) do
            if not seen[n * 2 + i - 1] and f.raw[axis] then out[#out + 1] = { usage = axis, value = f.raw[axis] } end
        end
        out[#out + 1] = { usage = SLOT, value = slot }
        f.new = false
        anchor(f)
    end

    -- A drag is the button held down, or a tap and then the finger down again at once.
    local count = fingers()
    for _, f in pairs(slots) do
        if f.lifted then
            f.lifted = false
            local short = not drag and not button and count == 0 and not f.crowd and time - f.since <= TAP and f.path < STILL
            tapped = short and time or nil
            f.crowd = false
        end
    end
    if count > 1 then for _, f in pairs(slots) do if f.down then f.crowd = true end end end
    if button then
        if drag ~= "button" then begin("button") end
    elseif drag == "button" then drag = nil end
    if next(fresh) then
        if not drag and tapped and count == 1 and time - tapped <= TAP then begin("tap") end
        tapped = nil
    end
    if drag == "tap" and (count == 0 or count > 2) then drag = nil end

    local was = running
    if onwards(time, out) then libinput:timer_set_relative(QUIET)
    elseif was then libinput:timer_cancel() end
    return out
end

-- The touchpad reports many times a second, also while the finger rests. If it does not, the timer steps in.
local function on_timer(now)
    if not running or not pad then return end
    local out = {}
    if not onwards(now, out) then running = false; return end
    pad:append_frame(out)
    libinput:timer_set_relative(STEP)
end

libinput:connect("new-evdev-device", function (device)
    if pad or not device:udev_properties()["ID_INPUT_TOUCHPAD"] then return end
    local abs = device:absinfos()
    if not abs[X] or not abs[Y] or not abs[SLOT] then return end
    axes = {}
    for axis, size in pairs({ [X] = 100, [Y] = 65 }) do      -- mm, if the touchpad does not say it
        local a = abs[axis]
        axes[axis] = { min = a.minimum, max = a.maximum, unit = a.resolution > 0 and a.resolution or (a.maximum - a.minimum) / size }
    end
    pad = device
    device:connect("evdev-frame", on_frame)
    device:connect("device-removed", function ()
        pad, slots, slot, button, tapped, drag, running = nil, {}, 0, false, nil, nil, false
        libinput:timer_cancel()
    end)
    libinput:log_info("edge-drag: on for " .. device:name())
end)
libinput:connect("timer-expired", on_timer)
