---@class notify.Notification
---@field id integer
---@field level string
---@field message string[]
---@field timeout number | boolean | (fun(notification: notify.Notification): number|boolean) | nil
---@field title string[]
---@field title_input string|string[]|nil raw user title before normalization
---@field icon string
---@field filetype string
---@field time number
---@field width number
---@field animate boolean
---@field hide_from_history boolean
---@field keep fun(): boolean
---@field on_open fun(win: number, record: notify.Record) | nil
---@field on_close fun(win: number, record: notify.Record) | nil
---@field on_replace fun(win: number, prev: notify.Notification, next: notify.Notification) | nil
---@field render fun(buf: integer, notification: notify.Notification, highlights: table<string, string>)
---@field duplicates? integer[] shared list of duplicate notifications by id
---@field highlights? table?
---@field captures? table? tags set by parser decorators/matchers

local compat = require("notify.compat")

local Notification = {}

-- local hl_config = {
--   prefix = "Notify",
--   levels = { "TRACE", "DEBUG", "INFO", "WARN", "ERROR" },
--   sections = { body = "Body", border = "Border", title = "Title", icon = "Icon" },
--   groups = { body = "", border = "", title = "", icon = "" },
-- }

local level_maps = vim.tbl_extend("keep", {}, vim.log.levels)
for k, v in pairs(vim.log.levels) do
  level_maps[v] = k
end

function Notification:new(id, message, level, opts, config)
  if type(level) == "number" then
    level = level_maps[level]
  end
  if type(message) == "string" then
    message = vim.split(message, "\n")
  end
  level = vim.fn.toupper(level or "info")
  local time = vim.fn.localtime()
  local title_input = opts.title
  local title = title_input or ""
  if type(title) == "string" then
    title = { title, vim.fn.strftime(config.time_formats().notification, time) }
  end

  local filetype = "lua"
  if type(opts.filetype) == "function" then
    filetype = opts.filetype()
  elseif type(opts.filetype) == "string" then
    filetype = opts.filetype
    -- elseif
    --   not vim.tbl_get(opts, "highlights", "inline")
    --   and type(opts.filetype) == "nil"
    --   and vim.fn.toupper(level) ~= "ERROR"
    --   and #message > 1
  end

  compat.validate("message", message, "table")
  compat.validate("level", level, "string")
  compat.validate("title", title, "table")

  local notif = {
    id = id,
    message = message,
    title = title,
    title_input = title_input,
    icon = opts.icon or config.icons()[level] or config.icons().INFO,
    time = time,
    timeout = opts.timeout,
    filetype = filetype,
    level = level,
    keep = opts.keep,
    on_open = opts.on_open,
    on_close = opts.on_close,
    on_replace = opts.on_replace,
    animate = opts.animate ~= false,
    render = opts.render,
    hide_from_history = opts.hide_from_history,
    highlights = opts.highlights,
    captures = opts.captures,
    duplicates = opts.duplicates,
  }

  self.__index = self
  setmetatable(notif, self)
  return notif
end

function Notification:record()
  return {
    id = self.id,
    message = self.message,
    level = self.level,
    time = self.time,
    title = self.title,
    title_input = self.title_input,
    icon = self.icon,
    render = self.render,
    duplicates = self.duplicates,
    filetype = self.filetype,
    highlights = self.highlights,
    captures = self.captures,
  }
end

---@param message string | string[]
---@param level string | number
---@param opts notify.Options
return function(id, message, level, opts, config)
  return Notification:new(id, message, level, opts, config)
end
