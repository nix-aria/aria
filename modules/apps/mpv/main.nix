{ lib, ... }: {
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

                        (buildLua {
                            pname = "visualizer";
                            version = "local";
                            src = ./plugins;
                            scriptPath = "visualizer";
                        })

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
