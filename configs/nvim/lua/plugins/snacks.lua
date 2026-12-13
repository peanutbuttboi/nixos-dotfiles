return {
	{
		"folke/snacks.nvim",
        priority = 1000,
        lazy = false,
		opts = {
			picker = {},
            image = {},
            terminal = {
                win = {
                    keys = {
                        term_normal = {
                            "<esc>",
                            "<C-\\><C-n>",
                            mode = "t",
                            desc = "Exit terminal mode",
                        },
                    },
                }
            },
            indent = {
                indent = {
                    char = "▏",
                },
                scope = {
                    char = "▏",
                    underline = true,
                },
            },
		},
		keys = {
            -- find
			{ "<leader>ff", function() require("snacks").picker.files() end, desc = "Find files" },
			{ "<leader>fg", function() require("snacks").picker.grep() end, desc = "Live grep" },
			{ "<leader>fb", function() require("snacks").picker.buffers() end, desc = "Buffers" },
			{ "<leader>fh", function() require("snacks").picker.help() end, desc = "Help tags" },
			{ "<leader>fr", function() require("snacks").picker.recent() end, desc = "Recent files" },
			{ "<leader>fl", function() require("snacks").picker.lines() end, desc = "Search lines" },
			{ "<leader>fc", function() require("snacks").picker.files({cwd = vim.fn.stdpath('config')}) end, desc = "Open config" },
			-- git
            { "<leader>gb", function() require("snacks").picker.git_branches() end, desc = "Git Branches" },
            { "<leader>gl", function() require("snacks").picker.git_log() end, desc = "Git Log" },
            { "<leader>gL", function() require("snacks").picker.git_log_line() end, desc = "Git Log Line" },
            { "<leader>gs", function() require("snacks").picker.git_status() end, desc = "Git Status" },
            { "<leader>gS", function() require("snacks").picker.git_stash() end, desc = "Git Stash" },
            { "<leader>gd", function() require("snacks").picker.git_diff() end, desc = "Git Diff (Hunks)" },
            { "<leader>gf", function() require("snacks").picker.git_log_file() end, desc = "Git Log File" },
            -- gh
            { "<leader>gi", function() require("snacks").picker.gh_issue() end, desc = "GitHub Issues (open)" },
            { "<leader>gI", function() require("snacks").picker.gh_issue({ state = "all" }) end, desc = "GitHub Issues (all)" },
            { "<leader>gp", function() require("snacks").picker.gh_pr() end, desc = "GitHub Pull Requests (open)" },
            { "<leader>gP", function() require("snacks").picker.gh_pr({ state = "all" }) end, desc = "GitHub Pull Requests (all)" },
		},
	},
}
