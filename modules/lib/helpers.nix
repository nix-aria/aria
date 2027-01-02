{ lib, ... }: {
    flake.lib = {
        mkDefaultAttrs = lib.mapAttrs (_: lib.mkDefault);

        mkChildModule = options: childConfig: {
            options.flake = options;
            config.flake = childConfig;
        };

        mkNixosModule = options: module: {
            inherit options;
            imports = [ module ];
        };
    };
}
