{ config, pkgs, ... }:

{
    # enable NVIDIA drivers
    hardware.graphics = {
        enable = true;
        enable32Bit = true;
    };

    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
        modesetting.enable = true;
        powerManagement.enable = true;
        powerManagement.finegrained = false;
        open = true;
        nvidiaSettings = true;
        package = config.boot.kernelPackages.nvidiaPackages.latest;
#        prime = {
#            offload = {
#                enable = true;
#                enableOffloadCmd = true;
#            };
#            amdgpuBusId = "PCI:6@0:0:0";
#            nvidiaBusId = "PCI:1@0:0:0";
#        };
    };
}
