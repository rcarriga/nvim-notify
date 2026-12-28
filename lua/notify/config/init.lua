---@tag notify.config

local Config = {}
local util = require("notify.util")
local parsers = require("notify.parsers")

require("notify.config.highlights")

local BUILTIN_RENDERERS = {
  DEFAULT = "default",
  MINIMAL = "minimal",
}

local BUILTIN_STAGES = {
  FADE = "fade",
  SLIDE = "slide",
  SLIDE_OUT = "slide_out",
  FADE_IN_SLIDE_OUT = "fade_in_slide_out",
  STATIC = "static",
}

local default_config = {
  level = vim.log.levels.INFO,
  timeout = 5000,
  debuglog = nil,
  max_width = nil,
  max_height = nil,
  stages = BUILTIN_STAGES.FADE_IN_SLIDE_OUT,
  render = BUILTIN_RENDERERS.DEFAULT,
  compact = false,
  render_ruleset = nil,
  captures = parsers.default_captures,
  formatter = parsers.default_formatter,
  background_color = "NotifyBackground",
  transparent_warn = true,
  on_open = nil,
  on_close = nil,
  on_replace = nil,
  minimum_width = 50,
  fps = 30,
  top_down = true,
  merge_duplicates = true,
  highlights = {
    body = nil,
    border = nil,
    icon = nil,
    title = nil,
    inline = nil,
  },
  rate_limits = {
    silence_all = {
      pending = nil,
      per_min = nil,
    },
    silence_dupes = {
      pending = nil,
      per_min = nil,
    },
  },
  time_formats = {
    notification_history = "%FT%T",
    notification = "%T",
  },
  icons = {
    ERROR = "",
    WARN = "",
    INFO = "",
    DEBUG = "",
    TRACE = "✎",
  },
}

---@class notify.Config
---@field level string|integer|nil Minimum log level to display. See vim.log.levels.
---@field timeout number|fun(notification: notify.Notification): number|boolean? Default timeout for notification, or a function returning it from the notification
---@field max_width number|function|nil Max number of columns for messages
---@field max_height number|function|nil Max number of lines for a message
---@field stages string|function[]|nil Animation stages
---@field background_color string? For stages that change opacity this is treated as the highlight behind the window. Set this to either a highlight group, an RGB hex value e.g. "#000000" or a function returning an RGB code for dynamic values
---@field transparent_warn boolean? Whether to warn about transparency, set to false if you use a transparent background and do not want a warning
---@field icons table? Icons for each level (upper case names)
---@field time_formats table? Time formats for different kind of notifications
---@field on_open function? Function called when a new window is opened, use for changing win settings/config
---@field on_close function? Function called when a window is closed
---@field on_replace function? Function called when a window is replaced
---@field render function|string|nil Function to render a notification buffer or a built-in renderer name
---@field minimum_width integer? Minimum width for notification windows
---@field fps integer? Frames per second for animation stages, higher value means smoother animations but more CPU usage
---@field top_down boolean? whether or not to position the notifications at the top or not
---@field merge_duplicates boolean? whether to replace visible notification if new one is the same, can be an integer for min duplicate count
---@field highlights table? override highlight groups
---@field compact boolean? when render = "auto", selects the "compact" ruleset instead of the default
---@field render_ruleset string? when render = "auto", picks a specific registered ruleset; overrides `compact`
---@field debuglog table|function|nil Interface for internal debug logging. Accepts plenary.log options (table), a function returning a logger object with level methods, or a function returning `(level, ...)` sink. Defaults to a plenary file logger.

local opacity_warned = false

local function validate_highlight(color_or_group, needs_opacity, transparent_warn)
  if type(color_or_group) == "function" then
    return color_or_group
  end
  if color_or_group:sub(1, 1) == "#" then
    return function()
      return color_or_group
    end
  end
  return function()
    local group = vim.api.nvim_get_hl(0, { name = color_or_group, link = false })
    local has_bg = group and group.bg

    if not has_bg then
      if needs_opacity and not opacity_warned and transparent_warn then
        opacity_warned = true
        vim.schedule(function()
          vim.notify("Highlight group '" .. color_or_group .. [[' has no background highlight
Please provide an RGB hex value or highlight group with a background value for 'background_color' option.
This is the color that will be used for 100% transparency.
```lua
require("notify").setup({
  background_color = "#000000",
})
```
Defaulting to #000000]], "warn", {
            title = "nvim-notify",
            on_open = function(win)
              local buf = vim.api.nvim_win_get_buf(win)
              vim.api.nvim_set_option_value("filetype", "markdown", { buf = buf })
            end,
          })
        end)
      end
      return "#000000"
    end
    return string.format("#%x", group.bg)
  end
end

function Config._format_default()
  return parsers.config_formatter(default_config)
end

--- Translate the deprecated `background_colour` option to `background_color` and warn.
---@param cfg table
---@return table
function Config.normalize(cfg)
  if cfg.background_colour == nil then
    return cfg
  end
  local normalized = vim.tbl_extend("force", {}, cfg)
  if normalized.background_color == nil then
    normalized.background_color = normalized.background_colour
  end
  normalized.background_colour = nil
  vim.schedule(function()
    vim.notify(
      "Option 'background_colour' is deprecated, use 'background_color' instead",
      vim.log.levels.WARN,
      { title = "nvim-notify" }
    )
  end)
  return normalized
end

function Config.setup(custom_config)
  custom_config = Config.normalize(custom_config or {})
  local user_config = vim.tbl_deep_extend("keep", custom_config, default_config)
  local logger = require("notify.util.log").setup(user_config.debuglog)
  local config = {}

  function config.merged()
    return user_config
  end

  function config.level()
    local level = user_config.level
    if type(level) == "number" then
      return level
    end
    return vim.log.levels[vim.fn.toupper(level)] or vim.log.levels.INFO
  end

  function config.fps()
    return user_config.fps
  end

  function config.background_color()
    return tonumber(user_config.background_color():gsub("#", "0x"), 16)
  end
  -- Backwards-compatible accessor name for the internal config object.
  config.background_colour = config.background_color

  function config.time_formats()
    return user_config.time_formats
  end

  function config.icons()
    return user_config.icons
  end

  function config.stages()
    return user_config.stages
  end

  ---@param notification notify.Notification
  function config.timeout(notification)
    if type(user_config.timeout) == "function" then
      return user_config.timeout(notification)
    end
    return user_config.timeout
  end
  config.default_timeout = config.timeout

  function config.on_open()
    return user_config.on_open
  end

  function config.top_down()
    return user_config.top_down
  end

  function config.merge_duplicates()
    return user_config.merge_duplicates
  end

  function config.on_close()
    return user_config.on_close
  end

  function config.on_replace()
    return user_config.on_replace
  end

  function config.render()
    return user_config.render
  end

  function config.compact()
    return user_config.compact
  end

  function config.render_ruleset()
    return user_config.render_ruleset
  end

  function config.minimum_width()
    return user_config.minimum_width
  end

  function config.max_width()
    return util.is_callable(user_config.max_width) and user_config.max_width()
      or user_config.max_width
  end

  function config.max_height()
    return util.is_callable(user_config.max_height) and user_config.max_height()
      or user_config.max_height
  end

  function config.format(...)
    return util.is_callable(user_config.format) and user_config.format(...)
  end

  function config.captures()
    return user_config.captures
  end

  function config.highlights()
    return user_config.highlights
  end

  function config.debuglog()
    return logger
  end

  local stages = config.stages()

  local needs_opacity =
    vim.tbl_contains({ BUILTIN_STAGES.FADE_IN_SLIDE_OUT, BUILTIN_STAGES.FADE }, stages)

  user_config.background_color =
    validate_highlight(user_config.background_color, needs_opacity, user_config.transparent_warn)

  return config
end

return Config
