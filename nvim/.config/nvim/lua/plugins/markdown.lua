-- In your lua/plugins/markdown.lua
return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = {
      {
        "cavanaug/render-markdown-mermaid.nvim",
        opts = {
          -- We configure render-markdown ourselves below.
          auto_setup_render_markdown = false,
        },
      },
    },
    opts = {
      code = {
        sign = false,
        width = "block",
        right_pad = 1,
      },
      heading = {
        sign = false,
      },
    },
  },
  {
    -- Standalone .mmd / .mermaid diagram files.
    -- Renders fenced ```mermaid blocks inline in Markdown via the plugin above.
    "kevalin/mermaid.nvim",
    ft = { "mermaid" },
    opts = {
      renderer = "beautiful-mermaid",
      lint = {
        -- Requires `mmdc`; enable if you install @mermaid-js/mermaid-cli.
        enabled = false,
      },
    },
  },
}
