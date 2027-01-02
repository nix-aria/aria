{ inputs, lib, ... }: {
    flake.apps.mpv = {
        settings = {
            defaultConfig = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = with pkgs; [
                (mpv.override {
                    scripts = with pkgs.mpvScripts; [
                        uosc
                        thumbfast
                        inputs.mpv-visualizer.packages.${pkgs.stdenv.hostPlatform.system}.default
                        sponsorblock
                        quality-menu
                    ];
                })

                ffmpeg
                yt-dlp
            ];
        };

        homeModule = { apps, ... }: {
            xdg.config.files = lib.mkIf apps.mpv.settings.defaultConfig {
                "mpv/mpv.conf".source = ./mpv.conf;

                "mpv/script-opts/uosc.conf".source = ./options/uosc.conf;
                "mpv/script-opts/visualizer.conf".source = ./options/visualizer.conf;
            };
        };
    };
}
