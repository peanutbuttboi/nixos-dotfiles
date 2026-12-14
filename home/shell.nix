{ lib, pkgs, ... }:

{
    programs.direnv = {
        enable = true;
        enableBashIntegration = true;
        nix-direnv.enable = true;
    };

    programs.eza = {
        enable = true;
        enableBashIntegration = true;
        extraOptions = [ "--group-directories-first" ];
    };

    programs.fzf = {
        enable = true;
        enableBashIntegration = true;
    };

    programs.yazi = {
        enable = true;
        enableBashIntegration = true;
        shellWrapperName = "y";

        plugins = {
            inherit (pkgs.yaziPlugins) toggle-pane;
        };

        initLua = ''
            require("toggle-pane"):entry("min-preview")

            function Linemode:size_and_mtime()
                local time = math.floor(self._file.cha.mtime or 0)
                if time == 0 then
                    time = ""
                elseif os.date("%Y", time) == os.date("%Y") then
                    time = os.date("%b %d %H:%M", time)
                else
                    time = os.date("%b %d  %Y", time)
                end

                local size = self._file:size()
                return string.format("%s %s", size and ya.readable_size(size) or "-", time)
            end
        '';

        settings = {
            mgr = {
                ratio = [ 0 4 3 ];
                linemode = "size_and_mtime";
                show_symlink = true;
                scrolloff = 5;
            };

            preview = {
                wrap = "yes";
                tab_size = 2;
                max_width = 4000;
                max_height = 4000;
            };

            opener.mddog = [
                { run = "mdd %s"; block = true; desc = "mddog"; for = "unix"; }
            ];

            open.prepend_rules = [
                { url = "*.md"; use = [ "mddog" "edit" ]; }
                { url = "*.markdown"; use = [ "mddog" "edit" ]; }
            ];

            plugin.prepend_previewers = [
                { url = "*.md"; run = "mddog"; }
                { url = "*.markdown"; run = "mddog"; }
            ];
        };

        keymap.mgr.prepend_keymap = [
            { on = "T"; run = "plugin toggle-pane min-preview"; desc = "Toggle preview pane"; }
            { on = [ "g" "d" ]; run = "cd ~/downloads"; desc = "Go ~/downloads"; }
        ];

        theme = {
            mgr = {
                cwd = { fg = "blue"; };
                border_symbol = " ";
                border_style = { fg = "gray"; };
            };

            tabs = {
                active = { bg = "blue"; fg = "black"; bold = true; };
                inactive = { fg = "black"; bg = "gray"; };
                sep_inner = { open = ""; close = ""; };
                sep_outer = { open = ""; close = ""; };
            };

            mode = {
                normal_main = { bg = "blue"; fg = "black"; bold = true; };
                normal_alt = { fg = "black"; bg = "gray"; };
                select_main = { bg = "red"; fg = "black"; bold = true; };
                select_alt = { fg = "red"; bg = "gray"; };
                unset_main = { bg = "red"; fg = "black"; bold = true; };
                unset_alt = { fg = "red"; bg = "gray"; };
            };

            indicator = {
                padding = { open = "█"; close = "█"; };
            };

            status = {
                sep_left = { open = ""; close = ""; };
                sep_right = { open = ""; close = ""; };
            };

            icon.prepend_dirs = [
                { name = "projects"; text = ""; fg = "#00bcd4"; }
                { name = "downloads"; text = ""; fg = "#00bcd4"; }
                { name = "books"; text = ""; fg = "#00bcd4"; }
                { name = "videos"; text = ""; fg = "#00bcd4"; }
                { name = "music"; text = ""; fg = "#00bcd4"; }
                { name = "pictures"; text = ""; fg = "#00bcd4"; }
                { name = "models"; text = ""; fg = "#00bcd4"; }
                { name = "games"; text = ""; fg = "#00bcd4"; }
                { name = "notes"; text = "󰠮"; fg = "#00bcd4"; }
                { name = "nixos"; text = ""; fg = "#00bcd4"; }
                { name = "dotfiles"; text = ""; fg = "#00bcd4"; }
                { name = "vms"; text = ""; fg = "#00bcd4"; }
            ];
        };
    };

    programs.readline = {
        enable = true;

        variables = {
            show-all-if-ambiguous = true;
            show-all-if-unmodified = true;
            menu-complete-display-prefix = true;
            completion-ignore-case = true;
        };

        bindings = {
            "\\t" = "menu-complete";
            "\\e" = "abort";
            "\\e\\e" = ''""'';
        };
    };

    programs.bash = {
        enable = true;
        enableCompletion = true;
        historySize = 5000;
        historyFileSize = 5000;

        shellAliases = {
            la = lib.mkForce "eza -la";
            grep = "grep --color=auto";
            rm = "rm -i";
            sv = "sudoedit";
            ssh = "kitten ssh";
            t = "tmux";
            ta = "tmux new -A -s";
            h = "herdr";
            vim = "nvim";
            v = "nvim";
            fetch = "fastfetch";
        };

        initExtra = ''
            PS1="\[\033[38;2;150;189;219m\]\w\[\033[0m\] "

            # Open yazi with Ctrl-O
            bind '"\C-o":"y\C-m"'

            # Source noctalia shell completions
            if command -v noctalia >/dev/null 2>&1; then
                [ -f "$HOME/.config/noctalia/completion.sh" ] || \
                    mkdir -p "$HOME/.config/noctalia" && \
                    noctalia completions bash > "$HOME/.config/noctalia/completion.sh"
                source "$HOME/.config/noctalia/completion.sh"
            fi

            # llama.cpp helper
            if command -v llama >/dev/null 2>&1; then
                export LLAMA_ARG_MODELS_PRESET="$HOME/.config/llama.cpp/config.ini"
                llama-update() {
                    cd "$HOME/projects/llama.cpp/" || return
                    git pull
                    cmake --build build --target llama-app -j12
                }
            fi

            rustingstrata-qwen() {
                rustingstrata serve --model ~/models/llm/Qwen4-35B-A3B/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf \
                --mmproj ~/models/llm/Qwen4-35B-A3B/mmproj-BF16.gguf \
                --gpu --kv q8 --ctx 262144 --max-tokens 65536 --chunk 2048 \
                --temp 1 --top-p 0.95 --top-k 20 --min-p 0 --preserve-thinking --pretty
            }

            lumiverse() {
                "$HOME/projects/Lumiverse/start.sh"
            }
        '';
    };
}
