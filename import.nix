{ inputs, ... }: inputs.parts.import {
    override = self: let
        collectModules = attr: dir: args:
            builtins.concatMap (m: builtins.attrValues (m.flake.${attr} or {}))
            (self.callList args dir);
    in {
        nixosModules = collectModules "nixosModules";
        homeModules = collectModules "homeModules";
    };
}
