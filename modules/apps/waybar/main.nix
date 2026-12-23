{ lib, ... }: {
    flake.apps.waybar = {
        module = { pkgs, ... }: {
            pickers.actions.commands = {
                toggle-bar = {
                    name = "Toggle bar";
                    order = 200;

                    command = "pkill -USR1 waybar";
                };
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
