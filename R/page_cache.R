# R/page_cache.R
# Every visitor gets the same start page: signing in and all data come later, over the session's websocket. Only the
# date fields depend on the UTC day. Building and rendering the page takes about half a second, so it is kept for the
# day. Requests with a query string and answers other than 200 are passed through.

cache_start_page <- function(handler, today = utc_today) {
  force(handler) # app.R assigns the result over the argument
  page <- NULL
  day <- NULL
  function(req) {
    cacheable <- identical(req$REQUEST_METHOD, "GET") && identical(req$PATH_INFO, "/") &&
      (is.null(req$QUERY_STRING) || req$QUERY_STRING %in% c("", "?"))
    if (!cacheable) return(handler(req))
    now <- today()
    if (is.null(page) || !identical(day, now)) {
      response <- handler(req)
      if (!identical(as.integer(response$status), 200L)) return(response)
      page <<- response
      day <<- now
    }
    page
  }
}
