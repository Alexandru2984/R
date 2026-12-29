source("../../R/analytics.R")
source("../../R/page_cache.R")

request <- function(method = "GET", path = "/", query = "") {
  list(REQUEST_METHOD = method, PATH_INFO = path, QUERY_STRING = query)
}
counting_handler <- function(status = 200L) {
  calls <- 0
  list(
    handle = function(req) {
      calls <<- calls + 1
      list(status = status, content = paste("render", calls))
    },
    calls = function() calls
  )
}

test_that("the start page is rendered once per UTC day", {
  day <- as.Date("2026-12-31")
  inner <- counting_handler()
  cached <- cache_start_page(inner$handle, today = function() day)

  expect_equal(cached(request())$content, "render 1")
  expect_equal(cached(request())$content, "render 1")
  day <- as.Date("2027-01-01")
  expect_equal(cached(request())$content, "render 2")
  expect_equal(inner$calls(), 2)
})

test_that("other requests never read or fill the cache", {
  inner <- counting_handler()
  cached <- cache_start_page(inner$handle)

  for (req in list(request(query = "?showcase=1"), request(method = "POST"), request(path = "/session/abc"))) cached(req)
  expect_equal(inner$calls(), 3)
  expect_equal(cached(request())$content, "render 4")
  expect_equal(cached(request(query = "?showcase=1"))$content, "render 5")
  expect_equal(cached(request())$content, "render 4")
})

test_that("a failed page is not kept", {
  inner <- counting_handler(status = 500L)
  cached <- cache_start_page(inner$handle)
  cached(request())
  cached(request())
  expect_equal(inner$calls(), 2)
})

test_that("the application serves the page through the cache with the dates of the current day", {
  source("../../R/ui_components.R")
  app <- shiny::shinyApp(ui, function(input, output, session) NULL)
  app$httpHandler <- cache_start_page(app$httpHandler) # exactly as in app.R
  handler <- app$httpHandler
  first <- handler(request())
  expect_equal(first$status, 200)
  expect_match(first$content, sprintf('value="%s"', utc_today()), fixed = TRUE)
  expect_identical(handler(request()), first)
})
