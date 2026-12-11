{ inputs, ... }: let
    module = { lib, config, ... }: let
        collect = attr: {
            imports = lib.mapAttrsToList (_: p: p.${attr} or {}) config.packages;
        };
    in {
        options.packages = lib.mkOption {
            type = lib.types.lazyAttrsOf lib.types.raw;
            default = {};
        };

        config.flake = {
            nixosModules.packages = collect "module";
            homeModules.packages = collect "homeModule";
        };
    };
in {
    imports = [ module ] ++ (inputs.parts.import {
        filter = p:
            (p.isFile && p.name == "main.nix")
            || p.isDirectory;
    }).list ../packages;

    flake.flakeModules.packages = module;
}
