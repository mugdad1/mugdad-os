-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Adapted from zaneyos' nixvim/nvf keymaps.
local map = vim.keymap.set

map("i", "jk", "<Esc>", { desc = "Exit insert mode" })

for _, mode in ipairs({ "n", "i", "v" }) do
  map(mode, "<F1>", "<Nop>", { desc = "Disable accidental F1 help" })
end

map("n", "<leader>dj", vim.diagnostic.goto_next, { desc = "Go to next diagnostic" })
map("n", "<leader>dk", vim.diagnostic.goto_prev, { desc = "Go to previous diagnostic" })
map("n", "<leader>dl", vim.diagnostic.open_float, { desc = "Show diagnostic details" })
map("n", "<leader>dt", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Toggle diagnostics list" })
