{ lib, ... }: let
    command = cmd: { command = cmd; type = "command"; };
in {
    flake.lib.hypr-command = command;

    flake.apps.hyprland = {
        settings = {
            autostart = [];
            monitors = {};

            binds = {
                "SUPER, Q" = "foot";
                "SUPER, E" = "nautilus";

                "SUPER, R" = "anyrun";
                "SUPER, SHIFT, R" = "aria-picker";

                "SUPER, V" = command ''Window.tag({ tag = "no_share" })'';
                "SUPER, F" = command ''Window.float({ action = "toggle" })'';

                "SUPER, C" = command "Window.close()";
                "SUPER, SHIFT, C" = command "Window.kill()";

                "SUPER, A" = command ''Layout("togglesplit")'';
                "SUPER, S" = command ''Layout("rotatesplit")'';
                "SUPER, D" = command ''Layout("swapsplit")'';

                "\"\", PRINT" = "hyprshot -m region --freeze";
                "SHIFT, PRINT" = "hyprshot -m window --freeze";
                "CTRL, PRINT" = "hyprshot -m output --freeze";

                "CTRL, SHIFT, ESC" = "gnome-system-monitor";

                "SUPER, LEFT" = command "Window.move({ direction = LEFT })";
                "SUPER, RIGHT" = command "Window.move({ direction = RIGHT })";

                "SUPER, DOWN" = command ''Window.fullscreen({ mode = "fullscreen", action = "toggle" })'';

                "SUPER, LMB" = command "Window.drag(), { mouse = true }";
                "SUPER, RMB" = command "Window.resize(), { mouse = true }";
            };

            input = {
                layouts = [];
                sensitivity = 0;
                options = [];
            };

            extraConfig = "";
        };

        module = { apps, pkgs, ... }: let
            settings = apps.hyprland.settings;
            join = lib.concatMapStringsSep ",";
            formatBind = v:
                if builtins.isAttrs v && (v.type or null) == "command"
                then v.command
                else builtins.toJSON v;
        in with builtins; {
            environment.etc."aria/hyprland.lua".text = lib.concatStringsSep "\n" (
                (map readFile (lib.filesystem.listFilesRecursive ./config))
                ++ [
                    ''
                    Autostart(${join toJSON settings.autostart})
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
                    } // lib.optionalAttrs ((mon.workspaces or null) != null) {
                        inherit (mon) workspaces;
                    }) settings.monitors)})
                    ${settings.extraConfig}
                    ''
                ]
            );

            pickers.power.commands = {
                shutdown.command = ''hyprshutdown --no-exit --post-cmd "shutdown now" -t "Shutting down..."'';
                reboot.command = ''hyprshutdown --no-exit --post-cmd "systemctl reboot" -t "Restarting..."'';
                logout.command = ''hyprshutdown --no-exit --post-cmd "sudo pkill -u $\{USER}" -t "Logging off..."'';
            };

            environment.systemPackages = [
                pkgs.hyprshot
                pkgs.hyprshutdown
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
