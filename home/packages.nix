{ pkgs, ... }:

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
        neovim
        fd
        ripgrep
        btop
        fastfetch
        rmpc
        pi-coding-agent
        herdr
        brightnessctl
        ddcutil
        playerctl
        tree-sitter
        trash-cli
        wl-clipboard

        # ai
        # sillytavern
        # (llama-cpp.override { cudaSupport = true; })

        # apps
        firefox
        telegram-desktop
        faugus-launcher
        keepassxc
        luciole
    ];
}
