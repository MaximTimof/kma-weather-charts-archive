library(httr)

ua <- "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"
base_kma <- paste0("https://weather.go.kr", "/w/repositary/image/cht/img/")
# Ставим Referer того же домена weather.go.kr
ref <- paste0("https://weather.go.kr", "/w/image/chart/gdps.do")

now_utc <- as.POSIXct(format(Sys.time(), tz = "UTC"), tz = "UTC")
date_folder <- format(now_utc, "%Y-%m-%d")
file_path <- file.path("kma_archive", date_folder)
dir.create(file_path, recursive = TRUE, showWarnings = FALSE)

log_file <- file.path(file_path, "download_log.txt")
cat("Start:", format(now_utc, "%Y-%m-%d %H:%M:%S"), "UTC\n", file = log_file, append = TRUE)

# Тестовый запрос на заведомо существующий файл с вашего скриншота
test_url <- paste0(base_kma, "surf_2026122400.png")
test_res <- tryCatch(GET(test_url, user_agent(ua), add_headers(Referer = ref), timeout(20)), error = function(e) e)
if (inherits(test_res, "error")) {
  cat("Test error:", conditionMessage(test_res), "\n", file = log_file, append = TRUE)
} else {
  cat("Test HTTP:", status_code(test_res), "Type:", http_type(test_res), "Size:", length(content(test_res, "raw")), "\n", file = log_file, append = TRUE)
}

curr_hour <- as.POSIXct(format(now_utc, "%Y-%m-%d %H:00:00"), tz = "UTC")
utc_hours <- seq(curr_hour - 24 * 3600, curr_hour, by = 3 * 3600)

chart_types <- list(
  list(prefix = "surf", hours = c(0, 3, 6, 9, 12, 15, 18, 21)),
  list(prefix = "up92", hours = c(0, 12)),
  list(prefix = "up85", hours = c(0, 12)),
  list(prefix = "up70", hours = c(0, 12)),
  list(prefix = "up50", hours = c(0, 12)),
  list(prefix = "up30", hours = c(0, 12)),
  list(prefix = "up20", hours = c(0, 12)),
  list(prefix = "up10", hours = c(0, 12))
)

downloaded <- 0

for (ct in chart_types) {
  for (st in utc_hours) {
    st_posix <- as.POSIXct(st, origin = "1970-01-01", tz = "UTC")
    hr <- as.integer(format(st_posix, "%H"))
    if (!(hr %in% ct$hours)) next

    ts_str <- format(st_posix, "%Y%m%d%H")
    fname <- paste0(ct$prefix, "_", ts_str, ".png")
    dest <- file.path(file_path, fname)
    if (file.exists(dest) && file.size(dest) > 0) next

    url <- paste0(base_kma, fname)
    res <- tryCatch(
      GET(url, user_agent(ua), add_headers(Referer = ref),
          write_disk(dest, overwrite = TRUE), timeout(20)),
      error = function(e) NULL
    )

    # Проверяем по магическим байтам PNG (первые 4 байта: 89 50 4E 47) или размеру > 40 КБ
    is_real_png <- FALSE
    if (!is.null(res) && status_code(res) == 200 && file.exists(dest) && file.size(dest) > 40000) {
      hdr <- readBin(dest, "raw", n = 4)
      if (identical(hdr, as.raw(c(0x89, 0x50, 0x4e, 0x47)))) {
        is_real_png <- TRUE
      }
    }

    if (is_real_png) {
      downloaded <- downloaded + 1
      cat("Downloaded:", fname, "\n", file = log_file, append = TRUE)
      Sys.sleep(0.3)
    } else {
      if (file.exists(dest)) unlink(dest)
    }
  }
}

cat("Total downloaded:", downloaded, "\n", file = log_file, append = TRUE)
print(paste("Скачано настоящих PNG KMA:", downloaded))

