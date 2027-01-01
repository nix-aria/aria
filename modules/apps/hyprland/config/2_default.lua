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
    "afoot",
    "org.gnome.FileRoller",
    "org.gnome.SystemMonitor"
)

for i = 1, 10 do
    local key = i % 10
    Binds(
        { { SUPER, key },        Focus({ workspace = i }) },
        { { SUPER, SHIFT, key }, Window.move({ workspace = i }) }
    )
end
