local function get_vue_plugin_path()
  local prefix = vim.env.PREFIX or "/data/data/com.termux/files/usr"
  local candidates = {
    prefix .. "/lib/node_modules/@vue/language-server/node_modules/@vue/typescript-plugin",
    "/usr/lib/node_modules/@vue/language-server/node_modules/@vue/typescript-plugin",
    "/usr/local/lib/node_modules/@vue/language-server/node_modules/@vue/typescript-plugin",
  }
  for _, path in ipairs(candidates) do
    if vim.fn.isdirectory(path) == 1 then
      return path
    end
  end
  return nil
end

local function find_tsserver()
  local root = vim.fs.root(0, { "tsconfig.json", "jsconfig.json", "package.json", ".git" }) or vim.fn.getcwd()
  local prefix = vim.env.PREFIX or "/data/data/com.termux/files/usr"
  local candidates = {
    root .. "/node_modules/typescript/lib/tsserver.js",
    root .. "/../node_modules/typescript/lib/tsserver.js",
    prefix .. "/lib/node_modules/typescript/lib/tsserver.js",
    "/usr/lib/node_modules/typescript/lib/tsserver.js",
    "/usr/local/lib/node_modules/typescript/lib/tsserver.js",
  }
  for _, path in ipairs(candidates) do
    if vim.fn.filereadable(path) == 1 then
      return path
    end
  end
  return nil
end

local function scroll_float(delta)
  return function()
    local cur = vim.api.nvim_get_current_win()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if win ~= cur then
        local cfg = vim.api.nvim_win_get_config(win)
        if cfg.relative ~= "" then
          vim.api.nvim_win_call(win, function()
            local line = vim.fn.line(".") + delta
            line = math.max(1, math.min(line, vim.fn.line("$")))
            vim.api.nvim_win_set_cursor(win, { line, 0 })
          end)
          return
        end
      end
    end
  end
end

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "saghen/blink.cmp" },
    config = function()
      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(ev)
          local opts = { buffer = ev.buf, silent = true }
          local hover_opts = {
            border = "rounded",
            max_width = math.min(80, math.floor(vim.o.columns * 0.9)),
            max_height = math.min(24, math.floor(vim.o.lines * 0.6)),
          }

          vim.keymap.set("n", "<C-k>", vim.lsp.buf.signature_help, vim.tbl_extend("force", opts, { desc = "LSP Signature Help" }))
          vim.keymap.set("n", "gd", vim.lsp.buf.definition, vim.tbl_extend("force", opts, { desc = "LSP Go to Definition" }))
          vim.keymap.set("n", "gr", vim.lsp.buf.references, vim.tbl_extend("force", opts, { desc = "LSP References" }))
          vim.keymap.set("n", "K", function() vim.lsp.buf.hover(hover_opts) end, vim.tbl_extend("force", opts, { desc = "LSP Hover Type/Docs" }))
          vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "LSP Rename" }))
          vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "LSP Code Action" }))
          vim.keymap.set("n", "gl", function() vim.diagnostic.open_float(hover_opts) end, vim.tbl_extend("force", opts, { desc = "LSP Line Diagnostics" }))
          vim.keymap.set("n", "[d", vim.diagnostic.goto_prev, vim.tbl_extend("force", opts, { desc = "Previous Diagnostic" }))
          vim.keymap.set("n", "]d", vim.diagnostic.goto_next, vim.tbl_extend("force", opts, { desc = "Next Diagnostic" }))

          vim.keymap.set({ "n", "i" }, "<C-f>", scroll_float(6), vim.tbl_extend("force", opts, { desc = "Scroll LSP float down" }))
          vim.keymap.set({ "n", "i" }, "<C-b>", scroll_float(-6), vim.tbl_extend("force", opts, { desc = "Scroll LSP float up" }))

          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client.name == "tailwindcss" and vim.lsp.document_color then
            pcall(vim.lsp.document_color.enable, true, { bufnr = ev.buf, client_id = client.id }, { style = "virtual" })
          end
        end,
      })

      local capabilities = vim.lsp.protocol.make_client_capabilities()
      local ok_blink, blink = pcall(require, "blink.cmp")
      if ok_blink then
        capabilities = blink.get_lsp_capabilities(capabilities)
      end

      local vue_plugin_path = get_vue_plugin_path()
      local ts_plugins = {}
      if vue_plugin_path then
        table.insert(ts_plugins, {
          name = "@vue/typescript-plugin",
          location = vue_plugin_path,
          languages = { "vue" },
        })
      end

      local ts_init_options = { plugins = ts_plugins }
      local tsserver_path = find_tsserver()
      if tsserver_path then
        ts_init_options.tsserver = { path = tsserver_path }
      end

      vim.lsp.config("ts_ls", {
        capabilities = capabilities,
        filetypes = { "typescript", "javascript", "javascriptreact", "typescriptreact", "vue" },
        init_options = ts_init_options,
      })
      vim.lsp.enable("ts_ls")

      if vim.lsp.config.vue_ls then
        vim.lsp.config("vue_ls", { capabilities = capabilities })
        vim.lsp.enable("vue_ls")
      end

      vim.lsp.config("intelephense", {
        capabilities = capabilities,
        root_markers = { "artisan", "composer.json", ".git" },
        settings = {
          intelephense = {
            stubs = {
              "apache", "bcmath", "bz2", "calendar", "Core", "curl", "date", "dom",
              "exif", "fileinfo", "filter", "gd", "gettext", "hash", "iconv", "intl",
              "json", "libxml", "mbstring", "mysqli", "openssl", "pcre", "PDO",
              "pdo_mysql", "pdo_sqlite", "Phar", "readline", "Reflection", "session",
              "SimpleXML", "sodium", "SPL", "sqlite3", "standard", "tokenizer", "xml",
              "xmlreader", "xmlwriter", "zip", "zlib",
              "wordpress", "woocommerce",
            },
            environment = { phpVersion = "8.5" },
            files = {
              maxSize = 5000000,
              exclude = {
                "**/vendor/**/_ide_helper*.php",
                "**/storage/framework/**",
                "**/node_modules/**",
                "**/public/build/**",
              },
            },
          },
        },
      })
      vim.lsp.enable("intelephense")

      vim.lsp.config("clangd", {
        capabilities = capabilities,
        cmd = { "clangd", "--background-index", "--clang-tidy" },
      })
      vim.lsp.enable("clangd")

      vim.lsp.config("tailwindcss", {
        capabilities = capabilities,
        filetypes = {
          "html",
          "css",
          "scss",
          "javascript",
          "javascriptreact",
          "typescript",
          "typescriptreact",
          "vue",
          "blade",
        },
        settings = {
          tailwindCSS = {
            includeLanguages = {
              blade = "html",
            },
            experimental = {
              classRegex = {
                { "cva\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
                { "cx\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                { "cn\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
              },
            },
          },
        },
      })
      vim.lsp.enable("tailwindcss")
    end,
  },
}

