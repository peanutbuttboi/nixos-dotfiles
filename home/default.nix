{ ... }:

{
    imports = [
        ./shell.nix
        ./git.nix
        ./terminal.nix
        ./media.nix
        ./apps.nix
        ./theme.nix
        ./configs.nix
        ./scripts.nix
        ./packages.nix
    ];

    home = {
        username = "peanut";
        homeDirectory = "/home/peanut";
        stateVersion = "26.05";

        sessionPath = [
            "$HOME/.local/bin"
            "$HOME/.cargo/bin"
        ];

        sessionVariables = {
            EDITOR = "nvim";
            VISUAL = "nvim";
            GOPATH = "$HOME/.go";
            npm_config_prefix = "$HOME/.local";
        };
    };
}
