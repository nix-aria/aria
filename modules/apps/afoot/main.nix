{ inputs, lib, ... }: {
    flake.apps.afoot = {
        settings = {
            defaultConfig = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = [
                inputs.afoot.packages.${pkgs.stdenv.hostPlatform.system}.afoot
            ];
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.afoot.settings.defaultConfig {
                "afoot/afoot.ini".source = ./afoot.ini;
            };
        };
    };
}
