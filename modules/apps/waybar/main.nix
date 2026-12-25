{ lib, ... }: {
    flake.apps.waybar = {
        module = { config, pkgs, ... }: let
            nmAppletWrapper = pkgs.writeShellApplication {
                name = "nm-applet-no-ethernet";
                runtimeInputs = [
                    pkgs.gnugrep
                    pkgs.networkmanager
                    config.programs.nm-applet.package
                ];
                text = ''
                    applet_pid=""

                    start_applet() {
                        if [ -z "$applet_pid" ] || ! kill -0 "$applet_pid" 2>/dev/null; then
                            nm-applet ${lib.optionalString config.programs.nm-applet.indicator "--indicator"} &
                            applet_pid=$!
                        fi
                    }

                    stop_applet() {
                        if [ -n "$applet_pid" ] && kill -0 "$applet_pid" 2>/dev/null; then
                            kill "$applet_pid" 2>/dev/null || true
                            wait "$applet_pid" 2>/dev/null || true
                        fi
                        applet_pid=""
                    }

                    sync_applet() {
                        if nmcli -t -f TYPE,STATE device 2>/dev/null | grep -q '^ethernet:connected'; then
                            stop_applet
                        else
                            start_applet
                        fi
                    }

                    trap 'stop_applet; exit 0' INT TERM EXIT

                    sync_applet

                    while IFS= read -r _; do
                        sync_applet
                    done < <(nmcli monitor)
                '';
            };
        in {
            pickers.actions.commands = {
                toggle-bar = {
                    name = "Toggle bar";
                    order = 200;

                    command = "pkill -USR1 waybar";
                };
            };

            programs.nm-applet = lib.mkIf config.networking.networkmanager.enable {
                enable = lib.mkDefault true;
                indicator = lib.mkDefault true;
            };

            systemd.user.services.nm-applet = lib.mkIf config.programs.nm-applet.enable {
                serviceConfig = {
                    ExecStart = lib.mkForce "${nmAppletWrapper}/bin/nm-applet-no-ethernet";
                    Restart = "always";
                    RestartSec = 2;
                };
            };

            environment.systemPackages = [
                pkgs.waybar
            ];
        };

        homeModule = { ... }: {
            xdg.config.files = {
                "waybar/config.jsonc".source = ./config.jsonc;
                "waybar/style.css".source = ./style.css;
            };
        };
    };
}
