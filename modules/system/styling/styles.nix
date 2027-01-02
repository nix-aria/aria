{ ... }: {
    flake.nixosModules.styles = { ... }: {
        programs.dconf = {
            enable = true;

            profiles.user.databases = [
                {
                    settings."org/gnome/desktop/interface" = {
                        color-scheme = "prefer-dark";
                        gtk-theme = "adw-gtk3-dark";
                    };
                }
            ];
        };

        qt = {
            enable = true;
            platformTheme = "qt5ct";
        };

        environment.sessionVariables = {
            COLOR_SCHEME = "prefer-dark";
        };
    };

    flake.homeModules.styles = { config, ... }: let
        qtColorScheme = ''
            [ColorScheme]
            active_colors=#ffffffff, #ff141414, #ff333333, #ff242424, #ff000000, #ff1a1a1a, #ffffffff, #ffffffff, #ffffffff, #ff000000, #ff000000, #ff000000, #ff3584e4, #ffffffff, #ff62a0ea, #ff9141ac, #ff0a0a0a, #ff000000, #ff000000, #ffffffff, #80ffffff
            disabled_colors=#ff808080, #ff141414, #ff333333, #ff242424, #ff000000, #ff1a1a1a, #ff808080, #ffffffff, #ff808080, #ff000000, #ff000000, #ff000000, #ff3584e4, #ff808080, #ff62a0ea, #ff9141ac, #ff0a0a0a, #ff000000, #ff000000, #ffffffff, #80ffffff
            inactive_colors=#ffffffff, #ff141414, #ff333333, #ff242424, #ff000000, #ff1a1a1a, #ffffffff, #ffffffff, #ffffffff, #ff000000, #ff000000, #ff000000, #ff3584e4, #ffffffff, #ff62a0ea, #ff9141ac, #ff0a0a0a, #ff000000, #ff000000, #ffffffff, #80ffffff
        '';

        qtStylesheet = ''
            QMainWindow, QDialog {
                background-color: #000000;
            }

            QMenuBar, QToolBar, QStatusBar {
                background-color: #000000;
                border: none;
            }

            QMenuBar::item:selected {
                background-color: rgba(255, 255, 255, 38);
                border-radius: 6px;
            }

            QMenu {
                background-color: #000000;
                color: #ffffff;
                border: 1px solid rgba(255, 255, 255, 51);
                border-radius: 12px;
                padding: 4px;
            }

            QMenu::item {
                background-color: transparent;
                color: #ffffff;
                padding: 6px 12px;
                border-radius: 8px;
            }

            QMenu::item:selected {
                background-color: rgba(255, 255, 255, 38);
                color: #ffffff;
            }

            QMenu::separator {
                height: 1px;
                background: rgba(255, 255, 255, 38);
                margin: 4px 8px;
            }

            QToolTip {
                background-color: #000000;
                color: #ffffff;
                border: 1px solid rgba(255, 255, 255, 51);
                border-radius: 8px;
                padding: 4px 8px;
            }

            QHeaderView::section {
                background-color: #000000;
                color: #ffffff;
                border: none;
                border-bottom: 1px solid rgba(255, 255, 255, 38);
                padding: 4px;
            }
        '';

        mkQtctConfig = dir: ''
            [Appearance]
            color_scheme_path=${config.xdg.config.directory}/${dir}/colors/oled.conf
            custom_palette=true
            icon_theme=YAMIS
            standard_dialogs=xdgdesktopportal
            style=Fusion

            [Interface]
            stylesheets=${config.xdg.config.directory}/${dir}/qss/oled.qss
        '';
    in {
        xdg.config.files."qt5ct/qt5ct.conf".text = mkQtctConfig "qt5ct";
        xdg.config.files."qt5ct/colors/oled.conf".text = qtColorScheme;
        xdg.config.files."qt5ct/qss/oled.qss".text = qtStylesheet;

        xdg.config.files."qt6ct/qt6ct.conf".text = mkQtctConfig "qt6ct";
        xdg.config.files."qt6ct/colors/oled.conf".text = qtColorScheme;
        xdg.config.files."qt6ct/qss/oled.qss".text = qtStylesheet;

        xdg.config.files."gtk-3.0/settings.ini".text = ''
            [Settings]
            gtk-theme-name=adw-gtk3-dark
            gtk-application-prefer-dark-theme=1
        '';

        xdg.config.files."gtk-3.0/gtk.css".text = ''
            @define-color window_bg_color #000000;
            @define-color view_bg_color #000000;
            @define-color headerbar_bg_color #000000;
            @define-color sidebar_bg_color #000000;
            @define-color headerbar_border_color #000000;
            @define-color headerbar_backdrop_color #000000;
            @define-color sidebar_backdrop_color #000000;
            @define-color popover_bg_color #000000;
            @define-color popover_fg_color #ffffff;

            window { background-color: #000000; }
            window.popup { background-color: transparent; }

            decoration,
            decoration:backdrop {
                border: none;
                box-shadow: none;
            }

            popover.background,
            .csd popover.background,
            menu,
            .menu,
            .context-menu,
            .csd menu,
            .csd .menu,
            .csd .context-menu {
                background-color: #000000;
                color: #ffffff;
                border: 1px solid rgba(255, 255, 255, 0.2);
                border-radius: 12px;
            }

            popover modelbutton,
            popover modelbutton.flat,
            menu menuitem,
            .menu menuitem,
            .context-menu menuitem {
                color: #ffffff;
            }

            popover modelbutton:hover,
            popover modelbutton.flat:hover,
            menu menuitem:hover,
            .menu menuitem:hover,
            .context-menu menuitem:hover {
                background-color: rgba(255, 255, 255, 0.15);
                color: #ffffff;
            }
        '';

        xdg.config.files."gtk-4.0/gtk.css".text = ''
            :root {
                --window-bg-color: #000000;
                --view-bg-color: #000000;
                --headerbar-bg-color: #000000;
                --sidebar-bg-color: #000000;
                --headerbar-border-color: #000000;
                --headerbar-backdrop-color: #000000;
                --sidebar-backdrop-color: #000000;
                --window-border: none;
            }
            window { background-color: #000000; }
            window.popup { background-color: transparent; }

            window.nautilus-window {
                --window-bg-color: rgba(0, 0, 0, 0.865);
                --view-bg-color: transparent;
                --headerbar-bg-color: transparent;
                --headerbar-backdrop-color: transparent;
                --sidebar-bg-color: transparent;
                --sidebar-backdrop-color: transparent;
                background-color: rgba(0, 0, 0, 0.865);
                backdrop-filter: blur(20px);
            }

            popover > contents {
                background-color: #000000;
                color: #ffffff;
                border: 1px solid rgba(255, 255, 255, 0.2);
                border-radius: 12px;
            }

            popover arrow {
                background-color: #000000;
                border-color: rgba(255, 255, 255, 0.2);
            }

            popover modelbutton {
                color: #ffffff;
            }

            popover modelbutton:hover {
                background-color: rgba(255, 255, 255, 0.15);
                color: #ffffff;
            }
        '';
    };
}
