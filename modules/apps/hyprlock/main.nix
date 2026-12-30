{ lib, ... }: {
    flake.apps.hyprlock = {
        settings = {
            defaultConfig = true;
            autologin = false;
        };

        module = { ... }: {
            programs.hyprlock.enable = true;
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.hyprlock.settings.defaultConfig {
                "hypr/hyprlock.conf".source = ./hyprlock.conf;
                "hypr/logo.png".source = ../../../extra/logo.png;
            };
        };
    };
}
