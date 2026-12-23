-- Run against the loaded config, in a scratch buffer with no swap or ShaDa.
local api = vim.api
local function filetype(name)
  return vim.filetype.match({ filename = name })
end

assert(filetype("page.mdx") == "markdown.mdx")
assert(filetype("page.md") == "markdown")
assert(filetype("view.gotmpl") == "gotmpl")
assert(filetype("view.tmpl") ~= "gotmpl")
assert(vim.treesitter.query.get("go", "highlights"), "missing Go highlights query")

-- A longer mapping starting with Space w would delay saving.
assert(vim.fn.maparg(" w", "n") == "<Cmd>w<CR>")
assert(vim.fn.maparg(" ws", "n") == "")
assert(vim.fn.maparg(" fs", "n", false, true).desc == "Workspace Symbols")

local function jump(keys, start, row, col)
  api.nvim_win_set_cursor(0, { 1, start })
  vim.cmd.redraw()
  api.nvim_feedkeys(keys, "xt", false)
  local pos = api.nvim_win_get_cursor(0)
  assert(pos[1] == row and pos[2] == col, keys .. " landed at " .. vim.inspect(pos))
end

api.nvim_set_current_buf(api.nvim_create_buf(false, true))
api.nvim_set_current_line("a茶a茶a茶x")
jump("f茶c", 0, 1, 9)
jump("F茶b", 12, 1, 5)
api.nvim_set_current_line(("a "):rep(16000) .. "z")
jump("Faa", 32000, 1, 31998)

vim.wo.foldmethod = "manual"
vim.wo.foldenable = true
local lines = { "start" }
for i = 2, 80 do
  lines[i] = "g"
end
lines[81] = "target"
api.nvim_buf_set_lines(0, 0, -1, false, lines)
vim.cmd("2,80fold")
jump("sg", 0, 81, 3)
