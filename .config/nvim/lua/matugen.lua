 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#141312',
    base01 = '#201f1f',
    base02 = '#2b2a29',
    base03 = '#959087',
    base04 = '#cbc6bc',
    base05 = '#e6e2e0',
    base06 = '#e6e2e0',
    base07 = '#e6e2e0',
    base08 = '#ffb4ab',
    base09 = '#c5c7bf',
    base0A = '#cac6c0',
    base0B = '#cbc6bb',
    base0C = '#c5c7bf',
    base0D = '#cbc6bb',
    base0E = '#cac6c0',
    base0F = '#e7e2dc',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e6e2e0',          bg = '#141312' })
  hi('TelescopeBorder',         { fg = '#959087',             bg = '#141312' })
  hi('TelescopePromptNormal',   { fg = '#e6e2e0',          bg = '#141312' })
  hi('TelescopePromptBorder',   { fg = '#959087',             bg = '#141312' })
  hi('TelescopePromptPrefix',   { fg = '#cbc6bb',             bg = '#141312' })
  hi('TelescopePromptCounter',  { fg = '#cbc6bc',  bg = '#141312' })
  hi('TelescopePromptTitle',    { fg = '#141312',             bg = '#cbc6bb' })
  hi('TelescopePreviewTitle',   { fg = '#141312',             bg = '#cac6c0' })
  hi('TelescopeResultsTitle',   { fg = '#141312',             bg = '#c5c7bf' })
  hi('TelescopeSelection',      { fg = '#e6e2e0',          bg = '#2b2a29' })
  hi('TelescopeSelectionCaret', { fg = '#cbc6bb',             bg = '#2b2a29' })
  hi('TelescopeMatching',       { fg = '#cbc6bb',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e6e2e0',          bg = '#141312' })
  hi('MiniPickBorder',         { fg = '#959087',             bg = '#141312' })
  hi('MiniPickPrompt',   { fg = '#e6e2e0',          bg = '#141312' })
  hi('MiniPickPromptPrefix',   { fg = '#cbc6bb',             bg = '#141312' })
  hi('MiniPickBorderText',    { fg = '#141312',             bg = '#cbc6bb' })
  hi('MiniPickMatchCurrent',      { fg = '#e6e2e0',          bg = '#2b2a29' })
  hi('MiniPickPromptCaret', { fg = '#cbc6bb',             bg = '#2b2a29' })
  hi('MiniPickMatchRanges',       { fg = '#cbc6bb',             bold = true })
end

-- Register a signal handler for SIGUSR1 (matugen updates).
-- The handler re-requires this module, which re-runs the code below, so the
-- previous handle is stopped first; otherwise handlers double on every signal.
if _G.__matugen_signal then
  _G.__matugen_signal:stop()
  _G.__matugen_signal:close()
end

local signal = vim.uv.new_signal()
_G.__matugen_signal = signal
signal:start(
  'sigusr1',
  vim.schedule_wrap(function()
    package.loaded['matugen'] = nil
    require('matugen').setup()
  end)
)

return M
