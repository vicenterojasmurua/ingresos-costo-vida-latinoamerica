project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "processed"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}

raw_files <- c(
  file.path(project_root, "data", "raw", "chile", "casen_2024.dta"),
  file.path(project_root, "data", "raw", "chile", "base-personas-ix-epf-stata.dta"),
  file.path(project_root, "data", "raw", "chile", "base-gastos-ix-epf-stata.dta"),
  file.path(project_root, "data", "raw", "argentina", "usu_hogar_T226.txt"),
  file.path(project_root, "data", "raw", "argentina", "usu_individual_T226.txt"),
  file.path(project_root, "data", "raw", "argentina", "serie_cba_cbt.xls"),
  file.path(project_root, "data", "raw", "brasil", "PNADC_032026.txt"),
  file.path(project_root, "data", "raw", "brasil", "input_PNADC_trimestral.txt"),
  file.path(project_root, "data", "raw", "brasil", "exporta.xls")
)
missing_raw_files <- raw_files[!file.exists(raw_files)]
if (length(missing_raw_files) > 0) {
  stop(
    "Faltan archivos de las fuentes empíricas 2024-2026: ",
    paste(missing_raw_files, collapse = ", "),
    call. = FALSE
  )
}
message("Se encontraron todos los archivos locales de datos 2024-2026.")

source(file.path(
  project_root, "scripts", "01_data_analysis", "r", "00_quality_checks.R"
))

countries <- c("chile", "brasil", "argentina")
expected_sources <- list(
  chile = c(
    survey = "CASEN",
    reference_period = "2024",
    income_concept = "Ingreso monetario corregido del hogar (ymonecorh)"
  ),
  brasil = c(
    survey = "PNAD Contínua trimestral",
    reference_period = "2026-T3",
    income_concept = "Ingreso laboral efectivo agregado del hogar (VD4020)"
  ),
  argentina = c(
    survey = "EPH",
    reference_period = "2026-T2",
    income_concept = "Ingreso total familiar (ITF)"
  )
)
household_files <- file.path(
  project_root, "data", "processed", countries, "hogares_armonizados.rds"
)
missing_files <- household_files[!file.exists(household_files)]
if (length(missing_files) > 0) {
  stop(
    "Faltan bases armonizadas; ejecute primero 01_harmonize_households.R: ",
    paste(missing_files, collapse = ", "),
    call. = FALSE
  )
}

households <- lapply(household_files, readRDS)
names(households) <- countries
for (country in countries) {
  expected <- expected_sources[[country]]
  report <- validate_household_data(
    households[[country]],
    paste("Base armonizada", country)
  )
  actual <- c(
    survey = unique(households[[country]]$survey),
    reference_period = unique(households[[country]]$reference_period),
    income_concept = unique(households[[country]]$income_concept)
  )
  if (!identical(unname(actual), unname(expected))) {
    stop(
      "Base armonizada ", country,
      " no corresponde al alcance 2024-2026; ejecute 01_harmonize_households.R.",
      call. = FALSE
    )
  }
  message(
    country, ": control aprobado; ", report$households, " hogares, ",
    report$geographies, " geografías, sin ingresos o ponderadores faltantes."
  )
}

catalog_file <- file.path(
  project_root, "data", "metadata", "canastas_y_precios.csv"
)
if (!file.exists(catalog_file)) {
  stop("No se encontró el catálogo de canastas: ", catalog_file, call. = FALSE)
}
catalog <- utils::read.csv(
  catalog_file,
  stringsAsFactors = FALSE,
  check.names = FALSE
)
catalog_report <- validate_canasta_catalog(catalog)
message(
  "Catálogo de canastas: ", catalog_report$observations,
  " observaciones válidas por esquema. Las unidades y geografías se transforman ",
  "en el análisis de cobertura antes de emparejar: líneas CASEN por hogar, ",
  "canastas INDEC por adulto equivalente y DIEESE por capital."
)
