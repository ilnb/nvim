local function augroup(name)
  return vim.api.nvim_create_augroup('root_' .. name, { clear = true })
end

local create = vim.api.nvim_create_autocmd

-- Check if we need to reload the file when it changed
create({ 'FocusGained', 'TermClose', 'TermLeave' }, {
  group = augroup 'checktime',
  callback = function()
    if vim.o.buftype ~= 'nofile' then
      vim.cmd('checktime')
    end
  end,
})

-- Highlight on yank and paste
create({ 'TextYankPost', 'TextPutPost' }, {
  group = augroup 'highlight_yank',
  callback = function()
    vim.hl.hl_op()
  end,
})

-- resize splits if window got resized
create({ 'VimResized' }, {
  group = augroup 'resize_splits',
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd 'tabdo wincmd ='
    vim.cmd('tabnext ' .. current_tab)
  end,
})

-- go to last loc when opening a buffer
create('BufReadPost', {
  group = augroup 'last_loc',
  callback = function(event)
    local exclude = { 'gitcommit' }
    local buf = event.buf
    if vim.tbl_contains(exclude, vim.bo[buf].filetype) or vim.b[buf].last_loc_restored then
      return
    end
    vim.b[buf].last_loc_restored = true
    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    local lcount = vim.api.nvim_buf_line_count(buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- close some filetypes with <q>
create('FileType', {
  group = augroup 'close_with_q',
  pattern = {
    'PlenaryTestPopup',
    'checkhealth',
    'dbout',
    'gitsigns-blame',
    'grug-far',
    'help',
    'lspinfo',
    'neotest-output',
    'neotest-output-panel',
    'neotest-summary',
    'notify',
    'qf',
    'spectre_panel',
    'startuptime',
    'tsplayground',
  },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.schedule(function()
      vim.keymap.set('n', 'q', function()
        vim.cmd('close')
        pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
      end, {
        buffer = event.buf,
        silent = true,
        desc = 'Quit buffer',
      })
    end)
  end,
})

-- make it easier to close man-files when opened inline
create('FileType', {
  group = augroup 'man_unlisted',
  pattern = { 'man' },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
  end,
})

-- wrap and check for spell in text filetypes
create('FileType', {
  group = augroup 'wrap_spell',
  pattern = { 'text', 'plaintex', 'typst', 'gitcommit', 'markdown' },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

-- Fix conceallevel for json files
create({ 'FileType' }, {
  group = augroup 'json_conceal',
  pattern = { 'json', 'jsonc', 'json5' },
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})

-- Auto create dir when saving a file, in case some intermediate directory does not exist
create({ 'BufWritePre' }, {
  group = augroup 'auto_create_dir',
  callback = function(event)
    if event.match:match '^%w%w+:[\\/][\\/]' then
      return
    end
    local file = vim.uv.fs_realpath(event.match) or event.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ':p:h'), 'p')
  end,
})

-- enable snacks indent guides for new files
create('BufNewFile', {
  callback = function()
    local ok, idt = pcall(require, 'snacks.indent')
    if ok then
      idt.enable()
    end
  end
})

-- # comment symbol for asm
create('FileType', {
  pattern = 'asm',
  callback = function()
    vim.bo.commentstring = '# %s'
  end
})

-- diagnostics config
create('User', {
  pattern = 'VeryLazy',
  callback = function()
    vim.diagnostic.config {
      float = { border = 'rounded' },
      update_in_insert = false,
      virtual_text = {
        current_line = nil,
        spacing = 4,
        source = 'if_many',
        prefix = '●',
      },
      severity_sort = true,
      signs = {
        text = NeoVim.icons.diagnostics,
      },
    }

    local hl = vim.api.nvim_set_hl
    local get = vim.api.nvim_get_hl
    local uc = { 'DiagnosticUnderlineWarn', 'DiagnosticUnderlineInfo', 'DiagnosticUnderlineHint' }
    local ul = { 'DiagnosticUnderlineError' }

    for _, name in ipairs(uc) do
      local ex = get(0, { name = name, link = false })
      ex.undercurl = true
      ex.underline = nil
      hl(0, name, ex --[[@as table]])
    end

    for _, name in ipairs(ul) do
      local ex = get(0, { name = name, link = false })
      ex.underline = true
      ex.undercurl = nil
      hl(0, name, ex --[[@as table]])
    end
  end
})

-- open embedded markdown files in lsp hover
create('FileType', {
  pattern = 'noice',
  callback = function()
    local buf = vim.api.nvim_get_current_buf()
    local bt = vim.api.nvim_get_option_value('buftype', { buf = buf })
    if bt ~= 'nofile' then return end

    vim.keymap.set('n', '<leader><cr>', function()
      local line = vim.api.nvim_get_current_line()
      local col = vim.api.nvim_win_get_cursor(0)[2] + 1

      -- expand left to find '['
      local start_idx = col
      while start_idx > 1 and line:sub(start_idx, start_idx) ~= '[' do
        start_idx = start_idx - 1
      end

      -- expand right to find ']'
      local end_idx = col
      while end_idx <= #line and line:sub(end_idx, end_idx) ~= ']' do
        end_idx = end_idx + 1
      end

      -- extract target in parentheses immediately after ']'
      local target = line:sub(end_idx + 2, line:find(')', end_idx + 2) - 1)

      if target and target:match '^file:' then
        local path, lnum = target:match('^file:(.+)#L(%d+)$')
        if not path then path = target:sub(6) end

        local buf_name = vim.api.nvim_buf_get_name(buf)

        -- already have the file open
        if vim.fn.fnamemodify(buf_name, ':p') == path then
          if lnum then vim.cmd('norm!' .. lnum .. 'G') end
          return
        end

        -- have it open in another window
        local ex = vim.fn.bufnr(path)
        if ex ~= -1 then
          for _, win in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_get_buf(win) == ex then
              vim.api.nvim_set_current_win(win)
              if lnum then vim.cmd('norm!' .. lnum .. 'G') end
              return
            end
          end
        end

        -- new file to open
        vim.cmd 'quit'
        vim.cmd('split ' .. path)
        if lnum then vim.cmd('norm!' .. lnum .. 'G') end
      end
    end, { buffer = buf, desc = 'Open the linked file' })
  end,
})

-- remove line in qflist
create('FileType', {
  pattern = 'qf',
  callback = function(ev)
    vim.keymap.set('n', 'dd', function()
      local idx = vim.fn.line '.'
      local qf = vim.fn.getqflist()
      table.remove(qf, idx)
      vim.fn.setqflist(qf, 'r')
      vim.cmd.copen()
    end, { buf = ev.buf })
  end
})

-- load the markdown preview coee for markdown filetypes
create('FileType', {
  pattern = 'markdown',
  callback = function()
    require 'utils.markdown'
  end
})

create('LspTokenUpdate', {
  callback = function(ev)
    -- preserve try catch treesitter highlight in zig
    if vim.bo[ev.buf].filetype == 'zig' then
      if vim.bo[ev.buf].filetype ~= 'zig' then return end

      local token = ev.data.token
      if token.type ~= 'keyword' then return end

      local captures = vim.treesitter.get_captures(ev.buf, { token.line, token.start_col })

      for _, capture in ipairs(captures) do
        if capture.capture == 'keyword.exception' then
          vim.lsp.semantic_tokens.highlight_token(
            token,
            ev.buf,
            ev.data.client_id,
            '@keyword.exception',
            { priority = 128 }
          )
          return
        end
      end
      return
    end

    -- highlight c3 `self` as a builtin
    if vim.bo[ev.buf].filetype == 'c3' then
      local token = ev.data.token
      if token.type ~= 'parameter' then return end

      local text = vim.api.nvim_buf_get_text(
        ev.buf,
        token.line,
        token.start_col,
        token.end_line,
        token.end_col
      )

      if table.concat(text) ~= 'self' then return end

      vim.lsp.semantic_tokens.highlight_token(
        token,
        ev.buf,
        ev.data.client_id,
        '@variable.builtin.c3',
        { priority = 128 }
      )
      return
    end
  end
})

-- force kanagawa for snacks dashboard
local grp = augroup 'dashboard_colors'

local base = NeoVim.color_scheme
local applying = false

local function apply(target)
  if vim.g.colors_name == target then return end
  applying = true
  NeoVim.load(target)
  pcall(vim.cmd.colorscheme, target)
  applying = false
end

-- Track manual colorscheme changes so the dashboard override never clobbers them.
create('ColorScheme', {
  group = grp,
  callback = function(ev)
    if applying then return end
    base = ev.match
    NeoVim.color_scheme = ev.match
  end,
})

create('User', {
  group = grp,
  pattern = 'SnacksDashboardOpened',
  nested = true,
  callback = function() apply 'kanagawa' end,
})

create('User', {
  group = grp,
  pattern = 'SnacksDashboardClosed',
  nested = true,
  callback = function() apply(base) end,
})
