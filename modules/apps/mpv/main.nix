{ ... }: {
    flake.apps.mpv = {
        module = { pkgs, ... }: {
            environment.systemPackages = with pkgs; [
                (mpv.override {
                    scripts = with pkgs.mpvScripts; [
                        uosc
                        thumbfast

                        visualizer

                        sponsorblock
                        quality-menu
                    ];
                })

                ffmpeg
                yt-dlp
            ];
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "mpv/mpv.conf".source = ./mpv.conf;

                "mpv/script-opts/uosc.conf".source = ./scripts/uosc.conf;
                "mpv/script-opts/visualizer.conf".source = ./scripts/visualizer.conf;
            };
        };
    };
}
