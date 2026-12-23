{ self, lib, ... }: {
    flake.scripts = {
        rebuild = lib.mkDefault ''
            ${self.lib.setup-nix-github-token}
            exec nh os switch "$@"
        '';

        update = lib.mkDefault ''
            ${self.lib.setup-nix-github-token}
            cd "''${ARIA_FLAKE:?ARIA_FLAKE is not set}"
            echo "Updating..."
            exec nix flake update "$@"
        '';

        upgrade = lib.mkDefault ''
            update
            exec rebuild "$@"
        '';

        collect-garbage = lib.mkDefault ''
            exec nh clean all "$@"
        '';
    };

    flake.nixosModules.build-scripts = { config, ... }: {
        options.aria.flake = lib.mkOption {
            type = lib.types.singleLineStr;
            default = "";
        };

        config = {
            environment.variables.ARIA_FLAKE = config.aria.flake;

            programs.nh = {
                enable = lib.mkForce true;
                flake = lib.mkForce config.aria.flake;

                clean = {
                    enable = true;
                    extraArgs = "--keep 3 --keep-since 3d";
                };
            };

            assertions = [
                {
                    assertion = config.aria.flake != "";
                    message = "aria.flake must be defined - it's your system's flake path";
                }
            ];
        };
    };
}
