{ lib, ... }: {
    flake.apps.waybar = {
        settings = {
            defaultConfig = true;
        };

        module = { config, pkgs, ... }: {
            pickers.actions.commands = {
                toggle-bar = {
                    name = "Toggle bar";
                    order = 200;

                    command = "pkill -USR1 waybar";
                };
            };

            programs.nm-applet = lib.mkIf config.networking.networkmanager.enable {
                enable = lib.mkDefault true;
                indicator = lib.mkDefault true;
            };

            environment.systemPackages = [
                pkgs.waybar
            ];
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.waybar.settings.defaultConfig {
                "waybar/config.jsonc".source = ./config.jsonc;
                "waybar/style.css".source = ./style.css;
            };
        };
    };
}
