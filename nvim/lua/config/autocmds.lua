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

vim.diagnostic.config({
  virtual_text = { spacing = 2, prefix = "●" },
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
  float = { border = "rounded", source = "if_many" },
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
