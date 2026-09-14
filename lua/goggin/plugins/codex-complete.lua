local local_plugin_path = vim.fn.expand("~/Projects/codex-complete.nvim")
local local_plugin = vim.uv.fs_stat(local_plugin_path)

local plugin = {
    name = "codex-complete.nvim",
    lazy = false,
    config = function()
        require("codex_complete").setup({
            codex = {
                command = { "mise", "x", "codex", "--", "codex" },
            },
        })
    end,
}

if local_plugin and local_plugin.type == "directory" then
    plugin.dir = local_plugin_path
else
    plugin[1] = "joegoggin/codex-complete.nvim"
end

return plugin
