{ lib, ... }: {
    flake.apps.anyrun = {
        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.anyrun
            ];

            picker.handler = lib.mkDefault "anyrun --plugins libstdin.so";
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "anyrun/config.ron".source = ./config.ron;
                "anyrun/style.css".source = ./style.css;
                "anyrun/nix-run.ron".source = ./plugins/nix-run.ron;
            };
        };
    };
}
