{ ... }: {
    flake.apps.foot = {
        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.foot
            ];
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "foot/foot.ini".source = ./foot.ini;
            };
        };
    };
}
