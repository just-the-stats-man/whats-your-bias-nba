source('scripts/load.R')
args <- commandArgs(trailingOnly=TRUE)
port <- if (length(args)) suppressWarnings(as.integer(args[1])) else 3838L
if (is.na(port) || port < 1L || port > 65535L) stop('Provide a valid local TCP port.')
Sys.setenv(WYB_PUBLICATION=normalizePath(prototype_default_path(),winslash='/',mustWork=TRUE))
shiny::runApp('product', host='127.0.0.1', port=port, launch.browser=interactive())
