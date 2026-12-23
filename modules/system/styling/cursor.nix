{ ... }: let
    cursor_path = ../../../extra/cursors/Moga-Cursor/Moga-Cursor;
    cursor_name = "Moga-Cursor";
in {
    flake.nixosModules.cursor = { pkgs, ... }: let
        cursor = pkgs.stdenv.mkDerivation {
            pname = cursor_name;
            version = "latest";

            src = cursor_path;

            installPhase = ''
                mkdir -p $out/share/icons/${cursor_name}
                cp -r * $out/share/icons/${cursor_name}
            '';
        };
    in {
        environment = {
            systemPackages = [ cursor ];
            variables = {
                XCURSOR_THEME = cursor_name;
                XCURSOR_SIZE = "24";
                HYPRCURSOR_THEME = cursor_name;
                HYPRCURSOR_SIZE = "24";
            };
        };
    };

    flake.homeModules.cursor = { ... }: {
        files.".icons/default".source = cursor_path;
    };
}
