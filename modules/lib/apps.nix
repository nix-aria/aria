{ self, inputs, lib, ... }: with lib; let
    mkDefaultApps = mapAttrs (_: app: app // {
        enable = mkDefault app.enable;
        settings = mapAttrsRecursiveCond
            (v: !(isDerivation v))
            (_: mkDefault)
            app.settings;
    });

    options.apps = mkOption {
        type = types.lazyAttrsOf self.types.app;
        default = {};
    };
in {
    imports = (inputs.parts.import {
        filter = p:
            (p.isFile && p.name == "main.nix")
            || p.isDirectory;
    }).list ../apps;

    options.flake = options;

    config.flake = {
        lib = {
            inherit mkDefaultApps;
            appsOptions = options;
        };

        types.app = types.submodule {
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

        flakeModules.apps = self.lib.mkChildModule options {
            apps = mkDefaultApps self.apps;
        };
    };
}
