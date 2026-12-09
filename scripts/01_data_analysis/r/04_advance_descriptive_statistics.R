project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "raw")) ||
    !dir.exists(file.path(project_root, "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}

required_packages <- c("haven", "survey", "tidyselect")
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

source(file.path(
  project_root, "scripts", "01_data_analysis", "r", "00_quality_checks.R"
))

required_file <- function(path) {
  if (!file.exists(path)) {
    stop("No se encontró el archivo requerido: ", path, call. = FALSE)
  }
  path
}

numeric_values <- function(value, variable, allow_missing = TRUE) {
  value <- haven::zap_labels(value)
  result <- suppressWarnings(as.numeric(value))
  invalid <- if (allow_missing) !is.na(result) & !is.finite(result) else
    !is.finite(result)
  if (any(invalid)) {
    stop(variable, " contiene valores no finitos.", call. = FALSE)
  }
  result
}

survey_mean <- function(variable, design) {
  formula <- stats::reformulate(variable)
  unname(stats::coef(survey::svymean(
    formula, design = design, na.rm = TRUE
  ))[[1]])
}

survey_median <- function(variable, design) {
  formula <- stats::reformulate(variable)
  result <- survey::svyquantile(
    formula,
    design = design,
    quantiles = 0.5,
    ci = FALSE,
    na.rm = TRUE
  )
  unname(as.numeric(result[[1]][1, 1]))
}

fmt_tex <- function(value, digits = 0) {
  formatC(
    value,
    format = "f",
    digits = digits,
    big.mark = ".",
    decimal.mark = "{,}"
  )
}

fmt_csv <- function(value, digits = 2) {
  format(
    round(value, digits),
    trim = TRUE,
    scientific = FALSE,
    big.mark = ".",
    decimal.mark = ",",
    nsmall = digits
  )
}

stars <- function(p_value) {
  if (is.na(p_value)) {
    return("")
  }
  if (p_value < 0.001) {
    return("***")
  }
  if (p_value < 0.01) {
    return("**")
  }
  if (p_value < 0.05) {
    return("*")
  }
  ""
}

casen_path <- required_file(file.path(
  project_root, "data", "raw", "chile", "casen_2024.dta"
))
casen <- haven::read_dta(
  casen_path,
  col_select = tidyselect::all_of(c(
    "tot_per_h", "edad", "e6a", "sexo", "y1", "pobreza",
    "ytotcorh", "expr", "varstrat", "varunit"
  ))
)
if (!haven::is.labelled(casen$pobreza)) {
  stop("CASEN: pobreza no conserva las etiquetas de categoría.", call. = FALSE)
}

casen$age <- numeric_values(casen$edad, "CASEN edad")
casen$education_code <- numeric_values(casen$e6a, "CASEN e6a")
casen$sex_code <- numeric_values(casen$sexo, "CASEN sexo")
casen$salary <- numeric_values(casen$y1, "CASEN y1")
casen$household_income <- numeric_values(casen$ytotcorh, "CASEN ytotcorh")
casen$household_size <- numeric_values(casen$tot_per_h, "CASEN tot_per_h")
casen$person_weight <- numeric_values(casen$expr, "CASEN expr", FALSE)
casen$stratum <- numeric_values(casen$varstrat, "CASEN varstrat")
casen$psu <- numeric_values(casen$varunit, "CASEN varunit")
casen$sex <- factor(
  ifelse(casen$sex_code == 1, "Hombre", ifelse(casen$sex_code == 2, "Mujer", NA)),
  levels = c("Hombre", "Mujer")
)
casen$poverty <- as.character(haven::as_factor(
  casen$pobreza, levels = "labels"
))
casen$poverty <- sub("^Pobreza extrema$", "Pobreza Extrema", casen$poverty)
casen$poverty <- sub("^Pobreza no extrema$", "Pobreza No Extrema", casen$poverty)
casen$poverty <- sub("^Fuera de la pobreza$", "No Pobre", casen$poverty)
casen$log_salary <- NA_real_
positive_salary <- !is.na(casen$salary) & casen$salary > 0
casen$log_salary[positive_salary] <- log(casen$salary[positive_salary])
casen$education_group <- cut(
  casen$education_code,
  breaks = c(0, 4, 8, 10, 14),
  labels = c("Básica", "Media", "Técnica", "Universitaria/posgrado"),
  include.lowest = TRUE
)
casen$education_group <- stats::relevel(casen$education_group, ref = "Básica")
if (any(!is.finite(casen$person_weight)) ||
    any(casen$person_weight <= 0, na.rm = TRUE)) {
  stop("CASEN: expr debe ser un ponderador finito y positivo.", call. = FALSE)
}

casen_design <- survey::svydesign(
  ids = ~psu,
  strata = ~stratum,
  weights = ~person_weight,
  data = casen,
  nest = TRUE
)
casen_sample_n <- nrow(casen)

age_stats <- c(
  mean = survey_mean("age", casen_design),
  median = survey_median("age", casen_design),
  minimum = min(casen$age, na.rm = TRUE),
  maximum = max(casen$age, na.rm = TRUE)
)
household_size_stats <- c(
  mean = survey_mean("household_size", casen_design),
  median = survey_median("household_size", casen_design),
  minimum = min(casen$household_size, na.rm = TRUE),
  maximum = max(casen$household_size, na.rm = TRUE)
)
income_stats <- c(
  household_income_mean = survey_mean("household_income", casen_design),
  household_income_median = survey_median("household_income", casen_design),
  individual_salary_mean = survey_mean("salary", casen_design),
  individual_salary_median = survey_median("salary", casen_design)
)

sex_categories <- c("Hombre", "Mujer")
sex_rows <- !is.na(casen$sex)
sex_counts <- vapply(sex_categories, function(category) {
  sum(sex_rows & casen$sex == category)
}, integer(1))
sex_shares <- vapply(sex_categories, function(category) {
  sum(casen$person_weight[sex_rows & casen$sex == category]) /
    sum(casen$person_weight[sex_rows]) * 100
}, numeric(1))

poverty_categories <- c(
  "Pobreza Extrema", "Pobreza No Extrema", "No Pobre"
)
poverty_valid <- !is.na(casen$poverty) & nzchar(casen$poverty)
unknown_poverty <- setdiff(unique(casen$poverty[poverty_valid]), poverty_categories)
if (length(unknown_poverty) > 0) {
  stop(
    "CASEN: categorías de pobreza no reconocidas: ",
    paste(unknown_poverty, collapse = ", "),
    call. = FALSE
  )
}
poverty_counts <- vapply(poverty_categories, function(category) {
  sum(poverty_valid & casen$poverty == category)
}, integer(1))
poverty_shares <- vapply(poverty_categories, function(category) {
  sum(casen$person_weight[poverty_valid & casen$poverty == category]) /
    sum(casen$person_weight[poverty_valid]) * 100
}, numeric(1))

salary_test_design <- subset(
  casen_design,
  !is.na(salary) & !is.na(sex)
)
salary_test <- survey::svyttest(salary ~ sex, design = salary_test_design)
salary_test_result <- data.frame(
  contrast = "Mujer - hombre",
  mean_difference_clp = unname(salary_test$estimate[[1]]),
  t_statistic = unname(salary_test$statistic),
  p_value = unname(salary_test$p.value),
  stringsAsFactors = FALSE
)

model_design <- subset(
  casen_design,
  is.finite(log_salary) & !is.na(sex) &
    !is.na(age) & !is.na(education_group) & !is.na(household_size)
)
salary_model <- survey::svyglm(
  log_salary ~ sex + age + I(age^2) + education_group + household_size,
  design = model_design
)
model_summary <- summary(salary_model)$coefficients
model_terms <- rownames(model_summary)
model_labels <- c(
  "(Intercept)" = "Intercepto",
  "sexMujer" = "Mujer vs. hombre",
  "age" = "Edad",
  "I(age^2)" = "Edad al cuadrado",
  "education_groupMedia" = "Educación media",
  "education_groupTécnica" = "Educación técnica",
  "education_groupUniversitaria/posgrado" = "Universitaria/posgrado",
  "household_size" = "Tamaño del hogar"
)
model_result <- data.frame(
  term = model_terms,
  label = unname(model_labels[model_terms]),
  estimate = model_summary[, "Estimate"],
  standard_error = model_summary[, "Std. Error"],
  p_value = model_summary[, ncol(model_summary)],
  stringsAsFactors = FALSE
)
if (anyNA(model_result$label)) {
  stop("CASEN: término de modelo sin etiqueta de salida.", call. = FALSE)
}

epf_people_path <- required_file(file.path(
  project_root, "data", "raw", "chile", "base-personas-ix-epf-stata.dta"
))
epf_expenses_path <- required_file(file.path(
  project_root, "data", "raw", "chile", "base-gastos-ix-epf-stata.dta"
))
epf_people <- haven::read_dta(
  epf_people_path,
  col_select = tidyselect::all_of(c(
    "folio_v", "folio", "fe", "npersonas", "ing_disp_hog_hd"
  ))
)
epf_people$folio_v <- trimws(
  as.character(haven::zap_labels(epf_people$folio_v))
)
epf_people$folio <- trimws(as.character(haven::zap_labels(epf_people$folio)))
epf_people <- epf_people[!is.na(epf_people$folio) & nzchar(epf_people$folio), ]
if (anyNA(epf_people$folio_v) || any(!nzchar(epf_people$folio_v))) {
  stop("EPF personas: folio_v contiene identificadores ausentes o vacíos.",
       call. = FALSE)
}
epf_size <- as.data.frame(table(epf_people$folio), stringsAsFactors = FALSE)
names(epf_size) <- c("folio", "household_size")
epf_size$household_size <- as.numeric(epf_size$household_size)
epf_people$survey_weight <- numeric_values(epf_people$fe, "EPF fe")
epf_people$person_count <- numeric_values(
  epf_people$npersonas, "EPF npersonas"
)
epf_people$disposable_income <- numeric_values(
  epf_people$ing_disp_hog_hd, "EPF ing_disp_hog_hd"
)
epf_people$household_id <- paste(epf_people$folio_v, epf_people$folio, sep = "-")
epf_income_records <- epf_people[, c(
  "household_id", "survey_weight", "person_count", "disposable_income"
)]
names(epf_income_records)[names(epf_income_records) == "person_count"] <-
  "household_size"
income_groups <- split(
  seq_len(nrow(epf_income_records)),
  epf_income_records$household_id
)
for (column in c("survey_weight", "household_size", "disposable_income")) {
  conflicts <- vapply(income_groups, function(rows) {
    length(unique(epf_income_records[[column]][rows])) > 1
  }, logical(1))
  if (any(conflicts)) {
    stop("EPF: ", column, " cambia dentro del hogar.", call. = FALSE)
  }
}
epf_income_by_household <- epf_income_records[
  !duplicated(epf_income_records$household_id), ,
  drop = FALSE
]

epf_expenses <- haven::read_dta(
  epf_expenses_path,
  col_select = tidyselect::all_of(c(
    "folio_v", "folio", "fe", "ccif", "d", "gasto"
  ))
)
epf_expenses$folio_v <- trimws(
  as.character(haven::zap_labels(epf_expenses$folio_v))
)
epf_expenses$folio <- trimws(as.character(haven::zap_labels(epf_expenses$folio)))
epf_expenses$ccif <- trimws(as.character(haven::zap_labels(epf_expenses$ccif)))
epf_expenses$division <- trimws(
  as.character(haven::zap_labels(epf_expenses$d))
)
epf_expenses$fe <- numeric_values(epf_expenses$fe, "EPF fe")
epf_expenses$gasto <- numeric_values(epf_expenses$gasto, "EPF gasto")
food_rows <- !is.na(epf_expenses$folio) & nzchar(epf_expenses$folio) &
  grepl("^01", epf_expenses$ccif)
if (!any(food_rows)) {
  stop("EPF: no hay gastos registrados en la división CCIF 01.", call. = FALSE)
}
if (any(epf_expenses$gasto[food_rows] < 0, na.rm = TRUE)) {
  stop("EPF: se encontraron gastos alimentarios negativos.", call. = FALSE)
}
food_data <- epf_expenses[food_rows, c("folio", "fe", "gasto")]
food_groups <- split(seq_len(nrow(food_data)), food_data$folio)
food_by_household <- do.call(rbind, lapply(names(food_groups), function(id) {
  rows <- food_groups[[id]]
  household_weights <- unique(stats::na.omit(food_data$fe[rows]))
  if (length(household_weights) != 1L || household_weights <= 0) {
    stop("EPF: fe ausente, no positivo o inconsistente en folio ", id, ".",
         call. = FALSE)
  }
  data.frame(
    folio = id,
    food_expenditure = sum(food_data$gasto[rows], na.rm = TRUE),
    survey_weight = household_weights,
    stringsAsFactors = FALSE
  )
}))
epf_summary <- merge(food_by_household, epf_size, by = "folio", all = FALSE)
if (nrow(epf_summary) == 0L) {
  stop("EPF: no se enlazaron hogares de gasto y personas.", call. = FALSE)
}
epf_summary$food_pc <- epf_summary$food_expenditure /
  epf_summary$household_size
epf_expenses$household_id <- paste(
  epf_expenses$folio_v, epf_expenses$folio, sep = "-"
)
if (anyNA(epf_expenses$folio_v) || any(!nzchar(epf_expenses$folio_v))) {
  message(
    "EPF gastos: los registros con folio_v ausente no podrán enlazarse y ",
    "se contabilizarán entre los gastos sin cruce de ingreso."
  )
}
cross_food_rows <- !is.na(epf_expenses$household_id) &
  !is.na(epf_expenses$division) & epf_expenses$division == "01"
if (!any(cross_food_rows)) {
  stop("EPF: no hay registros de la división 01 para el cruce intrahogar.",
       call. = FALSE)
}
if (any(!is.finite(epf_expenses$gasto[cross_food_rows])) ||
    any(epf_expenses$gasto[cross_food_rows] < 0)) {
  stop("EPF: gastos de la división 01 ausentes o inválidos.", call. = FALSE)
}
cross_food_by_household <- stats::aggregate(
  epf_expenses$gasto[cross_food_rows],
  by = list(household_id = epf_expenses$household_id[cross_food_rows]),
  FUN = sum
)
names(cross_food_by_household)[2] <- "food_expenditure"
epf_crosswalk <- merge(
  epf_income_by_household,
  cross_food_by_household,
  by = "household_id",
  all = FALSE,
  sort = FALSE
)
epf_crosswalk <- validate_epf_households(epf_crosswalk)
epf_cross_results <- summarize_epf_income_food(epf_crosswalk)
unmatched_food_households <- nrow(cross_food_by_household) -
  sum(cross_food_by_household$household_id %in% epf_income_by_household$household_id)
epf_statistics <- data.frame(
  indicator = c(
    "Gasto alimentario promedio del hogar",
    "Gasto alimentario mediano del hogar",
    "Gasto alimentario promedio per cápita",
    "Gasto alimentario mediano per cápita"
  ),
  value = c(
    stats::weighted.mean(
      epf_summary$food_expenditure,
      w = epf_summary$survey_weight
    ),
    stats::median(epf_summary$food_expenditure),
    stats::weighted.mean(epf_summary$food_pc, w = epf_summary$survey_weight),
    stats::median(epf_summary$food_pc)
  ),
  weighting = c(
    "Ponderado por fe", "No ponderado",
    "Ponderado por fe", "No ponderado"
  ),
  n_households = nrow(epf_summary),
  stringsAsFactors = FALSE
)

output_tables <- file.path(project_root, "output", "tables")
chapter_dir <- file.path(
  project_root, "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA", "capitulos"
)
dir.create(output_tables, recursive = TRUE, showWarnings = FALSE)
dir.create(chapter_dir, recursive = TRUE, showWarnings = FALSE)

casen_statistics <- data.frame(
  indicator = c(
    "Registros en CASEN",
    "Edad: promedio", "Edad: mediana", "Edad: mínimo", "Edad: máximo",
    "Personas por hogar: promedio", "Personas por hogar: mediana",
    "Ingreso corregido del hogar: promedio", "Ingreso corregido del hogar: mediana",
    "Salario individual y1: promedio", "Salario individual y1: mediana"
  ),
  value = c(
    casen_sample_n,
    age_stats,
    household_size_stats[1:2],
    income_stats
  ),
  unit = c(
    "personas en microdato",
    rep("años", 4),
    rep("personas", 2),
    rep("CLP", 4)
  ),
  method = c(
    "Conteo sin ponderar",
    rep("Estimación de diseño CASEN", 2),
    rep("Extremos observados sin ponderar", 2),
    rep("Estimación de diseño sobre registros de personas", 2),
    rep("Estimación de diseño sobre registros de personas", 4)
  ),
  stringsAsFactors = FALSE
)
sex_statistics <- data.frame(
  category = sex_categories,
  sample_n = unname(sex_counts),
  weighted_share_pct = unname(sex_shares),
  stringsAsFactors = FALSE
)
poverty_statistics <- data.frame(
  category = poverty_categories,
  sample_n = unname(poverty_counts),
  weighted_share_pct = unname(poverty_shares),
  stringsAsFactors = FALSE
)

utils::write.csv(
  casen_statistics,
  file.path(output_tables, "avance_casen_2024.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  sex_statistics,
  file.path(output_tables, "avance_casen_sexo_2024.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  poverty_statistics,
  file.path(output_tables, "avance_casen_pobreza_2024.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  salary_test_result,
  file.path(output_tables, "avance_casen_prueba_salario_sexo_2024.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  model_result,
  file.path(output_tables, "avance_casen_modelo_salario_2024.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
utils::write.csv(
  epf_statistics,
  file.path(output_tables, "avance_epf_gasto_alimentario_2021_2022.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
epf_cross_statistics <- data.frame(
  indicator = c(
    "Hogares con ingreso y gasto completos",
    "Mediana de ingreso disponible del hogar",
    "Mediana de gasto alimentario del hogar",
    "Correlación de rangos de Spearman",
    "Hogares con gasto sin cruce de ingreso"
  ),
  value = c(
    epf_cross_results$complete_pairs,
    epf_cross_results$median_disposable_income,
    epf_cross_results$median_food_expenditure,
    epf_cross_results$spearman_rho,
    unmatched_food_households
  ),
  unit = c("hogares", "CLP", "CLP", "coeficiente", "hogares"),
  method = c(
    rep("Cruce intrahogar no ponderado", 4),
    "Conteo de hogares"
  ),
  stringsAsFactors = FALSE
)
utils::write.csv(
  epf_cross_statistics,
  file.path(output_tables, "avance_epf_ingreso_gasto_cruce_2021_2022.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

model_rows <- vapply(seq_len(nrow(model_result)), function(index) {
  row <- model_result[index, ]
  paste0(
    "      ", row$label, " & ",
    fmt_tex(row$estimate, 3), stars(row$p_value), " & ",
    fmt_tex(row$standard_error, 3), " \\\\"
  )
}, character(1))
poverty_rows <- vapply(seq_len(nrow(poverty_statistics)), function(index) {
  row <- poverty_statistics[index, ]
  paste0(
    "      ", row$category, " & ",
    fmt_tex(row$sample_n), " & ",
    fmt_tex(row$weighted_share_pct, 1), "\\% \\\\"
  )
}, character(1))
sex_rows_tex <- vapply(seq_len(nrow(sex_statistics)), function(index) {
  row <- sex_statistics[index, ]
  paste0(
    "      ", row$category, " & ",
    fmt_tex(row$sample_n), " & ",
    fmt_tex(row$weighted_share_pct, 1), "\\% \\\\"
  )
}, character(1))
epf_rows <- vapply(seq_len(nrow(epf_statistics)), function(index) {
  row <- epf_statistics[index, ]
  paste0(
    "      ", row$indicator, " & ",
    fmt_tex(row$value), " & ", row$weighting, " \\\\"
  )
}, character(1))

salary_difference <- salary_test_result$mean_difference_clp
salary_p <- if (salary_test_result$p_value < 0.001) {
  "$p<0{,}001$"
} else {
  paste0("$p=", fmt_tex(salary_test_result$p_value, 3), "$")
}
unmatched_household_label <- if (unmatched_food_households == 1) {
  " hogar"
} else {
  " hogares"
}
tex_chapter <- c(
  "\\section{Resultados de CASEN y EPF}",
  "",
  "Esta sección integra las salidas reproducibles del análisis exploratorio ",
  "de CASEN 2024 y la IX EPF 2021--2022. Los descriptivos de CASEN respetan ",
  "su diseño muestral cuando se indica; los conteos de filas son muestrales. ",
  "La EPF describe gasto observado y no se interpreta como una canasta ",
  "normativa. No se estiman razones de cobertura.",
  "",
  "\\subsection{CASEN 2024: muestra y perfil sociodemográfico}",
  sprintf(
    "El archivo analítico del QMD contiene %s registros y 11 variables tras la transformación. ",
    fmt_tex(casen_sample_n)
  ),
  "Las estimaciones de edad y tamaño del hogar se calculan sobre registros ",
  "de personas con el factor de expansión, por lo que describen a las personas ",
  "según la composición de su hogar, no un promedio con una fila por hogar.",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Perfil sociodemográfico de CASEN 2024}",
  "\\begin{tabular}{lrrr}",
  "\\toprule",
  "Indicador & Promedio & Mediana & Rango observado \\\\",
  "\\midrule",
  paste0(
    "Edad (anos) & ", fmt_tex(age_stats["mean"], 1), " & ",
    fmt_tex(age_stats["median"], 1), " & ",
    fmt_tex(age_stats["minimum"]), "--", fmt_tex(age_stats["maximum"]), " \\\\"
  ),
  paste0(
    "Personas por hogar & ", fmt_tex(household_size_stats["mean"], 1), " & ",
    fmt_tex(household_size_stats["median"], 1), " & ",
    fmt_tex(household_size_stats["minimum"]), "--",
    fmt_tex(household_size_stats["maximum"]), " \\\\"
  ),
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Composición por sexo en CASEN 2024}",
  "\\begin{tabular}{lrr}",
  "\\toprule",
  "Sexo & Casos muestrales & Porcentaje poblacional \\\\",
  "\\midrule",
  sex_rows_tex,
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "\\subsection{Ingresos y pobreza por ingresos}",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Ingresos mensuales nominales en CASEN 2024 (CLP)}",
  "\\begin{tabular}{lrr}",
  "\\toprule",
  "Indicador & Promedio & Mediana \\\\",
  "\\midrule",
  paste0(
    "Ingreso corregido del hogar & ",
    fmt_tex(income_stats["household_income_mean"]), " & ",
    fmt_tex(income_stats["household_income_median"]), " \\\\"
  ),
  paste0(
    "Salario individual (y1) & ",
    fmt_tex(income_stats["individual_salary_mean"]), " & ",
    fmt_tex(income_stats["individual_salary_median"]), " \\\\"
  ),
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "El ingreso corregido del hogar está repetido en registros individuales y ",
  "se pondera con el factor de expansión de personas; no equivale al promedio ",
  "de hogares bajo un ponderador de hogar.",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Clasificación oficial de pobreza en CASEN 2024}",
  "\\begin{tabular}{lrr}",
  "\\toprule",
  "Categoría & Casos muestrales & Porcentaje poblacional \\\\",
  "\\midrule",
  poverty_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "\\subsection{Diferencia salarial por sexo y modelo exploratorio}",
  sprintf(
    paste0(
      "La prueba de diferencia de medias estima un contraste mujer menos ",
      "hombre de %s CLP (t=%s; %s). Se trata de una comparación ",
      "bivariada, no causal."
    ),
    fmt_tex(salary_difference),
    fmt_tex(salary_test_result$t_statistic, 2),
    salary_p
  ),
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Modelo de salario logarítmico: CASEN 2024}",
  "\\begin{tabular}{lrr}",
  "\\toprule",
  "Variable & Coeficiente & Error estándar \\\\",
  "\\midrule",
  model_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "El modelo ponderado estima asociaciones de salario con sexo, edad, edad al ",
  "cuadrado, educación y tamaño del hogar. No identifica efectos causales. ",
  "Los coeficientes del salario logarítmico requieren transformación ",
  "$(e^{\\beta}-1)\\times100$ para una interpretación porcentual aproximada.",
  "",
  "\\subsection{Gasto alimentario observado en la IX EPF}",
  "La base de gastos se agrega por hogar para la división CCIF 01 y se enlaza ",
  "con el número de integrantes de la base de personas. Los promedios se ",
  "ponderan con el factor de expansión de la EPF; las medianas de la salida ",
  "original son no ponderadas.",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Gasto alimentario observado en la IX EPF (CLP)}",
  "\\begin{tabular}{lrr}",
  "\\toprule",
  "Indicador & Monto & Método \\\\",
  "\\midrule",
  epf_rows,
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "\\subsection{Cruce descriptivo intrahogar de ingreso y gasto en EPF}",
  "El cruce une el ingreso disponible del hogar imputado por hot deck con el ",
  "gasto de alimentos observado. Los siguientes estadísticos son muestrales, ",
  "no ponderados y calculados para los hogares con ambos datos disponibles.",
  "",
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Cruce intrahogar de ingreso y gasto en la IX EPF}",
  "\\begin{tabular}{lr}",
  "\\toprule",
  "Estadístico & Valor \\\\",
  "\\midrule",
  paste0(
    "Hogares completos & ", fmt_tex(epf_cross_results$complete_pairs), " \\\\"
  ),
  paste0(
    "Mediana ingreso disponible & ",
    fmt_tex(epf_cross_results$median_disposable_income), " CLP \\\\"
  ),
  paste0(
    "Mediana gasto alimentario & ",
    fmt_tex(epf_cross_results$median_food_expenditure), " CLP \\\\"
  ),
  paste0(
    "Correlación de rangos Spearman & ",
    fmt_tex(epf_cross_results$spearman_rho, 3), " \\\\"
  ),
  paste0(
    "Gastos sin cruce de ingreso & ",
    fmt_tex(unmatched_food_households), unmatched_household_label, " \\\\"
  ),
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}",
  "",
  "La correlación es una asociación descriptiva, no causal. No se calcula una ",
  "razón gasto/ingreso porque debe confirmarse la equivalencia del período de ",
  "referencia de ambas bases; el gasto EPF no es una canasta normativa.",
  "",
  "La IX EPF corresponde a 2021--2022; CASEN corresponde a 2024. El gasto ",
  "observado no es una CBA/CBT y no se combina con CASEN ni se divide por ",
  "ingresos para construir una tasa de cobertura.",
  "",
  "\\subsection{Alcance de los resultados}",
  "Las cifras precedentes describen CASEN 2024 y la IX EPF 2021--2022 en Chile. ",
  "La comparación preliminar de ingreso y canastas para Chile, Argentina y Brasil ",
  "se presenta a continuación; se interpreta por separado para cada país, pues ",
  "difiere en período, cobertura territorial, ponderador, concepto de ingreso y ",
  "unidad de canasta.",
  "",
  "\\input{./capitulos/08_resultados_cobertura_comparada.tex}"
)
writeLines(
  enc2utf8(tex_chapter),
  file.path(chapter_dir, "08_resultados_exploratorios.tex"),
  useBytes = TRUE
)

cat("Resultados exploratorios actualizados.\n")
cat("CASEN 2024, filas:", casen_sample_n, "\n")
cat("CASEN, casos con sexo:", sum(sex_counts), "\n")
cat("CASEN, casos con pobreza valida:", sum(poverty_counts), "\n")
cat("EPF, hogares enlazados:", nrow(epf_summary), "\n")
cat(
  "EPF, cruce intrahogar completo:", epf_cross_results$complete_pairs,
  "hogares; rho Spearman =", round(epf_cross_results$spearman_rho, 3), "\n"
)
cat("Prueba de salario, contraste mujer - hombre:",
    fmt_csv(salary_difference), " CLP; p =", salary_p, "\n")
cat(
  "Tablas CSV guardadas en output/tables/avance_*.csv y capítulo generado en ",
  "SEMINARIO_GRADO_VICENTE_ROJAS_MURUA/capitulos/08_resultados_exploratorios.tex.\n",
  sep = ""
)
