return {
  "gbprod/substitute.nvim",
  -- kept on an event rather than `keys`: <leader>r is an operator, and
  -- lazy-loading it on keypress makes operator-pending motions unreliable
  event = { "BufReadPost", "BufNewFile" },
  config = function()
    local substitute = require("substitute")

    substitute.setup()

    -- set keymaps
    local keymap = vim.keymap

    keymap.set("n", "<leader>r", substitute.operator, { desc = "Substitute with motion" })
    keymap.set("n", "<leader>rr", substitute.line, { desc = "Substitute line" })
    keymap.set("n", "<leader>R", substitute.eol, { desc = "Substitute to end of line" })
    keymap.set("x", "<leader>r", substitute.visual, { desc = "Substitute in visual mode" })
  end,
}
