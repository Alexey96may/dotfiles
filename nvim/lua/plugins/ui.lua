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
          { "g", group = "goto / lsp" },
          { "<leader>d", group = "debug / diagnostics" },
          { "<leader>g", group = "git" },
          { "<leader>c", group = "C / C++" },
          {"<leader>f", group = "buffer" },
          { "<leader>t", group = "tests" },
          { "<leader>tw", group = "test watch" },
          { "<leader>z", group = "translate" },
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
