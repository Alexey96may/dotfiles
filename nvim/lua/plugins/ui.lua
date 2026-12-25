return {
  {
    "echasnovski/mini.icons",
    lazy = false,
    priority = 900,
    opts = {},
    config = function(_, opts)
      local icons = require("mini.icons")
      icons.setup(opts)
      icons.mock_nvim_web_devicons()
    end,
  },
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("tokyonight-night")
    end,
  },
  {
      "folke/which-key.nvim",
      event = "VeryLazy",
      dependencies = { "echasnovski/mini.icons" },
      opts = {
        delay = 300,
        icons = { mappings = true },
        spec = {
          { "<leader>?", desc = "Local Keymaps (which-key)", icon = { icon = vim.fn.nr2char(0xf02d6), color = "cyan" } },
          { "<leader>e", desc = "Toggle file tree",      icon = { icon = vim.fn.nr2char(0xf024b), color = "blue" } },
          { "g",          group = "goto / lsp",          icon = { icon = vim.fn.nr2char(0xf0318), color = "blue" } },
          { "<leader>d",  group = "debug / diagnostics", icon = { icon = vim.fn.nr2char(0xf00e4), color = "red" } },
          { "<leader>f",  group = "buffer",              icon = { icon = vim.fn.nr2char(0xf0214), color = "green" } },
          { "<leader>g",  group = "git",                 icon = { icon = vim.fn.nr2char(0xf02a2), color = "orange" } },
          { "<leader>t",  group = "tests",               icon = { icon = vim.fn.nr2char(0xf0668), color = "yellow" } },
          { "<leader>c",  group = "C / C++",             icon = { icon = vim.fn.nr2char(0xf0671), color = "cyan" } },
          { "<leader>r",  group = "refactor / lsp",      icon = { icon = vim.fn.nr2char(0xf0456), color = "yellow" } },
          { "<leader>ra", desc = "LSP Code Action",      icon = { icon = vim.fn.nr2char(0xf0456), color = "yellow" } },
          { "<leader>rr", desc = "LSP Rename",           icon = { icon = vim.fn.nr2char(0xf02bf), color = "blue" } },
          { "<leader>tw", group = "test watch",          icon = { icon = vim.fn.nr2char(0xf0453), color = "yellow" } },
          { "<leader>z",  group = "translate",           icon = { icon = vim.fn.nr2char(0xf05ca), color = "purple" } },
          { "<leader>l",  desc = "linter: run manually", icon = { icon = vim.fn.nr2char(0xf02a9), color = "orange" } },
        },
      },
      keys = {
        {
          "<leader>?",
          function() require("which-key").show({ global = false }) end,
          desc = "Buffer Local Keymaps (which-key)",
        },
      },
    },
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    dependencies = { "echasnovski/mini.icons" },
    opts = {
      options = {
        theme = "tokyonight",
        globalstatus = true,
        section_separators = "",
        component_separators = "|",
      },
      sections = {
        lualine_c = { { "filename", path = 1 } },
        lualine_x = { "diagnostics", "filetype" },
      },
    },
  },
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "echasnovski/mini.icons" },
    keys = {
      { "<leader>e", "<cmd>NvimTreeToggle<cr>", desc = "Toggle file tree" },
    },
    opts = {
      sync_root_with_cwd = true,
      respect_buf_cwd = true,
      update_focused_file = { enable = true, update_root = false },
      renderer = {
        icons = {
          show = { file = true, folder = true, folder_arrow = true, git = true },
        },
      },
      view = { width = 30 },
      actions = { open_file = { quit_on_open = true } },
      filters = { dotfiles = false },
    },
  },
}
