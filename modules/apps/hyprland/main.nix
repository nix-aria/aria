{ lib, ... }: {
    flake.apps.hyprland = {
        settings = {
            extraConfig = "";
        };

        module = { apps, pkgs, ... }: {
            environment.etc."aria/hyprland.lua".text = lib.concatStringsSep "\n" (
                (map builtins.readFile (lib.filesystem.listFilesRecursive ./config))
                ++ [ apps.hyprland.settings.extraConfig ]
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
