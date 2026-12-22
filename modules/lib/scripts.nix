{ self, lib, ... }: with lib; let
    mkDefaultScripts = mapAttrs (_: mkDefault);

    scriptsOptions = { lib, ... }: with lib; {
        options.flake.scripts = mkOption {
            type = types.attrsOf types.str;
            default = {};
        };
    };

    childScripts = { ... }: {
        flake.scripts = mkDefaultScripts self.scripts;
    };
in {
    imports = [ scriptsOptions ];

    flake.lib.mkDefaultScripts = mkDefaultScripts;

    flake.flakeModules.scripts = {
        imports = [
            scriptsOptions
            childScripts
        ];
    };

    flake.nixosModules.scripts = { config, pkgs, ... }: {
        options.scripts = mkOption {
            type = types.attrsOf types.str;
            default = {};
        };

        config.environment.systemPackages = mapAttrsToList
            (name: script: pkgs.writeShellScriptBin name ''
                set -euo pipefail
                ${script}
            '')
            config.scripts;
    };
}
