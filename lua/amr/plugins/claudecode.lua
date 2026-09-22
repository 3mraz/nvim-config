-- Claude Code IDE integration (coder/claudecode.nvim): floating terminal,
-- in-Neovim diff accept/deny, and sending selections/files to Claude over the
-- same WebSocket protocol the official VS Code extension uses.
--
-- The launch-flag conveniences (permission mode / effort / agent / resume) that
-- this plugin doesn't cover live in amr.claude_code, which steers THIS plugin's
-- single terminal rather than running a second claude. That module's setup()
-- runs below, after the plugin is configured.
return {
  "coder/claudecode.nvim",
  dependencies = { "folke/snacks.nvim" },
  event = "VeryLazy",
  config = function()
    local claude = require("amr.claude_code")

    require("claudecode").setup({
      -- claude is not on $PATH (desktop-app-managed), so hand the plugin the
      -- resolved binary explicitly
      terminal_cmd = claude.resolve_bin() or "claude",
      terminal = {
        provider = "snacks",
        snacks_win_opts = {
          position = "float",
          width = 0.85,
          height = 0.85,
          border = "rounded",
        },
      },
    })

    claude.setup()
  end,
}
