{ lib, ... }: {
    flake.apps.zed = {
        module = { pkgs, ... }: {
            environment.systemPackages = with pkgs; [
                zed-editor
                nixd
                nil
            ];
        };

        homeModule = { ... }: {
            aria.shell.aliases = {
                code = lib.mkDefault "zeditor";
            };

            xdg.config.files = {
                "zed/settings.json".source = ./settings.json;
            };
        };
    };
}
