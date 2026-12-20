{ self, lib, ... }: with lib; {
    flake.types.module = types.deferredModule;
    flake.types.homeModule = types.deferredModule;

    flake.flakeModules.modules = { ... }: {
        options = {
            flake.modules = mkOption {
                type = types.lazyAttrsOf self.types.module;
                default = {};
            };
        };
    };
}
