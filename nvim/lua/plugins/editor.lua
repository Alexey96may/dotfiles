local blink_cycle_idx = 0
local blink_modes = {
  { label = "ALL", providers = nil },
  { label = "SNIPPETS", providers = { "snippets" } },
  { label = "PATH", providers = { "path" } },
  { label = "LSP", providers = { "lsp" } },
}

return {
  { "rafamadriz/friendly-snippets", lazy = true },
  {
    "saghen/blink.cmp",
    version = "*",
    event = "InsertEnter",
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
      keymap = {
        preset = "default",
        ["<C-f>"] = {
          function(cmp)
            blink_cycle_idx = (blink_cycle_idx % #blink_modes) + 1
            local mode = blink_modes[blink_cycle_idx]
            vim.notify("blink: " .. mode.label, vim.log.levels.INFO, { title = "blink.cmp" })
            cmp.hide()
            vim.schedule(function()
              if mode.providers then
                cmp.show({ providers = mode.providers })
              else
                cmp.show()
              end
            end)
          end,
        },
        ["<CR>"] = { "accept", "fallback" },
        ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
        ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      },
      completion = {
        accept = { auto_brackets = { enabled = true } },
        menu = {
          auto_show = true,
          draw = {
            columns = {
              { "kind_icon", gap = 1 },
              { "label", "label_description", gap = 1 },
              { "source_name", gap = 1 },
            },
          },
        },
      },
      snippets = { preset = "default" },
      sources = {
        default = { "lsp", "snippets", "path", "buffer" },
        providers = {
          lsp = { name = "LSP", score_offset = 10 },
          snippets = { name = "Snip", score_offset = 5 },
          path = { name = "Path" },
          buffer = { name = "Buf", score_offset = -5 },
        },
      },
    },
  },
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      local lint = require("lint")

      lint.linters_by_ft = {
        c = { "cppcheck" },
        javascript = { "eslint_d" },
        typescript = { "eslint_d" },
        vue = { "eslint_d" },
        php = { "phpstan" },
      }

      local augroup = vim.api.nvim_create_augroup("nvim_lint_autocheck", { clear = true })
      vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
        group = augroup,
        callback = function()
          lint.try_lint()
        end,
      })

      vim.keymap.set("n", "<leader>l", function()
        lint.try_lint()
      end, { desc = "Run linter" })
    end,
  },
  {
    "echasnovski/mini.surround",
    version = false,
    keys = {
      { "sa", desc = "Add surrounding" },
      { "sd", desc = "Delete surrounding" },
      { "sr", desc = "Replace surrounding" },
      { "sf", desc = "Find surrounding right" },
      { "sF", desc = "Find surrounding left" },
      { "sh", desc = "Highlight surrounding" },
    },
    opts = {
      mappings = {
        add = "sa",
        delete = "sd",
        find = "sf",
        find_left = "sF",
        highlight = "sh",
        replace = "sr",
        update_n_lines = "sn",
      },
    },
  },
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = { modes = { search = { enabled = false } } },
    keys = {
      { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash jump" },
      { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash treesitter" },
    },
  },
  {
    "nvim-telescope/telescope.nvim",
    cmd = "Telescope",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "Find files" },
      { "<leader>fg", "<cmd>Telescope live_grep<cr>", desc = "Grep in project" },
      { "<leader>fb", "<cmd>Telescope buffers<cr>", desc = "Buffers" },
      { "<leader>fd", "<cmd>Telescope diagnostics<cr>", desc = "Diagnostics" },
    },
  },
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = { check_ts = true },
  },
  {
    "windwp/nvim-ts-autotag",
    ft = { "html", "xml", "vue", "javascriptreact", "typescriptreact" },
    opts = {
      opts = { enable_close = true, enable_rename = true, enable_close_on_slash = true },
    },
  },
}
  
