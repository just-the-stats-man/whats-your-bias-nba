# Source from the repository root. No network calls or installs on load.
if (dir.exists('.library')) .libPaths(c(normalizePath('.library'), .libPaths()))
dev_library <- Sys.getenv('WYB_DEV_LIBRARY')
if (nzchar(dev_library)) .libPaths(c(.libPaths(), dev_library))
for (f in sort(list.files('R', pattern = '\\.R$', recursive = TRUE, full.names = TRUE))) {
  # Parse UTF-8 bytes even when Windows starts R in the C locale.
  code <- readLines(f, encoding='UTF-8', warn=FALSE)
  eval(parse(text=code, encoding='UTF-8'), envir=.GlobalEnv)
}
