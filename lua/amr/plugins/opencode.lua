-- opencode runs as a TUI in a native `term://` buffer. TUIs draw on the
-- terminal's alternate screen, which keeps no scrollback -- so normal-mode
-- j/k only move within the *visible* screen and there is nothing above to
-- scroll to. Scrolling the conversation means asking opencode itself to
-- scroll, which `require("opencode").command()` does over its server API.
local scroll_commands = {
  ["k"] = "session.line.up",
  ["j"] = "session.line.down",
  ["<C-u>"] = "session.half.page.up",
  ["<C-d>"] = "session.half.page.down",
  ["<C-b>"] = "session.page.up",
  ["<C-f>"] = "session.page.down",
  ["gg"] = "session.first",
  ["G"] = "session.last",
}

local function is_opencode_term(buf)
  return vim.bo[buf].buftype == "terminal" and vim.api.nvim_buf_get_name(buf):find("opencode", 1, true) ~= nil
end

local function opencode_term_buf()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and is_opencode_term(buf) then
      return buf
    end
  end
end

-- `toggle()` was removed upstream (the bundled terminal manager is gone and
-- `server.start` is a plain `term://` split), so roll our own.
local function toggle()
  local buf = opencode_term_buf()
  if not buf then
    return require("opencode.config").opts.server.start()
  end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(win) == buf then
      return vim.api.nvim_win_hide(win)
    end
  end
  vim.cmd("vsplit")
  vim.api.nvim_win_set_buf(0, buf)
end

return {
  "NickvanDyke/opencode.nvim",
  -- snacks.nvim (configured in snacks.lua) provides `ask()` and `select()`
  dependencies = { "folke/snacks.nvim" },
  event = "VeryLazy",
  config = function()
    ---@type opencode.Opts
    vim.g.opencode_opts = {
      -- Your configuration, if any — see `lua/opencode/config.lua`, or "goto definition".
    }

    -- Required for `opts.auto_reload`.
    vim.o.autoread = true

    -- vim-style scrolling of the response, in normal mode, inside the
    -- opencode terminal buffer
    vim.api.nvim_create_autocmd("TermOpen", {
      group = vim.api.nvim_create_augroup("amr-opencode-scroll", { clear = true }),
      callback = function(event)
        if not is_opencode_term(event.buf) then
          return
        end
        for lhs, command in pairs(scroll_commands) do
          vim.keymap.set("n", lhs, function()
            require("opencode").command(command)
          end, { buffer = event.buf, desc = "opencode: " .. command })
        end
      end,
    })

    -- Recommended/example keymaps.
    vim.keymap.set({ "n", "x" }, "<C-a>", function()
      require("opencode").ask("@this: ", { submit = true })
    end, { desc = "Ask opencode" })
    vim.keymap.set({ "n", "x" }, "<C-x>", function()
      require("opencode").select()
    end, { desc = "Execute opencode action…" })
    vim.keymap.set({ "n", "x" }, "ga", function()
      require("opencode").prompt("@this")
    end, { desc = "Add to opencode" })
    vim.keymap.set({ "n", "t" }, "<C-.>", toggle, { desc = "Toggle opencode" })

    -- ask about a selection, answer rendered in a floating window
    vim.keymap.set("x", "<leader>oa", function()
      require("amr.opencode_hover").ask_selection()
    end, { desc = "Ask opencode about selection (float)" })
    vim.keymap.set("n", "<leader>oh", function()
      require("amr.opencode_hover").reopen()
    end, { desc = "Reopen last opencode answer" })
    -- Claude Code (<leader>oc + :Claude*) is set up in plugins/claudecode.lua.
    -- <C-A-u>/<C-A-d> rather than the upstream README's <S-C-u>/<S-C-d>:
    -- terminals cannot encode ctrl+shift+letter distinctly from ctrl+letter,
    -- so those mappings never fire. These also match opencode's own defaults.
    vim.keymap.set("n", "<C-A-u>", function()
      require("opencode").command("session.half.page.up")
    end, { desc = "opencode half page up" })
    vim.keymap.set("n", "<C-A-d>", function()
      require("opencode").command("session.half.page.down")
    end, { desc = "opencode half page down" })
    -- You may want these if you stick with the opinionated "<C-a>" and "<C-x>" above — otherwise consider "<leader>o".
    vim.keymap.set("n", "+", "<C-a>", { desc = "Increment", noremap = true })
    vim.keymap.set("n", "-", "<C-x>", { desc = "Decrement", noremap = true })
  end,
}
