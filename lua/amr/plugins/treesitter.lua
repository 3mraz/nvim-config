return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main", -- Force migration to the modern branch
  lazy = false,
  build = ":TSUpdate",
  opts = {
    ensure_installed = {
      "bash",
      "c",
      "css",
      "dockerfile",
      "gitignore",
      "graphql",
      "html",
      "javascript",
      "json",
      "latex",
      "lua",
      "markdown",
      "markdown_inline",
      "prisma",
      "query",
      "rust",
      "svelte",
      "tsx",
      "typescript",
      "vim",
      "vimdoc",
      "yaml",
    },
  },
  config = function(_, opts)
    -- Use the modern setup format, NOT the deprecated .configs module
    require("nvim-treesitter").setup({
      install_dir = vim.fn.stdpath("data") .. "/site",
    })

    -- Install the parsers
    require("nvim-treesitter").install(opts.ensure_installed)

    -- Enable Neovim's native treesitter highlighting for all files
    vim.api.nvim_create_autocmd("FileType", {
      callback = function()
        pcall(vim.treesitter.start)
      end,
    })

    -- Use bash parser for zsh files
    vim.treesitter.language.register("bash", "zsh")
  end,
}
