{ self, inputs, lib, ... }: with lib; let
    mkDefaultApps = mapAttrs (_: app: app // {
        enable = mkDefault app.enable;
        settings = mapAttrsRecursiveCond
            (v: !(isDerivation v))
            (_: mkDefault)
            app.settings;
    });

    appsOptions = { lib, ... }: with lib; {
        options.flake.apps = mkOption {
            type = types.lazyAttrsOf self.types.app;
            default = {};
        };
    };

    childApps = { ... }: {
        flake.apps = mkDefaultApps self.apps;
    };
in {
    flake.lib.mkDefaultApps = mkDefaultApps;

    flake.types.app = types.submodule {
        freeformType = types.lazyAttrsOf types.anything;
        options = {
            enable = mkOption { type = types.bool; default = true; };
            settings = mkOption {
                type = types.submodule {
                    freeformType = types.lazyAttrsOf types.anything;
                };
                default = {};
            };
            module = mkOption { type = self.types.module; default = {}; };
            homeModule = mkOption { type = self.types.homeModule; default = {}; };
        };
    };

    imports = [
        appsOptions
    ] ++ (inputs.parts.import {
        filter = p:
            (p.isFile && p.name == "main.nix")
            || p.isDirectory;
    }).list ../apps;

    flake.flakeModules.apps = {
        imports = [
            appsOptions
            childApps
        ];
    };
}
