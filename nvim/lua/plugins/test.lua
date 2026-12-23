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

      for _, adapter in ipairs(require("neotest.config").adapters) do
        if adapter.name == "neotest-vitest" then
          local orig_is_test = adapter.is_test_file
          adapter.is_test_file = function(file_path)
            local ok, res = pcall(orig_is_test, file_path)
            if ok and res then
              return true
            end
            if type(file_path) ~= "string" or not file_path:match("%.(test|spec)%.[jt]sx?$") then
              return false
            end
            local root = vim.fs.root(file_path, { "package.json", "vitest.config.ts", "vitest.config.js", ".git" })
            if not root then
              return false
            end
            if vim.fn.isdirectory(root .. "/node_modules/vitest") == 1 then
              return true
            end
            local pkg_path = root .. "/package.json"
            if vim.fn.filereadable(pkg_path) == 1 then
              local lines = vim.fn.readfile(pkg_path)
              local dok, pkg = pcall(vim.json.decode, table.concat(lines, "\n"))
              if dok and type(pkg) == "table" then
                for _, section in ipairs({ "dependencies", "devDependencies" }) do
                  if type(pkg[section]) == "table" and pkg[section].vitest then
                    return true
                  end
                end
              end
            end
            return false
          end
        end
      end
    end,
  },
}