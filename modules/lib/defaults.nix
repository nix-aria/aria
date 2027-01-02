{ self, lib, ... }: with lib; let
    defaultAppType = types.nullOr (types.either types.singleLineStr (types.listOf types.singleLineStr));

    mkDefaultAppOption = description: mkOption {
        type = defaultAppType;
        default = null;
        inherit description;
    };

    options.defaults = mkOption {
        type = self.types.defaults;
        default = {};
        description = "Default desktop applications by category";
    };

    assoc = app: mimes:
        optionalAttrs (app != null) (
            genAttrs mimes (_: mkDefault (if isList app then app else [ app ]))
        );
in {
    options.flake = options;

    config.flake = {
        lib = {
            mkDefaultDefaults = self.lib.mkDefaultAttrs;
            defaultsOptions = options;
        };

        types.defaults = types.submodule {
            options = {
                browser = mkDefaultAppOption "Default web browser desktop entry";
                files = mkDefaultAppOption "Default file manager desktop entry";
                editor = mkDefaultAppOption "Default text/code editor desktop entry";
                audio = mkDefaultAppOption "Default audio player desktop entry";
                video = mkDefaultAppOption "Default video player desktop entry";
                photos = mkDefaultAppOption "Default image viewer desktop entry";
                pdf = mkDefaultAppOption "Default PDF viewer desktop entry";
                archives = mkDefaultAppOption "Default archive manager desktop entry";
                mail = mkDefaultAppOption "Default mail client desktop entry";
            };
        };

        defaults = {
            files = mkDefault "org.gnome.Nautilus.desktop";
            editor = mkDefault "dev.zed.Zed.desktop";
            audio = mkDefault "mpv.desktop";
            video = mkDefault "mpv.desktop";
            photos = mkDefault "mpv.desktop";
            pdf = mkDefault "org.gnome.Papers.desktop";
            archives = mkDefault "org.gnome.FileRoller.desktop";
        };

        flakeModules.defaults = self.lib.mkChildModule options {
            defaults = self.lib.mkDefaultAttrs self.defaults;
        };

        nixosModules.defaults = self.lib.mkNixosModule options ({ config, ... }: {
            config.xdg.mime.defaultApplications =
                assoc config.defaults.files [
                    "inode/directory"
                    "application/octet-stream"
                ]
                // assoc config.defaults.browser [
                    "x-scheme-handler/http"
                    "x-scheme-handler/https"
                    "text/html"
                ]
                // assoc config.defaults.editor [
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
                // assoc config.defaults.audio [
                    "audio/*"
                ]
                // assoc config.defaults.video [
                    "video/*"
                    "application/x-matroska"
                ]
                // assoc config.defaults.photos [
                    "image/jpeg"
                    "image/png"
                    "image/gif"
                    "image/webp"
                    "image/tiff"
                    "image/bmp"
                    "image/svg+xml"
                    "image/vnd.microsoft.icon"
                ]
                // assoc config.defaults.pdf [
                    "application/pdf"
                ]
                // assoc config.defaults.archives [
                    "application/zip"
                    "application/x-tar"
                    "application/gzip"
                    "application/x-bzip2"
                    "application/x-xz"
                    "application/x-7z-compressed"
                    "application/vnd.rar"
                    "application/x-rar"
                    "application/zstd"
                ]
                // assoc config.defaults.mail [
                    "x-scheme-handler/mailto"
                ];
        });
    };
}
