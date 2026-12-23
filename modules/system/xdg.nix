{ ... }: {
    flake.nixosModules.xdg = { pkgs, ... }: {
        xdg = {
            mime.enable = true;

            portal = {
                enable = true;
                xdgOpenUsePortal = true;

                extraPortals = [
                    pkgs.xdg-desktop-portal-gnome
                    pkgs.xdg-desktop-portal-gtk
                ];

                config = {
                    common = {
                        "org.freedesktop.impl.portal.FileChooser" = [ "gnome" ];
                        "org.freedesktop.impl.portal.Settings" = [ "gnome" ];
                    };

                    hyprland = {
                        "org.freedesktop.impl.portal.FileChooser" = [ "gnome" ];
                        "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
                        "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];

                        default = [ "hyprland" "gtk" ];
                    };
                };
            };
        };
    };
}
