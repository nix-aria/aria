{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        parts = {
            url = "github:nix-aria/parts";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        hjem = {
            url = "github:feel-co/hjem";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        nix-index-database = {
            url = "github:nix-community/nix-index-database";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        # EXTRAS
        anyrun.url = "github:anyrun-org/anyrun";
        zen-browser = {
            url = "github:youwen5/zen-browser-flake";
            inputs.nixpkgs.follows = "nixpkgs";
        };
    };

    outputs = inputs @ { self, parts, ... }: let
        importlib = import ./import.nix { inherit inputs; };
    in
        parts.lib.mkFlake { inherit inputs; } {
            imports = [
                ({ ... }: {
                    imports = (builtins.concatMap importlib.list [
                        ./modules/lib
                        ./modules/system
                    ]) ++ [
                        ./modules/packages/loader.nix
                    ];
                })
            ];
            flake.import = importlib;
        };
}
