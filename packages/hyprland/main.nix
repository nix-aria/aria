{ lib, ... }: {
    packages.hyprland = {
        module = { config, pkgs, ... }: let
            plugin_paths = [];
        in {
            options.aria.hyprland = {
                enable = lib.mkOption {
                    type = lib.types.bool;
                    default = true;
                };

                extraConfig = lib.mkOption {
                    type = lib.types.str;
                    default = "";
                };
            };

            config = lib.mkIf config.aria.hyprland.enable {
                environment.etc."aria/hyprland.lua".text = lib.concatStringsSep "\n" (
                    (map builtins.readFile (lib.filesystem.listFilesRecursive ./config))
                    ++ [ config.aria.hyprland.extraConfig ]
                );

                aria.scripts = {
                    aria-hyprland-unload-plugins = lib.concatMapStringsSep "\n" (
                        path: "hyprctl plugin unload ${path} || true"
                    ) plugin_paths;

                    aria-hyprland-load-plugins = ''
                        aria-hyprland-unload-plugins
                        ${lib.concatMapStringsSep "\n" (path: "hyprctl plugin load ${path}") plugin_paths}
                    '';
                };

                aria.pickers.power.commands = {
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

                nix.settings = {
                    substituters = [ "https://hyprland.cachix.org" ];
                    trusted-substituters = [ "https://hyprland.cachix.org" ];
                    trusted-public-keys = [ "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
                };
            };
        };

        homeModule = { config, ... }: {
            options.aria.hyprland = {
                extraConfig = lib.mkOption {
                    type = lib.types.str;
                    default = "";
                };
            };

            config = {
                xdg.config.files = {
                    "hypr/hyprland.lua".text = ''
                        require("/etc/aria/hyprland.lua")

                        ${config.aria.hyprland.extraConfig}
                    '';

                    "hypr/hyprtoolkit.conf".source = ./hyprtoolkit.conf;
                };
            };
        };
    };
}
