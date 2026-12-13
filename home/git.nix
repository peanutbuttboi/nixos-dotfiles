{ ... }:

{
    programs.git = {
        enable = true;

        settings = {
            user = {
                name = "peanutbuttboi";
                email = "butterpin@protonmail.com";
            };
            core.editor = "nvim";
            init.defaultBranch = "main";
            alias = {
                co = "checkout";
                cm = "commit";
                br = "branch";
                st = "status";
                last = "log -1 HEAD";
            };
        };
    };

    programs.gh = {
        enable = true;

        settings = {
            version = 1;
            git_protocol = "https";
            prompt = "enabled";
            prefer_editor_prompt = "disabled";
            color_labels = "enabled";
            accessible_colors = "disabled";
            accessible_prompter = "disabled";
            spinner = "enabled";
            aliases = {
                co = "pr checkout";
            };
        };
    };
}
