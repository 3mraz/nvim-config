return {
  "nvim-tree/nvim-tree.lua",
  dependencies = "nvim-tree/nvim-web-devicons",
  cmd = { "NvimTreeToggle", "NvimTreeFindFileToggle", "NvimTreeCollapse", "NvimTreeRefresh", "NvimTreeOpen" },
  keys = { "<leader>ee", "<leader>ef", "<leader>ec", "<leader>er" },
  init = function()
    -- recommended settings from nvim-tree documentation; must run before
    -- netrw would otherwise load, so they belong in init, not config
    vim.g.loaded_netrw = 1
    vim.g.loaded_netrwPlugin = 1

    -- netrw is gone, so take over when nvim is started on a directory
    -- (`nvim .`). This has to happen during startup rather than from a
    -- BufEnter autocmd: waiting until the directory buffer exists means the
    -- tree renders before nvim-web-devicons is loaded, and comes up with no
    -- file icons.
    if vim.fn.argc(-1) == 1 then
      local arg = vim.fn.argv(0)
      local stat = vim.uv.fs_stat(arg)
      if stat and stat.type == "directory" then
        require("lazy").load({ plugins = { "nvim-tree.lua" } })
      end
    end
  end,
  config = function()
    local nvimtree = require("nvim-tree")

    nvimtree.setup({
      view = {
        width = 35,
        relativenumber = true,
      },
      -- change folder arrow icons
      renderer = {
        indent_markers = {
          enable = true,
        },
        icons = {
          glyphs = {
            folder = {
              arrow_closed = "", -- arrow when folder is closed
              arrow_open = "", -- arrow when folder is open
            },
          },
        },
      },
      -- disable window_picker for
      -- explorer to work well with
      -- window splits
      actions = {
        open_file = {
          quit_on_open = true,
          window_picker = {
            enable = false,
          },
        },
      },
      filters = {
        custom = { ".DS_Store" },
      },
      git = {
        ignore = false,
      },
    })

    -- set keymaps
    local keymap = vim.keymap -- for conciseness

    keymap.set("n", "<leader>ee", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle file explorer" }) -- toggle file explorer
    keymap.set("n", "<leader>ef", "<cmd>NvimTreeFindFileToggle<CR>", { desc = "Toggle file explorer on current file" }) -- toggle file explorer on current file
    keymap.set("n", "<leader>ec", "<cmd>NvimTreeCollapse<CR>", { desc = "Collapse file explorer" }) -- collapse file explorer
    keymap.set("n", "<leader>er", "<cmd>NvimTreeRefresh<CR>", { desc = "Refresh file explorer" }) -- refresh file explorer
  end,
}
