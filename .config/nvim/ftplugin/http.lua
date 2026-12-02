vim.keymap.set("n", "<leader>Rr", function()
  require("config.http").run_request()
end, { buffer = true, desc = "Run HTTP request with curl" })
