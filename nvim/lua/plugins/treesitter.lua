return {
  {
    "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    build = ":TSUpdate",
    config = function()
      local ok, configs = pcall(require, "nvim-treesitter.configs")
      if ok then
        configs.setup({
          ensure_installed = {
            "javascript", "typescript", "tsx", "vue", "php",
            "html", "css", "json", "lua", "c", "cpp", "bash", "sql", "markdown", "blade"
          },
          highlight = { enable = true, additional_vim_regex_highlighting = false },
          indent = { enable = true },
        })
      end
    end,
  },
}
