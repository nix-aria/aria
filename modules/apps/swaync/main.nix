{ lib, ... }: {
    flake.apps.swaync = {
        settings = {
            defaultConfig = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.swaynotificationcenter
            ];
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.swaync.settings.defaultConfig {
                "swaync/config.json".source = ./config.json;
                "swaync/style.css".source = ./style.css;
            };
        };
    };
}
