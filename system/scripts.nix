{ self, lib, inputs, ... }: {
    flake.nixosModules.scripts = { config, pkgs, ... }: {
        options.aria = {
            flake = lib.mkOption {
                type = lib.types.singleLineStr;
                default = "";
            };

            scripts = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                default = {};
            };
        };

        config = {
            aria.scripts = {
                rebuild = ''
                    ${self.lib.setup-nix-github-token}
                    exec nh os switch "$@"
                '';

                update = ''
                    ${self.lib.setup-nix-github-token}
                    cd ${lib.escapeShellArg config.aria.flake}
                    echo "Updating..."
                    exec flk update "$@"
                '';

                upgrade = ''
                    update
                    exec rebuild "$@"
                '';

                collect-garbage = ''
                    exec nh clean all "$@"
                '';
            };

            environment.systemPackages = [ inputs.flk.packages.${pkgs.stdenv.hostPlatform.system}.default ] ++ lib.mapAttrsToList
                (name: script: pkgs.writeShellScriptBin name ''
                    set -euo pipefail
                    ${script}
                '')
                config.aria.scripts;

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
