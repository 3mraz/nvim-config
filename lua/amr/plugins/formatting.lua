-- Directories whose markdown is prose, not code: never reformat on save.
local function is_note(bufnr)
  local file = vim.api.nvim_buf_get_name(bufnr)
  for _, dir in ipairs({ "~/Documents/obsidian_notes", "~/Documents/tmp" }) do
    local root = vim.fn.expand(dir)
    if file:sub(1, #root + 1) == root .. "/" then
      return true
    end
  end
  return false
end

return {
  "stevearc/conform.nvim",
  event = { "BufReadPre", "BufNewFile" },
  config = function()
    local conform = require("conform")

    conform.setup({
      formatters_by_ft = {
        javascript = { "prettier" },
        typescript = { "prettier" },
        javascriptreact = { "prettier" },
        typescriptreact = { "prettier" },
        svelte = { "prettier" },
        css = { "prettier" },
        html = { "prettier" },
        json = { "prettier" },
        yaml = { "prettier" },
        markdown = { "prettier" },
        graphql = { "prettier" },
        liquid = { "prettier" },
        lua = { "stylua" },
        python = { "black" },
        bib = { "bibtex-tidy" },
      },
      format_on_save = function(bufnr)
        if is_note(bufnr) then
          return nil
        end
        return {
          lsp_format = "fallback",
          async = false,
          timeout_ms = 3000,
        }
      end,
    })

    vim.keymap.set({ "n", "v" }, "<leader>mp", function()
      conform.format({
        lsp_format = "fallback",
        async = false,
        timeout_ms = 1000,
      })
    end, { desc = "Format file or range (in visual mode)" })
  end,
}
