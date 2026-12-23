return {
  {
    "nvim-neotest/neotest",
    dependencies = {
      "nvim-neotest/nvim-nio",
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
      "V13Axel/neotest-pest",
      "marilari88/neotest-vitest",
    },
    keys = {
      { "<leader>tn", function() require("neotest").run.run() end, desc = "Test nearest" },
      { "<leader>tf", function() require("neotest").run.run(vim.fn.expand("%")) end, desc = "Test current file" },
      { "<leader>ts", function() require("neotest").summary.toggle() end, desc = "Test summary tree" },
      { "<leader>to", function() require("neotest").output.open({ enter = true }) end, desc = "Test output float" },
      { "<leader>tS", function() require("neotest").run.stop() end, desc = "Test stop" },

      { "<leader>tww", function() require("neotest").watch.toggle() end, desc = "Watch nearest test" },
      { "<leader>twf", function() require("neotest").watch.toggle(vim.fn.expand("%")) end, desc = "Watch current file" },
      { "<leader>tws", function() require("neotest").watch.stop() end, desc = "Watch stop nearest/file" },
      {
        "<leader>twx",
        function()
          local watch = require("neotest").watch
          for _, adapter_id in ipairs(watch.adapters()) do
            watch.stop({ adapter = adapter_id })
          end
        end,
        desc = "Watch stop all",
      },
    },
    config = function()
      local neotest = require("neotest")
      local php_bin = vim.fn.exepath("php")

      neotest.setup({
        watch = {
          enabled = true,
          symbol_queries = {
            php = [[
              ;query
              (function_definition name: (identifier) @symbol)
              (method_declaration name: (name) @symbol)
            ]],
            typescript = [[
              ;query
              (call_expression
                function: (identifier) @fn
                arguments: (arguments (string (string_fragment) @symbol))
                (#match? @fn "^(test|it|describe)$"))
            ]],
            javascript = [[
              ;query
              (call_expression
                function: (identifier) @fn
                arguments: (arguments (string (string_fragment) @symbol))
                (#match? @fn "^(test|it|describe)$"))
            ]],
          },
        },
        adapters = {
          require("neotest-pest")({
            pest_cmd = function()
              if php_bin ~= "" then
                return { php_bin, "vendor/bin/pest" }
              end
              return "vendor/bin/pest"
            end,
          }),
          require("neotest-vitest")({
            filter_dir = function(name)
              return name ~= "node_modules"
            end,
            vitestCommand = "npx vitest",
          }),
        },
      })
    end,
  },
}