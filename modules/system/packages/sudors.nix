{ ... }: {
    flake.nixosModules.sudo-rs = { ... }: {
        security = {
            sudo.enable = false;
            sudo-rs = {
                enable = true;
                wheelNeedsPassword = true;
            };
        };
    };
}
