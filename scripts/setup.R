# Bootstrap renv locally; restore the exact lockfile without paid credentials.
dir.create('.library',showWarnings=FALSE)
.libPaths(c(normalizePath('.library'),.libPaths()))
repository <- Sys.getenv('RENV_CONFIG_REPOS_OVERRIDE', 'https://packagemanager.posit.co/cran/2026-10-23')
Sys.setenv(RENV_CONFIG_REPOS_OVERRIDE=repository)
options(repos=c(CRAN=repository))
if (.Platform$OS.type == 'windows' && identical(Sys.getenv('GITHUB_ACTIONS'), 'true'))
  options(pkgType='win.binary')
if (!requireNamespace('renv',quietly=TRUE)) install.packages('renv',lib='.library')
renv::restore(lockfile='renv.lock',library=normalizePath('.library'),prompt=FALSE)
con <- DBI::dbConnect(duckdb::duckdb(), dbdir=':memory:')
tryCatch(stopifnot(DBI::dbGetQuery(con, 'SELECT 1 AS ready')$ready == 1L),
         finally=DBI::dbDisconnect(con, shutdown=TRUE))
