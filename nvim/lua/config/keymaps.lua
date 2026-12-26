vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

vim.keymap.set("n", "<leader>zw", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  local out = vim.fn.system({ "trans", "-b", ":ru", word })
  if vim.v.shell_error ~= 0 then
    vim.notify("Ошибка trans:\n" .. vim.trim(out), vim.log.levels.ERROR)
    return
  end
  vim.notify(word .. " -> " .. vim.trim(out), vim.log.levels.INFO)
end, { desc = "Translate word auto->ru" })

vim.keymap.set("n", "<leader>zl", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  vim.ui.input({ prompt = "Pair (e.g. es:ru, el:ru, fr:en): ", default = "es:ru" }, function(pair)
    if not pair or pair == "" then return end
    vim.cmd("botright split | terminal trans " .. vim.fn.shellescape(pair) .. " " .. vim.fn.shellescape(word))
  end)
end, { desc = "Translate word with custom pair" })

vim.keymap.set("n", "<leader>zW", function()
  local word = vim.fn.expand("<cword>")
  if word == "" then return end
  vim.cmd("botright split | terminal trans en:ru " .. vim.fn.shellescape(word))
end, { desc = "Translate word full (en->ru)" })

-- Компилирует текущий .c файл с жёсткими флагами и запускает в сплит-терминале
vim.keymap.set("n", "<leader>ct", function()
  vim.cmd("write")
  local file = vim.fn.expand("%")
  local out = vim.fn.expand("%:r")
  local cmd = string.format(
    "clang -std=c17 -Wall -Wextra -Wpedantic -fsanitize=address,undefined -g %s -o %s && ./%s",
    vim.fn.shellescape(file),
    vim.fn.shellescape(out),
    vim.fn.shellescape(out)
  )
  vim.cmd("botright 12split | terminal " .. cmd)
end, { desc = "C17: build (ASan/UBSan) and run the current file" })


local term_buf = nil

vim.keymap.set("n", "<leader>o", function()
  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_get_buf(win) == term_buf then
        vim.api.nvim_win_close(win, true)
        return
      end
    end
  end

  vim.cmd("botright 12split")
  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    vim.api.nvim_win_set_buf(0, term_buf)
  else
    vim.cmd("terminal")
    term_buf = vim.api.nvim_get_current_buf()
  end
  vim.cmd("startinsert")
end, { desc = "Open terminal" })

vim.keymap.set("t", "<C-q>", [[<C-\><C-n>]], { desc = "Terminal normal mode" })

local map_opts = { remap = true, silent = true }

vim.keymap.set("n", "<C-/>", "gcc", vim.tbl_extend("force", map_opts, { desc = "Toggle comment line" }))
vim.keymap.set("x", "<C-/>", "gc",  vim.tbl_extend("force", map_opts, { desc = "Toggle comment selection" }))
vim.keymap.set("n", "<C-_>", "gcc", vim.tbl_extend("force", map_opts, { desc = "Toggle comment line" }))
vim.keymap.set("x", "<C-_>", "gc",  vim.tbl_extend("force", map_opts, { desc = "Toggle comment selection" }))