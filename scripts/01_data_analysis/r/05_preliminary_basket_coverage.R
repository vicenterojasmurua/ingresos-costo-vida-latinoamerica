project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "raw")) ||
    !dir.exists(file.path(project_root, "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}

required_packages <- c("haven", "readxl", "readr", "survey")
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

required_file <- function(path) {
  if (!file.exists(path)) {
    stop("No se encontró el archivo requerido: ", path, call. = FALSE)
  }
  path
}

numeric_values <- function(value, variable, allow_missing = TRUE) {
  value <- trimws(as.character(haven::zap_labels(value)))
  value[value %in% c("", "NA", "NaN", "*********")] <- NA_character_
  result <- suppressWarnings(as.numeric(gsub(",", ".", value, fixed = TRUE)))
  invalid <- if (allow_missing) {
    !is.na(value) & !is.finite(result)
  } else {
    !is.finite(result)
  }
  if (any(invalid)) {
    examples <- paste(utils::head(unique(value[invalid]), 5), collapse = ", ")
    stop(
      variable, " contiene valores no numéricos: ", examples,
      call. = FALSE
    )
  }
  result
}

weighted_mean <- function(value, weight) {
  valid <- is.finite(value) & is.finite(weight) & weight > 0
  if (!any(valid)) {
    return(NA_real_)
  }
  sum(value[valid] * weight[valid]) / sum(weight[valid])
}

weighted_median <- function(value, weight) {
  weighted_quantile(value, weight, 0.5)
}

weighted_quantile <- function(value, weight, probabilities) {
  valid <- is.finite(value) & is.finite(weight) & weight > 0
  if (!any(valid)) {
    return(rep(NA_real_, length(probabilities)))
  }
  value <- value[valid]
  weight <- weight[valid]
  ordering <- order(value)
  value <- value[ordering]
  weight <- weight[ordering]
  vapply(probabilities, function(probability) {
    value[which(cumsum(weight) >= sum(weight) * probability)[1]]
  }, numeric(1))
}

survey_mean_ci <- function(design, variable, multiplier = 1) {
  estimate <- survey::svymean(
    stats::as.formula(paste0("~", variable)),
    design,
    na.rm = TRUE
  )
  interval <- stats::confint(estimate, level = 0.95)
  c(
    estimate = unname(stats::coef(estimate)[1]) * multiplier,
    se = unname(survey::SE(estimate)[1]) * multiplier,
    ci95_low = interval[1, 1] * multiplier,
    ci95_high = interval[1, 2] * multiplier
  )
}

summarize_households <- function(
    data, country, period, geography, income_concept, basket_source,
    sample_design) {
  valid <- is.finite(data$income) & data$income >= 0 &
    is.finite(data$weight) & data$weight > 0 &
    is.finite(data$food_cost) & data$food_cost > 0
  if (!is.null(data$total_cost)) {
    valid <- valid & is.finite(data$total_cost) & data$total_cost > 0
  }
  data <- data[valid, , drop = FALSE]
  if (nrow(data) == 0L) {
    stop(country, ": no hay hogares completos para estimar.", call. = FALSE)
  }

  has_psu <- "psu" %in% names(data) && !anyNA(data$psu)
  if ("psu" %in% names(data) && anyNA(data$psu)) {
    stop(country, ": hay identificadores de UPM/conglomerado faltantes.",
         call. = FALSE)
  }
  if (!"stratum" %in% names(data)) {
    data$stratum <- NA_character_
  }

  food_coverage <- data$income / data$food_cost
  data$food_coverage <- food_coverage
  data$food_covered <- as.numeric(food_coverage >= 1)
  total_coverage <- if (is.null(data$total_cost)) {
    rep(NA_real_, nrow(data))
  } else {
    data$income / data$total_cost
  }
  has_total_cost <- !is.null(data$total_cost)
  if (has_total_cost) {
    data$total_coverage <- total_coverage
    data$total_covered <- as.numeric(total_coverage >= 1)
  }
  options(survey.lonely.psu = "adjust")
  design_args <- list(
    ids = if (has_psu) ~psu else ~1,
    weights = ~weight,
    data = data,
    nest = TRUE
  )
  if (all(!is.na(data$stratum))) {
    design_args$strata <- ~stratum
  }
  design <- do.call(survey::svydesign, design_args)

  income_stats <- survey_mean_ci(design, "income")
  food_cost_stats <- survey_mean_ci(design, "food_cost")
  food_coverage_stats <- survey_mean_ci(design, "food_coverage")
  food_rate_stats <- survey_mean_ci(design, "food_covered", multiplier = 100)
  total_cost_stats <- if (has_total_cost) {
    survey_mean_ci(design, "total_cost")
  } else {
    rep(NA_real_, 4L)
  }
  total_coverage_stats <- if (has_total_cost) {
    survey_mean_ci(design, "total_coverage")
  } else {
    rep(NA_real_, 4L)
  }
  total_rate_stats <- if (has_total_cost) {
    survey_mean_ci(design, "total_covered", multiplier = 100)
  } else {
    rep(NA_real_, 4L)
  }
  food_quantiles <- weighted_quantile(food_coverage, data$weight, c(0.25, 0.5, 0.75))
  total_quantiles <- if (has_total_cost) {
    weighted_quantile(total_coverage, data$weight, c(0.25, 0.5, 0.75))
  } else {
    rep(NA_real_, 3L)
  }

  data.frame(
    country = country,
    period = period,
    geography = geography,
    n_households = nrow(data),
    income_concept = income_concept,
    basket_source = basket_source,
    sample_design = sample_design,
    income_mean = income_stats["estimate"],
    income_mean_se = income_stats["se"],
    income_mean_ci95_low = income_stats["ci95_low"],
    income_mean_ci95_high = income_stats["ci95_high"],
    income_median = weighted_median(data$income, data$weight),
    food_basket_mean = food_cost_stats["estimate"],
    food_basket_mean_se = food_cost_stats["se"],
    food_basket_mean_ci95_low = food_cost_stats["ci95_low"],
    food_basket_mean_ci95_high = food_cost_stats["ci95_high"],
    total_basket_mean = total_cost_stats["estimate"],
    total_basket_mean_se = total_cost_stats["se"],
    total_basket_mean_ci95_low = total_cost_stats["ci95_low"],
    total_basket_mean_ci95_high = total_cost_stats["ci95_high"],
    food_coverage_mean = food_coverage_stats["estimate"],
    food_coverage_mean_se = food_coverage_stats["se"],
    food_coverage_mean_ci95_low = food_coverage_stats["ci95_low"],
    food_coverage_mean_ci95_high = food_coverage_stats["ci95_high"],
    food_coverage_p25 = food_quantiles[1],
    food_coverage_median = food_quantiles[2],
    food_coverage_p75 = food_quantiles[3],
    total_coverage_mean = total_coverage_stats["estimate"],
    total_coverage_mean_se = total_coverage_stats["se"],
    total_coverage_mean_ci95_low = total_coverage_stats["ci95_low"],
    total_coverage_mean_ci95_high = total_coverage_stats["ci95_high"],
    total_coverage_p25 = total_quantiles[1],
    total_coverage_median = total_quantiles[2],
    total_coverage_p75 = total_quantiles[3],
    pct_food_covered = food_rate_stats["estimate"],
    pct_food_covered_se = food_rate_stats["se"],
    pct_food_covered_ci95_low = food_rate_stats["ci95_low"],
    pct_food_covered_ci95_high = food_rate_stats["ci95_high"],
    pct_total_covered = total_rate_stats["estimate"],
    pct_total_covered_se = total_rate_stats["se"],
    pct_total_covered_ci95_low = total_rate_stats["ci95_low"],
    pct_total_covered_ci95_high = total_rate_stats["ci95_high"],
    stringsAsFactors = FALSE
  )
}

read_eph <- function(path, columns) {
  readr::read_delim(
    path,
    delim = ";",
    col_select = tidyselect::all_of(columns),
    col_types = readr::cols(.default = readr::col_character()),
    locale = readr::locale(decimal_mark = ",", grouping_mark = "."),
    na = c("", "NA"),
    trim_ws = TRUE,
    progress = FALSE,
    show_col_types = FALSE
  )
}

assert_constant_by_id <- function(data, id, columns, label) {
  unique_records <- unique(data[, c(id, columns), drop = FALSE])
  if (anyDuplicated(unique_records[[id]])) {
    stop(
      label, ": una variable de hogar cambia entre registros de personas.",
      call. = FALSE
    )
  }
  unique_records
}

fmt_tex <- function(value, digits = 0) {
  if (!is.finite(value)) {
    return("--")
  }
  formatC(
    value,
    format = "f",
    digits = digits,
    big.mark = ".",
    decimal.mark = "{,}"
  )
}

fmt_short_ci <- function(estimate, lower, upper, digits = 1, suffix = "") {
  if (!is.finite(estimate) || !is.finite(lower) || !is.finite(upper)) {
    return("--")
  }
  paste0(
    "\\shortstack{",
    fmt_tex(estimate, digits), suffix,
    "\\\\",
    "\\mbox{[IC95\\%]}",
    "\\\\",
    "\\mbox{[", fmt_tex(lower, digits), "; ", fmt_tex(upper, digits), "]",
    suffix, "}}"
  )
}

tex_row <- function(values) {
  paste0(paste(values, collapse = " & "), " \\\\")
}

argentina_households_path <- required_file(file.path(
  project_root, "data", "raw", "argentina", "usu_hogar_T226.txt"
))
argentina_individuals_path <- required_file(file.path(
  project_root, "data", "raw", "argentina", "usu_individual_T226.txt"
))
argentina_basket_path <- required_file(file.path(
  project_root, "data", "raw", "argentina", "serie_cba_cbt.xls"
))

argentina_households_raw <- read_eph(
  argentina_households_path,
  c(
    "CODUSU", "NRO_HOGAR", "REGION", "ITF", "PONDIH", "IX_TOT",
    "ANO4", "TRIMESTRE"
  )
)
argentina_year <- numeric_values(argentina_households_raw$ANO4, "EPH ANO4", FALSE)
argentina_quarter_number <- numeric_values(
  argentina_households_raw$TRIMESTRE, "EPH TRIMESTRE", FALSE
)
if (any(argentina_year != 2026) || any(argentina_quarter_number != 2)) {
  stop("EPH: el archivo no corresponde íntegramente al segundo trimestre de 2026.",
       call. = FALSE)
}
argentina_households_raw$region <- numeric_values(
  argentina_households_raw$REGION, "EPH REGION"
)
argentina_households_raw <- argentina_households_raw[
  argentina_households_raw$region == 1, , drop = FALSE
]
argentina_households_raw$household_id <- paste(
  argentina_households_raw$CODUSU,
  argentina_households_raw$NRO_HOGAR,
  sep = ":"
)
argentina_households_raw$income <- numeric_values(
  argentina_households_raw$ITF, "EPH ITF"
)
argentina_households_raw$weight <- numeric_values(
  argentina_households_raw$PONDIH, "EPH PONDIH", FALSE
)
argentina_households_raw$reported_size <- numeric_values(
  argentina_households_raw$IX_TOT, "EPH IX_TOT", FALSE
)
if (anyDuplicated(argentina_households_raw$household_id)) {
  stop("EPH hogares: la llave CODUSU + NRO_HOGAR no es única.", call. = FALSE)
}

argentina_people <- read_eph(
  argentina_individuals_path,
  c("CODUSU", "NRO_HOGAR", "CH04", "CH06")
)
argentina_people$household_id <- paste(
  argentina_people$CODUSU, argentina_people$NRO_HOGAR, sep = ":"
)
argentina_people$sex <- numeric_values(argentina_people$CH04, "EPH CH04")
argentina_people$age <- numeric_values(argentina_people$CH06, "EPH CH06")

equivalence_raw <- readxl::read_excel(
  argentina_basket_path,
  sheet = "Tabla de adulto equivalente",
  range = "A4:C28"
)
names(equivalence_raw) <- c("age_group", "women", "men")
equivalence_raw$age_group <- trimws(as.character(equivalence_raw$age_group))
equivalence_raw <- equivalence_raw[
  !is.na(equivalence_raw$age_group) & nzchar(equivalence_raw$age_group),
  ,
  drop = FALSE
]
if (nrow(equivalence_raw) != 23L) {
  stop(
    "EPH: la tabla de equivalencias no contiene las 23 edades/grupos esperados.",
    call. = FALSE
  )
}
equivalence_women <- numeric_values(equivalence_raw$women, "Tabla equivalencias mujeres", FALSE)
equivalence_men <- numeric_values(equivalence_raw$men, "Tabla equivalencias varones", FALSE)

argentina_people$equivalence_index <- NA_integer_
valid_age <- is.finite(argentina_people$age) &
  argentina_people$age >= 0 & argentina_people$age <= 120
argentina_people$equivalence_index[valid_age] <- ifelse(
  argentina_people$age[valid_age] < 18,
  as.integer(argentina_people$age[valid_age]) + 1L,
  ifelse(
    argentina_people$age[valid_age] <= 29, 19L,
    ifelse(
      argentina_people$age[valid_age] <= 45, 20L,
      ifelse(
        argentina_people$age[valid_age] <= 60, 21L,
        ifelse(argentina_people$age[valid_age] <= 75, 22L, 23L)
      )
    )
  )
)
argentina_people$adult_equivalent <- NA_real_
men_rows <- valid_age & argentina_people$sex == 1
women_rows <- valid_age & argentina_people$sex == 2
argentina_people$adult_equivalent[men_rows] <-
  equivalence_men[argentina_people$equivalence_index[men_rows]]
argentina_people$adult_equivalent[women_rows] <-
  equivalence_women[argentina_people$equivalence_index[women_rows]]
if (anyNA(argentina_people$adult_equivalent)) {
  invalid_households <- unique(
    argentina_people$household_id[is.na(argentina_people$adult_equivalent)]
  )
  argentina_people <- argentina_people[
    !argentina_people$household_id %in% invalid_households, ,
    drop = FALSE
  ]
}
argentina_equivalence <- stats::aggregate(
  adult_equivalent ~ household_id,
  data = argentina_people,
  FUN = sum
)
argentina_roster <- stats::aggregate(
  adult_equivalent ~ household_id,
  data = argentina_people,
  FUN = length
)
names(argentina_roster)[2] <- "roster_size"
argentina_equivalence <- merge(
  argentina_equivalence,
  argentina_roster,
  by = "household_id",
  sort = FALSE
)
argentina_households <- merge(
  argentina_households_raw,
  argentina_equivalence,
  by = "household_id",
  all = FALSE,
  sort = FALSE
)
argentina_households <- argentina_households[
  argentina_households$reported_size == argentina_households$roster_size,
  ,
  drop = FALSE
]
if (nrow(argentina_households) == 0L) {
  stop(
    "EPH GBA: no hay hogares con roster de edad/sexo completo y consistente.",
    call. = FALSE
  )
}

argentina_months <- readxl::read_excel(
  argentina_basket_path,
  sheet = "CBA-CBT",
  range = "A8:D134",
  col_names = FALSE
)
names(argentina_months) <- c("excel_date", "cba_per_adult", "engel", "cbt_per_adult")
if (inherits(argentina_months$excel_date, "POSIXt")) {
  argentina_months$date <- as.Date(argentina_months$excel_date)
} else {
  argentina_months$date <- as.Date(
    as.numeric(argentina_months$excel_date),
    origin = "1899-12-30"
  )
}
argentina_quarter <- argentina_months[
  argentina_months$date >= as.Date("2026-04-01") &
    argentina_months$date <= as.Date("2026-06-30"),
  ,
  drop = FALSE
]
if (nrow(argentina_quarter) != 3L ||
    any(!is.finite(argentina_quarter$cba_per_adult)) ||
    any(!is.finite(argentina_quarter$cbt_per_adult))) {
  stop("INDEC: faltan valores mensuales de CBA/CBT para abril-junio de 2026.",
       call. = FALSE)
}
argentina_cba <- mean(argentina_quarter$cba_per_adult)
argentina_cbt <- mean(argentina_quarter$cbt_per_adult)
argentina_households$food_cost <-
  argentina_households$adult_equivalent * argentina_cba
argentina_households$total_cost <-
  argentina_households$adult_equivalent * argentina_cbt
argentina_summary <- summarize_households(
  data.frame(
    income = argentina_households$income,
    weight = argentina_households$weight,
    food_cost = argentina_households$food_cost,
    total_cost = argentina_households$total_cost
  ),
  country = "Argentina",
  period = "2T 2026 (abr-jun)",
  geography = "GBA (REGION=1)",
  income_concept = "ITF mensual del hogar",
  basket_source = "INDEC; promedio mensual por adulto equivalente",
  sample_design = paste(
    "PONDIH; el archivo público no incluye variables explícitas de estrato",
    "ni UPM, por lo que svydesign usa ids=~1 y no reproduce la varianza",
    "completa del diseño estratificado y multietápico de EPH"
  )
)

pnad_layout_path <- required_file(file.path(
  project_root, "data", "raw", "brasil", "input_PNADC_trimestral.txt"
))
pnad_data_path <- required_file(file.path(
  project_root, "data", "raw", "brasil", "PNADC_032026.txt"
))
diese_path <- required_file(file.path(
  project_root, "data", "raw", "brasil", "exporta.xls"
))
pnad_layout_lines <- readLines(
  pnad_layout_path, warn = FALSE, encoding = "latin1"
)
pnad_layout_lines <- iconv(
  pnad_layout_lines, from = "CP1252", to = "UTF-8", sub = ""
)
pnad_layout_lines <- pnad_layout_lines[!is.na(pnad_layout_lines)]
layout_matches <- regmatches(
  pnad_layout_lines,
  regexec(
    "^\\s*@([0-9]+)\\s+([[:alnum:]_]+)\\s+\\$?([0-9]+)\\.",
    pnad_layout_lines,
    perl = TRUE
  )
)
layout_matches <- Filter(function(match) length(match) == 4L, layout_matches)
pnad_layout <- data.frame(
  start = vapply(layout_matches, function(match) as.integer(match[2]), integer(1)),
  name = vapply(layout_matches, function(match) match[3], character(1)),
  width = vapply(layout_matches, function(match) as.integer(match[4]), integer(1)),
  stringsAsFactors = FALSE
)
pnad_fields <- c(
  "Ano", "Trimestre", "UF", "Capital", "UPA", "Estrato", "V1008",
  "V1014", "V1028", "V2001", "VD4020"
)
pnad_positions <- match(pnad_fields, pnad_layout$name)
if (anyNA(pnad_positions)) {
  stop(
    "PNAD input: faltan campos requeridos: ",
    paste(pnad_fields[is.na(pnad_positions)], collapse = ", "),
    call. = FALSE
  )
}
pnad_fields_layout <- pnad_layout[pnad_positions, , drop = FALSE]
pnad_column_positions <- readr::fwf_positions(
  start = pnad_fields_layout$start,
  end = pnad_fields_layout$start + pnad_fields_layout$width - 1L,
  col_names = pnad_fields_layout$name
)
pnad_people <- readr::read_fwf(
  pnad_data_path,
  col_positions = pnad_column_positions,
  col_types = readr::cols(.default = readr::col_character()),
  locale = readr::locale(encoding = "windows-1252"),
  trim_ws = TRUE,
  progress = interactive(),
  show_col_types = FALSE
)
pnad_people$year <- numeric_values(pnad_people$Ano, "PNAD Ano", FALSE)
pnad_people$quarter <- numeric_values(
  pnad_people$Trimestre, "PNAD Trimestre", FALSE
)
if (any(pnad_people$year != 2026) || any(pnad_people$quarter != 3)) {
  stop("PNAD: el archivo no corresponde íntegramente al tercer trimestre de 2026.",
       call. = FALSE)
}
pnad_people$capital_code <- numeric_values(pnad_people$Capital, "PNAD Capital")
pnad_people$stratum <- pnad_people$Estrato
pnad_people$psu <- pnad_people$UPA
pnad_people$weight <- numeric_values(pnad_people$V1028, "PNAD V1028", FALSE)
pnad_people$household_size <- numeric_values(pnad_people$V2001, "PNAD V2001", FALSE)
pnad_people$effective_work_income <- numeric_values(
  pnad_people$VD4020, "PNAD VD4020"
)

capital_crosswalk <- data.frame(
  capital_code = c(
    11, 12, 13, 14, 15, 16, 17, 21, 22, 23, 24, 25, 26, 27,
    28, 29, 31, 32, 33, 35, 41, 42, 43, 50, 51, 52, 53
  ),
  city = c(
    "Porto Velho", "Rio Branco", "Manaus", "Boa Vista", "Belém", "Macapá",
    "Palmas", "São Luís", "Teresina", "Fortaleza", "Natal", "João Pessoa",
    "Recife", "Maceió", "Aracaju", "Salvador", "Belo Horizonte", "Vitória",
    "Rio de Janeiro", "São Paulo", "Curitiba", "Florianópolis",
    "Porto Alegre", "Campo Grande", "Cuiabá", "Goiânia", "Brasília"
  ),
  stringsAsFactors = FALSE
)
normalize_city <- function(value) {
  value <- iconv(value, from = "UTF-8", to = "ASCII//TRANSLIT", sub = "")
  tolower(gsub("[^[:alnum:]]", "", value))
}
capital_crosswalk$city_key <- normalize_city(capital_crosswalk$city)

diese <- readxl::read_excel(
  diese_path,
  sheet = "Tabela",
  range = "A2:B30"
)
names(diese) <- c("city", "food_basket_per_person")
diese$city <- as.character(diese$city)
diese$food_basket_per_person <- numeric_values(
  diese$food_basket_per_person, "DIEESE total da cesta"
)
diese <- diese[
  !is.na(diese$city) & nzchar(trimws(diese$city)) &
    is.finite(diese$food_basket_per_person),
  ,
  drop = FALSE
]
diese$city_key <- normalize_city(diese$city)
if (anyDuplicated(diese$city_key)) {
  stop("DIEESE: há nomes de capital duplicados na planilla.", call. = FALSE)
}
capital_prices <- merge(
  capital_crosswalk,
  diese[, c("city_key", "city", "food_basket_per_person")],
  by = "city_key",
  all.x = TRUE,
  sort = FALSE,
  suffixes = c("_survey", "_diese")
)
if (anyNA(capital_prices$food_basket_per_person) ||
    nrow(capital_prices) != 27L) {
  stop(
    "DIEESE/PNAD: no se emparejaron las 27 capitales estatales/distritales.",
    call. = FALSE
  )
}

pnad_people <- merge(
  pnad_people,
  capital_crosswalk[, c("capital_code", "city", "city_key")],
  by.x = "capital_code",
  by.y = "capital_code",
  all = FALSE,
  sort = FALSE
)
pnad_people$household_id <- paste(
  pnad_people$UPA, pnad_people$V1008, pnad_people$V1014, sep = ":"
)
pnad_groups <- split(seq_len(nrow(pnad_people)), pnad_people$household_id)
pnad_households <- do.call(rbind, lapply(names(pnad_groups), function(id) {
  rows <- pnad_groups[[id]]
  for (column in c(
    "weight", "household_size", "city", "city_key", "stratum", "psu"
  )) {
    if (length(unique(pnad_people[[column]][rows])) != 1L) {
      stop("PNAD: ", column, " cambia dentro del hogar ", id, ".", call. = FALSE)
    }
  }
  income <- pnad_people$effective_work_income[rows]
  if (any(income < 0, na.rm = TRUE)) {
    stop("PNAD: VD4020 contiene ingresos laborales negativos.", call. = FALSE)
  }
  data.frame(
    household_id = id,
    city = pnad_people$city[rows[1]],
    city_key = pnad_people$city_key[rows[1]],
    income = sum(income, na.rm = TRUE),
    weight = pnad_people$weight[rows[1]],
    household_size = pnad_people$household_size[rows[1]],
    stratum = pnad_people$stratum[rows[1]],
    psu = pnad_people$psu[rows[1]],
    stringsAsFactors = FALSE
  )
}))
pnad_households$household_id <- NULL
pnad_households <- merge(
  pnad_households,
  capital_prices[, c("city_key", "food_basket_per_person")],
  by = "city_key",
  all = FALSE,
  sort = FALSE
)
pnad_households$food_cost <-
  pnad_households$food_basket_per_person * pnad_households$household_size
pnad_summary <- summarize_households(
  data.frame(
    income = pnad_households$income,
    weight = pnad_households$weight,
    food_cost = pnad_households$food_cost,
    stratum = pnad_households$stratum,
    psu = pnad_households$psu
  ),
  country = "Brasil",
  period = "3T 2026 (jul-sep)",
  geography = "27 capitales con cesta DIEESE",
  income_concept =
    "Ingreso laboral efectivo agregado del hogar (VD4020)",
  basket_source =
    "DIEESE septiembre 2026 por persona trabajadora adulta, escalada por V2001",
  sample_design =
    "Estratificado por Estrato y UPA; ponderador calibrado V1028"
)
pnad_city_summaries <- do.call(rbind, lapply(
  split(pnad_households, pnad_households$city),
  function(city_data) {
    result <- summarize_households(
      data.frame(
        income = city_data$income,
        weight = city_data$weight,
        food_cost = city_data$food_cost,
        stratum = city_data$stratum,
        psu = city_data$psu
      ),
      country = "Brasil",
      period = "3T 2026; cesta sep. 2026",
      geography = city_data$city[1],
      income_concept =
        "Ingreso laboral efectivo agregado del hogar (VD4020)",
      basket_source = "DIEESE septiembre 2026",
      sample_design =
        "Estratificado por Estrato y UPA; ponderador calibrado V1028"
    )
    result$diese_basket_per_person <- weighted_mean(
      city_data$food_basket_per_person, city_data$weight
    )
    result
  }
))
pnad_city_summaries <- pnad_city_summaries[
  order(pnad_city_summaries$geography), ,
  drop = FALSE
]
if (nrow(pnad_city_summaries) != 27L) {
  stop(
    "PNAD/DIEESE: se esperaba al menos una observación válida en cada capital; ",
    "solo se encontraron ", nrow(pnad_city_summaries), ".",
    call. = FALSE
  )
}

casen_path <- required_file(file.path(
  project_root, "data", "raw", "chile", "casen_2024.dta"
))
casen_columns <- c(
  "folio", "hogar", "ymonecorh", "li", "lp", "expr", "tot_per_h",
  "varstrat", "varunit"
)
casen <- haven::read_dta(
  casen_path,
  col_select = tidyselect::all_of(casen_columns)
)
casen_households_raw <- data.frame(
  household_id = paste(
    as.character(haven::zap_labels(casen$folio)),
    as.character(haven::zap_labels(casen$hogar)),
    sep = ":"
  ),
  income = numeric_values(casen$ymonecorh, "CASEN ymonecorh"),
  food_cost = numeric_values(casen$li, "CASEN li"),
  total_cost = numeric_values(casen$lp, "CASEN lp"),
  weight = numeric_values(casen$expr, "CASEN expr", FALSE),
  household_size = numeric_values(casen$tot_per_h, "CASEN tot_per_h", FALSE),
  stratum = numeric_values(casen$varstrat, "CASEN varstrat", FALSE),
  psu = numeric_values(casen$varunit, "CASEN varunit", FALSE),
  stringsAsFactors = FALSE
)
casen_households <- assert_constant_by_id(
  casen_households_raw,
  "household_id",
  c(
    "income", "food_cost", "total_cost", "weight", "household_size",
    "stratum", "psu"
  ),
  "CASEN"
)
casen_summary <- summarize_households(
  data.frame(
    income = casen_households$income,
    weight = casen_households$weight,
    food_cost = casen_households$food_cost,
    total_cost = casen_households$total_cost,
    stratum = casen_households$stratum,
    psu = casen_households$psu
  ),
  country = "Chile",
  period = "2024",
  geography = "Cobertura CASEN 2024",
  income_concept = "Ingreso corregido monetario del hogar (ymonecorh)",
  basket_source = "CASEN 2024; líneas oficiales li/lp a nivel de hogar",
  sample_design =
    "Estratificado por varstrat y conglomerado varunit; ponderador expr"
)

summary <- rbind(casen_summary, argentina_summary, pnad_summary)
city_output <- file.path(project_root, "output", "tables")
chapter_dir <- file.path(
  project_root, "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA", "capitulos"
)
dir.create(city_output, recursive = TRUE, showWarnings = FALSE)
dir.create(chapter_dir, recursive = TRUE, showWarnings = FALSE)
utils::write.csv(
  summary,
  file.path(city_output, "cobertura_canastas_preliminar_2024_2026.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  pnad_city_summaries,
  file.path(city_output, "cobertura_dieese_por_capital_3T2026.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

income_rows <- vapply(seq_len(nrow(summary)), function(index) {
  row <- summary[index, ]
  tex_row(c(
    row$country,
    row$period,
    fmt_tex(row$n_households),
    row$income_concept,
    fmt_short_ci(
      row$income_mean,
      row$income_mean_ci95_low,
      row$income_mean_ci95_high,
      0
    ),
    fmt_tex(row$income_median)
  ))
}, character(1))
basket_rows <- vapply(seq_len(nrow(summary)), function(index) {
  row <- summary[index, ]
  tex_row(c(
    row$country,
    fmt_short_ci(
      row$food_basket_mean,
      row$food_basket_mean_ci95_low,
      row$food_basket_mean_ci95_high,
      0
    ),
    fmt_short_ci(
      row$total_basket_mean,
      row$total_basket_mean_ci95_low,
      row$total_basket_mean_ci95_high,
      0
    )
  ))
}, character(1))
coverage_row <- function(row, basket_type) {
  if (basket_type == "CBA") {
    mean <- row$food_coverage_mean
    mean_low <- row$food_coverage_mean_ci95_low
    mean_high <- row$food_coverage_mean_ci95_high
    quantiles <- c(
      row$food_coverage_p25,
      row$food_coverage_median,
      row$food_coverage_p75
    )
    rate <- row$pct_food_covered
    rate_low <- row$pct_food_covered_ci95_low
    rate_high <- row$pct_food_covered_ci95_high
  } else {
    mean <- row$total_coverage_mean
    mean_low <- row$total_coverage_mean_ci95_low
    mean_high <- row$total_coverage_mean_ci95_high
    quantiles <- c(
      row$total_coverage_p25,
      row$total_coverage_median,
      row$total_coverage_p75
    )
    rate <- row$pct_total_covered
    rate_low <- row$pct_total_covered_ci95_low
    rate_high <- row$pct_total_covered_ci95_high
  }
  tex_row(c(
    row$country,
    basket_type,
    fmt_short_ci(mean, mean_low, mean_high, 2),
    fmt_tex(quantiles[1], 2),
    fmt_tex(quantiles[2], 2),
    fmt_tex(quantiles[3], 2),
    fmt_short_ci(rate, rate_low, rate_high, 1, suffix = "\\%")
  ))
}
coverage_rows <- unlist(lapply(seq_len(nrow(summary)), function(index) {
  row <- summary[index, ]
  c(
    coverage_row(row, "CBA"),
    if (is.finite(row$total_coverage_mean)) coverage_row(row, "CBT")
  )
}), use.names = FALSE)

tex_chapter <- c(
  "\\subsection{Comparación preliminar de cobertura de canastas}",
  "",
  "Se presentan estimaciones descriptivas por hogar para los cortes ",
  "transversales 2024--2026. Las medias y tasas incluyen errores estándar e ",
  "intervalos de confianza al 95\\% calculados con el diseño muestral disponible; ",
  "los percentiles de cobertura se ponderan y no se comparan montos nominales entre monedas.",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Ingreso mensual y concepto por país}",
  "\\scriptsize",
  "\\setlength{\\tabcolsep}{2pt}",
  "\\begin{tabular}{p{1.4cm}p{1.5cm}r p{2.6cm} p{3.0cm} r}",
  "\\toprule",
  "País & Período & Hogares & Concepto de ingreso & Ingreso medio & Mediana \\\\",
  "\\midrule",
  income_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\par\\vspace{2pt}",
  "\\begin{minipage}{0.97\\linewidth}",
  "\\footnotesize Nota: Montos mensuales nominales en moneda local. Los IC95\\% de medias usan linealización de Taylor y los ponderadores de cada fuente. Chile: CASEN 2024, estratos \\texttt{varstrat}, UPM \\texttt{varunit}, peso \\texttt{expr}; Argentina: EPH 2T 2026, GBA y peso \\texttt{PONDIH}; los TXT públicos suministrados no identifican estratos ni UPM, por lo que se usa \\texttt{ids=~1} y el IC no refleja el diseño complejo completo; Brasil: PNADC 3T 2026, estratos \\texttt{Estrato}, UPM \\texttt{UPA} y peso \\texttt{V1028}. Unidades primarias solitarias se ajustan con \\texttt{survey.lonely.psu='adjust'}. Brasil reporta Ingreso laboral efectivo agregado del hogar (\\texttt{VD4020}), no ingreso total; su valor es una cota inferior de capacidad adquisitiva laboral frente a la cesta. Sin CBT brasileña. Los conceptos, unidades y geografía difieren: no hay ranking ni equivalencia directa entre países.",
  "\\end{minipage}",
  "\\end{table}",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Costos medios de referencia por hogar}",
  "\\scriptsize",
  "\\setlength{\\tabcolsep}{2pt}",
  "\\begin{tabular}{p{1.6cm}p{4.3cm}p{4.3cm}}",
  "\\toprule",
  "País & CBA media & CBT media \\\\",
  "\\midrule",
  basket_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\par\\vspace{2pt}",
  "\\begin{minipage}{0.97\\linewidth}",
  "\\footnotesize Nota: Montos nominales en moneda local. Brasil no dispone de CBT en este emparejamiento; su cesta DIEESE se refiere a trabajador adulto y se escala linealmente por residentes.",
  "\\end{minipage}",
  "\\end{table}",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Distribución de la razón de cobertura y hogares sobre el umbral}",
  "\\scriptsize",
  "\\setlength{\\tabcolsep}{2pt}",
  "\\begin{tabular}{p{1.5cm}p{1.1cm}p{2.5cm}rrrp{2.5cm}}",
  "\\toprule",
  "País & Canasta & Media R [IC95\\%] & P25 & Mediana & P75 & Cubre [IC95\\%] \\\\",
  "\\midrule",
  coverage_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\par\\vspace{2pt}",
  "\\begin{minipage}{0.97\\linewidth}",
  "\\footnotesize Nota: $R_h=Y_h/C_h$; P25, mediana y P75 son cuantiles ponderados. IC95\\% de las medias y tasas de cobertura (\\texttt{svymean}) basados en el diseño muestral disponible. En Argentina se usa \\texttt{PONDIH} con \\texttt{ids=~1}, pues los TXT no identifican estratos ni UPM y los IC no reproducen la varianza completa de EPH. En Brasil, el Ingreso laboral efectivo agregado del hogar (\\texttt{VD4020}) excluye pensiones y transferencias no observadas en la PNADC trimestral y es una cota inferior de capacidad adquisitiva laboral. DIEESE publica la cesta por trabajador adulto, escalada aquí linealmente por residentes (\\texttt{V2001}). No comparar ni ordenar directamente los niveles de ingreso total de Chile/Argentina frente al ingreso laboral brasileño.",
  "\\end{minipage}",
  "\\end{table}",
  "",
  "En PNADC trimestral no se identificó un ingreso total del hogar que reúna ",
  "salarios, pensiones y transferencias. El ingreso laboral efectivo agregado del hogar ",
  "(\\texttt{VD4020}) suma por hogar el ingreso mensual efectivo de todos los trabajos y ",
  "es una cota inferior de capacidad adquisitiva laboral, no un ingreso total comparable ",
  "con ITF o \\texttt{ymonecorh}. Se excluyen Macaé y cualquier localidad sin código de capital ",
  "en PNADC: Macaé figura en la planilla DIEESE, pero no es una capital estatal. ",
  "Los resultados por capital y el valor unitario de cada cesta se entregan en ",
  "\\texttt{output/tables/cobertura\\_dieese\\_por\\_capital\\_3T2026.csv}.",
  ""
)
writeLines(
  enc2utf8(tex_chapter),
  file.path(chapter_dir, "08_resultados_cobertura_comparada.tex"),
  useBytes = TRUE
)

cat("Resultados preliminares de cobertura actualizados.\n")
print(summary[, c(
  "country", "period", "n_households", "income_mean", "income_median",
  "food_basket_mean", "total_basket_mean", "food_coverage_mean",
  "total_coverage_mean", "pct_food_covered", "pct_total_covered"
)], row.names = FALSE)
cat(
  "Capitales PNAD con cesta DIEESE emparejada:",
  length(unique(pnad_city_summaries$geography)), "de 27.\n"
)
cat(
  "Tablas CSV guardadas en output/tables/ y resultados LaTeX generados en ",
  "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA/capitulos/08_resultados_cobertura_comparada.tex.\n",
  sep = ""
)
