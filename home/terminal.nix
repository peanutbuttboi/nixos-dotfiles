{ ... }:

{
    programs.kitty = {
        enable = true;
        shellIntegration.mode = "no-cursor";

        settings = {
            font_family = "family='JetBrainsMono Nerd Font' postscript_name=JetBrainsMonoNF-Regular";
            bold_font = "auto";
            italic_font = "auto";
            bold_italic_font = "auto";
            font_size = "11.0";

            window_padding_width = 10;
            scrollbar = "never";
            cursor_shape = "block";
            confirm_os_window_close = 0;
            enable_audio_bell = "none";

            tab_bar_style = "hidden";
            tab_bar_show_new_tab_button = "no";

            # Theme
            cursor = "#aaaaaa";
            cursor_text_color = "#111111";

            background = "#111111";
            foreground = "#cccccc";

            selection_background = "#828282";
            selection_foreground = "#111111";

            color0 = "#191919";
            color8 = "#3c3c3c";
            color1 = "#e17373";
            color9 = "#ffa0a0";
            color2 = "#94b978";
            color10 = "#bddeab";
            color3 = "#ffb97b";
            color11 = "#ffdba0";
            color4 = "#96bddb";
            color12 = "#b1d7f6";
            color5 = "#e1c0fa";
            color13 = "#fbdaff";
            color6 = "#00988e";
            color14 = "#19b2a7";
            color7 = "#cccccc";
            color15 = "#ffffff";
        };

        keybindings = {
            "kitty_mod+t" = "no_op";
            "kitty_mod+enter" = "no_op";
            "kitty_mod+n" = "no_op";
            "kitty_mod+right" = "no_op";
            "kitty_mod+left" = "no_op";
            "kitty_mod+q" = "no_op";
            "kitty_mod+p" = "no_op";
        };
    };

    programs.tmux = {
        enable = true;
        terminal = "tmux-256color";
        prefix = "C-x";
        mouse = true;
        focusEvents = true;
        escapeTime = 0;
        historyLimit = 50000;
        baseIndex = 1;
        keyMode = "vi";

        extraConfig = ''
            set -as terminal-features ",*:RGB"
            set -g allow-passthrough on

            set -as terminal-features ',*:extkeys'
            set -g extended-keys on
            set -g extended-keys-format csi-u

            set -g allow-rename on
            set -g display-time 4000
            set -g status-keys emacs

            # General keybinds
            bind C-p previous-window
            bind C-n next-window
            bind-key -T prefix x kill-pane
            bind R source "$HOME/.config/tmux/tmux.conf" \; display-message " Config reloaded "
            bind -T copy-mode-vi y send-keys -X copy-pipe-and-cancel "wl-copy"

            # Pane navigation
            bind h select-pane -L
            bind C-h select-pane -L
            bind j select-pane -D
            bind C-j select-pane -D
            bind k select-pane -U
            bind C-k select-pane -U
            bind l select-pane -R
            bind C-l select-pane -R

            # Pane resizing (5 cells at a time, repeatable)
            bind -r H resize-pane -L 5
            bind -r J resize-pane -D 5
            bind -r K resize-pane -U 5
            bind -r L resize-pane -R 5

            # Pane splitting
            bind '|' split-window -hc "#{pane_current_path}"
            bind - split-window -c "#{pane_current_path}"
            bind '\' split-window -fhc "#{pane_current_path}"
            bind '_' split-window -fc "#{pane_current_path}"

            # Move windows
            bind -r '<' swap-window -d -t -1
            bind -r '>' swap-window -d -t +1

            # Status bar
            set -g status-position top
            set -g status-justify absolute-centre
            set -g status-style "fg=#8197BF,bg=#111111"

            set -g status-left " #S #[fg=#111111,bg=#111111] "
            set -g status-left-style "fg=#111111,bg=#8197BF,bold"

            set -g window-status-format " #I:#W "
            set -g window-status-current-format " #I:#W "
            set -g window-status-separator " "
            set -g window-status-style "fg=#8197BF,bg=#111111,bold"
            set -g window-status-current-style "fg=#111111,bg=#8197BF,bold"

            set -g status-right "%d.%m.%Y #[fg=#111111,bg=#8197BF] %H:%M "
            set -g status-right-style "fg=#8197BF,bg=#111111,bold"

            set -g message-style "fg=#111111,bg=#94b978"
            set -g mode-style "fg=#111111,bg=#828282"

            # Pane borders
            set -g pane-border-lines single
            set -g pane-border-style "fg=#222222,bg=#111111"
            set -g pane-active-border-style "fg=#8197BF,bg=#111111"
        '';
    };
}
