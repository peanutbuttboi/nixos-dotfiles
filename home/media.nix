{ config, pkgs, inputs, ... }:

{
    imports = [
        inputs.spicetify-nix.homeManagerModules.default
    ];

    services.mpd = {
        enable = true;
        musicDirectory = "${config.home.homeDirectory}/music";
        network = {
            listenAddress = "127.0.0.1";
            port = 6600;
        };
        extraConfig = ''
            auto_update "yes"
            restore_paused "yes"

            audio_output {
                type "pipewire"
                name "PipeWire Sound Server"
            }

            audio_output {
                type "fifo"
                name "Visualizer"
                format "44100:16:2"
                path "/tmp/mpd.fifo"
            }
        '';
    };
    services.mpd-mpris.enable = true;

    programs.mpv = {
        enable = true;
        scripts = with pkgs.mpvScripts; [
            modernz
        ];
        config = {
            osc = false;
            title-bar = false;
        };
        scriptOpts.modernz = {
            layout = "mini";
            icon_theme = "material";
            icon_style = "outline";
            window_controls = false;
            windowcontrols_independent = false;
        };
    };

    programs.spicetify =
    let
        spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    in
    {
        enable = true;

        enabledExtensions = with spicePkgs.extensions; [
            adblock
            hidePodcasts
            shuffle
        ];
        # enabledCustomApps = with spicePkgs.apps; [
        #     newReleases
        #     ncsVisualizer
        # ];
        # enabledSnippets = with spicePkgs.snippets; [
        #     rotatingCoverart
        #     pointer
        # ];

        theme = spicePkgs.themes.dribbblish;
        colorScheme = "lunar";
    };
}
