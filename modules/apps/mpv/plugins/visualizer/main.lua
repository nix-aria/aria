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
    theme = "ice",
    bloom = 1.0,
    exposure = 1.15,
    scope_scale = 0.90,
    grid = 0.0,
    rotate = false,
}

local sizes = { verylow = 384, low = 512, medium = 640, high = 768, veryhigh = 1024 }
local scopes = { "lissajous", "lissajous_xy", "polar" }
local scales = { "sqrt", "lin", "cbrt", "log" }
local themes = { "ice", "phosphor", "amber", "mono", "violet" }
local contrast = { aaline = { 85, 45, 24 }, line = { 68, 36, 19 }, dot = { 155, 86, 48 } }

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

local function build_filter(aid, gpu)
    local fps = opts.fps == "auto" and mp.get_property_number("display-fps") or tonumber(opts.fps)
    fps = clamp(round(fps or 144), 1, 1000)
    -- Exactly one integer block of samples per frame, including at odd refresh rates.
    local rate = fps * round(144000 / fps)
    local size = sizes[opts.quality] or sizes.high
    local draw = contrast[opts.draw] and opts.draw or "aaline"
    local gain = (fps / 144) ^ 0.18
    local function channel(i, lifetime)
        -- avectorscope subtracts a fixed integer from each channel per frame.
        local fade = 255 / (fps * lifetime * clamp(opts.persistence, 0.1, 5))
        return clamp(round(contrast[draw][i] * gain), 1, 255), clamp(round(fade), 1, 255)
    end
    local rc, rf = channel(1, 0.042)
    local gc, gf = channel(2, 0.120)
    local bc, bf = channel(3, 0.320)
    if not gpu then
        -- Direct RGB fallback. Keep a cool white beam with a blue trail.
        rc, gc, bc = round(rc * 0.8), rc, round(rc * 1.1)
        bf = gf
        gf = round((rf + gf) / 2)
    end
    return string.format(
        "[aid%d]asplit[ao],aformat=sample_rates=%d:channel_layouts=stereo," ..
        "avectorscope=size=%dx%d:r=%d:mode=%s:draw=%s:scale=%s:zoom=%g:" ..
        "rc=%d:gc=%d:bc=%d:rf=%d:gf=%d:bf=%d:af=0,setdar=16/%d[vo]",
        aid, rate, size, size, fps, scopes[index(scopes, opts.scope)], draw,
        scales[index(scales, opts.scale)], clamp(opts.zoom, 0, 10),
        rc, gc, bc, rf, gf, bf, height())
end

local function parameters()
    return {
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
    graph = next_graph
end

local optics = { theme = true, bloom = true, exposure = true, scope_scale = true,
                 grid = true, rotate = true }
local function on_options_update(changes)
    for key in pairs(changes) do
        if not optics[key] then
            update()
            return
        end
    end
    if applied then set_shader(true) end
end

options.read_options(opts, "visualizer", on_options_update)
mp.add_hook("on_preloaded", 50, function()
    loaded = true
    update()
end)
mp.add_hook("on_unload", 50, function()
    set_shader(false)
    -- mpv restores file-local options itself at end of file.
    loaded, graph, saved = false, nil, {}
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
    mp.register_script_message("visualizer-" .. name, run)
    mp.add_key_binding(key, "visualizer-" .. name, run)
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
    update()
    return opts.scope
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
