{ lib, ... }: {
    flake.apps.hyprlock = {
        settings = {
            defaultConfig = true;
            autologin = false;
        };

        module = { config, ... }: {
            programs.hyprlock.enable = true;
            security.pam.services.hyprlock.enableGnomeKeyring = lib.mkIf config.services.gnome.gnome-keyring.enable true;
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.hyprlock.settings.defaultConfig {
                "hypr/hyprlock.conf".source = ./hyprlock.conf;
                "hypr/logo.png".source = ../../../extra/logo.png;
            };
        };
    };
}
