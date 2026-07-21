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
    -- your configuration comes here
    -- or leave it empty to use the default settings
    -- refer to the configuration section below
  },
}
