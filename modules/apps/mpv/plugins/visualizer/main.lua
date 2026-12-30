local options = require("mp.options")
local utils = require("mp.utils")
local shader = utils.join_path(mp.get_script_directory(), "vectorscope.glsl")

local opts = {
    mode = "novideo", -- off | noalbumart | novideo | force
    quality = "high",
    height = 9,
    fps = "144", -- integer or auto
    forcewindow = true,
    scope = "lissajous",
    draw = "aaline",
    scale = "sqrt",
    zoom = 1.0,
    persistence = 1.0,
    shader = true,
    smooth = 0.65,
    react = 1.0,
    react_band = "bass",
    theme = "ice",
    bloom = 1.0,
    exposure = 1.15,
    scope_scale = 0.90,
    grid = 0.0,
    rotate = false,
}

local sizes = { verylow = 384, low = 512, medium = 640, high = 768, veryhigh = 1024 }
local scopes = { "lissajous", "halo", "nova", "spiral", "gyro" }
local scales = { "sqrt", "lin", "cbrt", "log" }
local themes = { "ice", "phosphor", "amber", "mono", "violet", "blood" }
local bands = { "bass", "sub", "mid", "treble", "full", "off" }
local contrast = { aaline = 85, line = 68, dot = 155 }
local slices = { verylow = 2, low = 2, medium = 3, high = 4, veryhigh = 5 }

local function index(list, value)
    for i, name in ipairs(list) do
        if value == name then return i end
    end
    return 1
end

local function clamp(x, lo, hi)
    return math.min(hi, math.max(lo, x))
end

local function round(x)
    return math.floor(x + 0.5)
end

local function height()
    return clamp(round(opts.height), 4, 12)
end

local fps, reset = 144, 0
local function build_filter(aid, gpu)
    local rate = opts.fps == "auto" and mp.get_property_number("display-fps") or tonumber(opts.fps)
    fps = clamp(round(rate or 144), 1, 1000)
    if gpu then
        -- One stereo sample per column, with the newest CQT row directly below.
        -- Keep both clocks integral and leave the audio output branch untouched.
        local pcm = clamp(256 * fps, 8000, 192000)
        local sync = pcm == 256 * fps and "" or ",fps=" .. fps
        return string.format(
            "[aid%d]asplit[ao][av];[av]asplit[aw][ac];" ..
            "[aw]aformat=sample_rates=%d:channel_layouts=stereo," ..
            "showwaves=s=256x512:r=%d:mode=point:split_channels=1:n=1:draw=full:" ..
            "colors=white|white,format=rgba%s[vw];" ..
            "[ac]aformat=sample_rates=%d:channel_layouts=stereo," ..
            "showcqt=s=256x8:fps=%d:sono_h=8:bar_h=0:axis=0:count=1:tc=0.06:" ..
            "sono_v='3.5*pow(f/100,0.45)':sono_g=1.4:cscheme='1|0|0|0|1|0',format=rgba[vc];" ..
            "[vw][vc]vstack,setdar=16/%d[vo]",
            aid, pcm, fps, sync, fps * round(72000 / fps), fps, height())
    end

    -- Direct RGB fallback. avectorscope subtracts a fixed integer per frame.
    local size = sizes[opts.quality] or sizes.high
    local scope = index(scopes, opts.scope) == 1 and "lissajous" or "polar"
    local draw = contrast[opts.draw] and opts.draw or "aaline"
    local gain = clamp(round(contrast[draw] * (fps / 144) ^ 0.18), 1, 255)
    local function fade(lifetime)
        return clamp(round(255 / (fps * lifetime * clamp(opts.persistence, 0.1, 5))), 1, 255)
    end
    local fast, slow = fade(0.042), fade(0.120)
    return string.format(
        "[aid%d]asplit[ao],aformat=sample_rates=%d:channel_layouts=stereo," ..
        "avectorscope=size=%dx%d:r=%d:mode=%s:draw=%s:scale=%s:zoom=%g:" ..
        "rc=%d:gc=%d:bc=%d:rf=%d:gf=%d:bf=%d:af=0,setdar=16/%d[vo]",
        aid, fps * round(144000 / fps), size, size, fps, scope, draw,
        scales[index(scales, opts.scale)], clamp(opts.zoom, 0, 10),
        round(gain * 0.8), gain, round(gain * 1.1), fast, round((fast + slow) / 2), slow, height())
end

local function parameters()
    return {
        viz_fps = tostring(fps),
        viz_paused = mp.get_property_native("pause") and "1" or "0",
        viz_reset = tostring(reset),
        viz_smooth = tostring(clamp(opts.smooth, 0, 1)),
        viz_react = tostring(clamp(opts.react, 0, 2)),
        viz_react_band = tostring(index(bands, opts.react_band) - 1),
        viz_scale_mode = tostring(index(scales, opts.scale) - 1),
        viz_zoom = tostring(clamp(opts.zoom, 0, 10)),
        viz_persistence = tostring(clamp(opts.persistence, 0.1, 5)),
        viz_quality = tostring(slices[opts.quality] or slices.high),
        viz_theme = tostring(index(themes, opts.theme) - 1),
        viz_mode = tostring(index(scopes, opts.scope) - 1),
        viz_bloom = tostring(clamp(opts.bloom, 0, 2)),
        viz_exposure = tostring(clamp(opts.exposure, 0.3, 3)),
        viz_scale = tostring(clamp(opts.scope_scale, 0.5, 1.5)),
        viz_grid = tostring(clamp(opts.grid, 0, 1)),
        viz_rotate = opts.rotate and "1" or "0",
    }
end

-- Merge with the live lists so changes made by other scripts survive teardown.
local previous, applied, appended
local function set_shader(enabled)
    if not enabled and not applied then return end
    local values = mp.get_property_native("glsl-shader-opts", {})
    local shaders = mp.get_property_native("glsl-shaders", {})
    if enabled then
        previous = previous or {}
        local params = parameters()
        for key, value in pairs(params) do
            if not applied or values[key] ~= applied[key] then
                previous[key] = values[key]
            end
            values[key] = value
        end
        applied = params
        mp.set_property_native("glsl-shader-opts", values)
        for _, path in ipairs(shaders) do
            if path == shader then return end
        end
        table.insert(shaders, shader)
        mp.set_property_native("glsl-shaders", shaders)
        appended = true
    else
        if appended then
            for i = #shaders, 1, -1 do
                if shaders[i] == shader then
                    table.remove(shaders, i)
                    mp.set_property_native("glsl-shaders", shaders)
                    break
                end
            end
        end
        for key, value in pairs(applied) do
            if values[key] == value then values[key] = previous[key] end
        end
        mp.set_property_native("glsl-shader-opts", values)
        previous, applied, appended = nil, nil, nil
    end
end

local loaded, graph
local saved = {}
local function override(name, value)
    if value ~= nil then
        if saved[name] == nil then saved[name] = mp.get_property(name) end
    else
        value = saved[name]
        saved[name] = nil
    end
    if value and value ~= mp.get_property(name) then
        mp.set_property("file-local-options/" .. name, value)
    end
end

local function audio_track()
    if opts.mode == "off" or (not opts.forcewindow and mp.get_property("force-window") == "no") then
        return
    end
    local selected = mp.get_property("options/aid")
    if selected == "no" then return end
    local aid, first
    for _, track in ipairs(mp.get_property_native("track-list", {})) do
        if track.type == "audio" then
            first = first or track.id
            if track.selected or track.id == tonumber(selected) then aid = track.id end
        elseif track.type == "video" and opts.mode ~= "force"
            and (opts.mode ~= "novideo" or not track.albumart) then
            return
        end
    end
    return aid or first
end

local function restore_tracks()
    -- Removing [ao]/[vo] leaves both outputs disconnected. Reapply the
    -- original selections, even when the underlying option is still "auto".
    for _, key in ipairs({ "aid", "vid" }) do
        local selection = mp.get_property("options/" .. key)
        if selection ~= "no" then
            mp.set_property("file-local-options/" .. key, "no")
            mp.set_property("file-local-options/" .. key, selection)
        end
    end
end

local function is_gpu_next()
    local active = mp.get_property("current-vo")
    if active and active ~= "" then return active == "gpu-next" end
    local configured = mp.get_property("vo", "")
    return configured == "" or configured == "gpu-next" or configured:match("^gpu%-next,") ~= nil
end

local bindings = {}
local function bind_actions(enabled)
    for name, binding in pairs(bindings) do
        if enabled then
            mp.add_key_binding(binding.key, name, binding.run)
        else
            mp.remove_key_binding(name)
        end
    end
end

local function update()
    if not loaded then return end
    local current = mp.get_property("lavfi-complex", "")
    local aid = (current == "" or current == graph) and audio_track()
    local gpu = aid and opts.shader and is_gpu_next()
    local next_graph = aid and build_filter(aid, gpu) or nil
    if not graph and not next_graph then return end

    set_shader(gpu)
    -- The fallback has no shader to undo setdar or fill transparent RGBA pixels.
    override("keepaspect", aid and (gpu and "no" or "yes") or nil)
    override("video-scale-x", aid and not gpu and tostring(height() / 16) or nil)
    override("background", aid and "color" or nil)
    override("background-color", aid and "#000000" or nil)
    override("deband", aid and "no" or nil)
    override("scale", aid and "bilinear" or nil)
    if current == (graph or "") and graph ~= next_graph then
        mp.set_property("file-local-options/lavfi-complex", next_graph or "")
        if not next_graph then restore_tracks() end
    end
    if not graph or not next_graph then bind_actions(next_graph ~= nil) end
    graph = next_graph
end

-- Only changing the generated filter string reconnects lavfi. On gpu-next
-- even scope, scale and persistence changes are shader uniforms.
options.read_options(opts, "visualizer", update)
mp.add_hook("on_preloaded", 50, function()
    reset = reset + 1
    loaded = true
    update()
end)
mp.add_hook("on_unload", 50, function()
    set_shader(false)
    if graph then bind_actions(false) end
    -- mpv restores file-local options itself at end of file.
    loaded, graph, saved = false, nil, {}
end)
mp.register_event("seek", function()
    reset = reset + 1
    if applied then set_shader(true) end
end)
mp.observe_property("pause", "bool", function()
    if applied then set_shader(true) end
end)
mp.observe_property("display-fps", "number", function()
    if opts.fps == "auto" then update() end
end)
mp.observe_property("current-vo", "string", function()
    if loaded then update() end
end)
mp.observe_property("track-list/count", "number", function()
    if loaded and not graph then update() end
end)

local function action(name, key, callback, active_only)
    local function run()
        if active_only and not graph then return end
        mp.osd_message("Vectorscope · " .. callback(), 1.2)
    end
    local id = "visualizer-" .. name
    mp.register_script_message(id, run)
    if active_only then
        bindings[id] = { key = key, run = run }
    else
        mp.add_key_binding(key, id, run)
    end
end

local last_mode = "novideo"
action("toggle", "Alt+c", function()
    if opts.mode == "off" then
        opts.mode = last_mode
    else
        last_mode, opts.mode = opts.mode, "off"
    end
    update()
    return opts.mode
end, false)
action("cycle-theme", "c", function()
    opts.theme = themes[index(themes, opts.theme) % #themes + 1]
    if applied then set_shader(true) end
    return opts.theme
end, true)
action("cycle-scope", "C", function()
    opts.scope = scopes[index(scopes, opts.scope) % #scopes + 1]
    if applied then set_shader(true) else update() end
    return opts.scope
end, true)
action("cycle-band", "Alt+b", function()
    opts.react_band = bands[index(bands, opts.react_band) % #bands + 1]
    if applied then set_shader(true) end
    return opts.react_band
end, true)
local last_grid = 0.22
action("toggle-grid", "Alt+g", function()
    if opts.grid > 0 then
        last_grid, opts.grid = opts.grid, 0
    else
        opts.grid = last_grid
    end
    if applied then set_shader(true) end
    return opts.grid > 0 and "grid on" or "grid off"
end, true)
action("toggle-rotate", "Alt+r", function()
    opts.rotate = not opts.rotate
    if applied then set_shader(true) end
    return opts.rotate and "horizontal" or "vertical"
end, true)
