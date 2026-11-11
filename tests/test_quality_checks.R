project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
source(file.path(
  project_root, "scripts", "01_data_analysis", "r", "00_quality_checks.R"
))

expect_error <- function(expression, pattern) {
  error <- tryCatch(
    {
      force(expression)
      NULL
    },
    error = identity
  )
  if (is.null(error) || !grepl(pattern, conditionMessage(error))) {
    stop("Se esperaba un error que coincidiera con: ", pattern, call. = FALSE)
  }
}

households <- data.frame(
  country = c("Chile", "Chile"),
  survey = c("CASEN", "CASEN"),
  reference_period = c("2024", "2024"),
  geography = c("Chile; cobertura nacional", "Chile; cobertura nacional"),
  household_id = c("r1", "r2"),
  currency = c("CLP", "CLP"),
  household_income_monthly = c(200000, 600000),
  household_size = c(2, 3),
  household_income_pc_monthly = c(100000, 200000),
  survey_weight = c(1, 2),
  income_concept = c("ingreso", "ingreso"),
  stringsAsFactors = FALSE
)

catalog <- data.frame(
  country = "Chile",
  source_type = "oficial",
  institution = "Institución de prueba",
  source_url = "https://example.org/canasta",
  measure_name = "Canasta de prueba",
  reference_period = "2024-06",
  geography = "Chile; cobertura nacional",
  unit = "persona",
  currency = "CLP",
  value = 50000,
  definition = "Observación sintética para prueba.",
  downloaded_on = "2026-11-10",
  stringsAsFactors = FALSE
)

stopifnot(validate_household_data(households)$households == 2L)
stopifnot(validate_canasta_catalog(catalog)$observations == 1L)

duplicate_id <- households
duplicate_id$household_id[2] <- duplicate_id$household_id[1]
expect_error(validate_household_data(duplicate_id), "no es único")

wrong_pc <- households
wrong_pc$household_income_pc_monthly[1] <- 999
expect_error(validate_household_data(wrong_pc), "no coincide")

wrong_period <- catalog
wrong_period$reference_period <- "2024"
expect_error(validate_canasta_catalog(wrong_period), "AAAA-MM")

empty_catalog <- catalog[FALSE, ]
stopifnot(validate_canasta_catalog(empty_catalog)$observations == 0L)

exact_month_households <- households
exact_month_households$reference_period <- "2024-06"
exact_month <- assess_canasta_pairing(exact_month_households, catalog)
stopifnot(
  exact_month$eligible,
  exact_month$period_status == "compatible",
  exact_month$unit_status == "compatible",
  exact_month$geography_status == "compatible"
)

annual_pairing <- assess_canasta_pairing(households, catalog)
stopifnot(
  !annual_pairing$eligible,
  grepl("requiere confirmación", annual_pairing$period_status)
)

brazil_households <- households[1, ]
brazil_households$country <- "Brasil"
brazil_households$survey <- "PNAD Contínua, visita 1"
brazil_households$reference_period <- "2025 (anual, visita 1)"
brazil_households$geography <- "Capital da UF SP (V1023=1)"
brazil_households$household_id <- "b1"
brazil_households$currency <- "BRL"
brazil_catalog <- catalog
brazil_catalog$country <- "Brasil"
brazil_catalog$reference_period <- "2025-01"
brazil_catalog$geography <- "São Paulo, SP"
brazil_catalog$unit <- "persona trabajadora adulta"
brazil_catalog$currency <- "BRL"
brazil_pairing <- assess_canasta_pairing(brazil_households, brazil_catalog)
stopifnot(
  !brazil_pairing$eligible,
  brazil_pairing$unit_status == "incompatible",
  brazil_pairing$geography_status == "incompatible",
  grepl("requiere confirmación", brazil_pairing$period_status)
)

epf_records <- data.frame(
  household_id = c("e1", "e1", "e2", "e2", "e3", "e3"),
  survey_weight = rep(c(10, 20, 30), each = 2),
  household_size = rep(c(2, 3, 4), each = 2),
  disposable_income = rep(c(100, 200, 300), each = 2),
  food_expenditure = rep(c(50, 100, 150), each = 2),
  stringsAsFactors = FALSE
)
epf_households <- validate_epf_households(epf_records)
epf_summary <- summarize_epf_income_food(epf_households)
stopifnot(
  nrow(epf_households) == 3L,
  epf_summary$complete_pairs == 3L,
  epf_summary$median_disposable_income == 200,
  epf_summary$median_food_expenditure == 100,
  epf_summary$spearman_rho == 1
)

conflicting_epf <- epf_records
conflicting_epf$food_expenditure[2] <- 60
expect_error(
  validate_epf_households(conflicting_epf),
  "cambia dentro del hogar"
)

negative_food <- epf_records
negative_food$food_expenditure[1] <- -1
expect_error(validate_epf_households(negative_food), "gastos de alimentos negativos")

local_files <- file.path(
  project_root, "data", "processed",
  c("chile", "brasil", "argentina"), "hogares_armonizados.rds"
)
if (all(file.exists(local_files))) {
  for (path in local_files) {
    validate_household_data(readRDS(path), basename(dirname(path)))
  }
  cat("Controles sintéticos y tres bases locales: aprobados.\n")
} else {
  cat("Controles sintéticos aprobados; no había tres bases locales para validar.\n")
}
