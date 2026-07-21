return {
  "nvim-treesitter/nvim-treesitter-textobjects",
  branch = "main", -- must match the branch used by nvim-treesitter
  event = { "BufReadPost", "BufNewFile" },
  dependencies = { "nvim-treesitter/nvim-treesitter" },
  config = function()
    require("nvim-treesitter-textobjects").setup({
      select = {
        -- Automatically jump forward to textobj, similar to targets.vim
        lookahead = true,
      },
      move = {
        set_jumps = true, -- whether to set jumps in the jumplist
      },
    })

    local select = require("nvim-treesitter-textobjects.select")
    local swap = require("nvim-treesitter-textobjects.swap")
    local move = require("nvim-treesitter-textobjects.move")

    local function map_select(lhs, query, desc, group)
      vim.keymap.set({ "x", "o" }, lhs, function()
        select.select_textobject(query, group or "textobjects")
      end, { desc = desc })
    end

    -- You can use the capture groups defined in textobjects.scm
    map_select("a=", "@assignment.outer", "Select outer part of an assignment")
    map_select("i=", "@assignment.inner", "Select inner part of an assignment")
    map_select("l=", "@assignment.lhs", "Select left hand side of an assignment")
    map_select("r=", "@assignment.rhs", "Select right hand side of an assignment")

    -- works for javascript/typescript files (custom capture in after/queries/ecma/textobjects.scm)
    map_select("a:", "@property.outer", "Select outer part of an object property")
    map_select("i:", "@property.inner", "Select inner part of an object property")
    map_select("l:", "@property.lhs", "Select left part of an object property")
    map_select("r:", "@property.rhs", "Select right part of an object property")

    map_select("aa", "@parameter.outer", "Select outer part of a parameter/argument")
    map_select("ia", "@parameter.inner", "Select inner part of a parameter/argument")

    map_select("ai", "@conditional.outer", "Select outer part of a conditional")
    map_select("ii", "@conditional.inner", "Select inner part of a conditional")

    map_select("al", "@loop.outer", "Select outer part of a loop")
    map_select("il", "@loop.inner", "Select inner part of a loop")

    map_select("af", "@call.outer", "Select outer part of a function call")
    map_select("if", "@call.inner", "Select inner part of a function call")

    map_select("am", "@function.outer", "Select outer part of a method/function definition")
    map_select("im", "@function.inner", "Select inner part of a method/function definition")

    map_select("ac", "@class.outer", "Select outer part of a class")
    map_select("ic", "@class.inner", "Select inner part of a class")

    -- swap
    local function map_swap(lhs, fn, query, desc)
      vim.keymap.set("n", lhs, function()
        swap[fn](query)
      end, { desc = desc })
    end

    map_swap("<leader>na", "swap_next", "@parameter.inner", "Swap parameter/argument with next")
    map_swap("<leader>n:", "swap_next", "@property.outer", "Swap object property with next")
    map_swap("<leader>nm", "swap_next", "@function.outer", "Swap function with next")

    map_swap("<leader>pa", "swap_previous", "@parameter.inner", "Swap parameter/argument with previous")
    map_swap("<leader>p:", "swap_previous", "@property.outer", "Swap object property with previous")
    map_swap("<leader>pm", "swap_previous", "@function.outer", "Swap function with previous")

    -- move
    local function map_move(lhs, fn, query, desc, group)
      vim.keymap.set({ "n", "x", "o" }, lhs, function()
        move[fn](query, group or "textobjects")
      end, { desc = desc })
    end

    map_move("]f", "goto_next_start", "@call.outer", "Next function call start")
    map_move("]m", "goto_next_start", "@function.outer", "Next method/function def start")
    map_move("]c", "goto_next_start", "@class.outer", "Next class start")
    map_move("]i", "goto_next_start", "@conditional.outer", "Next conditional start")
    map_move("]l", "goto_next_start", "@loop.outer", "Next loop start")
    -- captures from other query groups than textobjects.scm
    map_move("]s", "goto_next_start", "@local.scope", "Next scope", "locals")
    map_move("]z", "goto_next_start", "@fold", "Next fold", "folds")

    map_move("]F", "goto_next_end", "@call.outer", "Next function call end")
    map_move("]M", "goto_next_end", "@function.outer", "Next method/function def end")
    map_move("]C", "goto_next_end", "@class.outer", "Next class end")
    map_move("]I", "goto_next_end", "@conditional.outer", "Next conditional end")
    map_move("]L", "goto_next_end", "@loop.outer", "Next loop end")

    map_move("[f", "goto_previous_start", "@call.outer", "Prev function call start")
    map_move("[m", "goto_previous_start", "@function.outer", "Prev method/function def start")
    map_move("[c", "goto_previous_start", "@class.outer", "Prev class start")
    map_move("[i", "goto_previous_start", "@conditional.outer", "Prev conditional start")
    map_move("[l", "goto_previous_start", "@loop.outer", "Prev loop start")

    map_move("[F", "goto_previous_end", "@call.outer", "Prev function call end")
    map_move("[M", "goto_previous_end", "@function.outer", "Prev method/function def end")
    map_move("[C", "goto_previous_end", "@class.outer", "Prev class end")
    map_move("[I", "goto_previous_end", "@conditional.outer", "Prev conditional end")
    map_move("[L", "goto_previous_end", "@loop.outer", "Prev loop end")

    local ts_repeat_move = require("nvim-treesitter-textobjects.repeatable_move")

    -- vim way: ; goes to the direction you were moving.
    vim.keymap.set({ "n", "x", "o" }, ";", ts_repeat_move.repeat_last_move)
    vim.keymap.set({ "n", "x", "o" }, ",", ts_repeat_move.repeat_last_move_opposite)

    -- Optionally, make builtin f, F, t, T also repeatable with ; and ,
    vim.keymap.set({ "n", "x", "o" }, "f", ts_repeat_move.builtin_f_expr, { expr = true })
    vim.keymap.set({ "n", "x", "o" }, "F", ts_repeat_move.builtin_F_expr, { expr = true })
    vim.keymap.set({ "n", "x", "o" }, "t", ts_repeat_move.builtin_t_expr, { expr = true })
    vim.keymap.set({ "n", "x", "o" }, "T", ts_repeat_move.builtin_T_expr, { expr = true })
  end,
}
