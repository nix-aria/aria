{ lib, ... }: {
    flake.apps.zed = {
        settings = {
            defaultConfig = true;
            codeAlias = true;
        };

        module = { pkgs, ... }: {
            environment.systemPackages = with pkgs; [
                zed-editor
                nixd
                nil
            ];
        };

        homeModule = { apps, pkgs, ... }: let
            theme = pkgs.fetchurl {
                url = "https://raw.githubusercontent.com/Sha1rholder/polycarbonate-dark-theme/e18461d8d212e7a60fb3ac51019d99dea275e62b/themes/polycarbonate-dark-theme.json";
                hash = "sha256-WXDHtILNESzEP96ynzoMrtA3fvUlAN+7gj0t/7/fYUA=";
            };
        in {
            aria.shell.aliases = lib.mkIf apps.zed.settings.codeAlias {
                code = lib.mkDefault "zeditor";
            };

            xdg.config.files = lib.mkIf apps.zed.settings.defaultConfig {
                "zed/settings.json".source = ./settings.json;
                "zed/themes/polycarbonate-dark-theme.json".source = theme;
            };
        };
    };
}
