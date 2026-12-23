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

      local function is_vitest_file(file_path)
        if type(file_path) ~= "string" or file_path:find("node_modules", 1, true) then
          return false
        end
        local matched = false
        for _, suffix in ipairs({
          ".test.ts",
          ".spec.ts",
          ".test.tsx",
          ".spec.tsx",
          ".test.js",
          ".spec.js",
          ".test.jsx",
          ".spec.jsx",
        }) do
          if vim.endswith(file_path, suffix) then
            matched = true
            break
          end
        end
        if not matched then
          return false
        end
        local root = vim.fs.root(file_path, {
          "vitest.config.ts",
          "vitest.config.mts",
          "vitest.config.js",
          "vitest.config.mjs",
          "package.json",
          ".git",
        })
        if not root then
          return false
        end
        if vim.fn.isdirectory(root .. "/node_modules/vitest") == 1 then
          return true
        end
        local pkg_path = root .. "/package.json"
        if vim.fn.filereadable(pkg_path) == 1 then
          local ok, pkg = pcall(vim.json.decode, table.concat(vim.fn.readfile(pkg_path), "\n"))
          if ok and type(pkg) == "table" then
            for _, section in ipairs({ "dependencies", "devDependencies" }) do
              local deps = pkg[section]
              if type(deps) == "table" and (deps.vitest or deps["@vitest/ui"] or deps["@vitest/coverage-v8"]) then
                return true
              end
            end
          end
        end
        return false
      end

      local pest_adapter = require("neotest-pest")({
        pest_cmd = function()
          return "vendor/bin/pest"
        end,
      })

      local vitest_adapter = require("neotest-vitest")({
        filter_dir = function(name)
          return name ~= "node_modules"
        end,
        vitestCommand = "npx vitest",
      })
      vitest_adapter.is_test_file = is_vitest_file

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
          pest_adapter,
          vitest_adapter,
        },
      })
    end,
  },
}

