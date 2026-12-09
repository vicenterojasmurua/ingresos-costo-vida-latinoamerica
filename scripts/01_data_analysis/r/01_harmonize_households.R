# Armoniza una fila por hogar con ingreso, tamaño y ponderador de cada encuesta.
required_packages <- c("dplyr", "haven", "readr", "tidyselect")
missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_packages) > 0) {
  stop(
    "Instale los paquetes requeridos: ",
    paste(missing_packages, collapse = ", "),
    call. = FALSE
  )
}

project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "raw"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}
source(file.path(
  project_root, "scripts", "01_data_analysis", "r", "00_quality_checks.R"
))

required_file <- function(path) {
  if (!file.exists(path)) {
    stop("No se encontró el archivo requerido: ", path, call. = FALSE)
  }
  path
}

to_numeric <- function(x, variable) {
  if (haven::is.labelled(x)) {
    x <- haven::zap_labels(x)
  }
  if (is.factor(x)) {
    x <- as.character(x)
  }

  if (is.character(x)) {
    x <- trimws(x)
    x[x == ""] <- NA_character_
  }

  result <- suppressWarnings(as.numeric(x))
  invalid <- !is.na(x) & is.na(result)
  if (any(invalid)) {
    examples <- paste(utils::head(unique(x[invalid]), 5), collapse = ", ")
    stop(
      "Valores no numéricos en ", variable, ": ", examples,
      call. = FALSE
    )
  }
  result
}

require_columns <- function(data, columns, source) {
  missing <- setdiff(columns, names(data))
  if (length(missing) > 0) {
    stop(
      "Faltan variables en ", source, ": ",
      paste(missing, collapse = ", "),
      call. = FALSE
    )
  }
}

one_row_per_household <- function(data, source) {
  grouped <- dplyr::group_by(data, household_id)
  distinct_counts <- dplyr::summarise(
    grouped,
    dplyr::across(
      dplyr::everything(),
      ~ dplyr::n_distinct(.x, na.rm = TRUE)
    ),
    .groups = "drop"
  )
  conflicts <- names(distinct_counts)[
    vapply(distinct_counts[-1], function(x) any(x > 1), logical(1))
  ]
  if (length(conflicts) > 0) {
    stop(
      source, ": variables inconsistentes dentro del hogar: ",
      paste(conflicts, collapse = ", "),
      call. = FALSE
    )
  }

  dplyr::summarise(
    grouped,
    dplyr::across(dplyr::everything(), function(x) {
      observed <- x[!is.na(x)]
      if (length(observed) == 0) x[NA_integer_] else observed[1]
    }),
    .groups = "drop"
  )
}

make_households <- function(
  country,
  survey,
  period,
  currency,
  household_id,
  geography,
  income_monthly,
  household_size,
  weight,
  income_concept,
  stratum = NULL,
  psu = NULL
) {
  income_monthly <- to_numeric(income_monthly, "income_monthly")
  household_size <- to_numeric(household_size, "household_size")
  weight <- to_numeric(weight, "survey_weight")
  household_id <- as.character(household_id)
  geography <- as.character(geography)

  invalid <- list(
    household_id = is.na(household_id) | !nzchar(trimws(household_id)),
    geography = is.na(geography) | !nzchar(trimws(geography)),
    income = !is.finite(income_monthly) | income_monthly < 0,
    household_size = !is.finite(household_size) | household_size <= 0,
    survey_weight = !is.finite(weight) | weight <= 0
  )
  valid <- !Reduce(`|`, invalid)

  removed <- sum(!valid)
  if (removed > 0) {
    reason_counts <- vapply(invalid, sum, integer(1))
    reason_counts <- reason_counts[reason_counts > 0]
    message(
      country, ": se excluyeron ", removed,
      " filas con uno o más campos inválidos. Casos por campo (pueden solaparse): ",
      paste(names(reason_counts), reason_counts, sep = "=", collapse = ", "),
      "."
    )
  }

  result <- data.frame(
    country = country,
    survey = survey,
    reference_period = period,
    geography = geography[valid],
    household_id = household_id[valid],
    currency = currency,
    household_income_monthly = income_monthly[valid],
    household_size = household_size[valid],
    household_income_pc_monthly =
      income_monthly[valid] / household_size[valid],
    survey_weight = weight[valid],
    survey_stratum = if (is.null(stratum)) {
      rep(NA_character_, sum(valid))
    } else {
      as.character(stratum[valid])
    },
    survey_psu = if (is.null(psu)) {
      rep(NA_character_, sum(valid))
    } else {
      as.character(psu[valid])
    },
    income_concept = income_concept,
    stringsAsFactors = FALSE
  )

  if (anyDuplicated(result$household_id)) {
    stop(
      country, ": el identificador no es único por hogar después de armonizar.",
      call. = FALSE
    )
  }
  validate_household_data(result, country)
  result
}

save_households <- function(data, country) {
  validate_household_data(data, country)
  output_dir <- file.path(project_root, "data", "processed", country)
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  output_file <- file.path(output_dir, "hogares_armonizados.rds")
  saveRDS(data, output_file, version = 3)
  message(
    country, ": ", nrow(data), " hogares guardados en ",
    normalizePath(output_file, winslash = "/", mustWork = TRUE)
  )
  invisible(data)
}

read_haven_source <- function(path, variables) {
  path <- required_file(path)
  data <- haven::read_dta(
    path,
    col_select = tidyselect::all_of(variables)
  )
  require_columns(data, variables, path)
  data
}

casen <- read_haven_source(
  file.path(project_root, "data", "raw", "chile", "casen_2024.dta"),
  c(
    "folio", "hogar", "region", "expr", "ymonecorh", "tot_per_h",
    "varstrat", "varunit"
  )
)
casen_households_raw <- one_row_per_household(
  data.frame(
    household_id = paste(casen$folio, casen$hogar, sep = "-"),
    region = casen$region,
    income_monthly = casen$ymonecorh,
    household_size = casen$tot_per_h,
    weight = casen$expr,
    varstrat = casen$varstrat,
    varunit = casen$varunit,
    stringsAsFactors = FALSE
  ),
  "CASEN"
)
casen_households <- make_households(
  country = "Chile",
  survey = "CASEN",
  period = "2024",
  currency = "CLP",
  household_id = casen_households_raw$household_id,
  geography = ifelse(
    is.na(casen_households_raw$region),
    NA_character_,
    "Chile; cobertura nacional"
  ),
  income_monthly = casen_households_raw$income_monthly,
  household_size = casen_households_raw$household_size,
  weight = casen_households_raw$weight,
  income_concept = "Ingreso monetario corregido del hogar (ymonecorh)",
  stratum = casen_households_raw$varstrat,
  psu = casen_households_raw$varunit
)
save_households(casen_households, "chile")
rm(casen, casen_households_raw, casen_households)

argentina_path <- required_file(file.path(
  project_root, "data", "raw", "argentina", "usu_hogar_T226.txt"
))
argentina <- readr::read_delim(
  argentina_path,
  delim = ";",
  col_types = readr::cols(.default = readr::col_character()),
  na = c("", "NA"),
  trim_ws = TRUE,
  show_col_types = FALSE,
  progress = interactive()
)
require_columns(
  argentina,
  c("CODUSU", "NRO_HOGAR", "REGION", "PONDIH", "ITF", "IX_TOT"),
  argentina_path
)
arg_region <- to_numeric(argentina$REGION, "REGION")
argentina <- argentina[!is.na(arg_region) & arg_region == 1, , drop = FALSE]
arg_households <- make_households(
  country = "Argentina",
  survey = "EPH",
  period = "2026-T2",
  currency = "ARS",
  household_id = paste(argentina$CODUSU, argentina$NRO_HOGAR, sep = "-"),
  geography = rep("Gran Buenos Aires (EPH, REGION=1)", nrow(argentina)),
  income_monthly = argentina$ITF,
  household_size = argentina$IX_TOT,
  weight = argentina$PONDIH,
  income_concept = "Ingreso total familiar (ITF)"
)
save_households(arg_households, "argentina")
rm(argentina, arg_region, arg_households)

pnad_layout_path <- required_file(file.path(
  project_root, "data", "raw", "brasil", "input_PNADC_trimestral.txt"
))
pnad_data_path <- required_file(file.path(
  project_root, "data", "raw", "brasil", "PNADC_032026.txt"
))
pnad_layout_lines <- readLines(
  pnad_layout_path, warn = FALSE, encoding = "latin1"
)
pnad_layout_lines <- iconv(
  pnad_layout_lines, from = "CP1252", to = "UTF-8", sub = ""
)
pnad_layout_matches <- regmatches(
  pnad_layout_lines,
  regexec(
    "^\\s*@([0-9]+)\\s+([[:alnum:]_]+)\\s+\\$?([0-9]+)\\.",
    pnad_layout_lines,
    perl = TRUE
  )
)
pnad_layout_matches <- Filter(
  function(match) length(match) == 4L,
  pnad_layout_matches
)
pnad_layout <- data.frame(
  start = vapply(pnad_layout_matches, function(match) as.integer(match[2]), integer(1)),
  name = vapply(pnad_layout_matches, function(match) match[3], character(1)),
  width = vapply(pnad_layout_matches, function(match) as.integer(match[4]), integer(1)),
  stringsAsFactors = FALSE
)
pnad_variables <- c(
  "Ano", "Trimestre", "Capital", "UPA", "Estrato", "V1008", "V1014",
  "V1028", "V2001", "VD4020"
)
pnad_rows <- match(pnad_variables, pnad_layout$name)
if (nrow(pnad_layout) == 0L || anyNA(pnad_rows)) {
  stop(
    "No se encontraron variables requeridas en el input PNAD: ",
    paste(pnad_variables[is.na(pnad_rows)], collapse = ", "),
    call. = FALSE
  )
}
pnad_fields <- pnad_layout[pnad_rows, , drop = FALSE]

pnad <- readr::read_fwf(
  pnad_data_path,
  readr::fwf_positions(
    start = pnad_fields$start,
    end = pnad_fields$start + pnad_fields$width - 1L,
    col_names = pnad_fields$name
  ),
  col_types = readr::cols(.default = readr::col_character()),
  locale = readr::locale(encoding = "windows-1252"),
  trim_ws = TRUE,
  show_col_types = FALSE,
  progress = interactive()
)
require_columns(pnad, pnad_variables, pnad_data_path)
pnad_year <- to_numeric(pnad$Ano, "Ano")
pnad_quarter <- to_numeric(pnad$Trimestre, "Trimestre")
if (any(pnad_year != 2026) || any(pnad_quarter != 3)) {
  stop("PNAD: el archivo no corresponde íntegramente al tercer trimestre de 2026.",
       call. = FALSE)
}
capital_codes <- c(
  11, 12, 13, 14, 15, 16, 17, 21, 22, 23, 24, 25, 26, 27,
  28, 29, 31, 32, 33, 35, 41, 42, 43, 50, 51, 52, 53
)
pnad$capital_code <- to_numeric(pnad$Capital, "Capital")
pnad <- pnad[pnad$capital_code %in% capital_codes, , drop = FALSE]
pnad$household_id <- paste(pnad$UPA, pnad$V1008, pnad$V1014, sep = "-")
pnad$household_size <- to_numeric(pnad$V2001, "V2001")
pnad$weight <- to_numeric(pnad$V1028, "V1028")
pnad$income_person <- to_numeric(pnad$VD4020, "VD4020")
pnad_groups <- split(seq_len(nrow(pnad)), pnad$household_id)
pnad_households_raw <- do.call(rbind, lapply(names(pnad_groups), function(id) {
  rows <- pnad_groups[[id]]
  for (column in c(
    "capital_code", "household_size", "weight", "Estrato", "UPA"
  )) {
    if (length(unique(pnad[[column]][rows])) != 1L) {
      stop("PNAD: ", column, " cambia dentro del hogar ", id, ".", call. = FALSE)
    }
  }
  income <- pnad$income_person[rows]
  # Retain households without observed labor earnings with aggregate income zero.
  data.frame(
    household_id = id,
    capital_code = pnad$capital_code[rows[1]],
    household_size = pnad$household_size[rows[1]],
    income = sum(income, na.rm = TRUE),
    weight = pnad$weight[rows[1]],
    stratum = pnad$Estrato[rows[1]],
    psu = pnad$UPA[rows[1]],
    stringsAsFactors = FALSE
  )
}))
pnad_households <- make_households(
  country = "Brasil",
  survey = "PNAD Contínua trimestral",
  period = "2026-T3",
  currency = "BRL",
  household_id = pnad_households_raw$household_id,
  geography = paste0("Capital PNAD ", pnad_households_raw$capital_code),
  income_monthly = pnad_households_raw$income,
  household_size = pnad_households_raw$household_size,
  weight = pnad_households_raw$weight,
  income_concept = "Ingreso laboral efectivo agregado del hogar (VD4020)",
  stratum = pnad_households_raw$stratum,
  psu = pnad_households_raw$psu
)
save_households(pnad_households, "brasil")
