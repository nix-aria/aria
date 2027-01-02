{ self, lib, ... }: with lib; let
    options.scripts = mkOption {
        type = types.attrsOf types.str;
        default = {};
    };
in {
    options.flake = options;

    config.flake = {
        lib = {
            mkDefaultScripts = self.lib.mkDefaultAttrs;
            scriptsOptions = options;
        };

        flakeModules.scripts = self.lib.mkChildModule options {
            scripts = self.lib.mkDefaultAttrs self.scripts;
        };

        nixosModules.scripts = self.lib.mkNixosModule options ({ config, pkgs, ... }: {
            config.environment.systemPackages = mapAttrsToList
                (name: script: pkgs.writeShellScriptBin name ''
                    set -euo pipefail
                    ${script}
                '')
                config.scripts;
        });
    };
}
