-- Wrapping compact renderer. Emits either an `icon + title` header row
-- followed by a wrapped body, or inlines the icon with the first wrapped
-- line when the notification has no user-set title.
local base = require("notify.render.base")

---@param bufnr number
---@param notif table
---@param highlights table
---@param config table plugin config_obj
return function(bufnr, notif, highlights, config)
  local icon = notif.icon
  local title = notif.title[1]

  local max_width = config.max_width() or 80
  local default_titles = { "Error", "Warning", "Notify" }
  local has_valid_manual_title = type(title) == "string"
    and #title > 0
    and not vim.tbl_contains(default_titles, title)

  -- If the message has a `[plugin-name]` prefix but no title, use that prefix as the title.
  local message_lines = notif.message
  local render_notif = notif
  local pseudo_title = notif.message[1] and notif.message[1]:match("^%[.-%] ?")
  if pseudo_title and not has_valid_manual_title then
    title = vim.trim(pseudo_title):sub(2, -2)
    has_valid_manual_title = true
    message_lines = vim.deepcopy(notif.message)
    message_lines[1] = message_lines[1]:sub(#pseudo_title + 1)
    local inline = vim.tbl_get(notif, "highlights", "inline")
    if inline then
      local cut = #pseudo_title
      local shifted = {}
      for _, hl in ipairs(inline) do
        local start_col, end_col = hl[3], hl[4]
        if hl[2] == 0 then
          start_col = math.max(0, start_col - cut)
          end_col = math.max(0, end_col - cut)
        end
        if start_col < end_col then
          table.insert(shifted, { hl[1], hl[2], start_col, end_col })
        end
      end
      render_notif = vim.tbl_extend("force", {}, notif)
      render_notif.message = message_lines
      render_notif.highlights =
        vim.tbl_extend("force", {}, notif.highlights, { inline = shifted })
    end
  end

  local prefix
  if has_valid_manual_title then
    -- The title row is " <icon> <title>".
    local available = max_width - 2 - vim.fn.strdisplaywidth(icon)
    prefix = string.format(" %s %s", icon, base.fit_title(title, notif, available, "%s x%d"))
  else
    prefix = base.apply_duplicates(string.format(" %s", icon), notif, "%s x%d")
  end

  local message, segments = base.custom_wrap(message_lines, max_width, {
    pad_left = " ",
    pad_right = " ",
    first_line_reserve = has_valid_manual_title and 0 or vim.fn.strdisplaywidth(prefix) + 1,
  })

  -- Where the body starts: the row after a title row, or after the prefix on the first row.
  local body_line, body_col
  if has_valid_manual_title then
    table.insert(message, 1, prefix)
    body_line, body_col = 1, 0
  else
    message[1] = string.format("%s %s", prefix, message[1] or "")
    body_line, body_col = 0, #prefix + 1
    if segments[1] then
      segments[1].col = segments[1].col + body_col
    end
  end

  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, message)

  local icon_length = string.len(icon)

  base.set_extmark(bufnr, 0, 0, {
    hl_group = highlights.icon,
    end_col = icon_length + 1,
    priority = 50,
  })
  base.set_extmark(bufnr, 0, icon_length + 1, {
    hl_group = highlights.title,
    end_col = has_valid_manual_title and #prefix or body_col,
    priority = 50,
  })
  base.highlight_body(bufnr, highlights, render_notif, body_line, body_col, #message)
  base.highlight_inline_wrapped(bufnr, highlights, render_notif, body_line, segments)
end
