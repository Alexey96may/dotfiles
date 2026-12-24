# Neovim Configuration

Модульная конфигурация Neovim (0.13.0) для Termux и Linux: JS/TS, Vue 3, PHP/Laravel/WordPress, C/C++ (LLDB) и работа с тестами.

## Structure

```text
nvim/
├── init.lua
├── README.md
└── lua/
    ├── config/
    │   ├── autocmds.lua
    │   ├── keymaps.lua
    │   ├── lazy.lua
    │   └── options.lua
    └── plugins/
        ├── dap.lua
        ├── editor.lua
        ├── git.lua
        ├── lint.lua
        ├── lsp.lua
        ├── test.lua
        ├── treesitter.lua
        └── ui.lua
```

## Core Modules (`lua/config/`)

- `options.lua` — базовые параметры редактора, отступы, диагностика и поведение буферов.
- `keymaps.lua` — общие кеймапы, перемещение выделения в visual-режиме (`J` / `K`), переводчик `trans` под префиксом `<leader>z` (`zw`, `zl`, `zW`).
- `autocmds.lua` — автокоманды, включая автоформатирование при сохранении и `:Format`.
- `lazy.lua` — инициализация менеджера плагинов `lazy.nvim`.

## Plugins (`lua/plugins/`)

### `lsp.lua`

- `neovim/nvim-lspconfig` — настройка и включение серверов через `vim.lsp.config` / `vim.lsp.enable`.
- `ts_ls` — автопоиск локального `tsserver.js` от корня проекта с откатом на дефолт и подключением `@vue/typescript-plugin` при наличии.
- `vue_ls` — поддержка Vue-файлов (если доступен в окружении).
- `intelephense` — PHP 8.5, стабы WordPress и WooCommerce, исключение служебных директорий Laravel/vendor.
- `clangd` — C/C++ с фоновым индексом и `clang-tidy`.

### `editor.lua`

- `saghen/blink.cmp` + `rafamadriz/friendly-snippets` — автодополнение и сниппеты.
- `echasnovski/mini.surround` — работа с обрамлением (`sa`, `sd`, `sr`, `sf`, `sF`, `sh`).
- `folke/flash.nvim` — быстрая навигация (`s`, `S`).
- `nvim-telescope/telescope.nvim` — поиск файлов, grep, буферов и диагностик (`<leader>ff`, `<leader>fg`, `<leader>fb`, `<leader>fd`).
- `windwp/nvim-autopairs` — автозакрытие парных символов с учётом Treesitter.
- `windwp/nvim-ts-autotag` — автозакрытие и переименование тегов для HTML, XML, Vue и JSX/TSX.

### `dap.lua`

- `mfussenegger/nvim-dap` + `rcarriga/nvim-dap-ui` + `nvim-neotest/nvim-nio` — отладка C/C++ через `lldb-dap` (с fallback на `lldb-vscode`).
- Управление точками останова, шагами и панелями через `<leader>d*`.

### `test.lua`

- `nvim-neotest/neotest` + `nvim-nio` + `plenary.nvim` + `nvim-treesitter`.
- `V13Axel/neotest-pest` — запуск и watch-режим тестов Pest/PHP.
- `marilari88/neotest-vitest` — запуск и watch-режим тестов Vitest.
- Кеймапы: `<leader>t*` (запуск, дерево, вывод, остановка) и `<leader>tw*` (watch-режим).

### `treesitter.lua`

- `nvim-treesitter/nvim-treesitter` — подсветка и отступы для JS, TS, TSX, Vue, PHP, Blade, HTML, CSS, JSON, Lua, C, C++, Bash, SQL и Markdown.

### `git.lua`

- `lewis6991/gitsigns.nvim` — маркеры изменений в gutter, навигация по ханкам (`]h` / `[h`), превью, blame и сброс (`<leader>gp`, `<leader>gb`, `<leader>gr`).

### `lint.lua`

- `mfussenegger/nvim-lint` — запуск внешних линтеров по событиям `BufEnter`, `BufWritePost` и `InsertLeave` с выводом ошибок в единый `vim.diagnostic`.
- Маппинг по типам файлов: `c` (`cppcheck`), `javascript` / `typescript` / `vue` (`eslint_d`), `php` (`phpstan`).
- Ручной запуск проверки: `<leader>l`. Если бинарник линтера не установлен в окружении или проекте, `try_lint()` пропускает его без падения редактора.

### `ui.lua`

- `echasnovski/mini.icons` — иконки и совместимость с `nvim-web-devicons`.
- `folke/tokyonight.nvim` — тема `tokyonight-night`.
- `folke/which-key.nvim` — подсказки по префиксам (`<leader>d`, `<leader>g`, `<leader>t`, `<leader>tw`, `<leader>z`, `g`).
- `nvim-lualine/lualine.nvim` — строка состояния с путём к файлу, диагностиками и типом файла.
- `nvim-tree/nvim-tree.lua` — файловое дерево (`<leader>e`).

## Leader Prefixes

| Префикс      | Назначение                  | Основные бинды / источники                                       |
| :----------- | :-------------------------- | :--------------------------------------------------------------- |
| `<leader>d`  | Отладка (DAP) и диагностики | `db`, `dB`, `dc`, `di`, `do`, `dO`, `dr`, `dq`, `du` (`dap.lua`) |
| `<leader>e`  | Файловое дерево             | `nvim-tree.lua`                                                  |
| `<leader>f`  | Поиск (Telescope)           | `ff`, `fg`, `fb`, `fd` (`editor.lua`)                            |
| `<leader>g`  | Git (gitsigns)              | `gp`, `gb`, `gr` (`git.lua`)                                     |
| `<leader>t`  | Тесты (neotest)             | `tn`, `tf`, `ts`, `to`, `tS` (`test.lua`)                        |
| `<leader>tw` | Watch-режим тестов          | `tww`, `twf`, `tws`, `twx` (`test.lua`)                          |
| `<leader>z`  | Переводчик (`trans`)        | `zw`, `zl`, `zW` (`keymaps.lua`)                                 |
| `<leader>?`  | Локальные кеймапы буфера    | `which-key.nvim` (`ui.lua`)                                      |
