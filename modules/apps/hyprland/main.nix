{ lib, ... }: {
    flake.apps.hyprland = {
        settings = {
            autostart = [];
            binds = {};
            monitors = {};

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
        in with builtins; {
            environment.etc."aria/hyprland.lua".text = lib.concatStringsSep "\n" (
                (map readFile (lib.filesystem.listFilesRecursive ./config))
                ++ [
                    ''
                    Autostart(${join toJSON settings.autostart})
                    Binds(${join (bind: ''{{${bind.name}},${toJSON bind.value}}'') (lib.attrsToList settings.binds)})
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
