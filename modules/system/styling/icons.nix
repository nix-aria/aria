{ ... }: {
    flake.nixosModules.icons = { pkgs, ... }: let
        YAMIS = pkgs.stdenvNoCC.mkDerivation {
            pname = "yet-another-monochrome-icon-set";
            version = "latest";

            src = pkgs.fetchgit {
                url = "https://bitbucket.org/dirn-typo/yet-another-monochrome-icon-set.git";
                rev = "7f963ebde1005816085b9c9d1b5c9817b0a43616";
                sha256 = "sha256-jy6pNf1oygrlwH5zWXIE1qcINSCeOHXStMZCv1BCMho=";
            };

            installPhase = ''
                mkdir -p $out/share/icons/YAMIS
                cp -r * $out/share/icons/YAMIS/
            '';
        };
    in {
        xdg.icons.enable = true;
        environment.systemPackages = [
            YAMIS
        ];

        programs.dconf = {
            enable = true;
            profiles.user.databases = [
                {
                    settings."org/gnome/desktop/interface" = {
                        icon-theme = "YAMIS";
                    };
                }
            ];
        };
    };
}
