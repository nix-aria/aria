{ self, lib, ... }: {
    flake.scripts = {
        rebuild = lib.mkDefault ''
            ${self.lib.setup-nix-github-token}
            exec nh os switch "$@"
        '';

        upgrade = lib.mkDefault ''
            update
            exec rebuild "$@"
        '';

        collect-garbage = lib.mkDefault ''
            exec nh clean all "$@"
        '';
    };

    flake.nixosModules.nh = { config, ... }: {
        options.aria.flake = lib.mkOption {
            type = lib.types.singleLineStr;
            default = "";
        };

        config = {
            scripts.update = lib.mkOptionDefault ''
                ${self.lib.setup-nix-github-token}
                cd ${lib.escapeShellArg config.aria.flake}
                echo "Updating..."
                exec nix flake update "$@"
            '';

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
