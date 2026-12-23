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

local format_group = vim.api.nvim_create_augroup("UserAutoFormat", { clear = true })

local function find_project_root(bufnr)
  return vim.fs.root(bufnr, { "composer.json", "package.json", ".git" }) or vim.fn.getcwd()
end

local function find_prettier(bufnr)
  local root = find_project_root(bufnr)
  local local_bin = root .. "/node_modules/.bin/prettier"
  if vim.fn.executable(local_bin) == 1 then
    return local_bin
  end
  return vim.fn.exepath("prettier")
end

local function find_php_formatter(bufnr)
  local root = find_project_root(bufnr)
  local candidates = {
    { bin = root .. "/vendor/bin/pint", kind = "pint" },
    { bin = vim.fn.exepath("pint"), kind = "pint" },
    { bin = root .. "/vendor/bin/php-cs-fixer", kind = "cs_fixer" },
    { bin = vim.fn.exepath("php-cs-fixer"), kind = "cs_fixer" },
  }

  for _, item in ipairs(candidates) do
    if item.bin ~= "" and vim.fn.executable(item.bin) == 1 then
      return item.bin, item.kind
    end
  end
  return "", nil
end

local function find_clang_format(bufnr)
  local root = find_project_root(bufnr)
  local local_bin = root .. "/.clang-format-bin/clang-format"
  if vim.fn.executable(local_bin) == 1 then
    return local_bin
  end
  return vim.fn.exepath("clang-format")
end

local function apply_formatted_lines(bufnr, lines)
  local view = vim.fn.winsaveview()
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.fn.winrestview(view)
end

local function apply_formatted_stdout(bufnr, stdout)
  local formatted = vim.split(stdout, "\n", { plain = true })
  if formatted[#formatted] == "" then
    table.remove(formatted, #formatted)
  end
  apply_formatted_lines(bufnr, formatted)
end

local function run_cmd_in_dir(cmd, cwd, stdin)
  local ok, result = pcall(function()
    return vim.system(cmd, { cwd = cwd, stdin = stdin, text = true }):wait()
  end)
  if ok and result then
    local out = (result.stdout or "") .. (result.stderr or "")
    return result.code, out
  end
  local out = stdin and vim.fn.system(cmd, stdin) or vim.fn.system(cmd)
  return vim.v.shell_error, out
end

vim.api.nvim_create_autocmd("BufWritePre", {
  group = format_group,
  pattern = { "*.js", "*.ts", "*.vue", "*.json", "*.css", "*.html" },
  callback = function(args)
    local file = vim.api.nvim_buf_get_name(args.buf)
    if file == "" or not vim.bo[args.buf].modifiable then
      return
    end

    local bin = find_prettier(args.buf)
    if bin == "" then
      return
    end

    local lines = vim.api.nvim_buf_get_lines(args.buf, 0, -1, false)
    local input = table.concat(lines, "\n") .. "\n"
    local root = find_project_root(args.buf)
    local code, out = run_cmd_in_dir({ bin, "--stdin-filepath", file }, root, input)

    if code ~= 0 then
      vim.notify("Prettier error:\n" .. out, vim.log.levels.ERROR)
      return
    end

    apply_formatted_stdout(args.buf, out)
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = format_group,
  pattern = "*.php",
  callback = function(args)
    local file = vim.api.nvim_buf_get_name(args.buf)
    if file == "" or not vim.bo[args.buf].modifiable then
      return
    end

    local bin, kind = find_php_formatter(args.buf)
    if bin == "" then
      return
    end

    local root = find_project_root(args.buf)

    if kind == "pint" then
      local code, out = run_cmd_in_dir({ bin, "--dirty", file }, root, nil)
      if code ~= 0 then
        vim.notify("Pint error:\n" .. out, vim.log.levels.WARN)
        return
      end
      vim.cmd("checktime " .. vim.fn.fnameescape(file))
    elseif kind == "cs_fixer" then
      local tmp = vim.fn.tempname() .. ".php"
      local lines = vim.api.nvim_buf_get_lines(args.buf, 0, -1, false)
      vim.fn.writefile(lines, tmp)
      local code, out = run_cmd_in_dir({ bin, "fix", "--using-cache=no", "--quiet", tmp }, root, nil)
      local fixed = vim.fn.filereadable(tmp) == 1 and vim.fn.readfile(tmp) or nil
      pcall(vim.fn.delete, tmp)

      if code ~= 0 or not fixed then
        vim.notify("php-cs-fixer error:\n" .. out, vim.log.levels.WARN)
        return
      end

      apply_formatted_lines(args.buf, fixed)
    end
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = format_group,
  pattern = { "*.c", "*.h", "*.cpp", "*.hpp" },
  callback = function(args)
    local file = vim.api.nvim_buf_get_name(args.buf)
    if file == "" or not vim.bo[args.buf].modifiable then
      return
    end

    local bin = find_clang_format(args.buf)
    if bin == "" then
      return
    end

    local lines = vim.api.nvim_buf_get_lines(args.buf, 0, -1, false)
    local input = table.concat(lines, "\n") .. "\n"
    local root = find_project_root(args.buf)
    local code, out = run_cmd_in_dir({ bin, "--assume-filename=" .. file }, root, input)

    if code ~= 0 then
      vim.notify("clang-format error:\n" .. out, vim.log.levels.WARN)
      return
    end

    apply_formatted_stdout(args.buf, out)
  end,
})

vim.api.nvim_create_user_command("Format", function()
  local bufnr = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(bufnr)
  if file == "" then
    vim.notify("Сначала сохрани файл с именем", vim.log.levels.WARN)
    return
  end

  local ext = vim.fn.fnamemodify(file, ":e")
  local root = find_project_root(bufnr)

  if ext == "c" or ext == "h" or ext == "cpp" or ext == "hpp" then
    local bin = find_clang_format(bufnr)
    if bin == "" then
      vim.notify("clang-format не найден в PATH", vim.log.levels.WARN)
      return
    end

    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local input = table.concat(lines, "\n") .. "\n"
    local code, out = run_cmd_in_dir({ bin, "--assume-filename=" .. file }, root, input)
    if code ~= 0 then
      vim.notify("Ошибка clang-format:\n" .. out, vim.log.levels.ERROR)
      return
    end

    apply_formatted_stdout(bufnr, out)
    return
  end

  if ext == "php" then
    local bin, kind = find_php_formatter(bufnr)
    if bin == "" then
      vim.notify("Pint / php-cs-fixer не найден", vim.log.levels.WARN)
      return
    end

    local view = vim.fn.winsaveview()
    vim.cmd("write")
    local cmd = kind == "pint" and { bin, file } or { bin, "fix", "--using-cache=no", file }
    local code, out = run_cmd_in_dir(cmd, root, nil)
    if code ~= 0 then
      vim.notify("Ошибка PHP-форматтера:\n" .. out, vim.log.levels.ERROR)
      return
    end

    vim.cmd("edit!")
    vim.fn.winrestview(view)
    return
  end

  local bin = find_prettier(bufnr)
  if bin == "" then
    vim.notify("Prettier не найден (ни в PATH, ни в node_modules/.bin)", vim.log.levels.WARN)
    return
  end

  local view = vim.fn.winsaveview()
  vim.cmd("write")

  local code, out = run_cmd_in_dir({ bin, "--write", file }, root, nil)
  if code ~= 0 then
    vim.notify("Ошибка Prettier:\n" .. out, vim.log.levels.ERROR)
    return
  end

  vim.cmd("edit!")
  vim.fn.winrestview(view)
end, { desc = "Format current file with Prettier / Pint / php-cs-fixer / clang-format" })