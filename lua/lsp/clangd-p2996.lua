local capabilities = vim.tbl_deep_extend('force', {},
  vim.lsp.protocol.make_client_capabilities(),
  require 'blink.cmp'.get_lsp_capabilities {
    textDocument = {
      completion = {
        completionItem = {
          snippetSupport = false,
        },
      },
    },
  },
  {
    offsetEncoding = { 'utf-8', 'utf-16' },
    textDocument = {
      completion = {
        editsNearCursor = true,
      },
    },
  }
)

---@type vim.lsp.Config
return {
  root_markers = { 'Makefile', '.clangd', '.clang-format' },
  capabilities = capabilities,
  cmd = {
    vim.fn.expand('~/opt/clang-p2996/bin/clangd'),
    '--background-index',
    '--clang-tidy',
    '--header-insertion=iwyu',
    '--completion-style=detailed',
    '--function-arg-placeholders',
    '--fallback-style=llvm',
    '--query-driver=/usr/bin/g++',
  },
  init_options = {
    usePlaceholders = true,
    completeUnimported = true,
    clangdFileStatus = true,
  },
}
