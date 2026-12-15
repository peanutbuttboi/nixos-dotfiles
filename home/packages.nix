{ inputs, pkgs, ... }:

{
    home.packages = with pkgs; [
        # dev
        python3
        uv
        rustup
        nodejs
        gcc
        # clang

        # cli tools
        wget
        curl
        aria2
        fd
        ripgrep
        btop
        dust
        duf
        brightnessctl
        ddcutil
        playerctl
        fastfetch
        trash-cli
        wl-clipboard
        rmpc
        tree-sitter
        neovim
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
        inputs.mddog.packages.${pkgs.stdenv.hostPlatform.system}.default
        herdr

        # ai
        sillytavern

        # apps
        firefox
        telegram-desktop
        obs-studio
        discord
        faugus-launcher
        keepassxc
        inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
        imv
    ];
}
