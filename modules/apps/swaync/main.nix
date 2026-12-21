{ ... }: {
    flake.apps.swaync = {
        module = { pkgs, ... }: {
            environment.systemPackages = [
                pkgs.swaynotificationcenter
            ];
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "swaync/config.json".source = ./config.json;
                "swaync/style.css".source = ./style.css;
            };
        };
    };
}
