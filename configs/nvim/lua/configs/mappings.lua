local map = vim.keymap.set
vim.g.mapleader = " "

map("i", "<C-b>", "<ESC>^i", { desc = "move beginning of line" })
map("i", "<C-e>", "<End>", { desc = "move end of line" })
map("i", "<C-h>", "<Left>", { desc = "move left" })
map("i", "<C-l>", "<Right>", { desc = "move right" })
map("i", "<C-j>", "<Down>", { desc = "move down" })
map("i", "<C-k>", "<Up>", { desc = "move up" })

map("n", "<C-h>", "<C-w>h", { desc = "switch window left" })
map("n", "<C-l>", "<C-w>l", { desc = "switch window right" })
map("n", "<C-j>", "<C-w>j", { desc = "switch window down" })
map("n", "<C-k>", "<C-w>k", { desc = "switch window up" })

map("n", "<Esc>", "<cmd>noh<CR>", { desc = "general clear highlights" })

map("n", "<C-s>", "<cmd>w<CR>", { desc = "general save file" })
map("n", "<C-c>", "<cmd>%y+<CR>", { desc = "general copy whole file" })

-- toggles
map("n", "<leader>tn", "<cmd>set nu!<CR>", { desc = "toggle line number" })
map("n", "<leader>tr", "<cmd>set rnu!<CR>", { desc = "toggle relative number" })
map("n", "<leader>ts", "<cmd>StarfallToggle<CR>", { desc = "toggle starfall" })

-- comment
map("n", "<leader>/", "gcc", { desc = "toggle comment", remap = true })
map("v", "<leader>/", "gc", { desc = "toggle comment", remap = true })

-- buffer
map("n", "<Tab>", "<cmd>bnext<CR>", { desc = "next buffer" })
map("n", "<S-Tab>", "<cmd>bprevious<CR>", { desc = "previous buffer" })
map("n", "<leader>x", "<cmd>bdelete<CR>", { desc = "delete buffer" })

-- dir
map("n", "<leader>E", "<cmd>Oil<CR>", { desc = "open oil" })
map("n", "<leader>e", "<cmd>NvimTreeToggle<CR>", { desc = "nvimtree toggle" })
map("n", "<C-n>", "<cmd>NvimTreeToggle<CR>", { desc = "nvimtree toggle" })

-- terminal
map("t", "<ESC>", "<C-\\><C-N>", { desc = "terminal escape terminal mode" })
map("t", "<C-g>", "<C-\\><C-N>", { desc = "terminal escape terminal mode" })

map("n", "<leader>-", function() require("snacks").terminal.toggle(nil, { count = 1, win = { position = "bottom", height = 0.35 } }) end, { desc = "terminal horizontal" })
map("n", "<leader>h", function() require("snacks").terminal.toggle(nil, { count = 1, win = { position = "bottom", height = 0.35 } }) end, { desc = "terminal horizontal" })
map("n", "<leader>\\", function() require("snacks").terminal.toggle(nil, { count = 2, win = { position = "right", width = 0.35 } }) end, { desc = "terminal vertical" })
map("n", "<leader>v", function() require("snacks").terminal.toggle(nil, { count = 2, win = { position = "right", width = 0.35 } }) end, { desc = "terminal vertical" })
map("n", "<leader>=", function() require("snacks").terminal.toggle(nil, { count = 3, win = { position = "float", width = 0.60, height = 0.60, border = "rounded" } }) end, { desc = "terminal floating" })
map("n", "<leader>i", function() require("snacks").terminal.toggle(nil, { count = 3, win = { position = "float", width = 0.60, height = 0.60, border = "rounded" } }) end, { desc = "terminal floating" })
