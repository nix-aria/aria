{ ... }: {
    flake.nixosModules.fonts = { pkgs, ... }: {
        fonts = {
            packages = with pkgs; [
                noto-fonts
                noto-fonts-cjk-sans
                noto-fonts-cjk-serif
                noto-fonts-color-emoji

                nerd-fonts.symbols-only
                font-awesome

                jetbrains-mono
                corefonts
            ];

            fontconfig = {
                defaultFonts = {
                    emoji = ["Noto Color Emoji"];
                };
            };
        };
    };
}
