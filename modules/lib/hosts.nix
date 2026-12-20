{ self, lib, ... }: with lib; with builtins; {
    flake.types.host = types.submodule {
        options = {
            modules = mkOption { type = types.lazyAttrsOf self.types.module; default = {}; };
            homeModules = mkOption { type = types.lazyAttrsOf self.types.homeModule; default = {}; };

            users = mkOption { type = types.listOf self.types.user; default = []; };

            system = mkOption { type = types.singleLineStr; };
            flake = mkOption { type = types.singleLineStr; };
            stateVersion = mkOption { type = types.singleLineStr; };

            extra = mkOption { type = types.lazyAttrsOf types.raw; default = {}; };
        };
    };

    flake.lib.mkHost = hostname: host: args: args.inputs.nixpkgs.lib.nixosSystem {
        specialArgs = { inherit (args) inputs; };
        modules = (attrValues self.nixosModules)
            ++ (attrValues host.modules)
            ++ (concatMap (user: attrValues user.modules) host.users)
            ++ [(
            { pkgs, ... }: {
                hjem.extraModules = (attrValues self.homeModules) ++ (attrValues host.homeModules);

                nixpkgs.hostPlatform = host.system;
                aria.flake = host.flake;
                networking.hostName = mkDefault hostname;
                system.stateVersion = host.stateVersion;

                users.users = listToAttrs (map (user: {
                    name = user.name;
                    value = let
                        sudoGroups = if (user.sudo) then [ "wheel" ] else [ ];
                        userGroups = user.extra.extraGroups or [ ];

                        groups = sudoGroups ++ userGroups;
                        extra = removeAttrs user.extra [ "extraGroups" ];
                    in {
                        isNormalUser = mkDefault true;
                        extraGroups = mkAfter groups;
                        shell = pkgs.zsh;
                    } // extra;
                }) host.users);

                hjem.users = listToAttrs (map (user: {
                    name = user.name;
                    value = {
                        enable = mkDefault true;
                        imports = attrValues user.homeModules;
                    };
                }) host.users);
            }
        )];
    } // host.extra;

    flake.flakeModules.hosts = args @ { config, ... }: {
        options.flake.hosts = mkOption {
            type = types.lazyAttrsOf self.types.host;
            default = {};
        };

        config.flake.nixosConfigurations = mapAttrs (
            hostname: host: self.lib.mkHost hostname host args
        ) config.flake.hosts;
    };
}
