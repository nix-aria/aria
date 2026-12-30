{ lib, ... }: {
    flake.apps.waybar = {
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

        homeModule = { ... }: {
            xdg.config.files = {
                "waybar/config.jsonc".source = ./config.jsonc;
                "waybar/style.css".source = ./style.css;
            };
        };
    };
}
