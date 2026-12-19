return {
  {
    "3rd/image.nvim",
    build = false, -- use the ImageMagick CLI instead of building the magick rock
    lazy = false,
    opts = {
      -- foot supports Sixel, not Kitty's graphics protocol.
      backend = "sixel",
      processor = "magick_cli",
      max_width = 80,
      max_height = 30,
      max_width_window_percentage = 80,
      max_height_window_percentage = 50,
      integrations = {
        markdown = {
          enabled = true,
          -- Render every image inline, not only the one under the cursor.
          only_render_image_at_cursor = false,
          clear_in_insert_mode = false,
        },
      },
    },
  },
}
