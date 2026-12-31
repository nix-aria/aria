{ lib, ... }: {
    flake.nixosModules.keyring = { config, ... }: {
        services.gnome.gnome-keyring.enable = lib.mkDefault true;
        programs.seahorse.enable = lib.mkDefault true;

        security.pam.services.greetd = lib.mkIf (config.services.gnome.gnome-keyring.enable && config.services.greetd.enable) {
            enableGnomeKeyring = true;
        };

        xdg.portal.config = lib.mkIf config.services.gnome.gnome-keyring.enable {
            common."org.freedesktop.impl.portal.Secret" = lib.mkDefault [ "gnome-keyring" ];
            hyprland."org.freedesktop.impl.portal.Secret" = lib.mkDefault [ "gnome-keyring" ];
        };
    };
}
