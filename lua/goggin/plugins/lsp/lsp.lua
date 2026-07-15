return {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
        "hrsh7th/cmp-nvim-lsp",
        { "antosha417/nvim-lsp-file-operations", config = true },
    },
    config = function()
        local cmp_nvim_lsp = require("cmp_nvim_lsp")

        local keymap = vim.keymap.set

        -- disable virtual text
        vim.diagnostic.config({
            virtual_text = false,
        })

        -- add custom key maps
        vim.api.nvim_create_autocmd("LspAttach", {
            group = vim.api.nvim_create_augroup("UserLspConfig", {}),
            callback = function()
                keymap("n", "<leader>lw", vim.lsp.buf.references, {
                    desc = "Find LSP References Of Word Under Cursor",
                })
                keymap("n", "<leader>lr", vim.lsp.buf.rename, {
                    desc = "Rename",
                })
                keymap("n", "<leader>la", vim.lsp.buf.code_action, {
                    desc = "Run Code Action",
                })
                keymap("n", "gd", vim.lsp.buf.definition, {
                    desc = "Go to Definition",
                })
                keymap("n", "gi", vim.lsp.buf.implementation, {
                    desc = "Go to Implementation",
                })
                keymap("n", "gl", vim.diagnostic.open_float, {
                    desc = "Show Diagnostics Info",
                })
                keymap("n", "K", vim.lsp.buf.hover, {
                    desc = "Hover",
                })
            end,
        })

        -- used to enable autocompletion (assign to every lsp server config)
        local capabilities = cmp_nvim_lsp.default_capabilities()

        vim.lsp.config("*", {
            capabilities = capabilities,
        })

        -- Change the Diagnostic symbols in the sign column (gutter)
        local severity = vim.diagnostic.severity
        local mobile_max_columns = 80
        local diagnostic_signs = {
            mobile = {
                [severity.ERROR] = "E ",
                [severity.WARN] = "W ",
                [severity.HINT] = "H ",
                [severity.INFO] = "I ",
            },
            desktop = {
                [severity.ERROR] = " ",
                [severity.WARN] = " ",
                [severity.HINT] = "󰠠 ",
                [severity.INFO] = " ",
            },
        }

        local function update_diagnostic_signs()
            vim.diagnostic.config({
                signs = {
                    text = vim.o.columns <= mobile_max_columns and diagnostic_signs.mobile or diagnostic_signs.desktop,
                },
            })
        end

        update_diagnostic_signs()

        vim.api.nvim_create_autocmd("VimResized", {
            group = vim.api.nvim_create_augroup("ResponsiveDiagnosticSigns", { clear = true }),
            callback = update_diagnostic_signs,
        })

        -- suppress banDropTable lint in .down.sql migration files
        vim.lsp.config("postgres_lsp", {
            handlers = {
                ["textDocument/publishDiagnostics"] = function(err, result, ctx, config)
                    if result and result.uri and result.uri:match("%.down%.sql$") then
                        result.diagnostics = vim.tbl_filter(function(d)
                            local code = d.code or ""
                            return code ~= "banDropTable"
                                and code ~= "safety/banDropTable"
                                and code ~= "lint/safety/banDropTable"
                        end, result.diagnostics)
                    end
                    vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx, config)
                end,
            },
        })

        vim.lsp.config("rust_analyzer", {
            settings = {
                ["rust-analyzer"] = {
                    cargo = {
                        features = "all",
                    },
                    check = {
                        features = "all",
                    },
                },
            },
        })

        -- enable LSP servers not installed through mason
        vim.lsp.enable("rust_analyzer")
    end,
}
