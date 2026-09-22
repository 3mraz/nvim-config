-- Thin launch-flag layer over coder/claudecode.nvim.
--
-- claudecode.nvim owns the Claude terminal, IDE integration, model picker
-- (:ClaudeCodeSelectModel) and working directory. This module only adds the
-- launch flags it doesn't expose -- permission mode, effort, agent, extra
-- --add-dir paths -- plus resuming past sessions, by steering that plugin's
-- single terminal (never launching a second claude).
--
-- Flags apply at launch. Set them before opening Claude; if you change one
-- while a session is live, it takes effect the next time you open Claude
-- (exit with /exit, then <leader>oc). We never kill a running claude from Lua.

local M = {}

M.config = {
  bin = nil, ---@type string? explicit binary; else auto-resolved
  permission_mode = nil, ---@type string? --permission-mode
  effort = nil, ---@type string? --effort
  agent = nil, ---@type string? --agent
  add_dirs = {}, ---@type string[] --add-dir (repeatable)
  extra_args = {}, ---@type string[] anything else, verbatim
}

---------------------------------------------------------------------------
-- locate the claude binary (the desktop app puts no shim on $PATH)
---------------------------------------------------------------------------

function M.resolve_bin()
  if M.config.bin then
    return M.config.bin
  end
  local on_path = vim.fn.exepath("claude")
  if on_path ~= "" then
    return on_path
  end
  local matches = vim.fn.glob(vim.fn.expand("~/.config/Claude/claude-code/*/claude"), false, true)
  if #matches == 0 then
    return nil
  end
  local function version_parts(p)
    local ver = p:match("claude%-code/([^/]+)") or ""
    local t = {}
    for n in ver:gmatch("%d+") do
      t[#t + 1] = tonumber(n)
    end
    return t
  end
  table.sort(matches, function(a, b)
    local pa, pb = version_parts(a), version_parts(b)
    for i = 1, math.max(#pa, #pb) do
      local x, y = pa[i] or 0, pb[i] or 0
      if x ~= y then
        return x < y
      end
    end
    return false
  end)
  return matches[#matches] -- highest version
end

---------------------------------------------------------------------------
-- flags -> cmd_args string passed to claudecode.nvim's terminal
---------------------------------------------------------------------------

---@param extra string? extra flags prepended (e.g. "--resume")
---@return string
local function build_args(extra)
  local a = {}
  if extra and extra ~= "" then
    table.insert(a, extra)
  end
  local c = M.config
  if c.permission_mode then
    vim.list_extend(a, { "--permission-mode", c.permission_mode })
  end
  if c.effort then
    vim.list_extend(a, { "--effort", c.effort })
  end
  if c.agent then
    vim.list_extend(a, { "--agent", c.agent })
  end
  for _, d in ipairs(c.add_dirs or {}) do
    vim.list_extend(a, { "--add-dir", d })
  end
  vim.list_extend(a, c.extra_args or {})
  return table.concat(a, " ")
end

local function terminal()
  return require("claudecode.terminal")
end

local function active_bufnr()
  local ok, buf = pcall(function()
    return terminal().get_active_terminal_bufnr()
  end)
  if ok and buf and vim.api.nvim_buf_is_valid(buf) then
    return buf
  end
  return nil
end

---------------------------------------------------------------------------
-- controls
---------------------------------------------------------------------------

-- Toggle claudecode.nvim's terminal, applying our flags on a fresh launch.
-- (Flags are only consumed when claude actually starts; a toggle that merely
-- re-shows a running session ignores them -- which is fine.)
function M.toggle()
  local args = build_args()
  terminal().simple_toggle({}, args ~= "" and args or nil)
end

-- Browse past sessions. claude --resume opens an interactive picker that lists
-- past conversations (with its own delete keybind); sessions also live as files
-- under ~/.claude/projects/<cwd>/. We deliberately never kill a running claude
-- from Lua (it's unreliable): if one is already up, point at its native
-- /resume; otherwise launch a fresh one straight into the picker.
function M.resume()
  if active_bufnr() then
    vim.notify("Claude is running — type /resume in it to browse or delete past sessions.", vim.log.levels.INFO)
    terminal().focus_toggle({}, nil) -- bring it to the front so /resume is one keystroke away
    return
  end
  terminal().simple_toggle({}, build_args("--resume"))
end

-- A flag only takes effect at launch, and we don't hot-restart, so just tell the
-- user how to apply it when a session is already live.
local function note_if_running()
  if active_bufnr() then
    vim.notify(
      "Flag saved — it applies next launch. Exit Claude (/exit), then <leader>oc to reopen.",
      vim.log.levels.INFO
    )
  end
end

---------------------------------------------------------------------------
-- flag pickers
---------------------------------------------------------------------------

local UNSET = "default (unset)"

---@param items string[]
---@param prompt string
---@param apply fun(value: string?)
local function pick(items, prompt, apply)
  vim.ui.select(items, { prompt = prompt }, function(choice)
    if not choice then
      return
    end
    apply(choice == UNSET and nil or choice)
    note_if_running()
  end)
end

function M.set_mode()
  pick(
    { UNSET, "plan", "acceptEdits", "auto", "dontAsk", "bypassPermissions", "manual" },
    "Permission mode",
    function(v)
      M.config.permission_mode = v
    end
  )
end

function M.set_effort()
  pick({ UNSET, "low", "medium", "high", "xhigh", "max" }, "Effort level", function(v)
    M.config.effort = v
  end)
end

local function list_agents()
  local seen, out = {}, {}
  for _, dir in ipairs({ vim.fn.getcwd() .. "/.claude/agents", vim.fn.expand("~/.claude/agents") }) do
    for _, f in ipairs(vim.fn.glob(dir .. "/*.md", false, true)) do
      local name = vim.fn.fnamemodify(f, ":t:r")
      if not seen[name] then
        seen[name] = true
        table.insert(out, name)
      end
    end
  end
  return out
end

function M.set_agent()
  local items = { UNSET }
  vim.list_extend(items, list_agents())
  table.insert(items, "custom…")
  vim.ui.select(items, { prompt = "Agent" }, function(choice)
    if not choice then
      return
    end
    if choice == "custom…" then
      vim.ui.input({ prompt = "Agent name: " }, function(name)
        if name and name ~= "" then
          M.config.agent = name
          note_if_running()
        end
      end)
      return
    end
    M.config.agent = choice == UNSET and nil or choice
    note_if_running()
  end)
end

function M.add_dir()
  vim.ui.input({ prompt = "Additional allowed directory: ", completion = "dir" }, function(dir)
    if not dir or dir == "" then
      return
    end
    dir = vim.fn.fnamemodify(vim.fn.expand(dir), ":p"):gsub("/$", "")
    table.insert(M.config.add_dirs, dir)
    note_if_running()
  end)
end

function M.status()
  local c = M.config
  local lines = {
    "Claude Code (via claudecode.nvim)",
    "  session         : " .. (active_bufnr() and "running" or "not started"),
    "  binary          : " .. (M.resolve_bin() or "NOT FOUND"),
    "  permission mode : " .. (c.permission_mode or "default"),
    "  effort          : " .. (c.effort or "default"),
    "  agent           : " .. (c.agent or "default"),
    "  add-dir         : " .. (#c.add_dirs > 0 and table.concat(c.add_dirs, ", ") or "none"),
    "  launch flags    : " .. (build_args() ~= "" and build_args() or "(none)"),
  }
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "Claude Code" })
end

---------------------------------------------------------------------------
-- keymap + commands
---------------------------------------------------------------------------

function M.setup()
  vim.keymap.set("n", "<leader>oc", M.toggle, { desc = "Toggle Claude Code" })

  local cmds = {
    ClaudeToggle = M.toggle,
    ClaudeMode = M.set_mode,
    ClaudeEffort = M.set_effort,
    ClaudeAgent = M.set_agent,
    ClaudeAddDir = M.add_dir,
    ClaudeResume = M.resume,
    ClaudeStatus = M.status,
    -- model selection is claudecode.nvim's job; alias for discoverability
    ClaudeModel = function()
      vim.cmd("ClaudeCodeSelectModel")
    end,
  }
  for name, fn in pairs(cmds) do
    vim.api.nvim_create_user_command(name, function()
      fn()
    end, {})
  end
end

return M
