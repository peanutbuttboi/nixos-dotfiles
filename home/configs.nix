{ config, ... }:

let
    link = path: config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nixos/configs/${path}";
in
{
    # Immutable (Nix store) config symlinks
    xdg.configFile = {
        "btop/btop.conf".source = ../configs/btop/btop.conf;
        "fastfetch/config.jsonc".source = ../configs/fastfetch/config.jsonc;
        "herdr/config.toml".source = ../configs/herdr/config.toml;
        "llama.cpp/config.ini".source = ../configs/llama.cpp/config.ini;
        "rmpc".source = ../configs/rmpc;

        # Mutable (live-editable) config symlinks
        "nvim".source = link "nvim";
        "emacs".source = link "emacs";
        "noctalia/config.toml".source = link "noctalia/config.toml";
        "umbriel/config.toml".source = link "umbriel/config.toml";
    };

    # Mutable individual links for pi agent (keeps auth.json, sessions, npm, etc. unmanaged)
    home.file = {
        ".pi/agent/extensions".source = link "pi/agent/extensions";
        ".pi/agent/themes".source = link "pi/agent/themes";
        ".pi/agent/gate-rules.json".source = link "pi/agent/gate-rules.json";
        ".pi/agent/keybindings.json".source = link "pi/agent/keybindings.json";
        ".pi/agent/models.json".source = link "pi/agent/models.json";
        ".pi/agent/pi-cc-extensions.json".source = link "pi/agent/pi-cc-extensions.json";
        ".pi/agent/settings.json".source = link "pi/agent/settings.json";
    };
}
