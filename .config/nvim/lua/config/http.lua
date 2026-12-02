local M = {}

function M.run_request()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local start = vim.fn.line(".")
  local request_line

  for line = start, 1, -1 do
    if lines[line]:match("^%s*[%w]+%s+%S+") then
      request_line = line
      break
    end
    if lines[line]:match("^%s*###") then
      break
    end
  end

  if not request_line then
    vim.notify("No HTTP request found above the cursor", vim.log.levels.ERROR)
    return
  end

  local method, url = lines[request_line]:match("^%s*(%w+)%s+(%S+)")
  local args = { "--silent", "--show-error", "--include", "--request", method }
  local body = {}
  local in_body = false

  for line = request_line + 1, #lines do
    local value = lines[line]
    if value:match("^%s*###") then
      break
    elseif not in_body and value == "" then
      in_body = true
    elseif not in_body and value:match("^[%w%-]+:") then
      table.insert(args, "--header")
      table.insert(args, value)
    elseif in_body then
      table.insert(body, value)
    end
  end

  if #body > 0 then
    table.insert(args, "--data-binary")
    table.insert(args, table.concat(body, "\n"))
  end
  table.insert(args, url)

  vim.system(vim.list_extend({ "curl" }, args), { text = true }, function(result)
    vim.schedule(function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_name(buf, "HTTP Response")
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(result.stdout or result.stderr or "", "\n"))
      vim.bo[buf].filetype = "httpResponse"
      vim.cmd("botright new")
      vim.api.nvim_win_set_buf(0, buf)
      if result.code ~= 0 then
        vim.notify("HTTP request failed (curl exit " .. result.code .. ")", vim.log.levels.ERROR)
      end
    end)
  end)
end

return M
