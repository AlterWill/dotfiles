-- Clipboard image paste for Markdown.
--
-- img-clip.nvim only understands image/png on Wayland (and image/png on X11).
-- This wrapper detects any image/* MIME type offered by the clipboard, saves
-- the original bytes to a temp file with the matching extension, then hands
-- that file to img-clip so its path/prompt/template handling is reused.

local MIME_EXT = {
  ["image/png"] = "png",
  ["image/x-png"] = "png",
  ["image/apng"] = "apng",
  ["image/jpeg"] = "jpg",
  ["image/jpg"] = "jpg",
  ["image/pjpeg"] = "jpg",
  ["image/webp"] = "webp",
  ["image/gif"] = "gif",
  ["image/bmp"] = "bmp",
  ["image/x-bmp"] = "bmp",
  ["image/x-ms-bmp"] = "bmp",
  ["image/tiff"] = "tiff",
  ["image/x-tiff"] = "tiff",
  ["image/avif"] = "avif",
  ["image/heic"] = "heic",
  ["image/heif"] = "heif",
  ["image/svg+xml"] = "svg",
  ["image/x-icon"] = "ico",
  ["image/vnd.microsoft.icon"] = "ico",
}

local ALL_FORMATS = {
  "png",
  "apng",
  "jpg",
  "jpeg",
  "webp",
  "gif",
  "bmp",
  "tiff",
  "tif",
  "avif",
  "heic",
  "heif",
  "svg",
  "ico",
}

-- Normalized MIME types in preference order.
local MIME_PRIORITY = {
  "image/png",
  "image/apng",
  "image/jpeg",
  "image/jpg",
  "image/webp",
  "image/gif",
  "image/bmp",
  "image/tiff",
  "image/avif",
  "image/heic",
  "image/heif",
  "image/svg+xml",
  "image/x-icon",
  "image/vnd.microsoft.icon",
}

---@param t string
---@return string normalized, string? ext
local function normalize_type(t)
  local mime = vim.trim(t):lower():match("^([^;]+)") or ""
  mime = vim.trim(mime)
  if MIME_EXT[mime] then
    return mime, MIME_EXT[mime]
  end
  if mime:match("^image/[%w.+-]+$") then
    local subtype = mime:match("^image/(.+)$")
    local ext = subtype:gsub("^svg%+xml$", "svg"):gsub("^x%-", ""):gsub("jpeg", "jpg"):gsub("jfif", "jpg")
    ext = ext:gsub("[^%w]", "")
    if ext ~= "" then
      MIME_EXT[mime] = ext
      return mime, ext
    end
  end
  return mime, nil
end

local function system_lines(cmd)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 or not res.stdout then
    return nil
  end
  local out = {}
  for line in res.stdout:gmatch("[^\r\n]+") do
    line = vim.trim(line)
    if line ~= "" then
      out[#out + 1] = line
    end
  end
  return out
end

---@return string? provider, string[]? types
local function clipboard_types()
  if vim.env.WAYLAND_DISPLAY and vim.fn.executable("wl-paste") == 1 then
    return "wl-paste", system_lines({ "wl-paste", "--list-types" })
  end
  if vim.env.DISPLAY and vim.fn.executable("xclip") == 1 then
    return "xclip", system_lines({ "xclip", "-selection", "clipboard", "-t", "TARGETS", "-o" })
  end
  return nil, nil
end

---@param provider string
---@param mime string
---@return string?
local function clipboard_bytes(provider, mime)
  local cmd
  if provider == "wl-paste" then
    cmd = { "wl-paste", "--type", mime }
  else
    cmd = { "xclip", "-selection", "clipboard", "-t", mime, "-o" }
  end
  local res = vim.system(cmd, { text = false }):wait()
  if res.code ~= 0 or not res.stdout or #res.stdout == 0 then
    return nil
  end
  return res.stdout
end

---@param types string[]
---@return string? original_type, string? ext
local function pick_image(types)
  local offered = {}
  local normalized_to_original = {}
  for _, original in ipairs(types) do
    local norm, ext = normalize_type(original)
    if ext then
      offered[norm] = ext
      normalized_to_original[norm] = original
    end
  end
  for _, norm in ipairs(MIME_PRIORITY) do
    if offered[norm] then
      return normalized_to_original[norm], offered[norm]
    end
  end
  for norm, ext in pairs(offered) do
    return normalized_to_original[norm], ext
  end
  return nil, nil
end

---@param tmp string
---@param data string
---@return boolean
local function write_binary(tmp, data)
  local uv = vim.uv or vim.loop
  local fd = uv.fs_open(tmp, "w", 420)
  if not fd then
    return false
  end
  local ok = uv.fs_write(fd, data, 0)
  uv.fs_close(fd)
  return ok ~= nil
end

local function paste_image()
  local api = require("img-clip")
  local provider, types = clipboard_types()
  if not provider then
    vim.notify("No clipboard tool found (need wl-paste on Wayland or xclip on X11)", vim.log.levels.ERROR)
    return
  end
  if not types or #types == 0 then
    vim.notify("Clipboard is empty", vim.log.levels.WARN)
    return
  end

  local mime, ext = pick_image(types)
  if not mime then
    -- Maybe the clipboard holds a text path/URL; let img-clip try that.
    local has_text = false
    for _, t in ipairs(types) do
      local norm = normalize_type(t)
      if norm:match("^text/") or norm == "utf8_string" or norm == "string" or norm == "text" then
        has_text = true
        break
      end
    end
    if has_text then
      local ok = api.paste_image(nil, nil)
      if not ok then
        vim.notify("Clipboard has text, but it is not an image path or URL", vim.log.levels.WARN)
      end
    else
      vim.notify("Clipboard has no image (types: " .. table.concat(types, ", ") .. ")", vim.log.levels.WARN)
    end
    return
  end

  local data = clipboard_bytes(provider, mime)
  if not data then
    vim.notify("Could not read " .. mime .. " data from clipboard", vim.log.levels.ERROR)
    return
  end

  local tmp = vim.fn.tempname() .. "." .. ext
  if not write_binary(tmp, data) then
    vim.notify("Could not write image to temporary file", vim.log.levels.ERROR)
    return
  end

  -- copy_images = true makes img-clip save it into ./assets (relative to the
  -- markdown file) using the detected extension and insert the Markdown link.
  local ok, err = pcall(api.paste_image, {
    copy_images = true,
    extension = ext,
    formats = ALL_FORMATS,
  }, tmp)

  os.remove(tmp)
  if not ok then
    vim.notify("Paste image failed: " .. tostring(err), vim.log.levels.ERROR)
  end
end

return {
  {
    "HakonHarnes/img-clip.nvim",
    lazy = false,
    opts = {
      default = {
        -- Save pasted images next to the Markdown file, in ./assets.
        dir_path = "assets",
        relative_to_current_file = true,
        use_absolute_path = false,
        formats = { "png", "apng", "jpg", "jpeg", "webp", "gif", "bmp", "tiff", "tif", "avif", "heic", "heif", "svg", "ico" },
      },
      filetypes = {
        markdown = {
          url_encode_path = true,
          template = "![$CURSOR]($FILE_PATH)",
          download_images = false,
        },
      },
    },
    config = function(_, opts)
      require("img-clip").setup(opts)
      vim.api.nvim_create_user_command("PasteImage", paste_image, {
        desc = "Paste image from clipboard (PNG, JPEG, WebP, GIF, ...)",
        force = true,
      })
    end,
    keys = {
      {
        "<leader>p",
        "<cmd>PasteImage<cr>",
        desc = "Paste image from clipboard",
        ft = "markdown",
      },
    },
  },
}
