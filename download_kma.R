library(httr)

ua <- "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"
base_kma <- paste0("https://www.weather.go.kr", "/repositary/image/cht/img/")
ref <- paste0("https://www.kma.go.kr", "/neng/image/chart/analysis-chart.do")

now_utc <- as.POSIXct(format(Sys.time(), tz = "UTC"), tz = "UTC")
date_folder <- format(now_utc, "%Y-%m-%d")
file_path <- file.path("kma_archive", date_folder)
dir.create(file_path, recursive = TRUE, showWarnings = FALSE)

log_file <- file.path(file_path, "download_log.txt")
cat("Start:", format(now_utc, "%Y-%m-%d %H:%M:%S"), "UTC\n", file = log_file, append = TRUE)

# Округляем текущее время вниз до начала часа
curr_hour <- as.POSIXct(format(now_utc, "%Y-%m-%d %H:00:00"), tz = "UTC")

# Синоптические сроки за последние 24 часа с шагом 3 часа
syn_times <- seq(curr_hour - 24 * 3600, curr_hour, by = 3 * 3600)

# Типы карт KMA: приземный анализ (каждые 3ч) и высотные (каждые 12ч: 00 и 12 UTC)
chart_types <- list(
  list(prefix = "sfc3", step = 3),
  list(prefix = "925",  step = 12),
  list(prefix = "850",  step = 12),
  list(prefix = "700",  step = 12),
  list(prefix = "500",  step = 12),
  list(prefix = "300",  step = 12),
  list(prefix = "200",  step = 12),
  list(prefix = "100",  step = 12)
)

downloaded <- 0

for (ct in chart_types) {
  for (st in syn_times) {
    st_posix <- as.POSIXct(st, origin = "1970-01-01", tz = "UTC")
    hr <- as.integer(format(st_posix, "%H"))
    
    # Пропускаем неподходящие часы для карт с шагом 12ч (оставляем только 00 и 12 UTC)
    if (ct$step == 12 && !(hr %in% c(0, 12))) next
    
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
    
    if (!is.null(res) && status_code(res) == 200 && file.exists(dest) && file.size(dest) > 0) {
      downloaded <- downloaded + 1
      cat("Downloaded:", fname, "\n", file = log_file, append = TRUE)
      Sys.sleep(0.3)
    } else {
      if (file.exists(dest)) unlink(dest)
    }
  }
}

cat("Total downloaded:", downloaded, "\n", file = log_file, append = TRUE)
print(paste("Скачано файлов KMA:", downloaded))
