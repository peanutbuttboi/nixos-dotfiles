return {
	-- {
	-- 	"hrsh7th/nvim-cmp",
	-- 	dependencies = {
	-- 		"hrsh7th/cmp-nvim-lsp",
	-- 		"hrsh7th/cmp-buffer",
	-- 		"hrsh7th/cmp-path",
	-- 		"hrsh7th/cmp-cmdline",
	--
	-- 		"L3MON4D3/LuaSnip",
	-- 		"saadparwaiz1/cmp_luasnip",
	-- 		"rafamadriz/friendly-snippets",
	--
	--            "onsails/lspkind.nvim",
	-- 	},
	-- 	config = function()
	-- 		local cmp = require("cmp")
	-- 		local luasnip = require("luasnip")
	--            local lspkind = require("lspkind")
	--
	--
	-- 		require("luasnip.loaders.from_vscode").lazy_load()
	--
	-- 		cmp.setup({
	--                formatting = {
	--                    format = lspkind.cmp_format({
	--                        mode = "symbol_text",
	--                        maxwidth = 50,
	--                    }),
	--                },
	--
	-- 			window = {
	-- 				completion = {
	-- 					border = "rounded",
	-- 				},
	-- 				documentation = {
	-- 					border = "rounded",
	-- 				},
	-- 			},
	--
	-- 			snippet = {
	-- 				expand = function(args)
	-- 					luasnip.lsp_expand(args.body)
	-- 				end,
	-- 			},
	--
	-- 			sources = {
	-- 				{ name = "nvim_lsp" },
	-- 				{ name = "luasnip" },
	-- 				{ name = "buffer" },
	-- 				{ name = "path" },
	-- 			},
	--
	-- 			mapping = cmp.mapping.preset.insert({
	-- 				["<C-Space>"] = cmp.mapping.complete(),
	-- 				["<CR>"] = cmp.mapping.confirm({ select = true }),
	-- 				["<Tab>"] = cmp.mapping.select_next_item(),
	-- 				["<S-Tab>"] = cmp.mapping.select_prev_item(),
	-- 			}),
	-- 		})
	--
	-- 		-- Command-line completion
	-- 		cmp.setup.cmdline(":", {
	-- 			mapping = cmp.mapping.preset.cmdline(),
	-- 			sources = {
	-- 				{ name = "path" },
	-- 				{ name = "cmdline" },
	-- 			},
	-- 		})
	--
	-- 		-- Search completion
	-- 		cmp.setup.cmdline({ "/", "?" }, {
	-- 			mapping = cmp.mapping.preset.cmdline(),
	-- 			sources = {
	-- 				{ name = "buffer" },
	-- 			},
	-- 		})
	-- 	end,
	-- },
	--
	-- {
	-- 	"windwp/nvim-autopairs",
	-- 	opts = {
	-- 		fast_wrap = {},
	-- 		disable_filetype = { "TelescopePrompt", "vim" },
	-- 	},
	-- 	config = function(_, opts)
	-- 		require("nvim-autopairs").setup(opts)
	--
	-- 		-- setup cmp for autopairs
	-- 		local cmp_autopairs = require("nvim-autopairs.completion.cmp")
	-- 		require("cmp").event:on("confirm_done", cmp_autopairs.on_confirm_done())
	-- 	end,
	-- },

	{
		"saghen/blink.cmp",
		-- optional: provides snippets for the snippet source
		dependencies = { "rafamadriz/friendly-snippets" },
		version = "1.*",
		opts = {
			keymap = { preset = "enter" },

			appearance = {
				nerd_font_variant = "mono",
			},

			completion = { documentation = { auto_show = false } },

			sources = {
				default = { "lsp", "path", "snippets", "buffer" },
			},

			fuzzy = { implementation = "prefer_rust_with_warning" },
		},
		opts_extend = { "sources.default" },
	},

    {
        'windwp/nvim-autopairs',
        event = "InsertEnter",
        config = true
        -- use opts = {} for passing setup options
        -- this is equivalent to setup({}) function
    },
}
