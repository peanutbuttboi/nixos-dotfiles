{ config, lib, pkgs, ... }:

{
    imports =
    [
        ./hardware-configuration.nix
        ./modules/nvidia.nix
        ./modules/nix-ld.nix
        ./modules/packages.nix
        ./modules/wayland.nix
        ./modules/virtualisation.nix
    ];

    # Use the systemd-boot EFI boot loader.
    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.consoleMode = "max";
    boot.loader.efi.canTouchEfiVariables = true;

    hardware.i2c.enable = true;

    # Use latest kernel.
    boot.kernelPackages = pkgs.linuxPackages_latest;

    # Define hostname and networking.
    networking.hostName = "bottle";
    networking.firewall.enable = false;

    # Set time zone.
    time.timeZone = "Asia/Tehran";

    # Select internationalisation properties.
    i18n.defaultLocale = "en_US.UTF-8";
    console = {
        font = "Lat2-Terminus16";
        keyMap = "us";
        # useXkbConfig = true; # use xkb.options in tty.
    };

    # Define user.
    users.users.peanut = {
        isNormalUser = true;
        extraGroups = [
            "wheel"
            "networkmanager"
            "i2c"
        ];
    };

    zramSwap.enable = true;

    services.openssh = {
        enable = true;
        openFirewall = true;
        settings = {
            PermitRootLogin = "no";
            PasswordAuthentication = true;
        };
    };

    programs.nh = {
        enable = true;
        clean.enable = true;
        clean.extraArgs = "--keep-since 4d --keep 3 --keep-one";
        flake = "/home/peanut/nixos"; # sets NH_OS_FLAKE variable for you
    };

    nix.settings = {
        experimental-features = [ "nix-command" "flakes" ];
        auto-optimise-store = true;
        trusted-users = [ "root" "@wheel" ];
        extra-substituters = [
            "https://noctalia.cachix.org"
            "https://cache.numtide.com"
        ];
        extra-trusted-public-keys = [
            "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
            "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        ];
    };
    nixpkgs.config.allowUnfree = true;

    system.stateVersion = "26.05";
}

