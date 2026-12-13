{ config, pkgs, ... }:

{
    programs.mtr.enable = true;
    programs.gnupg.agent = {
        enable = true;
        enableSSHSupport = true;
    };

    # Enable appimages
    programs.appimage = {
        enable = true;
        binfmt = true;
    };

    # Throne
    programs.throne.enable = true;
    programs.throne.tunMode.enable = true;
    programs.throne.tunMode.setuid = true;

    services.gvfs.enable = true;
}
