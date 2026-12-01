 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#131314',
    base01 = '#1f2020',
    base02 = '#2a2a2b',
    base03 = '#8e9196',
    base04 = '#c4c6cc',
    base05 = '#e4e2e3',
    base06 = '#e4e2e3',
    base07 = '#e4e2e3',
    base08 = '#ffb4ab',
    base09 = '#d5c0d3',
    base0A = '#c3c7cd',
    base0B = '#bbc8d8',
    base0C = '#d5c0d3',
    base0D = '#bbc8d8',
    base0E = '#c3c7cd',
    base0F = '#dfe3ea',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e4e2e3',          bg = '#131314' })
  hi('TelescopeBorder',         { fg = '#8e9196',             bg = '#131314' })
  hi('TelescopePromptNormal',   { fg = '#e4e2e3',          bg = '#131314' })
  hi('TelescopePromptBorder',   { fg = '#8e9196',             bg = '#131314' })
  hi('TelescopePromptPrefix',   { fg = '#bbc8d8',             bg = '#131314' })
  hi('TelescopePromptCounter',  { fg = '#c4c6cc',  bg = '#131314' })
  hi('TelescopePromptTitle',    { fg = '#131314',             bg = '#bbc8d8' })
  hi('TelescopePreviewTitle',   { fg = '#131314',             bg = '#c3c7cd' })
  hi('TelescopeResultsTitle',   { fg = '#131314',             bg = '#d5c0d3' })
  hi('TelescopeSelection',      { fg = '#e4e2e3',          bg = '#2a2a2b' })
  hi('TelescopeSelectionCaret', { fg = '#bbc8d8',             bg = '#2a2a2b' })
  hi('TelescopeMatching',       { fg = '#bbc8d8',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e4e2e3',          bg = '#131314' })
  hi('MiniPickBorder',         { fg = '#8e9196',             bg = '#131314' })
  hi('MiniPickPrompt',   { fg = '#e4e2e3',          bg = '#131314' })
  hi('MiniPickPromptPrefix',   { fg = '#bbc8d8',             bg = '#131314' })
  hi('MiniPickBorderText',    { fg = '#131314',             bg = '#bbc8d8' })
  hi('MiniPickMatchCurrent',      { fg = '#e4e2e3',          bg = '#2a2a2b' })
  hi('MiniPickPromptCaret', { fg = '#bbc8d8',             bg = '#2a2a2b' })
  hi('MiniPickMatchRanges',       { fg = '#bbc8d8',             bold = true })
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
