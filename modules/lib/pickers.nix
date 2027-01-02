{ self, lib, ... }: with lib; let
    mkDefaultPickers = mapAttrs (_: p:
        {
            name = mkDefault p.name;
            order = mkDefault p.order;
            commands = mkDefaultPickers p.commands;
        } // optionalAttrs (p.command != null) {
            command = mkDefault p.command;
        }
    );

    pickersOptions = { lib, ... }: with lib; {
        options.flake = {
            picker.handler = mkOption {
                type = types.str;
                default = "";
                description = "Command that returns the picked choice";
            };

            pickers = mkOption {
                type = types.attrsOf self.types.picker;
                default = {};
                description = "Available picker entries";
            };
        };
    };

    childPickers = { ... }: {
        flake.picker.handler = mkDefault self.picker.handler;
        flake.pickers = mkDefaultPickers self.pickers;
    };

    validPicker = p:
        ((p.command != null) != (p.commands != {}))
        && all validPicker (attrValues p.commands);

    validNames = pickers: let
        names = mapAttrsToList (_: p: p.name) pickers;
    in
        length names == length (unique names)
        && all
            (p: validNames p.commands)
            (attrValues pickers);

    mkMenu = handler: pickers: let
        entries = sort
            (a: b:
                a.value.order < b.value.order
                || (a.value.order == b.value.order && a.name < b.name)
            )
            (attrsToList pickers);

        names = map (entry: entry.value.name) entries;

        cases = concatMapStringsSep "\n" (entry: let
            p = entry.value;
        in ''
            ${escapeShellArg p.name})
                ${
                    if p.command != null
                    then p.command
                    else mkMenu handler p.commands
                }
                ;;
        '') entries;
    in
        if pickers == {} then
            "exit 1"
        else ''
            choice="$(
                printf '%s\n' ${escapeShellArgs names} |
                    ${handler}
            )" || exit 1

            case "$choice" in
                ${cases}
                *)
                    exit 1
                    ;;
            esac
        '';
in {
    imports = [ pickersOptions ];

    flake.lib.mkDefaultPickers = mkDefaultPickers;

    flake.types.picker = types.submodule ({ name, ... }: {
        options = {
            name = mkOption {
                type = types.singleLineStr;
                default = name;
                description = "Display name of the picker";
            };

            command = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "Command to execute";
            };

            commands = mkOption {
                type = types.attrsOf self.types.picker;
                default = {};
                description = "Nested picker entries";
            };

            order = mkOption {
                type = types.int;
                default = 100;
                description = "Display order (lower values appear first)";
            };
        };
    });

    flake.pickers = {
        power = {
            name = mkDefault "Power";
            order = mkDefault 10;

            commands = {
                shutdown = {
                    name = mkDefault "Shutdown";
                    order = mkDefault 10;

                    command = mkDefault "shutdown now";
                };

                reboot = {
                    name = mkDefault "Reboot";
                    order = mkDefault 20;

                    command = mkDefault "systemctl reboot";
                };

                logout = {
                    name = mkDefault "Logout";
                    order = mkDefault 30;

                    command = mkDefault ''loginctl terminate-user "$USER"'';
                };
            };
        };

        actions = {
            name = mkDefault "Quick actions";
            order = mkDefault 20;

            commands = {};
        };
    };

    flake.flakeModules.pickers = {
        imports = [
            pickersOptions
            childPickers
        ];
    };

    flake.nixosModules.pickers = { config, ... }: {
        options = {
            picker.handler = mkOption {
                type = types.str;
                default = "";
                description = "Command that returns the picked choice";
            };

            pickers = mkOption {
                type = types.attrsOf self.types.picker;
                default = {};
                description = "Available picker entries";
            };
        };

        config = let
            activePickers = filterAttrs (
                name: p: !(name == "actions" && p.command == null && p.commands == {})
            ) config.pickers;
        in {
            scripts.aria-picker = mkOptionDefault (mkMenu config.picker.handler activePickers);

            assertions = [
                {
                    assertion = config.picker.handler != "";
                    message = "picker.handler must be defined";
                }
                {
                    assertion = all validPicker (
                        attrValues activePickers
                    );
                    message = "Each picker must define either command or non-empty commands, but not both";
                }
                {
                    assertion = validNames activePickers;
                    message = "Picker display names must be unique within each menu";
                }
            ];
        };
    };
}
