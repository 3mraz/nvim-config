-- Markdown viewing: browser preview (like vimtex's :VimtexView for PDFs)
-- and opening the current note in Obsidian.

local function encode_path(path)
  return (path:gsub("[^%w%-%._~/]", function(c)
    return string.format("%%%02X", string.byte(c))
  end))
end

local function obsidian_vaults()
  local config = vim.fn.expand("~/.config/obsidian/obsidian.json")
  local ok, data = pcall(vim.fn.readfile, config)
  if not ok then
    return {}
  end
  local decoded = vim.json.decode(table.concat(data, "\n"))
  local paths = {}
  for _, vault in pairs(decoded.vaults or {}) do
    if vault.path then
      table.insert(paths, vault.path)
    end
  end
  return paths
end

-- Subfolder (inside the real vault) that out-of-vault files get copied into,
-- so they render with all your Obsidian config rather than in a bare vault.
local SCRATCH_SUBDIR = "nvim-scratch"

local function in_a_vault(file)
  for _, vault in ipairs(obsidian_vaults()) do
    if file:sub(1, #vault + 1) == vault .. "/" then
      return true
    end
  end
  return false
end

-- The real vault that carries your Obsidian config (themes, plugins, settings):
-- a registered vault with a .obsidian/ directory, preferring a top-level one
-- (not another vault nested inside it).
local function primary_vault()
  local candidates = {}
  for _, v in ipairs(obsidian_vaults()) do
    if vim.fn.isdirectory(v .. "/.obsidian") == 1 then
      table.insert(candidates, v)
    end
  end
  table.sort(candidates, function(a, b)
    return #a < #b
  end)
  for _, v in ipairs(candidates) do
    local nested = false
    for _, other in ipairs(candidates) do
      if other ~= v and v:sub(1, #other + 1) == other .. "/" then
        nested = true
        break
      end
    end
    if not nested then
      return v
    end
  end
  return candidates[1]
end

-- Obsidian can only open files that live inside a vault, so mirror the buffer
-- into <real vault>/nvim-scratch/ and open that copy. Editing the copy does not
-- write back to the original.
local function copy_into_vault(file)
  local vault = primary_vault()
  if not vault then
    vim.notify("No Obsidian vault with a .obsidian config was found", vim.log.levels.ERROR)
    return nil
  end
  local dir = vault .. "/" .. SCRATCH_SUBDIR
  vim.fn.mkdir(dir, "p")
  local target = dir .. "/" .. vim.fs.basename(file)
  local ok, err = vim.uv.fs_copyfile(file, target)
  if not ok then
    vim.notify("Could not copy into vault: " .. tostring(err), vim.log.levels.ERROR)
    return nil
  end
  return target
end

local function open_in_obsidian()
  local file = vim.fn.expand("%:p")
  if file == "" then
    vim.notify("Buffer has no file on disk", vim.log.levels.WARN)
    return
  end
  if vim.bo.modified then
    vim.cmd.write()
  end

  local target = file
  if not in_a_vault(file) then
    target = copy_into_vault(file)
    if not target then
      return
    end
    vim.notify("Copied into vault: " .. target, vim.log.levels.INFO)
  end

  vim.ui.open("obsidian://open?path=" .. encode_path(target))
end

return {
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreview", "MarkdownPreviewStop", "MarkdownPreviewToggle" },
    ft = { "markdown" },
    build = function()
      vim.fn["mkdp#util#install"]()
    end,
    init = function()
      vim.g.mkdp_auto_close = 0
      vim.g.mkdp_theme = "dark"
      vim.g.mkdp_filetypes = { "markdown" }

      vim.api.nvim_create_autocmd("FileType", {
        pattern = "markdown",
        group = vim.api.nvim_create_augroup("amr-markdown-view", { clear = true }),
        callback = function(event)
          vim.keymap.set("n", "<leader>mv", "<cmd>MarkdownPreviewToggle<CR>", {
            buffer = event.buf,
            desc = "Markdown: toggle browser preview",
          })
          vim.keymap.set("n", "<leader>mo", open_in_obsidian, {
            buffer = event.buf,
            desc = "Markdown: open in Obsidian",
          })
        end,
      })
    end,
  },
  {
    -- in-buffer rendering: headings, tables, code blocks, checkboxes
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
    ft = { "markdown" },
    opts = {
      render_modes = { "n", "c", "t" },
    },
    keys = {
      { "<leader>mr", "<cmd>RenderMarkdown toggle<CR>", desc = "Markdown: toggle inline rendering" },
    },
  },
}
