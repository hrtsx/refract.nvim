local M = {}
local config = {}

-- Release tag to fetch the prebuilt binary from. Pinned because the published
-- releases are prereleases, which GitHub's /releases/latest/ endpoint skips.
-- Override with require("refract").setup({ version = "v..." }).
local RELEASE_TAG = "v0.1.0-rc.1"

-- Returns the binary path to use, in priority order:
-- 1. user-configured path
-- 2. refract in PATH
-- 3. binary downloaded by install()
local function binary()
  if config.path then return config.path end
  local found = vim.fn.exepath("refract")
  if found ~= "" then return found end
  local managed = vim.fn.stdpath("data") .. "/refract/bin/refract"
  if vim.fn.executable(managed) == 1 then return managed end
end

-- Called by lazy.nvim's `build` hook, or manually via :lua require("refract").install()
function M.install()
  local uname = vim.uv.os_uname()
  local os_name = uname.sysname == "Darwin" and "macos" or "linux"
  local arch = (uname.machine == "arm64" or uname.machine == "aarch64") and "aarch64" or "x86_64"
  local tag = config.version or RELEASE_TAG
  local url = ("https://github.com/hrtsx/refract/releases/download/%s/refract-%s-%s"):format(tag, arch, os_name)
  local dir = vim.fn.stdpath("data") .. "/refract/bin"
  local dest = dir .. "/refract"
  vim.fn.mkdir(dir, "p")
  vim.notify("[refract] downloading binary…", vim.log.levels.INFO)
  local ok = os.execute(('curl -fsSL %q -o %q && chmod +x %q'):format(url, dest, dest))
  if ok == 0 then
    vim.notify("[refract] installed → " .. dest, vim.log.levels.INFO)
  else
    vim.notify("[refract] download failed — check your internet connection", vim.log.levels.ERROR)
  end
end

function M.setup(opts)
  config = vim.tbl_deep_extend("force", {
    path = nil,             -- override binary path
    version = nil,          -- release tag to download (defaults to pinned RELEASE_TAG)
    init_options = {},      -- passed to LSP initializationOptions
    filetypes = { "ruby", "eruby", "haml" },
  }, opts or {})

  vim.api.nvim_create_autocmd("FileType", {
    pattern = config.filetypes,
    callback = function()
      local bin = binary()
      if not bin then
        vim.notify(
          "[refract] binary not found — run :lua require('refract').install()",
          vim.log.levels.WARN
        )
        return
      end
      vim.lsp.start({
        name = "refract",
        cmd = { bin },
        root_dir = vim.fs.root(0, { "Gemfile", ".git" }),
        init_options = config.init_options,
      })
    end,
  })
end

return M
