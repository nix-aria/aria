{ self, lib, ... }: let
    usersModule = { config, ... }: let
        ariaUserType = lib.types.submodule ({ name, ... }: {
            options = with lib; {
                enable = mkEnableOption "user" // {
                    default = true;
                };

                name = mkOption {
                    type = types.str;
                    default = name;
                };

                group = mkOption {
                    type = types.str;
                    default = "users";
                };

                extraGroups = mkOption {
                    type = types.listOf types.str;
                    default = [];
                };

                description = mkOption {
                    type = types.str;
                    default = "";
                };

                home = mkOption {
                    type = types.str;
                    default = "/home/${name}";
                };

                createHome = mkOption {
                    type = types.bool;
                    default = true;
                };

                useDefaultShell = mkOption {
                    type = types.bool;
                    default = true;
                };

                modules = mkOption {
                    type = types.listOf types.deferredModule;
                    default = [];
                    description = "Home modules for this user";
                };
            };
        });

        globalUsers = config.aria.users;
    in {
        options.aria.users = lib.mkOption {
            type = lib.types.attrsOf ariaUserType;
            default = {};
            description = "User configuration";
        };

        config.flake.nixosModules.users = { config, pkgs, ... }: let
            enabledUsers = lib.filterAttrs (
                name: user:
                    config.aria.userOverrides.${name} or user.enable
            ) globalUsers;
        in {
            options.aria.userOverrides = lib.mkOption {
                type = lib.types.attrsOf lib.types.bool;
                default = {};
                description = "Host-specific user toggles.";
            };

            config = {
                users.users = lib.mapAttrs (
                    _: user:
                        (removeAttrs user [
                            "enable"
                            "modules"
                        ]) // {
                            isNormalUser = true;
                            shell = pkgs.zsh;
                        }
                ) enabledUsers;

                hjem.users = lib.mapAttrs (
                    _: user: {
                        enable = true;
                        imports = (builtins.attrValues self.homeModules) ++ user.modules;
                    }
                ) enabledUsers;
            };
        };
    };
in {
    imports = [ usersModule ];
    flake.flakeModules.users = usersModule;

    flake.lib.importUsers = args: path:
        (self.import { filter = p: p.depth == 1; }).callSet args path;
}
