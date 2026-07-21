-- snacks.nvim replaces alpha-nvim (dashboard), lazygit.nvim, dressing.nvim
-- (input/select) and indent-blankline.nvim (indent guides).
return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,
  opts = {
    dashboard = {
      preset = {
        header = [[
███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗
████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║
██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║
██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║
██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║
╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝]],
        -- these mirror the real keymaps, so the hints are accurate
        keys = {
          { icon = " ", key = "e", desc = "New File", action = ":ene | startinsert" },
          { icon = " ", key = "<leader>ee", desc = "Toggle file explorer", action = ":NvimTreeToggle" },
          { icon = "󰱼 ", key = "<leader>sf", desc = "Find File", action = ":Telescope find_files" },
          { icon = " ", key = "<leader>sg", desc = "Find Word", action = ":Telescope live_grep" },
          { icon = "󰁯 ", key = "<leader>wr", desc = "Restore Session", action = ":SessionRestore" },
          { icon = "󰒲 ", key = "L", desc = "Lazy", action = ":Lazy" },
          { icon = " ", key = "q", desc = "Quit NVIM", action = ":qa" },
        },
      },
    },
    indent = {
      indent = { char = "┊" },
      scope = { char = "┊" },
    },
    input = {},
    picker = {},
    terminal = {},
    lazygit = {},
  },
  keys = {
    {
      "<leader>lg",
      function()
        Snacks.lazygit()
      end,
      desc = "Open lazy git",
    },
  },
}
