{ pkgs, ... }:

{
    programs.zathura = {
        enable = true;

        options = {
            default-fg = "rgba(255,255,254,1)";
            default-bg = "rgba(17,17,17,1)";

            completion-bg = "rgba(49,50,68,1)";
            completion-fg = "rgba(204,204,204,1)";
            completion-highlight-bg = "rgba(204,204,204,1)";
            completion-highlight-fg = "rgba(17,17,17,1)";
            completion-group-bg = "rgba(17,17,17,1)";
            completion-group-fg = "rgba(204,204,204,1)";

            statusbar-fg = "rgba(204,204,204,1)";
            statusbar-bg = "rgba(25,25,25,1)";
            inputbar-fg = "rgba(204,204,204,1)";
            inputbar-bg = "rgba(25,25,25,1)";

            notification-bg = "rgba(25,25,25,1)";
            notification-fg = "rgba(204,204,204,1)";
            notification-error-bg = "rgba(30,30,46,1)";
            notification-error-fg = "rgba(243,139,168,1)";
            notification-warning-bg = "rgba(30,30,46,1)";
            notification-warning-fg = "rgba(249,226,175,1)";

            recolor = true;
            recolor-lightcolor = "rgba(17,17,17,1)";
            recolor-darkcolor = "rgba(204,204,204,1)";

            index-fg = "rgba(204,204,204,1)";
            index-bg = "rgba(25,25,25,1)";
            index-active-fg = "rgba(204,204,204,1)";
            index-active-bg = "rgba(25,25,25,1)";

            render-loading-bg = "rgba(30,30,30,1)";
            render-loading-fg = "rgba(204,204,204,1)";

            highlight-color = "rgba(147,153,178,0.3)";
            highlight-fg = "rgba(205,214,244,1)";
            highlight-active-color = "rgba(203,166,247,0.3)";

            font = "JetBrainsMono Nerd Font 11";
            selection-clipboard = "clipboard";
        };
    };

    programs.emacs = {
        enable = true;
        package = pkgs.emacs-pgtk;
    };
}
