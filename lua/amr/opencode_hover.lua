-- Ask opencode about a visual selection and hold the conversation in a
-- floating "hover" window instead of a split.
--
-- Answers are fetched over opencode's HTTP API (POST /session/:id/message),
-- which returns the finished assistant message, rather than going through the
-- TUI. The window shows a running transcript; press `i` to compose a follow-up
-- in the same buffer, so it reads like a chat with an LLM.

local M = {}

local state = {
  buf = nil, ---@type integer? persistent transcript buffer (survives closing the window)
  win = nil, ---@type integer?
  session_id = nil, ---@type string? conversation's opencode session; context lives server-side
  timer = nil, ---@type uv.uv_timer_t?
  pending = false, ---@type boolean a request is in flight
  composing = false, ---@type boolean the follow-up prompt is open for editing
  prompt_row = nil, ---@type integer? 1-indexed row where the typed question begins
  transcript = {}, ---@type { role: "user"|"assistant", text: string }[]
  spinner = "", ---@type string current spinner frame
}

local SPINNER = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

---------------------------------------------------------------------------
-- buffer / window
---------------------------------------------------------------------------

local function is_open()
  return state.win and vim.api.nvim_win_is_valid(state.win)
end

---@param buf integer
---@param lines string[]
---@param modifiable boolean
local function write(buf, lines, modifiable)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = modifiable
end

local function ensure_buf()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
    return state.buf
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "hide" -- keep it so the conversation can be reopened
  vim.bo[buf].filetype = "markdown" -- render-markdown.nvim picks this up
  state.buf = buf

  local function bmap(mode, lhs, fn, desc)
    vim.keymap.set(mode, lhs, fn, { buffer = buf, desc = desc, silent = true })
  end

  -- q: cancel a compose in progress, otherwise close the window
  bmap("n", "q", function()
    if state.composing then
      M.cancel_followup()
    else
      M.close()
    end
  end, "Close opencode / cancel follow-up")

  -- i: start composing a follow-up. While already composing it behaves like a
  -- normal insert so you can keep editing your question.
  bmap("n", "i", function()
    if state.composing then
      vim.api.nvim_feedkeys("i", "n", false)
    else
      M.followup()
    end
  end, "Ask opencode a follow-up")

  -- submit the composed question with <CR> in normal mode (type, <Esc>, <CR>)
  bmap("n", "<CR>", function()
    if state.composing then
      M.submit()
    end
  end, "Send follow-up")

  return buf
end

---@param title string
local function open_win(title)
  local buf = ensure_buf()
  if is_open() then
    vim.api.nvim_win_set_config(state.win, { title = " " .. title .. " " })
    vim.api.nvim_set_current_win(state.win)
    return state.win
  end

  local width = math.min(100, math.floor(vim.o.columns * 0.8))
  local height = math.min(30, math.floor(vim.o.lines * 0.7))
  state.win = vim.api.nvim_open_win(buf, true, { -- true: focus, so vim motions work immediately
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " " .. title .. " ",
    title_pos = "center",
  })
  local wo = vim.wo[state.win]
  wo.wrap = true
  wo.linebreak = true
  wo.conceallevel = 2
  wo.cursorline = true
  return state.win
end

function M.close()
  if is_open() then
    vim.api.nvim_win_close(state.win, true)
  end
  state.win = nil
end

---------------------------------------------------------------------------
-- rendering the transcript
---------------------------------------------------------------------------

---@return string[]
local function transcript_lines()
  local lines = {}
  for _, turn in ipairs(state.transcript) do
    table.insert(lines, turn.role == "user" and "## You" or "## opencode")
    table.insert(lines, "")
    for _, l in ipairs(vim.split(turn.text, "\n", { plain = true })) do
      table.insert(lines, l)
    end
    table.insert(lines, "")
  end
  return lines
end

-- Draw the transcript. While a request is in flight a spinner stands in for the
-- pending answer; otherwise a footer hints at the follow-up/close keys.
local function render()
  local buf = ensure_buf()
  local lines = transcript_lines()
  if state.pending then
    table.insert(lines, "## opencode")
    table.insert(lines, "")
    table.insert(lines, "  " .. state.spinner .. "  thinking…")
  else
    table.insert(lines, "───")
    table.insert(lines, "_press **i** to ask a follow-up · **q** to close_")
  end
  write(buf, lines, false)
end

-- Put the cursor at the top of the most recent answer so long replies start at
-- their beginning rather than scrolled to the end.
local function focus_last_answer()
  if not is_open() then
    return
  end
  vim.api.nvim_set_current_win(state.win)
  local lines = vim.api.nvim_buf_get_lines(state.buf, 0, -1, false)
  local target = 1
  for i = #lines, 1, -1 do
    if lines[i] == "## opencode" then
      target = i
      break
    end
  end
  pcall(vim.api.nvim_win_set_cursor, state.win, { target, 0 })
end

---------------------------------------------------------------------------
-- spinner
---------------------------------------------------------------------------

local function stop_spinner()
  if state.timer then
    state.timer:stop()
    state.timer:close()
    state.timer = nil
  end
end

local function start_spinner()
  stop_spinner()
  local i = 0
  state.timer = vim.uv.new_timer()
  state.timer:start(
    0,
    100,
    vim.schedule_wrap(function()
      if not state.pending then
        return stop_spinner()
      end
      i = i + 1
      state.spinner = SPINNER[i % #SPINNER + 1]
      render()
    end)
  )
end

---------------------------------------------------------------------------
-- HTTP
---------------------------------------------------------------------------

-- opencode.nvim's own Server:curl hardcodes `--max-time 2` for non-persistent
-- requests, which a model call always blows through, so talk to the server
-- directly. Auth comes from the same config the plugin uses.
local REQUEST_TIMEOUT_S = 300

---@param server table
---@param path string
---@param body table?
---@param on_done fun(response: table)
---@param on_fail fun(msg: string)
local function request(server, path, body, on_done, on_fail)
  local server_opts = require("opencode.config").opts.server
  local cmd = {
    "curl",
    "-s",
    "-S",
    "--fail-with-body",
    "-X",
    "POST",
    "-H",
    "Content-Type: application/json",
    "-H",
    "Accept: application/json",
    "--max-time",
    tostring(REQUEST_TIMEOUT_S),
  }
  if server_opts.password then
    vim.list_extend(cmd, { "--user", (server_opts.username or "opencode") .. ":" .. server_opts.password })
  end
  if body then
    vim.list_extend(cmd, { "-d", vim.json.encode(body) })
  end
  table.insert(cmd, server.url .. path)

  -- vim.system calls back in a fast-event context, where the nvim API is off
  -- limits; hop to the main loop before anything touches a buffer or window
  vim.system(cmd, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        return on_fail(("curl exited %d: %s"):format(result.code, vim.trim(result.stderr or result.stdout or "")))
      end
      local ok, decoded = pcall(vim.json.decode, result.stdout)
      if not ok or type(decoded) ~= "table" then
        return on_fail("could not parse response: " .. vim.trim(tostring(result.stdout)):sub(1, 200))
      end
      on_done(decoded)
    end)
  end)
end

---@param server table
---@param body table
---@param on_done fun(response: table)
---@param on_fail fun(msg: string)
local function post_message(server, body, on_done, on_fail)
  request(server, "/session/" .. state.session_id .. "/message", body, on_done, on_fail)
end

---@param server table
---@param cb fun()
local function ensure_session(server, cb)
  if state.session_id then
    return cb()
  end
  request(server, "/session", { title = "nvim hover" }, function(session)
    state.session_id = session and session.id
    if not state.session_id then
      return M.finish_error("opencode did not return a session id")
    end
    cb()
  end, function(msg)
    M.finish_error("Could not create session: " .. tostring(msg))
  end)
end

---@param parts table[]
---@return string
local function answer_text(parts)
  local chunks = {}
  for _, part in ipairs(parts or {}) do
    -- skip step-start / step-finish / reasoning; only the answer itself
    if part.type == "text" and part.text and part.text ~= "" then
      table.insert(chunks, part.text)
    end
  end
  if #chunks == 0 then
    return "*opencode returned no text.*"
  end
  return table.concat(chunks, "\n\n")
end

function M.finish_error(msg)
  state.pending = false
  state.composing = false
  stop_spinner()
  table.insert(state.transcript, { role = "assistant", text = "**Error:** " .. msg })
  vim.schedule(function()
    if not is_open() then
      open_win("opencode")
    end
    render()
  end)
end

-- Send one message on the current session. The matching user turn is assumed to
-- already be in the transcript; `sent_text` is what actually goes to opencode
-- (for the first turn that includes the code context, which we don't re-render).
---@param sent_text string
local function do_send(sent_text)
  state.pending = true
  if not is_open() then
    open_win("opencode (thinking…)")
  end
  start_spinner()
  render()

  require("opencode.server.discovery")
    .get()
    :next(function(server)
      ensure_session(server, function()
        post_message(server, { parts = { { type = "text", text = sent_text } } }, function(response)
          state.pending = false
          stop_spinner()
          local info = response and response.info or {}
          if info.error then
            local err = info.error
            return M.finish_error(vim.inspect(err.data and err.data.message or err))
          end
          table.insert(state.transcript, { role = "assistant", text = answer_text(response.parts) })
          render()
          focus_last_answer()
        end, function(msg)
          M.finish_error("Request failed: " .. tostring(msg))
        end)
      end)
    end)
    :catch(function(err)
      M.finish_error("No opencode server: " .. tostring(err))
    end)
end

---------------------------------------------------------------------------
-- follow-up composing (inline prompt in the same buffer)
---------------------------------------------------------------------------

-- Open an editable prompt region at the bottom of the transcript and drop the
-- cursor into it in insert mode.
function M.followup()
  if state.pending or state.composing then
    return
  end
  if not is_open() then
    M.reopen()
  end
  state.composing = true
  local buf = ensure_buf()

  local lines = transcript_lines()
  table.insert(lines, "## You  —  _type, then <Esc> then <CR> to send (empty cancels)_")
  table.insert(lines, "")
  write(buf, lines, true) -- modifiable while composing
  state.prompt_row = #lines -- the trailing empty line

  vim.api.nvim_set_current_win(state.win)
  pcall(vim.api.nvim_win_set_cursor, state.win, { state.prompt_row, 0 })
  vim.cmd("startinsert")
end

function M.cancel_followup()
  if not state.composing then
    return
  end
  state.composing = false
  vim.cmd("stopinsert")
  render()
end

-- Read the composed question and send it as a follow-up.
function M.submit()
  if not state.composing then
    return
  end
  local buf = ensure_buf()
  local all = vim.api.nvim_buf_get_lines(buf, state.prompt_row - 1, -1, false)
  local question = vim.trim(table.concat(all, "\n"))

  state.composing = false
  vim.cmd("stopinsert")

  if question == "" then
    render() -- nothing typed: treat as cancel
    return
  end

  table.insert(state.transcript, { role = "user", text = question })
  do_send(question) -- session already holds the earlier context
end

---------------------------------------------------------------------------
-- entry points
---------------------------------------------------------------------------

---@return string? text, integer? first_line, integer? last_line
local function visual_selection()
  local mode = vim.fn.mode()
  if not mode:match("^[vV\22]") then
    return nil
  end
  local p1, p2 = vim.fn.getpos("v"), vim.fn.getpos(".")
  local lines = vim.fn.getregion(p1, p2, { type = mode })
  return table.concat(lines, "\n"), math.min(p1[2], p2[2]), math.max(p1[2], p2[2])
end

---Ask opencode about the current visual selection. Starts a fresh conversation.
function M.ask_selection()
  local snippet, first, last = visual_selection()
  -- leave visual mode so the float isn't opened from within it
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  if not snippet or snippet == "" then
    vim.notify("No visual selection", vim.log.levels.WARN)
    return
  end

  local file = vim.fn.expand("%:.")
  local ft = vim.bo.filetype

  vim.ui.input({ prompt = "Ask opencode about selection: " }, function(question)
    if not question or question == "" then
      return
    end

    local prompt = table.concat({
      question,
      "",
      ("From `%s` lines %d-%d:"):format(file ~= "" and file or "[unnamed buffer]", first, last),
      "",
      "```" .. ft,
      snippet,
      "```",
    }, "\n")

    -- fresh conversation: new session (context reset) and empty transcript
    state.session_id = nil
    state.transcript = { { role = "user", text = question } }
    do_send(prompt)
  end)
end

---Reopen the conversation without asking anything new.
function M.reopen()
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    vim.notify("No opencode answer yet", vim.log.levels.INFO)
    return
  end
  if is_open() then
    vim.api.nvim_set_current_win(state.win)
    return
  end
  open_win(state.pending and "opencode (thinking…)" or "opencode")
  focus_last_answer()
end

return M
