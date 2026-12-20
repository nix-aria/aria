{ inputs, ... }: {
    flake.nixosModules.hjem-configuration = {
        imports = [ inputs.hjem.nixosModules.default ];

        hjem = {
            clobberByDefault = true;
            linker = null;
        };
    };
}
