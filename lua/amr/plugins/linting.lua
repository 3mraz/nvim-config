return {
  "mfussenegger/nvim-lint",
  event = { "BufReadPre", "BufNewFile" },
  config = function()
    local lint = require("lint")

    lint.linters_by_ft = {
      python = { "pylint" },
      tex = { "vale" },
      markdown = { "vale" },
    }

    local lint_augroup = vim.api.nvim_create_augroup("lint", { clear = true })

    local function file_in_cwd(file_name)
      return vim.fs.find(file_name, {
        upward = true,
        stop = vim.uv.cwd():match("(.+)/"),
        path = vim.fs.dirname(vim.api.nvim_buf_get_name(0)),
        type = "file",
      })[1]
    end

    local function remove_linter(linters, linter_name)
      for k, v in ipairs(linters) do
        if v == linter_name then
          table.remove(linters, k) -- table.remove, so the list keeps no holes
          break
        end
      end
    end

    local function linter_in_linters(linters, linter_name)
      for k, v in pairs(linters) do
        if v == linter_name then
          return true
        end
      end
      return false
    end

    local function remove_linter_if_missing_config_file(linters, linter_name, config_file_name)
      if linter_in_linters(linters, linter_name) and not file_in_cwd(config_file_name) then
        remove_linter(linters, linter_name)
      end
    end

    local function try_linting()
      local configured = lint.linters_by_ft[vim.bo.filetype]
      if not configured then
        return
      end

      -- work on a copy so the removals below don't mutate linters_by_ft
      local linters = vim.deepcopy(configured)

      -- vale hard-errors ("E100 .vale.ini not found") when there is no config,
      -- so only run it in projects that actually have one
      remove_linter_if_missing_config_file(linters, "vale", ".vale.ini")

      if vim.tbl_isempty(linters) then
        return
      end

      lint.try_lint(linters)
    end

    vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
      group = lint_augroup,
      callback = function()
        try_linting()
      end,
    })

    vim.keymap.set("n", "<leader>l", function()
      try_linting()
    end, { desc = "Trigger linting for current file" })
  end,
}
