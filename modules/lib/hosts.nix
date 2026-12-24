{ self, lib, ... }: with lib; with builtins; let
    hostModule = {
        options = {
            apps = mkOption { type = types.lazyAttrsOf self.types.app; default = {}; };
            scripts = mkOption { type = types.attrsOf types.str; default = {}; };
            picker.handler = mkOption { type = types.str; default = ""; };
            pickers = mkOption { type = types.attrsOf self.types.picker; default = {}; };
            defaults = mkOption { type = self.types.defaults; default = {}; };
            modules = mkOption { type = types.lazyAttrsOf self.types.module; default = {}; };
            homeModules = mkOption { type = types.lazyAttrsOf self.types.homeModule; default = {}; };

            users = mkOption { type = types.listOf self.types.user; default = []; };

            system = mkOption { type = types.singleLineStr; };
            flake = mkOption { type = types.singleLineStr; };
            stateVersion = mkOption { type = types.singleLineStr; };

            extra = mkOption { type = types.lazyAttrsOf types.raw; default = {}; };
        };
    };
in {
    flake.types.host = types.submodule hostModule;

    flake.lib.mkHost = hostname: host: args: let
        enabledApps = filterAttrs (_: app: app.enable) host.apps;
    in args.inputs.nixpkgs.lib.nixosSystem {
        specialArgs = { inherit (args) inputs; inherit (host) apps; };
        modules = (attrValues self.nixosModules)
            ++ (attrValues args.config.flake.global.modules)
            ++ (attrValues host.modules)
            ++ (mapAttrsToList (_: app: app.module) enabledApps)
            ++ (concatMap (user: attrValues user.modules) host.users)
            ++ [(
            { pkgs, ... }: {
                hjem.specialArgs.apps = host.apps;
                hjem.extraModules = (attrValues self.homeModules)
                    ++ (attrValues args.config.flake.global.homeModules)
                    ++ (attrValues host.homeModules)
                    ++ (mapAttrsToList (_: app: app.homeModule) enabledApps);

                nixpkgs.hostPlatform = host.system;
                aria.flake = host.flake;
                networking.hostName = mkDefault hostname;
                system.stateVersion = host.stateVersion;

                scripts = self.lib.mkDefaultScripts host.scripts;
                picker.handler = mkIf (host.picker.handler != "") host.picker.handler;
                pickers = self.lib.mkDefaultPickers host.pickers;
                defaults = self.lib.mkDefaultDefaults host.defaults;

                users.users = listToAttrs (map (user: {
                    name = user.name;
                    value = let
                        defaultGroups = [ "audio" "video" "input" ];
                        sudoGroups = if (user.sudo) then [ "wheel" ] else [ ];
                        userGroups = user.extra.extraGroups or [ ];

                        groups = defaultGroups ++ sudoGroups ++ userGroups;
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
        options.flake.global = {
            modules = mkOption {
                type = types.lazyAttrsOf self.types.module;
                default = {};
            };
            homeModules = mkOption {
                type = types.lazyAttrsOf self.types.homeModule;
                default = {};
            };
        };

        options.flake.hosts = mkOption {
            type = types.lazyAttrsOf (types.submodule [
                hostModule
                {
                    apps = self.lib.mkDefaultApps (config.flake.apps or {});
                    scripts = self.lib.mkDefaultScripts (config.flake.scripts or {});
                    picker.handler = mkDefault (config.flake.picker.handler or "");
                    pickers = self.lib.mkDefaultPickers (config.flake.pickers or {});
                    defaults = self.lib.mkDefaultDefaults (config.flake.defaults or {});
                }
            ]);
            default = {};
        };

        config.flake.nixosConfigurations = mapAttrs (
            hostname: host: self.lib.mkHost hostname host args
        ) config.flake.hosts;
    };
}
