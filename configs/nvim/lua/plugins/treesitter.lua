return {
    {
        "nvim-treesitter/nvim-treesitter",
        lazy = false,
        build = ":TSUpdate",
        config = function()
            local langs = {
                "vim",
                "vimdoc",
                "lua",
                "bash",
                "json",
                "c",
                "cpp",
                "rust",
            }

            require("nvim-treesitter").install(langs)

            vim.api.nvim_create_autocmd("FileType", {
                pattern = langs,
                callback = function()
                    vim.treesitter.start()
                end,
            })
        end,
    }
}
