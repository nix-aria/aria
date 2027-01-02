{ lib, ... }: {
    flake.apps.anyrun = {
        settings = {
            defaultConfig = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.anyrun
            ];

            picker.handler = lib.mkDefault "anyrun --plugins libstdin.so";
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.anyrun.settings.defaultConfig {
                "anyrun/config.ron".source = ./config.ron;
                "anyrun/style.css".source = ./style.css;
                "anyrun/nix-run.ron".source = ./plugins/nix-run.ron;
            };
        };
    };
}
