return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      signs = {
        add = { text = "+" },
        change = { text = "~" },
        delete = { text = "_" },
        topdelete = { text = "‾" },
        changedelete = { text = "~" },
      },
      on_attach = function(bufnr)
        local gs = package.loaded.gitsigns
        local function map(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
        end

        map("n", "]h", gs.next_hunk, "Git next hunk")
        map("n", "[h", gs.prev_hunk, "Git prev hunk")
        map("n", "<leader>gp", gs.preview_hunk, "Git preview hunk")
        map("n", "<leader>gb", gs.blame_line, "Git blame line")
        map("n", "<leader>gr", gs.reset_hunk, "Git reset hunk")
      end,
    },
  },
}
