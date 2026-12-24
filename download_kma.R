library(httr)

ua <- "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"
base_kma <- paste0("https://www.weather.go.kr", "/w/repositary/image/cht/img/")
ref <- paste0("https://kma.go.kr", "/neng/image/chart/analysis-chart.do")

now_utc <- as.POSIXct(format(Sys.time(), tz = "UTC"), tz = "UTC")
date_folder <- format(now_utc, "%Y-%m-%d")
file_path <- file.path("kma_archive", date_folder)
dir.create(file_path, recursive = TRUE, showWarnings = FALSE)

log_file <- file.path(file_path, "download_log.txt")
cat("Start:", format(now_utc, "%Y-%m-%d %H:%M:%S"), "UTC\n", file = log_file, append = TRUE)

# Сетка синоптических сроков в UTC за последние 24 часа
curr_hour <- as.POSIXct(format(now_utc, "%Y-%m-%d %H:00:00"), tz = "UTC")
utc_hours <- seq(curr_hour - 24 * 3600, curr_hour, by = 3 * 3600)

# Коды карт KMA (время в UTC)
chart_types <- list(
  list(prefix = "surf", hours = c(0, 3, 6, 9, 12, 15, 18, 21)), # Приземный анализ Азии
  list(prefix = "up92", hours = c(0, 12)),                      # 925 гПа
  list(prefix = "up85", hours = c(0, 12)),                      # 850 гПа
  list(prefix = "up70", hours = c(0, 12)),                      # 700 гПа
  list(prefix = "up50", hours = c(0, 12)),                      # 500 гПа
  list(prefix = "up30", hours = c(0, 12)),                      # 300 гПа
  list(prefix = "up20", hours = c(0, 12)),                      # 200 гПа
  list(prefix = "up10", hours = c(0, 12))                       # 100 гПа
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
    
    # Проверяем не только статус 200, но и что сервер отдал именно картинку (image/png), а не HTML
    is_img <- !is.null(res) && status_code(res) == 200 && grepl("^image/", http_type(res))
    
    if (is_img && file.exists(dest) && file.size(dest) > 0) {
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
