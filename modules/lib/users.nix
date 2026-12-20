{ self, lib, ... }: with lib; {
    flake.types.user = types.submodule {
        options = {
            name = mkOption { type = types.singleLineStr; };
            sudo = mkOption { type = types.bool; default = false; };

            modules = mkOption { type = types.lazyAttrsOf self.types.module; default = {}; };
            homeModules = mkOption { type = types.lazyAttrsOf self.types.homeModule; default = {}; };

            extra = mkOption { type = types.lazyAttrsOf types.raw; default = {}; };
        };
    };

    flake.flakeModules.users = { ... }: {
        options.flake.users = mkOption {
            type = types.lazyAttrsOf self.types.user;
            default = {};
        };
    };
}
