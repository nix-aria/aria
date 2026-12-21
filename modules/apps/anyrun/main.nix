{ inputs, lib, ... }: {
    flake.apps.anyrun = {
        module = { pkgs, ... }: {
            environment.systemPackages = [
                inputs.anyrun.packages.${pkgs.stdenv.hostPlatform.system}.anyrun-with-all-plugins
            ];

            picker.handler = lib.mkDefault "anyrun --plugins libstdin.so";

            nix.settings = {
                builders-use-substitutes = true;
                substituters = [ "https://anyrun.cachix.org" ];
                trusted-substituters = [ "https://anyrun.cachix.org" ];
                trusted-public-keys = [ "anyrun.cachix.org-1:pqBobmOjI7nKlsUMV25u9QHa9btJK65/C8vnO3p346s=" ];
            };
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
