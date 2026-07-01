local M = {}

local line_changes_ns = vim.api.nvim_create_namespace("goggin_issue_line_changes")
local line_changes_augroup = vim.api.nvim_create_augroup("GogginIssueLineChanges", { clear = false })

local function warn(message)
    vim.notify(message, vim.log.levels.WARN)
end

local function current_line()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""

    return row, line
end

local function line_at(row)
    return vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
end

local function trim(value)
    return value:match("^%s*(.-)%s*$")
end

local function escape_pattern(value)
    return value:gsub("([^%w])", "%%%1")
end

local function fence_start(line)
    local marker, info = line:match("^%s*(```+)%s*([^%s`]*)")
    if marker then
        return marker, info
    end

    marker, info = line:match("^%s*(~~~+)%s*([^%s~]*)")
    if marker then
        return marker, info
    end

    return nil, nil
end

local function fence_end(line, marker)
    if not marker then
        return false
    end

    local escaped_marker = escape_pattern(marker)
    return line:match("^%s*" .. escaped_marker .. "%s*$") ~= nil
end

local function is_diff_info(info)
    return (info or ""):lower() == "diff"
end

local function diff_fence_rows(max_row)
    local rows = {}
    local in_fence = false
    local in_diff_fence = false
    local active_marker = nil

    for row = 1, max_row do
        local line = line_at(row)

        if in_fence then
            if in_diff_fence then
                rows[row] = true
            end

            if fence_end(line, active_marker) then
                in_fence = false
                in_diff_fence = false
                active_marker = nil
            end
        else
            local marker, info = fence_start(line)
            if marker then
                in_fence = true
                in_diff_fence = is_diff_info(info)
                active_marker = marker
            end
        end
    end

    return rows
end

local function cleaned_diff_lines(lines, source_rows)
    local max_row = 0

    for _, row in ipairs(source_rows) do
        if row > max_row then
            max_row = row
        end
    end

    local rows_in_diff_fences = diff_fence_rows(max_row)
    local cleaned = vim.deepcopy(lines)

    for index, line in ipairs(cleaned) do
        if rows_in_diff_fences[source_rows[index]] and line:match("^%+") then
            cleaned[index] = line:sub(2)
        end
    end

    return cleaned
end

local function copy_to_registers(lines, register_type)
    vim.fn.setreg("+", lines, register_type)
    vim.fn.setreg('"', lines, register_type)
end

local function save_current_buffer()
    if vim.bo.buftype ~= "" then
        return
    end

    if vim.api.nvim_buf_get_name(0) == "" then
        warn("Markdown checkbox toggled, but buffer has no file name to save")
        return
    end

    local ok, err = pcall(vim.cmd, "silent update")
    if not ok then
        warn("Markdown checkbox toggled, but save failed: " .. err)
    end
end

local function jump_to_matching_line(pattern, missing_message)
    local line_count = vim.api.nvim_buf_line_count(0)

    for row = 1, line_count do
        local line = line_at(row)
        if line:match(pattern) then
            vim.api.nvim_win_set_cursor(0, { row, 0 })
            return true
        end
    end

    warn(missing_message)
    return false
end

local function current_step_number()
    local current_row = vim.api.nvim_win_get_cursor(0)[1]

    for row = current_row, 1, -1 do
        local line = line_at(row)
        local step_number = line:match("^###%s+Step%s+(%d+)%s*$")

        if step_number then
            return step_number
        end
    end

    return nil
end

local function current_test_command()
    local _, line = current_line()

    return line:match("^%s*[-*+]%s+%[[ xX]%]%s+Run%s+`([^`]+)`")
end

local function is_confirm_checkmark(line)
    return line:match("^%s*[-*+]%s+%[[ xX]%]%s+Confirm%s+") ~= nil
end

local function useful_commands_block()
    local line_count = vim.api.nvim_buf_line_count(0)
    local heading_row = nil

    for row = 1, line_count do
        if line_at(row):match("^###%s+Useful commands%s*$") then
            heading_row = row
            break
        end
    end

    if not heading_row then
        return nil, nil
    end

    local fence_start = nil

    for row = heading_row + 1, line_count do
        local line = line_at(row)

        if line:match("^###%s+") then
            return nil, nil
        end

        if line:match("^```%s*[%w_-]*%s*$") then
            fence_start = row
            break
        end
    end

    if not fence_start then
        return nil, nil
    end

    for row = fence_start + 1, line_count do
        if line_at(row):match("^```%s*$") then
            return fence_start + 1, row - 1
        end
    end

    return fence_start + 1, line_count
end

local function current_useful_command()
    local row, line = current_line()
    local start_row, end_row = useful_commands_block()

    if not start_row or row < start_row or row > end_row then
        return nil
    end

    local command = trim(line)
    if command == "" then
        return nil
    end

    return command
end

local function confirm_checkmark_rows()
    local rows = {}
    local line_count = vim.api.nvim_buf_line_count(0)

    for row = 1, line_count do
        if is_confirm_checkmark(line_at(row)) then
            table.insert(rows, row)
        end
    end

    return rows
end

local function current_confirm_checkmark_index()
    local current_row, line = current_line()

    if not is_confirm_checkmark(line) then
        return nil
    end

    for index, row in ipairs(confirm_checkmark_rows()) do
        if row == current_row then
            return index
        end
    end

    return nil
end

local function rg_command_rows()
    local rows = {}
    local start_row, end_row = useful_commands_block()

    if not start_row then
        return rows
    end

    for row = start_row, end_row do
        local command = trim(line_at(row))

        if command:match("^rg%s+") then
            table.insert(rows, row)
        end
    end

    return rows
end

local function current_rg_command_index()
    local current_row = vim.api.nvim_win_get_cursor(0)[1]
    local command = current_useful_command()

    if not command or not command:match("^rg%s+") then
        return nil
    end

    for index, row in ipairs(rg_command_rows()) do
        if row == current_row then
            return index
        end
    end

    return nil
end

local function goto_useful_command(command)
    local start_row, end_row = useful_commands_block()

    if not start_row then
        warn("No ### Useful commands block found")
        return false
    end

    for row = start_row, end_row do
        if trim(line_at(row)) == command then
            vim.api.nvim_win_set_cursor(0, { row, 0 })
            return true
        end
    end

    warn("No useful command found for: " .. command)
    return false
end

local function goto_test_command(command)
    local escaped_command = escape_pattern(command)
    local pattern = "^%s*[-*+]%s+%[[ xX]%]%s+Run%s+`" .. escaped_command .. "`"

    return jump_to_matching_line(pattern, "No test checkmark found for: " .. command)
end

local function goto_rg_command(index)
    local rows = rg_command_rows()
    local row = rows[index]

    if row then
        vim.api.nvim_win_set_cursor(0, { row, 0 })
        return true
    end

    warn("No rg command found for Confirm checkmark " .. index)
    return false
end

local function goto_confirm_checkmark(index)
    local rows = confirm_checkmark_rows()
    local row = rows[index]

    if row then
        vim.api.nvim_win_set_cursor(0, { row, 0 })
        return true
    end

    warn("No Confirm checkmark found for rg command " .. index)
    return false
end

local function line_change_highlight(line)
    local function starts_with_label(label)
        return line == label or line:match("^" .. label .. ":%s*") or line:match("^" .. label .. "%s")
    end

    if starts_with_label("Added") or starts_with_label("Addeded") then
        return "DiffAdd"
    end

    if starts_with_label("Removed") then
        return "DiffDelete"
    end

    return nil
end

local function issue_count_highlight(line)
    if line:match("^%s") then
        return "DiffAdd"
    end

    if line:match("^%s") then
        return "DiffDelete"
    end

    return nil
end

function M.is_issue_file(bufnr)
    bufnr = bufnr or 0

    local name = vim.api.nvim_buf_get_name(bufnr)
    local basename = vim.fn.fnamemodify(name, ":t")

    return basename:match("^issue%-.*%.md$") ~= nil
end

function M.highlight_line_changes(bufnr)
    bufnr = bufnr or 0

    if not vim.api.nvim_buf_is_valid(bufnr) then
        return
    end

    vim.api.nvim_buf_clear_namespace(bufnr, line_changes_ns, 0, -1)

    if not M.is_issue_file(bufnr) then
        return
    end

    local in_line_changes = false
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)

    for index, line in ipairs(lines) do
        if in_line_changes and line:match("^#+%s+") then
            in_line_changes = false
        end

        local highlight = issue_count_highlight(line)

        if in_line_changes then
            highlight = highlight or line_change_highlight(line)
        end

        if highlight then
            vim.api.nvim_buf_set_extmark(bufnr, line_changes_ns, index - 1, 0, {
                end_col = #line,
                hl_group = highlight,
                priority = 250,
            })
        end

        if line:match("^###%s+Lines Changed%s*$") then
            in_line_changes = true
        end
    end
end

function M.setup_line_change_highlights(bufnr)
    bufnr = bufnr or 0

    M.highlight_line_changes(bufnr)

    if not M.is_issue_file(bufnr) then
        return
    end

    vim.api.nvim_clear_autocmds({ group = line_changes_augroup, buffer = bufnr })
    vim.api.nvim_create_autocmd({ "BufEnter", "TextChanged", "TextChangedI" }, {
        group = line_changes_augroup,
        buffer = bufnr,
        callback = function(event)
            M.highlight_line_changes(event.buf)
        end,
    })
end

function M.toggle_checkbox()
    local row, line = current_line()
    local start_index, end_index = line:find("%[[ xX]%]")

    if not start_index then
        warn("No Markdown checkbox found on this line")
        return
    end

    local state = line:sub(start_index + 1, start_index + 1)
    local replacement = state == " " and "[x]" or "[ ]"
    local updated = line:sub(1, start_index - 1) .. replacement .. line:sub(end_index + 1)

    vim.api.nvim_buf_set_lines(0, row - 1, row, false, { updated })
    save_current_buffer()
end

function M.copy_line()
    local row, line = current_line()
    local lines = cleaned_diff_lines({ line }, { row })

    copy_to_registers(lines, "V")
end

function M.copy_selection(selection_type)
    local start_pos
    local end_pos
    local active_selection = selection_type == nil

    if selection_type then
        start_pos = vim.fn.getpos("'<")
        end_pos = vim.fn.getpos("'>")
    else
        selection_type = vim.fn.mode()
        start_pos = vim.fn.getpos("v")
        end_pos = vim.fn.getpos(".")
    end

    local opts = { type = selection_type }
    local lines = vim.fn.getregion(start_pos, end_pos, opts)
    local regions = vim.fn.getregionpos(start_pos, end_pos, opts)
    local source_rows = {}

    for index, region in ipairs(regions) do
        source_rows[index] = region[1][2]
    end

    copy_to_registers(cleaned_diff_lines(lines, source_rows), selection_type)

    if active_selection then
        local escape = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
        vim.api.nvim_feedkeys(escape, "n", false)
    end
end

function M.goto_progress()
    local command = current_useful_command()

    if command then
        local rg_index = current_rg_command_index()

        if rg_index then
            goto_confirm_checkmark(rg_index)
            return
        end

        goto_test_command(command)
        return
    end

    local step_number = current_step_number()

    if step_number then
        jump_to_matching_line(
            "^%s*[-*+]%s+%[[ xX]%]%s+Step%s+" .. step_number .. "%s+%-",
            "No progress line found for Step " .. step_number
        )
        return
    end

    jump_to_matching_line("^###%s+Progress%s*$", "No ### Progress heading found")
end

function M.goto_step_definition()
    local _, line = current_line()
    local command = current_test_command()

    if command then
        goto_useful_command(command)
        return
    end

    local confirm_index = current_confirm_checkmark_index()

    if confirm_index then
        goto_rg_command(confirm_index)
        return
    end

    local step_number = line:match("^%s*[-*+]%s+%[[ xX]%]%s+Step%s+(%d+)%s+%-")

    if not step_number then
        warn("Current line is not a Markdown progress step")
        return
    end

    jump_to_matching_line(
        "^###%s+Step%s+" .. step_number .. "%s*$",
        "No ### Step " .. step_number .. " heading found"
    )
end

return M
