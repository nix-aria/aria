{ lib, ... }: let
    command = cmd: { command = cmd; type = "command"; };
    toLua = lib.generators.toLua { multiline = false; };

    actions = {
        close = command "Window.close()";
        kill = command "Window.kill()";
        drag = command "Window.drag(), { mouse = true }";
        resize = command "Window.resize(), { mouse = true }";

        tag = tag: command "Window.tag(${toLua { inherit tag; }})";
        float = action: command "Window.float(${toLua { inherit action; }})";
        fullscreen = { mode ? "fullscreen", action ? "toggle" }:
            command "Window.fullscreen(${toLua { inherit mode action; }})";

        move = direction: command "Window.move({ direction = ${direction} })";

        layout = op: command "Layout(${builtins.toJSON op})";
    };
in {
    flake.apps.hyprland = {
        inherit command actions;

        settings = {
            autostart = [];
            autologinUser = null;
            monitors = {};

            binds = {
                "SUPER, Q" = "afoot";
                "SUPER, E" = "nautilus --new-window";

                "SUPER, R" = "anyrun";
                "SUPER, SHIFT, R" = "aria-picker";

                "SUPER, V" = actions.tag "no_share";
                "SUPER, F" = actions.float "toggle";

                "SUPER, C" = actions.close;
                "SUPER, SHIFT, C" = actions.kill;

                "SUPER, A" = actions.layout "togglesplit";
                "SUPER, S" = actions.layout "rotatesplit";
                "SUPER, D" = actions.layout "swapsplit";

                "\"\", PRINT" = "hyprshot -m region --freeze";
                "SHIFT, PRINT" = "hyprshot -m window --freeze";
                "CTRL, PRINT" = "hyprshot -m output --freeze";

                "CTRL, SHIFT, ESC" = "gnome-system-monitor";

                "SUPER, LEFT" = actions.move "LEFT";
                "SUPER, RIGHT" = actions.move "RIGHT";

                "SUPER, DOWN" = actions.fullscreen {};

                "SUPER, LMB" = actions.drag;
                "SUPER, RMB" = actions.resize;

                "\"\", XF86AUDIORAISEVOLUME" = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+";
                "\"\", XF86AUDIOLOWERVOLUME" = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-";
                "\"\", XF86AUDIOMUTE" = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
                "\"\", XF86AUDIOMICMUTE" = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle";

                "\"\", XF86AUDIOPLAY" = "playerctl play-pause";
                "\"\", XF86AUDIOPAUSE" = "playerctl play-pause";
                "\"\", XF86AUDIOSTOP" = "playerctl stop";
                "\"\", XF86AUDIONEXT" = "playerctl next";
                "\"\", XF86AUDIOPREV" = "playerctl previous";

                "\"\", XF86MONBRIGHTNESSUP" = "brightnessctl set 5%+";
                "\"\", XF86MONBRIGHTNESSDOWN" = "brightnessctl set 5%-";
            };

            input = {
                layouts = [ "us" ];
                sensitivity = 0;
                options = [ "grp:alt_shift_toggle" ];
            };

            extraConfig = "";
        };

        module = { apps, config, pkgs, ... }: let
            settings = apps.hyprland.settings;
            join = lib.concatMapStringsSep ",";
            formatBind = v:
                if builtins.isAttrs v && (v.type or null) == "command"
                then v.command
                else builtins.toJSON v;

            lockOnStart = (apps.hyprlock.enable or false) && !(apps.hyprlock.settings.autologin or false);

            hyprlockStartup = pkgs.writeShellScript "aria-hyprlock-startup" ''
                if command -v awww >/dev/null 2>&1; then
                    for _ in $(seq 1 40); do
                        awww query 2>/dev/null | grep -q 'currently displaying: image:' && break
                        sleep 0.05
                    done
                fi
                exec ${lib.getExe config.programs.hyprlock.package} --no-fade-in
            '';

            autostart = lib.optional lockOnStart "${hyprlockStartup}" ++ settings.autostart;

            normalUsers = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);
            autologinUser =
                if settings.autologinUser != null then settings.autologinUser
                else if normalUsers != [] then builtins.head normalUsers
                else null;

            hyprlandSession = pkgs.writeShellScript "aria-hyprland-session" ''
                exec ${lib.getExe config.programs.uwsm.package} start -e -D Hyprland ${config.programs.hyprland.package}/share/wayland-sessions/hyprland.desktop > /dev/null 2>&1
            '';
        in with builtins; {
            environment.etc."aria/hyprland.lua".text = lib.concatStringsSep "\n" (
                (map readFile [
                    ./config/0_lib.lua
                    ./config/1_looks.lua
                    ./config/2_default.lua
                ])
                ++ [
                    ''
                    Autostart(${join toJSON autostart})
                    Binds(${join (bind: ''{{${bind.name}},${formatBind bind.value}}'') (lib.attrsToList settings.binds)})
                    Input({
                        layouts = {${join toJSON settings.input.layouts}},
                        options = {${join toJSON settings.input.options}},
                        sensitivity = ${toJSON settings.input.sensitivity}
                    })
                    Monitors(${lib.generators.toLua {} (lib.mapAttrs (_: mon: {
                        mode = mon.mode or "preferred";
                        position = mon.position or "auto";
                        default = mon.default or false;
                    } // lib.optionalAttrs ((mon.scale or null) != null) {
                        inherit (mon) scale;
                    } // lib.optionalAttrs ((mon.workspaces or null) != null) {
                        inherit (mon) workspaces;
                    }) settings.monitors)})
                    ${settings.extraConfig}
                    ''
                ]
            );

            services.greetd = {
                enable = lib.mkDefault true;

                settings = {
                    initial_session = {
                        command = "${hyprlandSession}";
                        user = autologinUser;
                    };

                    default_session = {
                        command = "${pkgs.greetd}/bin/agreety --cmd ${hyprlandSession}";
                        user = "greeter";
                    };
                };
            };

            assertions = [
                {
                    assertion = !config.services.greetd.enable || autologinUser != null;
                    message = "hyprland autolaunch requires at least one normal user or apps.hyprland.settings.autologinUser";
                }
            ];

            pickers.power.commands = {
                shutdown.command = ''hyprshutdown --post-cmd "shutdown now" -t "Shutting down..."'';
                reboot.command = ''hyprshutdown --post-cmd "systemctl reboot" -t "Restarting..."'';
                logout.command = ''hyprshutdown -t "Logging off..."'';
            };

            environment.systemPackages = [
                pkgs.hyprshot
                pkgs.hyprshutdown
                pkgs.playerctl
                pkgs.brightnessctl
            ];

            programs.hyprland = {
                enable = lib.mkForce true;
                withUWSM = lib.mkForce true;
            };
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "hypr/hyprland.lua".text = ''
                    require("/etc/aria/hyprland.lua")
                '';

                "hypr/hyprtoolkit.conf".source = ./hyprtoolkit.conf;
            };
        };
    };
}
