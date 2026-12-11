{ lib, self, ... }: let
    inherit (lib) mkOption types;
    public = self;

    hostsModule = { config, inputs, self, ... }: {
        options = {
            global-nixosModules = mkOption {
                type = types.lazyAttrsOf types.deferredModule;
                default = {};
            };

            global-homeModules = mkOption {
                type = types.lazyAttrsOf types.deferredModule;
                default = {};
            };

            aria.hosts = mkOption {
                type = with types; lazyAttrsOf (submodule {
                    options = {
                        system = mkOption {
                            type = singleLineStr;
                            description = "Target system platform.";
                        };

                        flake = mkOption {
                            type = singleLineStr;
                            description = "System's flake location.";
                        };

                        stateVersion = mkOption {
                            type = singleLineStr;
                            example = "26.11";
                            description = ''
                                NixOS state version used to preserve compatibility
                                with persistent system state and configuration defaults.
                            '';
                        };

                        modules = mkOption {
                            type = listOf deferredModule;
                            default = [];
                            description = "Host-specific NixOS modules.";
                        };

                        homeModules = mkOption {
                            type = listOf deferredModule;
                            default = [];
                            description = "Host-specific Hjem modules.";
                        };

                        users = mkOption {
                            type = attrsOf bool;
                            default = {};
                            description = "Host-specific user toggles.";
                        };
                    };
                });

                default = {};
                description = "NixOS host configurations.";
            };
        };

        config.flake.nixosConfigurations = builtins.mapAttrs (
            hostname: host: let
                modules =
                    builtins.attrValues (public.nixosModules // {
                        inherit (self.nixosModules) users;
                    })
                    ++ builtins.attrValues config.global-nixosModules
                    ++ [
                        {
                            nixpkgs.hostPlatform = host.system;
                            system.stateVersion = host.stateVersion;
                            networking.hostName = lib.mkDefault hostname;
                            hjem.extraModules = lib.mkAfter (host.homeModules ++ builtins.attrValues config.global-homeModules);

                            aria = {
                                flake = host.flake;
                                userOverrides = host.users;
                            };
                        }
                    ];
            in inputs.nixpkgs.lib.nixosSystem {
                specialArgs = { inherit inputs; };
                modules = host.modules ++ modules;
            }
        ) config.aria.hosts;
    };
in {
    imports = [ hostsModule ];
    flake.flakeModules.hosts = hostsModule;

    flake.lib.importHosts = args: path:
        builtins.mapAttrs (_: host: host.main) ((public.import {
            filter = p: !(public.import.lib.contains "modules" p.full);
        }).callSet args path);
}
