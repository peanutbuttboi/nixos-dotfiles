return {
    {
        "AvengeMedia/base46",
        lazy = false,
        priority = 10000,
        config = function()
            vim.cmd.colorscheme("base46-jellybeans")

            vim.api.nvim_set_hl(0, "Normal", { bg = "#111111", })
            vim.api.nvim_set_hl(0, "NormalNC", { bg = "#111111", })
            vim.api.nvim_set_hl(0, "Pmenu", { bg = "#111111", })
            vim.api.nvim_set_hl(0, "SnacksIndentScope", { fg = "#8197BF", })
        end
    },

    {
        "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {
            theme = "base46-jellybeans",
            options = {
                section_separators = "",
                component_separators = " ",
            },
            sections = {
                lualine_a = {"mode"},
                lualine_b = {
                    {
                        "filename",
                        icons_enabled = true,
                        icon = "󰈔",
                    },
                },
                lualine_c = {"branch", "diff", "diagnostics"},
                lualine_x = {"lsp_status", "filetype"},
                lualine_y = {"location"},
                lualine_z = {"progress"}
            },
        },
    },
}
