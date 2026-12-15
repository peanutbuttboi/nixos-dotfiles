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
        package = pkgs.appimage-run.override {
            extraPkgs = pkgs: [
                pkgs.libepoxy
                pkgs.mpv-unwrapped
            ];
        };
    };

    # Throne
    programs.throne.enable = true;
    programs.throne.tunMode.enable = true;
    programs.throne.tunMode.setuid = true;

    # Provide gsettings and GNOME proxy schemas for Throne's System Proxy mode
    environment.systemPackages = with pkgs; [
        glib
    ];
    environment.sessionVariables.XDG_DATA_DIRS = [
        "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}"
    ];

    services.gvfs.enable = true;

    # Steam
    programs.steam.enable = true;
}
