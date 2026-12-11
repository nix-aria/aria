{ self, inputs, ... }: let
    inherit (inputs) parts;

    mkFlake = flakeArgs: module:
        parts.lib.mkFlake flakeArgs (module // {
            imports = (module.imports or []) ++ builtins.attrValues self.flakeModules;
        });
in {
    flake = {
        inherit mkFlake;

        easyFlake = flakeArgs: args: mkFlake flakeArgs {
            imports = [
                (moduleArgs: {
                    flake.global-nixosModules = if args ? globalModules then self.import.nixosModules args.globalModules moduleArgs else {};
                    flake.global-homeModules = if args ? globalHomeModules then self.import.nixosModules args.globalHomeModules moduleArgs else {};
                    aria.hosts = if args ? hosts then self.lib.importHosts moduleArgs args.hosts else {};
                    aria.users = if args ? users then self.lib.importUsers moduleArgs args.users else {};
                })
            ] ++ self.import.list (args.imports or []);
        };
    };
}
