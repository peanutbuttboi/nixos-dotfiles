return {
	{
		"williamboman/mason.nvim",
		opts = {},
	},

	{
		"williamboman/mason-lspconfig.nvim",
		dependencies = {
			"williamboman/mason.nvim",
			"neovim/nvim-lspconfig",
		},
		opts = {
			ensure_installed = {
				-- "rust_analyzer",
				"clangd",
				"lua_ls",
			},
		},
	},

	{
		"neovim/nvim-lspconfig",
		config = function()
			vim.diagnostic.config({
				virtual_text = false,
				severity_sort = true,
				float = {
					style = "minimal",
					border = "rounded",
					source = "if_many",
					header = "",
					prefix = "",
				},
				signs = {
					text = {
						[vim.diagnostic.severity.ERROR] = "✘",
						[vim.diagnostic.severity.WARN] = "▲",
						[vim.diagnostic.severity.HINT] = "⚑",
						[vim.diagnostic.severity.INFO] = "»",
					},
				},
			})

			local orig = vim.lsp.util.open_floating_preview
			---@diagnostic disable-next-line: duplicate-set-field
			function vim.lsp.util.open_floating_preview(contents, syntax, opts, ...)
				opts = opts or {}
				opts.border = opts.border or "rounded"
				opts.max_width = opts.max_width or 80
				opts.max_height = opts.max_height or 24
				opts.wrap = opts.wrap ~= false
				return orig(contents, syntax, opts, ...)
			end

			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("my.lsp", {}),
				callback = function(args)
					local client = assert(vim.lsp.get_client_by_id(args.data.client_id))
					local bufnr = args.buf
					local function map(mode, l, r, opts)
						opts = opts or {}
						opts.buffer = bufnr
						vim.keymap.set(mode, l, r, opts)
					end

					map("n", "K", vim.lsp.buf.hover, { desc = "hover actions" })
					map("n", "<leader>ld", vim.lsp.buf.definition, { desc = "jump to definition" })
					map("n", "<leader>lD", vim.lsp.buf.declaration, { desc = "jump to declaration" })
					map("n", "<leader>li", vim.lsp.buf.implementation, { desc = "jump to implementation" })
					map("n", "<leader>lo", vim.lsp.buf.type_definition, { desc = "jump to type definition" })
					map("n", "<leader>lr", vim.lsp.buf.references, { desc = "show references" })
					map("n", "<leader>ls", vim.lsp.buf.signature_help, { desc = "signature help" })
					map("n", "<leader>ll", vim.diagnostic.open_float, { desc = "show diagnostics" })
					map("n", "<leader>ln", vim.lsp.buf.rename, { desc = "rename" })
					map("n", "<leader>la", vim.lsp.buf.code_action, { desc = "code action" })
					map({ "n", "x" }, "<leader>lf", function()
						vim.lsp.buf.format({ async = true })
					end, { desc = "format buffer" })

                    -- Rust keybinds
                    if client and client.name == "rust-analyzer" then
                        map("n", "K", function() vim.cmd.RustLsp({ "hover", "actions" }) end, { desc = "rust hover actions" } )
                        map("n", "<leader>la", function() vim.cmd.RustLsp("codeAction") end, { desc = "rust code action" })
                        map("n", "<leader>lR", function() vim.cmd.RustLsp("runnables") end, { desc = "rust runnables" })
                        -- map("n", "<leader>lg", function() vim.cmd.RustLsp("debuggables") end, { desc = "rust debuggables" })
                    end

					if client:supports_method("textDocument/documentHighlight") then
						local highlight_augroup = vim.api.nvim_create_augroup("my.lsp.highlight", { clear = false })
						vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
							buffer = bufnr,
							group = highlight_augroup,
							callback = vim.lsp.buf.document_highlight,
						})
						vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
							buffer = bufnr,
							group = highlight_augroup,
							callback = vim.lsp.buf.clear_references,
						})
					end
				end,
			})

			-- local capabilities = require("cmp_nvim_lsp").default_capabilities()
            local capabilities = require('blink.cmp').get_lsp_capabilities()

			-- clangd (C/C++)
			vim.lsp.config("clangd", {
				capabilities = capabilities,
			})

			-- lua + neovim env
			vim.lsp.config("lua_ls", {
				capabilities = capabilities,
				settings = {
					Lua = {
						runtime = { version = "LuaJIT" },

						diagnostics = {
							globals = { "vim" },
						},

						workspace = {
							checkThirdParty = false,
							library = {
								vim.env.VIMRUNTIME,
								vim.fn.stdpath("config"),
							},
						},

						telemetry = { enable = false },
					},
				},
			})

			vim.lsp.enable({
				"clangd",
				"lua_ls",
			})
		end,
	},

	{
        -- Rust
		"mrcjkb/rustaceanvim",
		version = "^9",
		lazy = false,
        init = function()
            vim.g.rustaceanvim = {
                server = {
                    default_settings = {
                        ["rust-analyzer"] = {
                            cargo = { allFeatures = true },
                            check = { command = "clippy" },
                			formatting = { command = { "rustfmt" } },
                        },
                    },
                },
            }
        end,
	},
}
