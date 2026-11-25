--- Selects one Rust formatting provider for stylesheet and ordinary Rust buffers.
---
--- Stylesheets use the Leptatui proxy; other Rust buffers prefer the existing
--- none-ls pipeline. Non-Rust buffers retain their normal formatting behavior.

local M = {}

--- Detects stylesheet invocations, including qualified names and imported aliases.
---
---@param bufnr integer Buffer whose current text should be inspected.
---@return boolean contains Whether a stylesheet invocation is present.
---
function M.contains_stylesheet(bufnr)
    local names = { stylesheet = true }
    local ok, parser = pcall(vim.treesitter.get_parser, bufnr, "rust")
    if ok and parser then
        local parsed, trees = pcall(parser.parse, parser)
        if parsed and trees[1] then
            local invocations = {}
            --- Collects imports and macro names from actual Rust syntax nodes.
            ---
            ---@param node TSNode Current syntax node.
            ---
            local function visit(node)
                if node:type() == "use_declaration" then
                    local text = vim.treesitter.get_node_text(node, bufnr)
                    for alias in text:gmatch("stylesheet%s+as%s+([%w_]+)") do
                        names[alias] = true
                    end
                elseif node:type() == "macro_invocation" then
                    local macro = node:field("macro")[1]
                    if macro then
                        local text = vim.treesitter.get_node_text(macro, bufnr)
                        invocations[#invocations + 1] = text:match("([%w_]+)$")
                    end
                end
                for child in node:iter_children() do
                    visit(child)
                end
            end
            visit(trees[1]:root())
            for _, name in ipairs(invocations) do
                if names[name] then
                    return true
                end
            end
            return false
        end
    end
    -- A conservative fallback can select the same Rust pipeline for an extra
    -- buffer, but never applies stylesheet edits to strings or comments.
    local text = table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), "\n")
    for alias in text:gmatch("stylesheet%s+as%s+([%w_]+)") do
        names[alias] = true
    end
    for name in text:gmatch("([%w_]+)%s*!%s*[%{%(%[]") do
        if names[name] then
            return true
        end
    end
    return false
end

--- Reports whether the stylesheet-aware Rust client can format this buffer.
---
---@param bufnr integer Buffer being formatted.
---@return boolean preferred Whether none-ls should defer to the proxy.
---
function M.prefer_proxy(bufnr)
    if vim.bo[bufnr].filetype ~= "rust" or not M.contains_stylesheet(bufnr) then
        return false
    end
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/formatting" })) do
        if client.name == "rust_analyzer" then
            return true
        end
    end
    return false
end

--- Formats the current buffer with one Rust provider and waits before saving.
---
function M.format()
    local bufnr = vim.api.nvim_get_current_buf()
    local selected
    if vim.bo[bufnr].filetype == "rust" then
        local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/formatting" })
        local preferred = M.prefer_proxy(bufnr) and "rust_analyzer" or "null-ls"
        for _, client in ipairs(clients) do
            if client.name == preferred then
                selected = client.id
                break
            end
        end
        selected = selected or (clients[1] and clients[1].id)
    end
    vim.lsp.buf.format({
        bufnr = bufnr,
        async = false,
        timeout_ms = 10000,
        filter = selected and function(client)
            return client.id == selected
        end or nil,
    })
end

return M
