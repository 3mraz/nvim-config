return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  init = function()
    vim.o.timeout = true
    -- 300 rather than 500: <leader>r and <leader>l are prefixes of longer
    -- mappings (<leader>rr/rn/rs, <leader>lg) and this is the wait for them
    vim.o.timeoutlen = 300
  end,
  opts = {
    spec = {
      -- Group names for <leader> prefixes; without these which-key only shows
      -- "+N keymaps" for each letter.
      { "<leader>c", group = "code" },
      { "<leader>e", group = "explorer" },
      { "<leader>h", group = "git hunks" },
      { "<leader>l", group = "lint" },
      { "<leader>m", group = "markdown / format" },
      { "<leader>n", group = "swap next" },
      { "<leader>o", group = "opencode / claude" },
      { "<leader>p", group = "swap previous" },
      { "<leader>r", group = "substitute" },
      { "<leader>s", group = "search (telescope)" },
      { "<leader>t", group = "tabs" },
      { "<leader>w", group = "workspace session" },
      { "<leader>x", group = "trouble" },
    },
  },
}
