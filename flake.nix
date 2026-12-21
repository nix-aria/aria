{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        hjem.url = "github:nix-aria/smoll-jem";

        parts = {
            url = "github:nix-aria/parts";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        nix-index-database = {
            url = "github:nix-community/nix-index-database";
            inputs.nixpkgs.follows = "nixpkgs";
        };

        anyrun.url = "github:anyrun-org/anyrun";
    };

    outputs = inputs @ { self, parts, ... }: let
        importlib = import ./import.nix { inherit inputs; };
    in
        parts.lib.mkFlake { inherit inputs; } {
            imports = builtins.concatMap importlib.list [
                ./modules/lib
                ./modules/system
            ];
            flake.import = importlib;
        };
}
