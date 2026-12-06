{ self, ... }: {
    flake.lib.setup-nix-github-token = ''
        if token=$(gh auth token 2>/dev/null); then
            export NIX_CONFIG="''${NIX_CONFIG:-}
        access-tokens = github.com=$token"
        fi
    '';

    flake.nixosModules.git = { pkgs, ... }: {
        programs.git = {
            enable = true;

            config = {
                credential = {
                    "https://github.com".helper = "!${pkgs.gh}/bin/gh auth git-credential";
                    "https://gist.github.com".helper = "!${pkgs.gh}/bin/gh auth git-credential";
                };
            };
        };

        aria.scripts.nix-gh = ''
            ${self.lib.setup-nix-github-token}
            exec nix "$@"
        '';

        environment.systemPackages = [ pkgs.gh ];
    };
}
