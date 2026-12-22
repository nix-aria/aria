{ self, lib, ... }: {
    flake.lib.setup-nix-github-token = ''
        if token=$(gh auth token 2>/dev/null); then
            export NIX_CONFIG="''${NIX_CONFIG:-}
        access-tokens = github.com=$token"
        fi
    '';

    flake.scripts.nix-gh = lib.mkDefault ''
        ${self.lib.setup-nix-github-token}
        exec nix "$@"
    '';

    flake.nixosModules.git = { pkgs, ... }: let
        ghHelper = "!${pkgs.gh}/bin/gh auth git-credential";
    in {
        programs.git = {
            enable = true;

            config = {
                credential = {
                    "https://github.com".helper = ghHelper;
                    "https://gist.github.com".helper = ghHelper;
                };
            };
        };

        environment.systemPackages = [ pkgs.gh ];
    };
}
