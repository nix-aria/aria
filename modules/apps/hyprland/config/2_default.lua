Env({
    GTK_USE_PORTAL = "1",
    QT_QPA_PLATFORM = "wayland",

    XDG_CURRENT_DESKTOP = "Hyprland",
    XDG_SESSION_DESKTOP = "Hyprland",
    XDG_SESSION_TYPE = "wayland",

    HYPRSHOT_DIR = "Pictures/Screenshots/",
})

Autostart(
    "dbus-update-activation-environment --systemd --all",
    "aria-wallpaper-update --instant",

    "anyrun daemon",
    "waybar",
    "systemctl --user start swaync.service"
)

LayerRules({
    match = { namespace = "anyrun" },
    no_anim = true
})

TranslucentLayers(
    "anyrun",
    "swaync-control-center"
)

Translucent(
    "foot",
    "org.gnome.Nautilus"
)

Binds(
    { { SUPER, Q },          "foot" },
    { { SUPER, E },          "nautilus" },

    { { SUPER, R },          "anyrun" },
    { { SUPER, SHIFT, R },   "aria-picker" },

    { { SUPER, V },          Window.tag({ tag = "no_share" }) },
    { { SUPER, F },          Window.float({ action = "toggle" }) },

    { { SUPER, C },          Window.close() },
    { { SUPER, SHIFT, C },   Window.kill() },

    { { SUPER, A },          Layout("togglesplit") },
    { { SUPER, S },          Layout("rotatesplit") },
    { { SUPER, D },          Layout("swapsplit") },

    { { "",    PRINT },      "hyprshot -m region --freeze" },
    { { SHIFT, PRINT },      "hyprshot -m window --freeze" },
    { { CTRL,  PRINT },      "hyprshot -m output --freeze" },

    { { CTRL,  SHIFT, ESC }, "gnome-system-monitor" },

    { { SUPER, LEFT },       Window.move({ direction = LEFT }) },
    { { SUPER, RIGHT },      Window.move({ direction = RIGHT }) },

    { { SUPER, DOWN },       Window.fullscreen({ mode = "fullscreen", action = "toggle" }) },

    { { SUPER, LMB },        Window.drag(),    { mouse = true } },
    { { SUPER, RMB },        Window.resize(),  { mouse = true } }
)

for i = 1, 10 do
    local key = i % 10
    Binds(
        { { SUPER, key },        Focus({ workspace = i }) },
        { { SUPER, SHIFT, key }, Window.move({ workspace = i }) }
    )
end
