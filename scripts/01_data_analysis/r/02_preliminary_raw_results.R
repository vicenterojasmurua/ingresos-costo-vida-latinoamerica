project_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(project_root, "data", "raw"))) {
  stop("Ejecute este script desde la raíz del repositorio.", call. = FALSE)
}

required_packages <- c("haven", "tidyselect")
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

to_numeric <- function(value, variable) {
  if (haven::is.labelled(value)) {
    value <- haven::zap_labels(value)
  }
  result <- suppressWarnings(as.numeric(value))
  if (any(!is.finite(result))) {
    stop(variable, " contiene valores ausentes o no finitos.", call. = FALSE)
  }
  result
}

casen_path <- required_file(file.path(
  project_root, "data", "raw", "chile", "casen_2024.dta"
))
casen <- haven::read_dta(
  casen_path,
  col_select = tidyselect::all_of(c("expr", "pobreza", "ymonecorh", "lp", "li"))
)
if (!haven::is.labelled(casen$pobreza)) {
  stop("CASEN: la variable pobreza no contiene etiquetas esperadas.", call. = FALSE)
}
casen_income <- to_numeric(casen$ymonecorh, "CASEN ymonecorh")
casen_li <- to_numeric(casen$li, "CASEN li")
casen_lp <- to_numeric(casen$lp, "CASEN lp")
casen_weight <- to_numeric(casen$expr, "CASEN expr")
casen_status <- as.character(haven::as_factor(casen$pobreza, levels = "labels"))
valid_casen <- !is.na(casen_status) & nzchar(casen_status) &
  is.finite(casen_income) & is.finite(casen_li) & is.finite(casen_lp) &
  is.finite(casen_weight) & casen_weight > 0
if (!any(valid_casen)) {
  stop("CASEN: no hay personas con clasificación e ingreso válidos.", call. = FALSE)
}

casen_statuses <- c(
  "Pobreza extrema", "Pobreza no extrema", "Fuera de la pobreza"
)
unknown_statuses <- setdiff(unique(casen_status[valid_casen]), casen_statuses)
if (length(unknown_statuses) > 0) {
  stop(
    "CASEN: categorías de pobreza no reconocidas: ",
    paste(unknown_statuses, collapse = ", "),
    call. = FALSE
  )
}
casen_counts <- vapply(casen_statuses, function(status) {
  sum(valid_casen & casen_status == status)
}, integer(1))
casen_weighted_shares <- vapply(casen_statuses, function(status) {
  sum(casen_weight[valid_casen & casen_status == status]) /
    sum(casen_weight[valid_casen]) * 100
}, numeric(1))
casen_results <- data.frame(
  category = casen_statuses,
  persons_in_microdata = unname(casen_counts),
  weighted_person_share_pct = unname(casen_weighted_shares),
  stringsAsFactors = FALSE
)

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
people_id <- paste(
  as.character(haven::zap_labels(epf_people$folio_v)),
  as.character(haven::zap_labels(epf_people$folio)),
  sep = "-"
)
epf_people_records <- data.frame(
  household_id = people_id,
  survey_weight = to_numeric(epf_people$fe, "EPF fe"),
  household_size = to_numeric(epf_people$npersonas, "EPF npersonas"),
  disposable_income = to_numeric(
    epf_people$ing_disp_hog_hd, "EPF ing_disp_hog_hd"
  ),
  stringsAsFactors = FALSE
)
people_household_rows <- split(
  seq_len(nrow(epf_people_records)),
  epf_people_records$household_id
)
for (column in c("survey_weight", "household_size", "disposable_income")) {
  conflicts <- vapply(people_household_rows, function(rows) {
    length(unique(epf_people_records[[column]][rows])) > 1
  }, logical(1))
  if (any(conflicts)) {
    stop(
      "EPF personas: ", column, " cambia dentro del hogar.",
      call. = FALSE
    )
  }
}
epf_household_income <- epf_people_records[
  !duplicated(epf_people_records$household_id), ,
  drop = FALSE
]

epf_expenses <- haven::read_dta(
  epf_expenses_path,
  col_select = tidyselect::all_of(c("folio_v", "folio", "d", "gasto"))
)
expense_id <- paste(
  as.character(haven::zap_labels(epf_expenses$folio_v)),
  as.character(haven::zap_labels(epf_expenses$folio)),
  sep = "-"
)
division <- trimws(as.character(haven::zap_labels(epf_expenses$d)))
expense <- suppressWarnings(
  as.numeric(haven::zap_labels(epf_expenses$gasto))
)
food_rows <- division == "01"
if (!any(food_rows)) {
  stop("EPF gastos: no se encontraron registros de la división CCIF 01.",
       call. = FALSE)
}
if (any(!is.finite(expense[food_rows]))) {
  stop("EPF gastos: hay montos ausentes o no finitos en CCIF 01.", call. = FALSE)
}
if (any(expense[food_rows] < 0)) {
  stop("EPF gastos: se encontraron gastos negativos en CCIF 01.", call. = FALSE)
}

food_by_household <- stats::aggregate(
  expense[food_rows],
  by = list(household_id = expense_id[food_rows]),
  FUN = sum
)
names(food_by_household)[2] <- "food_expenditure"
epf_crosswalk <- merge(
  epf_household_income,
  food_by_household,
  by = "household_id",
  all = FALSE,
  sort = FALSE
)
epf_households <- validate_epf_households(epf_crosswalk)
epf_results <- summarize_epf_income_food(epf_households)
unmatched_food_households <- nrow(food_by_household) -
  sum(food_by_household$household_id %in% epf_household_income$household_id)

cat("CASEN 2024: clasificación oficial de pobreza por ingresos.\n")
cat("Unidad: personas; factor de expansión expr; porcentajes ponderados.\n")
print(casen_results, row.names = FALSE)
cat("\nIX EPF 2021-2022: cruce dentro del hogar entre ingreso y gasto CCIF 01.\n")
cat(
  "Ingreso disponible imputado por HD; gasto agregado desde base-gastos; ",
  "estadísticos no ponderados.\n",
  sep = ""
)
cat("Hogares EPF completos:", epf_results$complete_pairs, "\n")
cat(
  "Mediana ingreso disponible:",
  format(
    round(epf_results$median_disposable_income),
    big.mark = ".",
    decimal.mark = ",",
    scientific = FALSE
  ),
  " CLP\n"
)
cat(
  "Mediana gasto CCIF 01:",
  format(
    round(epf_results$median_food_expenditure),
    big.mark = ".",
    decimal.mark = ",",
    scientific = FALSE
  ),
  " CLP (unidad temporal pendiente de confirmar)\n"
)
cat(
  "Correlación de rangos Spearman no ponderada:",
  round(epf_results$spearman_rho, 3), "\n"
)
cat("Filas de hogares con gasto sin cruce de ingreso:", unmatched_food_households, "\n")
cat(
  "\nEPH Argentina: ITF/IPCF disponibles; no hay variables de gasto alimentario ",
  "ni una variable de adulto equivalente en los archivos locales. No se calcula ",
  "cruce ingreso-gasto ni cobertura.\n",
  sep = ""
)
cat(
  "PNAD Brasil: los microdatos disponibles son de ingresos; no contienen gasto ",
  "alimentario ni una encuesta POF local para este análisis. No se calcula ",
  "cruce ingreso-gasto ni cobertura.\n",
  sep = ""
)
cat(
  "\nNo se calcula razón gasto/ingreso: debe confirmarse la equivalencia del ",
  "período de referencia en los dos archivos EPF. La IX EPF es gasto observado ",
  "y no una canasta normativa.\n",
  sep = ""
)
