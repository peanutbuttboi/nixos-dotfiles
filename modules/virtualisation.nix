{ config, pkgs, ... }:

{
    virtualisation = {
        containers.enable = true;
        podman = {
            enable = true;
            dockerCompat = true;
            defaultNetwork.settings.dns_enabled = true;
        };
    };

    environment.sessionVariables = {
        PODMAN_COMPOSE_WARNING_LOGS = "false";
    };

    environment.systemPackages = with pkgs; [
        podman-compose
    ];
}
