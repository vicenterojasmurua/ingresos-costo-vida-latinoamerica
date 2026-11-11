validate_household_data <- function(data, source = "base armonizada") {
  required <- c(
    "country", "survey", "reference_period", "geography", "household_id",
    "currency", "household_income_monthly", "household_size",
    "household_income_pc_monthly", "survey_weight", "income_concept"
  )

  if (!is.data.frame(data)) {
    stop(source, ": se esperaba un data.frame.", call. = FALSE)
  }
  missing_columns <- setdiff(required, names(data))
  if (length(missing_columns) > 0) {
    stop(
      source, ": faltan columnas requeridas: ",
      paste(missing_columns, collapse = ", "),
      call. = FALSE
    )
  }
  if (nrow(data) == 0) {
    stop(source, ": no contiene hogares para validar.", call. = FALSE)
  }

  text_columns <- c(
    "country", "survey", "reference_period", "geography", "household_id",
    "currency", "income_concept"
  )
  for (column in text_columns) {
    value <- as.character(data[[column]])
    if (anyNA(value) || any(!nzchar(trimws(value)))) {
      stop(source, ": hay valores ausentes o vacíos en ", column, ".", call. = FALSE)
    }
  }

  numeric_columns <- c(
    "household_income_monthly", "household_size",
    "household_income_pc_monthly", "survey_weight"
  )
  for (column in numeric_columns) {
    if (!is.numeric(data[[column]]) ||
        any(!is.finite(data[[column]]) | is.na(data[[column]]))) {
      stop(source, ": ", column, " debe contener solo números finitos.", call. = FALSE)
    }
  }

  if (anyDuplicated(data$household_id)) {
    stop(source, ": household_id no es único.", call. = FALSE)
  }
  if (any(data$household_income_monthly < 0)) {
    stop(source, ": hay ingresos mensuales negativos.", call. = FALSE)
  }
  if (any(data$household_size <= 0)) {
    stop(source, ": hay tamaños de hogar no positivos.", call. = FALSE)
  }
  if (any(data$survey_weight <= 0)) {
    stop(source, ": hay ponderadores no positivos.", call. = FALSE)
  }

  expected_pc <- data$household_income_monthly / data$household_size
  tolerance <- 1e-8 * pmax(1, abs(expected_pc))
  if (any(abs(data$household_income_pc_monthly - expected_pc) > tolerance)) {
    stop(
      source, ": ingreso per cápita no coincide con ingreso del hogar / tamaño.",
      call. = FALSE
    )
  }

  if (length(unique(data$country)) != 1 ||
      length(unique(data$survey)) != 1 ||
      length(unique(data$reference_period)) != 1 ||
      length(unique(data$currency)) != 1 ||
      length(unique(data$income_concept)) != 1) {
    stop(
      source, ": mezcla países, encuestas, períodos, monedas o conceptos de ingreso.",
      call. = FALSE
    )
  }

  invisible(list(
    households = nrow(data),
    geographies = length(unique(data$geography)),
    missing_income = sum(is.na(data$household_income_monthly)),
    missing_weight = sum(is.na(data$survey_weight))
  ))
}

validate_canasta_catalog <- function(catalog) {
  required <- c(
    "country", "source_type", "institution", "source_url", "measure_name",
    "reference_period", "geography", "unit", "currency", "value",
    "definition", "downloaded_on"
  )

  if (!is.data.frame(catalog)) {
    stop("El catálogo de canastas debe ser un data.frame.", call. = FALSE)
  }
  missing_columns <- setdiff(required, names(catalog))
  if (length(missing_columns) > 0) {
    stop(
      "Faltan columnas en el catálogo de canastas: ",
      paste(missing_columns, collapse = ", "),
      call. = FALSE
    )
  }
  if (nrow(catalog) == 0) {
    return(invisible(list(observations = 0L)))
  }

  text_columns <- setdiff(required, "value")
  for (column in text_columns) {
    value <- as.character(catalog[[column]])
    if (anyNA(value) || any(!nzchar(trimws(value)))) {
      stop(
        "El catálogo tiene valores ausentes o vacíos en ", column, ".",
        call. = FALSE
      )
    }
  }

  valid_countries <- c("Chile", "Brasil", "Argentina")
  if (any(!catalog$country %in% valid_countries)) {
    stop("El catálogo contiene un país fuera del alcance del estudio.", call. = FALSE)
  }

  valid_source_types <- c("oficial", "independiente")
  if (any(!tolower(catalog$source_type) %in% valid_source_types)) {
    stop(
      "source_type debe ser 'oficial' o 'independiente'.",
      call. = FALSE
    )
  }
  if (any(!grepl("^https?://", catalog$source_url, ignore.case = TRUE))) {
    stop("Cada observación debe incluir una URL http(s) verificable.", call. = FALSE)
  }

  reference_period <- as.character(catalog$reference_period)
  if (any(!grepl("^\\d{4}-(0[1-9]|1[0-2])$", reference_period))) {
    stop(
      "reference_period debe identificar el mes de referencia como AAAA-MM.",
      call. = FALSE
    )
  }

  value <- suppressWarnings(as.numeric(catalog$value))
  if (anyNA(value) || any(!is.finite(value)) || any(value <= 0)) {
    stop("value debe contener costos positivos y finitos.", call. = FALSE)
  }
  downloaded_on <- as.character(catalog$downloaded_on)
  valid_download_dates <- grepl("^\\d{4}-\\d{2}-\\d{2}$", downloaded_on) &
    !is.na(as.Date(downloaded_on, format = "%Y-%m-%d"))
  if (any(!valid_download_dates)) {
    stop("downloaded_on debe ser una fecha válida en formato AAAA-MM-DD.", call. = FALSE)
  }

  duplicate_key <- paste(
    catalog$country, catalog$institution, catalog$measure_name,
    catalog$reference_period, catalog$geography, sep = "\r"
  )
  if (anyDuplicated(duplicate_key)) {
    stop(
      "El catálogo repite país, institución, medida, período y geografía.",
      call. = FALSE
    )
  }

  invisible(list(observations = nrow(catalog)))
}

period_compatibility <- function(survey_period, basket_period) {
  if (grepl("^\\d{4}-\\d{2}$", survey_period)) {
    if (identical(survey_period, basket_period)) {
      return("compatible")
    }
    return("incompatible")
  }

  basket_year <- as.integer(substr(basket_period, 1, 4))
  survey_year <- suppressWarnings(as.integer(substr(survey_period, 1, 4)))
  if (is.na(survey_year) || basket_year != survey_year) {
    return("incompatible")
  }
  if (grepl("^\\d{4}$", survey_period) ||
      grepl("anual", survey_period, ignore.case = TRUE)) {
    return("requiere confirmación: año disponible, mes de ingreso no identificado")
  }

  quarter <- regmatches(
    survey_period,
    regexec("^\\d{4}-T([1-4])$", survey_period)
  )[[1]]
  if (length(quarter) == 2) {
    quarter_number <- as.integer(quarter[2])
    basket_month <- as.integer(substr(basket_period, 6, 7))
    if (basket_month >= (quarter_number - 1) * 3 + 1 &&
        basket_month <= quarter_number * 3) {
      return("requiere confirmación: trimestre coincide, mes de ingreso no identificado")
    }
  }

  "incompatible"
}

canonical_basket_unit <- function(unit) {
  normalized <- tolower(trimws(gsub("\\s+", " ", unit)))
  person_units <- c("persona", "personas", "person", "per person", "per capita")
  adult_equivalent_units <- c(
    "adulto equivalente", "adult equivalent", "adultos equivalentes"
  )
  worker_units <- c(
    "persona trabajadora adulta", "adulto trabajador", "adult worker"
  )

  if (normalized %in% person_units) {
    return("persona")
  }
  if (normalized %in% adult_equivalent_units) {
    return("adulto equivalente")
  }
  if (normalized %in% worker_units) {
    return("persona trabajadora adulta")
  }
  normalized
}

assess_canasta_pairing <- function(households, basket_row) {
  validate_household_data(households)
  validate_canasta_catalog(basket_row)
  if (nrow(basket_row) != 1) {
    stop("Evalúe una observación de canasta por vez.", call. = FALSE)
  }
  if (basket_row$country != unique(households$country)) {
    stop("La observación de canasta y la encuesta corresponden a países distintos.",
         call. = FALSE)
  }

  survey_unit <- "persona"
  basket_unit <- canonical_basket_unit(as.character(basket_row$unit))
  unit_status <- if (identical(survey_unit, basket_unit)) {
    "compatible"
  } else {
    "incompatible"
  }
  currency_status <- if (identical(
    as.character(basket_row$currency), unique(households$currency)
  )) "compatible" else "incompatible"
  geography_status <- if (as.character(basket_row$geography) %in%
                          unique(households$geography)) {
    "compatible"
  } else {
    "incompatible"
  }
  period_status <- period_compatibility(
    unique(as.character(households$reference_period)),
    as.character(basket_row$reference_period)
  )
  dimension_status <- c(
    unit_status, currency_status, geography_status, period_status
  )

  data.frame(
    country = unique(households$country),
    survey = unique(households$survey),
    measure_name = as.character(basket_row$measure_name),
    reference_period = as.character(basket_row$reference_period),
    unit_status = unit_status,
    currency_status = currency_status,
    geography_status = geography_status,
    period_status = period_status,
    eligible = all(dimension_status == "compatible"),
    stringsAsFactors = FALSE
  )
}

validate_epf_households <- function(data) {
  required <- c(
    "household_id", "survey_weight", "household_size",
    "disposable_income", "food_expenditure"
  )
  if (!is.data.frame(data)) {
    stop("EPF: se esperaba un data.frame.", call. = FALSE)
  }
  missing_columns <- setdiff(required, names(data))
  if (length(missing_columns) > 0) {
    stop(
      "EPF: faltan columnas requeridas: ",
      paste(missing_columns, collapse = ", "),
      call. = FALSE
    )
  }
  if (nrow(data) == 0) {
    stop("EPF: no hay registros para validar.", call. = FALSE)
  }
  if (anyNA(data$household_id) ||
      any(!nzchar(trimws(as.character(data$household_id))))) {
    stop("EPF: hay identificadores de hogar ausentes o vacíos.", call. = FALSE)
  }

  numeric_columns <- setdiff(required, "household_id")
  for (column in numeric_columns) {
    value <- data[[column]]
    if (!is.numeric(value) || any(!is.finite(value))) {
      stop("EPF: ", column, " debe contener solo números finitos.", call. = FALSE)
    }
  }
  if (any(data$survey_weight <= 0)) {
    stop("EPF: hay factores de expansión no positivos.", call. = FALSE)
  }
  if (any(data$household_size <= 0)) {
    stop("EPF: hay tamaños de hogar no positivos.", call. = FALSE)
  }
  if (any(data$food_expenditure < 0)) {
    stop("EPF: hay gastos de alimentos negativos.", call. = FALSE)
  }

  grouped_rows <- split(seq_len(nrow(data)), data$household_id)
  for (column in numeric_columns) {
    conflicts <- vapply(grouped_rows, function(rows) {
      length(unique(data[[column]][rows])) > 1
    }, logical(1))
    if (any(conflicts)) {
      stop(
        "EPF: ", column, " cambia dentro del hogar; no se puede colapsar ",
        "a una fila por hogar.",
        call. = FALSE
      )
    }
  }

  data[!duplicated(data$household_id), required, drop = FALSE]
}

summarize_epf_income_food <- function(households) {
  required <- c("disposable_income", "food_expenditure")
  missing_columns <- setdiff(required, names(households))
  if (length(missing_columns) > 0) {
    stop(
      "EPF: faltan variables para el cruce: ",
      paste(missing_columns, collapse = ", "),
      call. = FALSE
    )
  }
  complete <- is.finite(households$disposable_income) &
    is.finite(households$food_expenditure)
  if (sum(complete) < 2) {
    stop("EPF: se requieren al menos dos hogares completos.", call. = FALSE)
  }

  income <- households$disposable_income[complete]
  food <- households$food_expenditure[complete]
  association <- stats::cor(income, food, method = "spearman")
  if (!is.finite(association)) {
    stop("EPF: no se pudo estimar la correlación de Spearman.", call. = FALSE)
  }

  list(
    households = nrow(households),
    complete_pairs = sum(complete),
    median_disposable_income = stats::median(income),
    median_food_expenditure = stats::median(food),
    spearman_rho = unname(association)
  )
}
