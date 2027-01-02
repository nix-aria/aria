{ ... }: let
    cursor_path = ../../../extra/cursors/Moga-Cursor;
    cursor_name = "Moga-Cursor";

    mkCursor = pkgs: pkgs.stdenvNoCC.mkDerivation {
        pname = cursor_name;
        version = "latest";

        src = cursor_path;

        installPhase = ''
            mkdir -p $out/share/icons/${cursor_name}
            cp -r * $out/share/icons/${cursor_name}
        '';
    };
in {
    flake.nixosModules.cursor = { pkgs, ... }: {
        environment = {
            systemPackages = [ (mkCursor pkgs) ];
            variables = {
                XCURSOR_THEME = cursor_name;
                XCURSOR_SIZE = "24";
                HYPRCURSOR_THEME = cursor_name;
                HYPRCURSOR_SIZE = "24";
            };
        };
    };

    flake.homeModules.cursor = { pkgs, ... }: {
        files.".icons/default".source = "${mkCursor pkgs}/share/icons/${cursor_name}";
    };
}
