return {
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "night",
      on_highlights = function(hl, _)
        hl.LineNr = { fg = "#ffffff" }
        hl.LineNrAbove = { fg = "#ffffff" }
        hl.LineNrBelow = { fg = "#ffffff" }
      end,
    },
  },
}
