return {
    {
        "kylechui/nvim-surround",
        version = "^4.0.0",
        event = "VeryLazy",
        --     Old text                    Command         New text
        -- --------------------------------------------------------------------------------
        --     surr*ound_words             ysiw)           (surround_words)
        --     surr*ound_words             ysiw(           ( surround_words )
        --     *make strings               ys$"            "make strings"
        --     [delete ar*ound me!]        ds]             delete around me!
        --     remove <b>HTML t*ags</b>    dst             remove HTML tags
        --     'change quot*es'            cs'"            "change quotes"
        --     <b>or tag* types</b>        csth1<CR>       <h1>or tag types</h1>
        --     delete(functi*on calls)     dsf             function calls    },
    },

	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		opts = {
            preset = "helix",
        },
		keys = {
			{
				"<leader>?",
				function()
					require("which-key").show({ global = false })
				end,
				desc = "Buffer Local Keymaps (which-key)",
			},
		},
		config = function(_, opts)
			local wk = require("which-key")

			wk.setup(opts)

			wk.add({
				{ "<leader>f", group = "Find" },
				{ "<leader>t", group = "Toggles" },
				{ "<leader>l", group = "LSP" },
				{ "<leader>g", group = "Git" },
			})
		end,
	},

	{
		"catgoose/nvim-colorizer.lua",
		event = "BufReadPre",
		opts = {
			user_default_options = {
				names = false,
				mode = "background",
			},
		},
	},

    {
        "RedEye-Developers/starfall.nvim",
        cmd = { "StarfallStart", "StarfallStop", "StarfallToggle" },
        opts = {},
    },
}
