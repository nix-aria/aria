{ lib, ... }: {
    flake.nixosModules.xdg = { pkgs, ... }: let
        assoc = app: mimes: lib.genAttrs mimes (_: [ app ]);
    in {
        xdg = {
            icons.enable = true;

            mime = {
                enable = true;
                defaultApplications =
                    assoc "org.gnome.Nautilus.desktop" [
                        "inode/directory"
                        "application/octet-stream"
                    ]
                    // assoc "io.github.zen_browser.zen.desktop" [
                        "x-scheme-handler/http"
                        "x-scheme-handler/https"
                        "text/html"
                    ]
                    // assoc "codium.desktop" [
                        "text/plain"
                        "text/x-python"
                        "text/x-shellscript"
                        "text/x-csrc"
                        "text/x-c++src"
                        "text/x-java-source"
                        "application/json"
                        "application/xml"
                        "application/javascript"
                        "application/x-yaml"
                    ]
                    // assoc "mpv.desktop" [
                        "audio/*"
                        "video/*"
                        "application/x-matroska"
                        "image/jpeg"
                        "image/png"
                        "image/gif"
                        "image/webp"
                        "image/tiff"
                        "image/bmp"
                        "image/svg+xml"
                        "image/vnd.microsoft.icon"
                    ];
            };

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
