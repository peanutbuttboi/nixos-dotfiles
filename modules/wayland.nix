{ config, pkgs, inputs, ... }:

{
    imports = [
        inputs.umbriel.nixosModules.default
        inputs.noctalia.nixosModules.default
        inputs.noctalia-greeter.nixosModules.default
    ];

    # Necessary services.
    networking = { 
        networkmanager.enable = true;
        nameservers = [ "1.1.1.1" "8.8.8.8" ];
        networkmanager.dns = "none";
    };
    hardware.bluetooth.enable = true;
    services.upower.enable = true;
    services.power-profiles-daemon.enable = true;
    services.libinput.enable = true;
    # services.displayManager.ly = {
    #     settings = { session_log = ".local/state/ly-session.log"; };
    #     enable = true;
    # };
    services.displayManager.noctalia-greeter = {
        enable = true;
        passwordless-sync-users = [ "peanut" ];
        settings.output.refresh_rate = 165;
    };

    # Compositor.
    # programs.niri.enable = true;
    programs.umbriel.enable = true;
    programs.noctalia.enable = true;

    # Enable polkit.
    security.polkit.enable = true;
    services.gnome.gnome-keyring.enable = true;

    # Enable sound.
    security.rtkit.enable = true;
    services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
    };

    # XWayland support
    # environment.systemPackages = with pkgs; [
    #     xwayland-satellite
    # ];

    # Fonts.
    fonts.packages = with pkgs; [
        nerd-fonts.jetbrains-mono
        roboto
    ];
}
