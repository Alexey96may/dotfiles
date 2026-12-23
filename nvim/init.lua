vim.g.mapleader = " "
vim.g.maplocalleader = " "

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

vim.opt.termguicolors = true
vim.opt.number = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.completeopt = { "menu", "menuone", "noselect" }

vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.opt.foldlevel = 99
vim.opt.foldlevelstart = 99

vim.opt.spell = true
vim.opt.spelllang = { "en", "ru", "es", "fr" }

vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

vim.keymap.set("n", "<leader>tw", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  local out = vim.fn.system({ "trans", "-b", ":ru", word })
  if vim.v.shell_error ~= 0 then
    vim.notify("Ошибка trans:\n" .. vim.trim(out), vim.log.levels.ERROR)
    return
  end
  vim.notify(word .. " -> " .. vim.trim(out), vim.log.levels.INFO)
end, { desc = "Translate word auto->ru" })

vim.keymap.set("n", "<leader>tl", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  vim.ui.input({ prompt = "Pair (e.g. es:ru, el:ru, fr:en): ", default = "es:ru" }, function(pair)
    if not pair or pair == "" then return end
    vim.cmd("botright split | terminal trans " .. vim.fn.shellescape(pair) .. " " .. vim.fn.shellescape(word))
  end)
end, { desc = "Translate word with custom pair" })

vim.keymap.set("n", "<leader>tW", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  vim.cmd("botright split | terminal trans en:ru " .. vim.fn.shellescape(word))
end, { desc = "Translate word full (en->ru)" })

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

require("lazy").setup({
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
    "folke/which-key.nvim",
    event = "VeryLazy",
    dependencies = { "echasnovski/mini.icons" },
    opts = {
      delay = 300,
      icons = {
        mappings = true,
      },
      spec = {
        { "g", group = "goto / lsp" },
        { "<leader>d", group = "diagnostics" },
        { "<leader>g", group = "git" },
      },
    },
    keys = {
      {
        "<leader>?",
        function()
          require("which-key").show({ global = false })
        end,
        desc = "Buffer Local Keymaps (which-key)",
      },
    },
  },
  {
    "rafamadriz/friendly-snippets",
    lazy = true,
  },
  {
    "saghen/blink.cmp",
    version = "*",
    event = "InsertEnter",
    dependencies = {
      "rafamadriz/friendly-snippets",
    },
    opts = {
      keymap = {
        preset = "default",
        ["<CR>"] = { "accept", "fallback" },
        ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
        ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      },
      completion = {
        accept = {
          auto_brackets = { enabled = true },
        },
        menu = {
          auto_show = true,
          draw = {
            columns = {
              { "label", "label_description", gap = 1 },
              { "kind", "source_name", gap = 1 },
            },
          },
        },
      },
      snippets = {
        preset = "default",
      },
      sources = {
        default = { "lsp", "snippets", "path", "buffer" },
        providers = {
          lsp = {
            name = "LSP",
            score_offset = 10,
          },
          snippets = {
            name = "Snip",
            score_offset = 5,
          },
          path = {
            name = "Path",
          },
          buffer = {
            name = "Buf",
            score_offset = -5,
          },
        },
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "saghen/blink.cmp" },
    config = function()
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

      vim.lsp.config("ts_ls", {
        capabilities = capabilities,
        filetypes = { "typescript", "javascript", "javascriptreact", "typescriptreact", "vue" },
        init_options = {
          tsserver = {
            path = "/data/data/com.termux/files/home/lab/ts-lab/node_modules/typescript/lib/tsserver.js",
          },
          plugins = ts_plugins,
        },
      })
      vim.lsp.enable("ts_ls")

      if vim.lsp.config.vue_ls then
        vim.lsp.config("vue_ls", {
          capabilities = capabilities,
        })
        vim.lsp.enable("vue_ls")
      end

      vim.lsp.config("intelephense", {
        capabilities = capabilities,
        root_markers = { "artisan", "composer.json", ".git" },
        settings = {
          intelephense = {
            environment = {
              phpVersion = "8.4",
            },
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
    opts = {
      modes = {
        search = { enabled = false },
      },
    },
    keys = {
      { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash jump" },
      { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash treesitter" },
    },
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
    opts = {
      check_ts = true,
    },
  },
  {
    "windwp/nvim-ts-autotag",
    ft = { "html", "xml", "vue", "javascriptreact", "typescriptreact" },
    opts = {
      opts = {
        enable_close = true,
        enable_rename = true,
        enable_close_on_slash = true,
      },
    },
  },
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
        lualine_c = {
          { "filename", path = 1 },
        },
        lualine_x = {
          "diagnostics",
          "filetype",
        },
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
      update_focused_file = {
        enable = true,
        update_root = false,
      },
      renderer = {
        icons = {
          show = {
            file = true,
            folder = true,
            folder_arrow = true,
            git = true,
          },
        },
      },
      view = {
        width = 30,
      },
      actions = {
        open_file = {
          quit_on_open = true,
        },
      },
      filters = {
        dotfiles = false,
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    event = { "BufReadPost", "BufNewFile" },
    build = ":TSUpdate",
    config = function()
      local ok, configs = pcall(require, "nvim-treesitter.configs")
      if ok then
        configs.setup({
          ensure_installed = {
            "javascript",
            "typescript",
            "tsx",
            "vue",
            "php",
            "html",
            "css",
            "json",
            "lua",
          },
          highlight = {
            enable = true,
            additional_vim_regex_highlighting = false,
          },
          indent = {
            enable = true,
          },
        })
      end
    end,
  },
}, {
  checker = { enabled = false },
  change_detection = { enabled = false },
})

local sig_group = vim.api.nvim_create_augroup("AutoSignatureHelp", { clear = true })

vim.api.nvim_create_autocmd("TextChangedI", {
  group = sig_group,
  callback = function()
    local line = vim.api.nvim_get_current_line()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local prev_char = line:sub(col, col)
    if prev_char == "(" or prev_char == "," then
      vim.lsp.buf.signature_help()
    end
  end,
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = sig_group,
  callback = function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local cfg = vim.api.nvim_win_get_config(win)
      if cfg.relative ~= "" and vim.b[vim.api.nvim_win_get_buf(win)].lsp_floating_signature then
        pcall(vim.api.nvim_win_close, win, true)
      end
    end
  end,
})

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
    vim.keymap.set("n", "K", function()
      vim.lsp.buf.hover(hover_opts)
    end, vim.tbl_extend("force", opts, { desc = "LSP Hover Type/Docs" }))
    vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "LSP Rename" }))
    vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "LSP Code Action" }))
    vim.keymap.set("n", "gl", function()
      vim.diagnostic.open_float(hover_opts)
    end, vim.tbl_extend("force", opts, { desc = "LSP Line Diagnostics" }))
    vim.keymap.set("n", "[d", vim.diagnostic.goto_prev, vim.tbl_extend("force", opts, { desc = "Previous Diagnostic" }))
    vim.keymap.set("n", "]d", vim.diagnostic.goto_next, vim.tbl_extend("force", opts, { desc = "Next Diagnostic" }))

    vim.keymap.set({ "n", "i" }, "<C-f>", scroll_float(6), vim.tbl_extend("force", opts, { desc = "Scroll LSP float down" }))
    vim.keymap.set({ "n", "i" }, "<C-b>", scroll_float(-6), vim.tbl_extend("force", opts, { desc = "Scroll LSP float up" }))
  end,
})

vim.diagnostic.config({
  virtual_text = {
    spacing = 2,
    prefix = "●",
  },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = "E",
      [vim.diagnostic.severity.WARN] = "W",
      [vim.diagnostic.severity.INFO] = "I",
      [vim.diagnostic.severity.HINT] = "H",
    },
  },
  underline = true,
  update_in_insert = false,
  severity_sort = true,
  float = {
    border = "rounded",
    source = "if_many",
  },
})

local function find_prettier()
  local bin = vim.fn.exepath("prettier")
  if bin == "" and vim.fn.filereadable("node_modules/.bin/prettier") == 1 then
    bin = vim.fn.fnamemodify("node_modules/.bin/prettier", ":p")
  end
  return bin
end

vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = { "*.js", "*.ts", "*.vue", "*.json", "*.css", "*.html" },
  callback = function(args)
    local file = vim.api.nvim_buf_get_name(args.buf)
    if file == "" then return end

    local bin = find_prettier()
    if bin == "" then return end

    local lines = vim.api.nvim_buf_get_lines(args.buf, 0, -1, false)
    local input = table.concat(lines, "\n") .. "\n"
    local out = vim.fn.system({ bin, "--stdin-filepath", file }, input)

    if vim.v.shell_error ~= 0 then
      vim.notify("Prettier error:\n" .. out, vim.log.levels.ERROR)
      return
    end

    local formatted = vim.split(out, "\n", { plain = true })
    if formatted[#formatted] == "" then
      table.remove(formatted, #formatted)
    end

    local view = vim.fn.winsaveview()
    vim.api.nvim_buf_set_lines(args.buf, 0, -1, false, formatted)
    vim.fn.winrestview(view)
  end,
})

vim.api.nvim_create_user_command("Format", function()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("Сначала сохрани файл с именем", vim.log.levels.WARN)
    return
  end

  local bin = find_prettier()
  if bin == "" then
    vim.notify("Prettier не найден (ни в PATH, ни в node_modules/.bin)", vim.log.levels.WARN)
    return
  end

  local view = vim.fn.winsaveview()
  vim.cmd("write")

  local out = vim.fn.system({ bin, "--write", file })
  if vim.v.shell_error ~= 0 then
    vim.notify("Ошибка Prettier:\n" .. out, vim.log.levels.ERROR)
    return
  end

  vim.cmd("edit!")
  vim.fn.winrestview(view)
end, { desc = "Format current file with Prettier" })

