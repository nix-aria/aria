{ self, inputs, ... }: {
    flake.flake = flakeArgs: args: inputs.parts.lib.mkFlake flakeArgs {
        imports = (builtins.attrValues self.flakeModules) ++ (
            if args ? modules then self.import.list args.modules else []
        ) ++ (
            if args ? extras then args.extras else []
        );
    };
}
