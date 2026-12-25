{ ... }: {
    flake.nixosModules.no-docs = { ... }: {
        documentation = {
            doc.enable = false;
            info.enable = false;
            dev.enable = false;
            nixos.enable = false;
        };
    };
}
