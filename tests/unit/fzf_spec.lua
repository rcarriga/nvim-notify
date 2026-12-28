describe("fzf integration options", function()
  local integration
  local captured
  local old_fzf
  local old_previewer
  local old_integration

  before_each(function()
    captured = nil
    old_fzf = package.loaded["fzf-lua"]
    old_previewer = package.loaded["fzf-lua.previewer.builtin"]
    old_integration = package.loaded["notify.integrations.fzf"]
    package.loaded["fzf-lua"] = {
      fzf_exec = function(_, opts)
        captured = opts
      end,
    }
    package.loaded["fzf-lua.previewer.builtin"] = {
      buffer_or_file = {
        extend = function()
          return {}
        end,
      },
    }
    package.loaded["notify.integrations.fzf"] = nil
    integration = require("notify.integrations.fzf")
  end)

  after_each(function()
    package.loaded["notify.integrations.fzf"] = old_integration
    package.loaded["fzf-lua"] = old_fzf
    package.loaded["fzf-lua.previewer.builtin"] = old_previewer
  end)

  it("provides the default picker settings when no options are given", function()
    integration.open()
    assert.is_false(captured.prompt)
    assert.are.equal(" Filter Notifications ", captured.winopts.title)
    assert.are.equal("center", captured.winopts.preview.title_pos)
    assert.are.equal("2..", captured.fzf_opts["--with-nth"])
    assert.are.equal("function", type(captured.actions.default))
  end)

  it("keeps user overrides while filling in nested defaults", function()
    local custom_action = function() end
    local opts = {
      prompt = "History> ",
      winopts = { title = "Custom", preview = { title = "Details" } },
      fzf_opts = { ["--no-multi"] = "custom" },
      actions = { default = custom_action },
      previewer = "builtin",
    }
    local original = vim.deepcopy(opts)
    integration.open(opts)

    assert.are.equal("History> ", captured.prompt)
    assert.are.equal("Custom", captured.winopts.title)
    assert.are.equal("Details", captured.winopts.preview.title)
    assert.are.equal("center", captured.winopts.preview.title_pos)
    assert.are.equal("custom", captured.fzf_opts["--no-multi"])
    assert.are.equal("2..", captured.fzf_opts["--with-nth"])
    assert.are.equal(custom_action, captured.actions.default)
    assert.are.equal("builtin", captured.previewer)
    assert.are.same(original, opts)
  end)
end)
