{ ... }: {
    flake.nixosModules.desktop = { pkgs, ... }: {
        # for nautilus
        services.gvfs.enable = true;

        environment.systemPackages = with pkgs; [
            # packages
            nautilus
            file-roller
            papers
            pavucontrol
            qpwgraph
            gnome-system-monitor

            # themes
            adw-gtk3
            gnome-themes-extra

            # utils, libs
            gsettings-desktop-schemas
            glib
            virtiofsd
            libnotify
            xdg-utils
            libxcvt
            pulseaudio
            wl-clipboard
            wtype
        ];
    };
}
