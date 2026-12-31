-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Adapted from zaneyos' nixvim/nvf editor options.
local opt = vim.opt

opt.number = true
opt.relativenumber = false
opt.updatetime = 200
opt.clipboard = "unnamedplus"
opt.spell = true
opt.spelllang = { "en" }
opt.cursorline = true
opt.signcolumn = "yes"
opt.scrolloff = 8
