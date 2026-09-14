local M = {}

M._colors = nil
M._theme_name = nil

local home = os.getenv("HOME")
local theme_state_dir = home .. "/.local/state/omarchy/current"
local generated_palette = theme_state_dir .. "/theme/goggin-neovim.lua"

local function read_file(path)
    local f = io.open(path, "r")
    if not f then
        return nil
    end
    local content = f:read("*a")
    f:close()
    return content
end

local function get_theme_name()
    local content = read_file(theme_state_dir .. "/theme.name")
    if content then
        return content:match("^%s*(.-)%s*$")
    end
    return nil
end

local function load_generated_palette()
    local chunk = loadfile(generated_palette)
    if not chunk then
        return nil
    end

    local ok, colors = pcall(chunk)
    if ok and type(colors) == "table" then
        return colors
    end

    return nil
end

local default_colors = {
    bg = "#0f191c",
    fg = "#426644",
    black = "#0f191c",
    red = "#E83151",
    green = "#82d967",
    yellow = "#ffd700",
    blue = "#227358",
    magenta = "#663F46",
    cyan = "#50b45a",
    white = "#97ABB1",
    bright_black = "#688060",
    bright_red = "#E83151",
    bright_green = "#90d762",
    bright_yellow = "#faff00",
    bright_blue = "#227358",
    bright_magenta = "#663F46",
    bright_cyan = "#2fc079",
    bright_white = "#97ABB1",
    cursor = "#383838",
    cursor_text = "#00ff00",
    selection = "#18281e",
    selected_text = "#00ff87",
    link = "#2fc079",
    comment = "#304f59",
    accent = "#227358",
}

local function load_colors()
    return load_generated_palette() or default_colors
end

local function relative_luminance(hex)
    if type(hex) ~= "string" then
        return nil
    end

    local red, green, blue = hex:match("^#?(%x%x)(%x%x)(%x%x)$")
    if not red then
        return nil
    end

    local function linearize(channel)
        channel = tonumber(channel, 16) / 255
        if channel <= 0.04045 then
            return channel / 12.92
        end
        return ((channel + 0.055) / 1.055) ^ 2.4
    end

    return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
end

local function contrast_ratio(foreground, background)
    local foreground_luminance = relative_luminance(foreground)
    local background_luminance = relative_luminance(background)
    if not foreground_luminance or not background_luminance then
        return nil
    end

    local lighter = math.max(foreground_luminance, background_luminance)
    local darker = math.min(foreground_luminance, background_luminance)
    return (lighter + 0.05) / (darker + 0.05)
end

local function selection_foreground(colors)
    local selected_text_ratio = contrast_ratio(colors.selected_text, colors.selection)
    if selected_text_ratio and selected_text_ratio >= 4.5 then
        return colors.selected_text
    end

    local best_color = colors.selected_text or colors.fg
    local best_ratio = selected_text_ratio or 0
    for _, candidate in ipairs({ colors.black, colors.bright_white, colors.bg, colors.fg }) do
        local ratio = contrast_ratio(candidate, colors.selection)
        if ratio and ratio > best_ratio then
            best_color = candidate
            best_ratio = ratio
        end
    end

    return best_color
end

local function apply_highlights(colors)
    vim.cmd("highlight clear")
    if vim.fn.exists("syntax_on") == 1 then
        vim.cmd("syntax reset")
    end

    vim.g.colors_name = "omarchy"

    local set = vim.api.nvim_set_hl
    local selected_text = selection_foreground(colors)

    -- Editor highlights
    set(0, "Normal", { fg = colors.fg, bg = "None" })
    set(0, "NormalFloat", { fg = colors.fg, bg = colors.bg })
    set(0, "Cursor", { fg = colors.cursor_text, bg = colors.cursor })
    set(0, "CursorLine", { bg = "None" })
    set(0, "CursorColumn", { bg = colors.bright_black })
    set(0, "ColorColumn", { bg = colors.bright_black })
    set(0, "LineNr", { fg = colors.white })
    set(0, "CursorLineNr", { fg = colors.yellow, bold = true })
    set(0, "Visual", { fg = selected_text, bg = colors.selection })
    set(0, "VisualNOS", { fg = selected_text, bg = colors.selection })
    set(0, "Search", { fg = colors.black, bg = colors.yellow })
    set(0, "IncSearch", { fg = colors.black, bg = colors.bright_yellow })

    -- Syntax highlighting
    set(0, "Comment", { fg = colors.comment, italic = true })
    set(0, "Constant", { fg = colors.red })
    set(0, "String", { fg = colors.green })
    set(0, "Character", { fg = colors.green })
    set(0, "Number", { fg = colors.red })
    set(0, "Boolean", { fg = colors.red })
    set(0, "Float", { fg = colors.red })
    set(0, "Identifier", { fg = colors.cyan })
    set(0, "Function", { fg = colors.blue })
    set(0, "Statement", { fg = colors.magenta })
    set(0, "Conditional", { fg = colors.magenta })
    set(0, "Repeat", { fg = colors.magenta })
    set(0, "Label", { fg = colors.magenta })
    set(0, "Operator", { fg = colors.bright_red })
    set(0, "Keyword", { fg = colors.magenta })
    set(0, "Exception", { fg = colors.magenta })
    set(0, "PreProc", { fg = colors.yellow })
    set(0, "Include", { fg = colors.yellow })
    set(0, "Define", { fg = colors.yellow })
    set(0, "Macro", { fg = colors.yellow })
    set(0, "PreCondit", { fg = colors.yellow })
    set(0, "Type", { fg = colors.blue })
    set(0, "StorageClass", { fg = colors.blue })
    set(0, "Structure", { fg = colors.blue })
    set(0, "Typedef", { fg = colors.blue })
    set(0, "Special", { fg = colors.bright_cyan })
    set(0, "SpecialChar", { fg = colors.bright_cyan })
    set(0, "Tag", { fg = colors.bright_cyan })
    set(0, "Delimiter", { fg = colors.fg })
    set(0, "SpecialComment", { fg = colors.bright_cyan })
    set(0, "Debug", { fg = colors.bright_cyan })
    set(0, "Underlined", { fg = colors.link, underline = true })
    set(0, "Error", { fg = colors.bright_red, bg = colors.bg })
    set(0, "Todo", { fg = colors.bright_yellow, bg = colors.bg, bold = true })

    -- UI elements
    set(0, "Pmenu", { fg = colors.fg, bg = colors.bg })
    set(0, "PmenuSel", { fg = selected_text, bg = colors.selection })
    set(0, "PmenuSbar", { bg = colors.bright_black })
    set(0, "PmenuThumb", { bg = colors.white })
    set(0, "StatusLine", { fg = colors.fg, bg = colors.bright_black })
    set(0, "StatusLineNC", { fg = colors.white, bg = colors.black })
    set(0, "TabLine", { fg = colors.white, bg = "None" })
    set(0, "TabLineFill", { bg = "None" })
    set(0, "TabLineSel", { fg = colors.fg, bg = "None" })
    set(0, "WildMenu", { fg = selected_text, bg = colors.selection })
    set(0, "VertSplit", { fg = colors.bright_black })
    set(0, "Folded", { fg = colors.white, bg = colors.bright_black })
    set(0, "FoldColumn", { fg = colors.white, bg = colors.bg })
    set(0, "SignColumn", { fg = colors.white, bg = "None" })
    set(0, "MatchParen", { fg = colors.bright_yellow, bg = "None", bold = true })

    -- Diff highlighting
    set(0, "DiffAdd", { fg = colors.green, bg = colors.bg })
    set(0, "DiffChange", { fg = colors.yellow, bg = colors.bg })
    set(0, "DiffDelete", { fg = colors.red, bg = colors.bg })
    set(0, "DiffText", { fg = colors.bright_yellow, bg = colors.bg, bold = true })

    -- Git signs
    set(0, "GitSignsAdd", { fg = colors.green })
    set(0, "GitSignsChange", { fg = colors.yellow })
    set(0, "GitSignsDelete", { fg = colors.red })

    -- LSP diagnostics
    set(0, "DiagnosticError", { fg = colors.bright_red })
    set(0, "DiagnosticWarn", { fg = colors.yellow })
    set(0, "DiagnosticInfo", { fg = colors.cyan })
    set(0, "DiagnosticHint", { fg = colors.bright_cyan })

    -- TreeSitter
    set(0, "@comment", { link = "Comment" })
    set(0, "@constant", { link = "Constant" })
    set(0, "@string", { link = "String" })
    set(0, "@number", { link = "Number" })
    set(0, "@boolean", { link = "Boolean" })
    set(0, "@function", { link = "Function" })
    set(0, "@keyword", { link = "Keyword" })
    set(0, "@operator", { link = "Operator" })
    set(0, "@type", { link = "Type" })
    set(0, "@variable", { fg = colors.fg })
    set(0, "@property", { fg = colors.cyan })
    set(0, "@parameter", { fg = colors.bright_red })

    -- Telescope
    set(0, "TelescopeSelection", { fg = colors.bg, bg = colors.accent })
    set(0, "TelescopeSelectionCaret", { fg = colors.bg, bg = colors.accent })

    -- CodeDiff
    set(0, "CodeDiffExplorerSelected", { bg = colors.bg })
end

function M.get_lualine_theme()
    local colors = M._colors or load_colors()
    return {
        normal = {
            a = { bg = colors.blue, fg = colors.bg, gui = "bold" },
            b = { bg = colors.bg, fg = colors.fg },
            c = { bg = colors.bg, fg = colors.fg },
        },
        insert = {
            a = { bg = colors.green, fg = colors.bg, gui = "bold" },
            b = { bg = colors.bg, fg = colors.fg },
            c = { bg = colors.bg, fg = colors.fg },
        },
        visual = {
            a = { bg = colors.magenta, fg = colors.bg, gui = "bold" },
            b = { bg = colors.bg, fg = colors.fg },
            c = { bg = colors.bg, fg = colors.fg },
        },
        command = {
            a = { bg = colors.yellow, fg = colors.bg, gui = "bold" },
            b = { bg = colors.bg, fg = colors.fg },
            c = { bg = colors.bg, fg = colors.fg },
        },
        replace = {
            a = { bg = colors.red, fg = colors.bg, gui = "bold" },
            b = { bg = colors.bg, fg = colors.fg },
            c = { bg = colors.bg, fg = colors.fg },
        },
        inactive = {
            a = { bg = colors.bright_black, fg = colors.white, gui = "bold" },
            b = { bg = colors.bright_black, fg = colors.white },
            c = { bg = colors.bright_black, fg = colors.white },
        },
    }
end

function M.setup()
    M._theme_name = get_theme_name()
    M._colors = load_colors()
    apply_highlights(M._colors)
end

function M.reload()
    local name = get_theme_name()
    if name == M._theme_name then
        return
    end
    M.setup()
    pcall(function()
        require("lualine").setup({ options = { theme = M.get_lualine_theme() } })
    end)
end

return M
