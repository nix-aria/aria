{ lib, ... }: {
    flake.apps.foot = {
        settings = {
            defaultConfig = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.foot
            ];
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.foot.settings.defaultConfig {
                "foot/foot.ini".source = ./foot.ini;
            };
        };
    };
}
