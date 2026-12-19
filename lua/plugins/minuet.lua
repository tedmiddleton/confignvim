-- AI completion via minuet-ai.nvim + Claude Haiku, replacing Copilot's inline
-- suggestions. Delete this file to go back to Copilot.
--
-- API key: $MINUET_ANTHROPIC_API_KEY if set, otherwise the macOS Keychain.
-- To store it in the Keychain (prompts for the key):
--   security add-generic-password -U -a "$USER" -s minuet-anthropic -w
-- Deliberately not $ANTHROPIC_API_KEY, which Claude Code would also pick up.

local cached_key
local function api_key()
  if cached_key then
    return cached_key
  end
  local key = vim.env.MINUET_ANTHROPIC_API_KEY
  if (not key or key == "") and vim.fn.executable("security") == 1 then
    local out = vim.fn.system({ "security", "find-generic-password", "-s", "minuet-anthropic", "-w" })
    key = vim.v.shell_error == 0 and vim.trim(out) or nil
  end
  if key and key ~= "" then
    cached_key = key
  end
  return cached_key
end

-- Don't send likely secrets, or non-file buffers (pickers, chat), to the API.
local function should_complete()
  local name = vim.fn.expand("%:t")
  return vim.bo.buftype == "" and not (name:match("^%.env") or name:match("%.env$") or name:match("%.pem$") or name:match("%.key$"))
end

return {
  {
    "milanglacier/minuet-ai.nvim",
    lazy = false, -- must be loaded before the first FileType event
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      require("minuet").setup({
        provider = "claude",
        n_completions = 1,
        context_window = 8000, -- characters; half the default, to cut cost
        enable_predicates = { should_complete },
        provider_options = {
          claude = {
            model = "claude-haiku-5-5",
            api_key = api_key,
            optional = { thinking = { type = "disabled" } }, -- lower latency
          },
        },
        virtualtext = {
          auto_trigger_ft = { "*" },
          show_on_completion_menu = true,
          keymap = {
            next = "<M-]>", -- also requests a suggestion manually
            dismiss = "<C-]>",
          },
        },
      })

      -- <Tab> accepts the suggestion (LazyVim's blink.cmp config calls this)
      LazyVim.cmp.actions.ai_accept = function()
        local action = require("minuet.virtualtext").action
        if action.is_visible() then
          LazyVim.create_undo()
          action.accept()
          return true
        end
      end
    end,
  },

  -- Turn off Copilot's suggestions but keep it installed. CopilotChat is unaffected.
  { "zbirenbaum/copilot.lua", cond = false },
  { "fang2hou/blink-copilot", cond = false },
  {
    "saghen/blink.cmp",
    opts = function(_, opts)
      opts.sources.default = vim.tbl_filter(function(source)
        return source ~= "copilot"
      end, opts.sources.default)
      if opts.sources.providers then
        opts.sources.providers.copilot = nil
      end
      -- otherwise blink's ghost text would overlap minuet's
      opts.completion.ghost_text = { enabled = false }
    end,
  },
}
