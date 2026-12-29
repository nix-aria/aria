local options = require("mp.options")
local msg = require("mp.msg")

if mp.get_property("options/lavfi-complex", "") ~= "" then
    return
end

local opts = {
    mode = "novideo", -- off | noalbumart | novideo | force
    quality = "medium", -- verylow | low | medium | high | veryhigh
    height = 6, -- 4..12
    fps = 60, -- 1..1000
    forcewindow = true,
}

local QUALITIES = {
    verylow  = 640,
    low      = 960,
    medium   = 1280,
    high     = 1920,
    veryhigh = 2560,
}

local FILE_OPTIONS = {
    ["file-local-options/background"] = "color",
    ["file-local-options/background-color"] = "#FF000000",
    ["file-local-options/deband"] = "no",
    ["file-local-options/scale"] = "bilinear",
}

local cached_filter = nil
local filter_dirty = true

local function clamp(value, min, max)
    return math.floor(math.min(max, math.max(min, value)))
end

local function build_filter()
    local w = QUALITIES[opts.quality]
    if not w then
        msg.error("invalid quality: " .. tostring(opts.quality))
        return nil
    end

    local height = clamp(opts.height, 4, 12)
    local fps = clamp(opts.fps, 1, 1000)
    local h = w * height / 16

    return table.concat({
        "[aid1] asplit [ao]",
        "aformat=sample_rates=192000",
        string.format("avectorscope=size=%dx%d:r=%d:af=0 [vo]", w, h, fps),
    }, ",")
end

local function get_filter()
    if filter_dirty then
        cached_filter = build_filter()
        filter_dirty = false
    end
    return cached_filter
end

local function should_visualize(atrack, vtrack)
    if atrack == nil or opts.mode == "off" then
        return false
    elseif opts.mode == "force" then
        return true
    elseif opts.mode == "noalbumart" then
        return vtrack == nil
    elseif opts.mode == "novideo" then
        return vtrack == nil or vtrack.albumart == true
    end

    msg.error("invalid mode: " .. tostring(opts.mode))
    return false
end

local function resolve_tracks()
    local atrack = mp.get_property_native("current-tracks/audio")
    local vtrack = mp.get_property_native("current-tracks/video")

    if atrack ~= nil or vtrack ~= nil then
        return atrack, vtrack
    end

    local vid_enabled = mp.get_property("vid") ~= "no"
    for _, track in ipairs(mp.get_property_native("track-list", {})) do
        if track.type == "video" and vid_enabled and (vtrack == nil or vtrack.albumart) then
            vtrack = track
        elseif track.type == "audio" then
            atrack = track
        end
    end

    return atrack, vtrack
end

local function update()
    if mp.get_property_number("track-list/count", 0) <= 0 then
        return
    end

    local atrack, vtrack = resolve_tracks()
    if not should_visualize(atrack, vtrack) then
        return
    end

    local lavfi = get_filter()
    if not lavfi or lavfi == mp.get_property("lavfi-complex", "") then
        return
    end

    for key, value in pairs(FILE_OPTIONS) do
        mp.set_property(key, value)
    end
    mp.set_property("file-local-options/lavfi-complex", lavfi)
end

local function on_options_update()
    filter_dirty = true
    update()
end

options.read_options(opts, nil, on_options_update)

if not opts.forcewindow and mp.get_property("force-window") == "no" then
    return
end

mp.add_hook("on_preloaded", 50, update)
mp.observe_property("current-tracks/audio", "native", update)
mp.observe_property("current-tracks/video", "native", update)
