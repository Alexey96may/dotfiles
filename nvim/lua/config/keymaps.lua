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
