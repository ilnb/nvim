_G.NeoVim = {}

NeoVim.load = function(name)
  if NeoVim.pack_mode then
    if type(name) == 'string' then
      Pack.load(name)
    else
      for _, v in ipairs(name) do
        Pack.load(v)
      end
    end
  else
    require 'lazy'.load { plugins = name }
  end
end

NeoVim.icons = {
  kind = {
    Array         = ' ',
    Boolean       = '󰨙 ',
    Class         = ' ',
    Color         = ' ',
    Control       = ' ',
    Collapsed     = ' ',
    Constant      = '󰏿 ',
    Constructor   = ' ',
    Enum          = ' ',
    EnumMember    = ' ',
    Event         = ' ',
    Field         = ' ',
    File          = ' ',
    Folder        = ' ',
    Function      = '󰊕 ',
    Interface     = ' ',
    Key           = ' ',
    Keyword       = ' ',
    Method        = '󰊕 ',
    Module        = ' ',
    Namespace     = '󰦮 ',
    Null          = ' ',
    Number        = '󰎠 ',
    Object        = ' ',
    Operator      = ' ',
    Package       = ' ',
    Property      = ' ',
    Reference     = ' ',
    Snippet       = '󱄽 ',
    String        = ' ',
    Struct        = '󰆼 ',
    Supermaven    = ' ',
    Text          = ' ', -- 󰉿
    TypeParameter = ' ',
    Unit          = ' ',
    Value         = ' ',
    Variable      = '󰀫 ',
  },

  diagnostics = {
    ERROR = ' ',
    WARN  = ' ',
    INFO  = ' ',
    HINT  = ' ',
    error = ' ',
    warn  = ' ',
    info  = ' ',
    hint  = ' ',
    Error = ' ',
    Warn  = ' ',
    Info  = ' ',
    Hint  = ' ',
  },

  git = {
    -- added    = ' ',
    -- modified = ' ',
    -- removed  = ' ',
    added = '+',
    modified = '~',
    removed = '-',
  },
}

NeoVim.snippets = {
  langs = {
    'c',
    'cpp',
    'zig',
  },
  lang_done = {},
}

NeoVim.lsp = {
  servers = {
    -- asm_lsp          = 'asm',
    -- basedpyright     = 'python',
    -- ccls             = { 'c', 'cpp', 'objc', 'objcpp', 'cuda' },
    clangd           = { 'c', 'objc', 'objcpp', 'cuda' },
    ['clangd-p2996'] = 'cpp',
    c3lsp            = 'c3',
    gopls            = 'go',
    pyright          = 'python',
    lua_ls           = { 'lua', 'nvim-pack' },
    nimls            = 'nim',
    -- nixd             = 'nix',
    -- nil_ls           = 'nix',
    ols              = 'odin',
    -- rust_ls          = 'rust',
    serve_d          = 'd',
    tinymist         = 'typst',
    -- ts_ls            = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
    -- qmlls6           = { 'qml', 'qmljs' },
    zls              = 'zig',
  },

  set_ft  = function()
    local servers = NeoVim.lsp.servers
    for lsp, fts in pairs(servers) do
      local ft = type(fts) == 'string' and { fts } or vim.deepcopy(fts)
      servers[lsp] = { ft = ft }
    end
  end,

  gen_ft  = function()
    local ret = {}
    for _, v in pairs(NeoVim.lsp.servers) do
      vim.list_extend(ret, v.ft --[[@as table]])
    end
    NeoVim.lsp.ft = ret
  end,

  ---@param server string
  ---@return vim.lsp.Config
  config  = function(server)
    local t = NeoVim.lsp.servers[server]
    if not t.opts then
      local ok, cfg = pcall(require, 'lsp.' .. server)
      if not ok then
        vim.notify('Config not found for ' .. server, vim.log.levels.ERROR)
        return {}
      end
      cfg = ok and cfg or {} --[[@as vim.lsp.Config]]
      local f = cfg.on_attach or function() end --[[@as function]]
      cfg.on_attach = function(client, buf)
        require 'utils.lsp'.on_attach(client, buf); f(client, buf)
      end
      cfg.capabilities = vim.tbl_deep_extend('force', require 'utils.lsp'.capabilities, cfg.capabilities or {})
      cfg.name = server
      if not cfg.root_dir then
        cfg.root_markers = cfg.root_markers or {}
        if not vim.tbl_contains(cfg.root_markers, '.git') then
          vim.list_extend(cfg.root_markers, { '.git' })
        end
        cfg.root_dir = vim.fs.root(0, cfg.root_markers) or vim.uv.cwd()
      end
      cfg.filetypes = t.ft --[[@as table]]
      t.opts = cfg
      vim.lsp.config(server, cfg)
    end
    if not t.enabled then
      t.enabled = true
      vim.lsp.enable(server)
    end
    return t.opts
  end,

  ---@param server string
  start   = function(server)
    local opts = NeoVim.lsp.config(server)
    if vim.tbl_isempty(opts) then return end
    vim.lsp.start(opts)
  end
}

NeoVim.lsp.set_ft()
NeoVim.lsp.gen_ft()
