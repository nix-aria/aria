{ lib, inputs, ... }: {
    flake.nixosModules.shell = { pkgs, ... }: {
        imports = [ inputs.nix-index-database.nixosModules.default ];

        environment.systemPackages = with pkgs; [
            bat
            eza
            ripgrep
            zoxide

            zip
            unzip
            fd
            jq
            wget
            curl
            usbutils
        ];

        programs.zsh = {
            enable = true;
            syntaxHighlighting.enable = true;
        };

        programs.starship.enable = true;
        programs.nix-index-database.comma.enable = true;

        programs.command-not-found.enable = false;
        programs.nix-index.enableZshIntegration = false;
    };

    flake.homeModules.shell = { config, ... }: {
        options.aria.shell = {
            aliases = lib.mkOption {
                type = lib.types.attrsOf lib.types.singleLineStr;
                default = {};
                description = "Shell aliases";
            };

            extraConfig = lib.mkOption {
                type = lib.types.str;
                default = "";
            };

            extraProfile = lib.mkOption {
                type = lib.types.str;
                default = "";
            };
        };

        config = let
            mkAliases = aliases:
                lib.concatStrings (
                    lib.mapAttrsToList (name: command:
                        "alias ${lib.escapeShellArg name}=${lib.escapeShellArg command}\n"
                    ) aliases
                );
        in {
            aria.shell.aliases = lib.mapAttrs (_: lib.mkDefault) {
                cd = "z";
                cdi = "zi";
                cat = "bat";
                catp = "bat --plain";
                ls = "eza --long --color=always --no-user --no-permissions --no-filesize --no-time";
                lsf = "eza --long";
            };

            files = lib.mkMerge [
                {
                    ".zshrc".text = lib.concatStringsSep "\n" (
                        lib.filter (s: s != "") [
                            (mkAliases config.aria.shell.aliases)
                            (builtins.readFile ./zsh/.zshrc)
                            config.aria.shell.extraConfig
                        ]
                    );
                }
                (lib.mkIf (config.aria.shell.extraProfile != "") {
                    ".zprofile".text = config.aria.shell.extraProfile;
                })
            ];

            xdg.config.files = {
                "starship.toml".source = ./starship/starship.toml;
            };
        };
    };
}
