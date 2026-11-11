project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "processed"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}

source(file.path(
  project_root, "scripts", "01_data_analysis", "r", "00_quality_checks.R"
))

countries <- c("chile", "brasil", "argentina")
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
  report <- validate_household_data(
    households[[country]],
    paste("Base armonizada", country)
  )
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

if (catalog_report$observations == 0L) {
  message(
    "No hay observaciones documentadas de canastas. No se puede validar ",
    "ningún emparejamiento ni estimar cobertura."
  )
} else {
  results <- list()
  result_index <- 0L
  for (country in countries) {
    country_name <- unique(households[[country]]$country)
    rows <- catalog[catalog$country == country_name, , drop = FALSE]
    for (row_index in seq_len(nrow(rows))) {
      result_index <- result_index + 1L
      results[[result_index]] <- assess_canasta_pairing(
        households[[country]],
        rows[row_index, , drop = FALSE]
      )
    }
  }
  if (length(results) == 0L) {
    message(
      "El catálogo tiene observaciones, pero ninguna corresponde a los países ",
      "armonizados; no se puede estimar cobertura."
    )
  } else {
    pairing_report <- do.call(rbind, results)
    print(pairing_report, row.names = FALSE)
    if (!all(pairing_report$eligible)) {
      message(
        "Los emparejamientos no aprobados deben resolverse antes de estimar ",
        "o publicar cobertura."
      )
    }
  }
}
