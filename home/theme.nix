{ config, pkgs, ... }:

let
    uiFont = "DejaVu Sans";
    monoFont = "JetBrainsMono Nerd Font";
    uiFontSize = 10;

    qtFonts = {
        # Quotes are required so QSettings parses the comma-separated QFont string
        # as a single string rather than a list. Using only family + point size
        # keeps it compatible with both Qt 5 and Qt 6 weight scales.
        general = "\"${uiFont},${toString uiFontSize}\"";
        fixed = "\"${monoFont},${toString uiFontSize}\"";
    };
in
{
    # GTK 3 & 4 (adw-gtk3 + Papirus-Dark, importing Noctalia's live noctalia.css)
    gtk = {
        enable = true;

        theme = {
            name = "adw-gtk3-dark";
            package = pkgs.adw-gtk3;
        };

        iconTheme = {
            name = "Papirus-Dark";
            package = pkgs.papirus-icon-theme;
        };

        cursorTheme = {
            name = "breeze_cursors";
            package = pkgs.kdePackages.breeze;
            size = 24;
        };

        font = {
            name = uiFont;
            size = uiFontSize;
        };

        gtk3 = {
            extraCss = ''@import url("noctalia.css");'';
            extraConfig.gtk-application-prefer-dark-theme = true;
        };

        gtk4 = {
            extraCss = ''@import url("noctalia.css");'';
            extraConfig.gtk-application-prefer-dark-theme = true;
        };
    };

    # Modern GTK4 / libadwaita apps and xdg-desktop-portal-gtk read dconf rather than settings.ini
    dconf.settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        gtk-theme = "adw-gtk3-dark";
        icon-theme = "Papirus-Dark";
        cursor-theme = "breeze_cursors";
        cursor-size = 24;
        font-name = "${uiFont} ${toString uiFontSize}";
        monospace-font-name = "${monoFont} ${toString uiFontSize}";
    };

    # Qt 5 & 6 via qt5ct/qt6ct (reading Noctalia's colors/noctalia.conf)
    qt = {
        enable = true;
        platformTheme.name = "qtct";

        qt5ctSettings = {
            Appearance = {
                color_scheme_path = "${config.xdg.configHome}/qt5ct/colors/noctalia.conf";
                custom_palette = true;
                icon_theme = "Papirus-Dark";
                standard_dialogs = "xdgdesktopportal";
                style = "Breeze";
            };
            Fonts = qtFonts;
        };

        qt6ctSettings = {
            Appearance = {
                color_scheme_path = "${config.xdg.configHome}/qt6ct/colors/noctalia.conf";
                custom_palette = true;
                icon_theme = "Papirus-Dark";
                standard_dialogs = "xdgdesktopportal";
                style = "Breeze";
            };
            Fonts = qtFonts;
        };
    };

    home.sessionVariables.QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";

    home.packages = with pkgs; [
        kdePackages.breeze
        kdePackages.breeze.qt5
    ];
}
