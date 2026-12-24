{ ... }: {
    flake.nixosModules.hardware = { pkgs, ... }: {
        hardware.enableRedistributableFirmware = true;
        hardware.firmware = [
            pkgs.linux-firmware
        ];
    };
}
