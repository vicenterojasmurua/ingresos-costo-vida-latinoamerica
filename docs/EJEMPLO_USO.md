# Uso del repositorio

El repositorio reúne productos de tesis, análisis de encuestas y revisión bibliográfica, pero todavía no contiene un pipeline único que procese las tres encuestas de extremo a extremo.

## Iniciar R

Abra R en la raíz del proyecto y restaure el entorno una vez:

```r
install.packages("renv")
renv::restore()
```

Los paquetes fijados están descritos en `renv.lock`. Las bases descargadas no se incluyen; sus rutas y períodos aparecen en [DATOS.md](DATOS.md).

## Armonización inicial de los hogares

Desde la raíz del repositorio, con los microdatos locales y las dependencias restauradas:

```powershell
Rscript scripts/01_data_analysis/r/01_harmonize_households.R
```

El script guarda una base RDS por país en `data/processed/{chile,brasil,argentina}/`. La salida incluye ingresos mensuales, tamaño del hogar, ingreso per cápita, ponderador, período, diseño muestral disponible y ámbito geográfico; los identificadores y datos procesados permanecen locales. El alcance es CASEN 2024, EPH 2T 2026 en Gran Buenos Aires y PNAD Contínua trimestral 3T 2026 en las 27 capitales compatibles con DIEESE. En Brasil se agrega `VD4020` por hogar como ingreso laboral efectivo, no como ingreso total, porque la PNAD trimestral no capta pensiones ni transferencias estatales. Consulte [DATOS.md](DATOS.md) antes de interpretar estas salidas.

Para comprobar la integridad y los emparejamientos documentados, ejecute:

```powershell
Rscript scripts/01_data_analysis/r/03_validate_inputs.R
Rscript tests/test_quality_checks.R
```

Los resúmenes de armonización son descriptivos; el análisis de cobertura posterior usa `survey` para calcular errores estándar e intervalos del 95 % con el diseño disponible. En EPH, los archivos suministrados no identifican estratos ni UPM, por lo que sus intervalos no reproducen la varianza completa del diseño.

## Resultados preliminares desde las bases originales

Ejecute `Rscript scripts/01_data_analysis/r/02_preliminary_raw_results.R` para reproducir los porcentajes ponderados de personas por la clasificación CASEN y el cruce intrahogar de ingreso disponible y gasto de la división CCIF 01 en la IX EPF. El cruce EPF es no ponderado, usa el ingreso imputado por hot deck y el gasto agregado de `base-gastos`; no calcula una razón de cobertura ni interpreta el gasto observado como canasta normativa.

No se puede construir el mismo cruce para Argentina y Brasil: las bases EPH disponibles registran ingresos, edad y sexo, pero no gastos de consumo ni una variable de adulto equivalente; PNAD registra ingresos y no se dispone de una base POF local. CASEN y EPF tampoco se enlazan a nivel hogar porque corresponden a encuestas y períodos diferentes.

## CASEN 2024

El do-file existente en `scripts/01_data_analysis/stata/proc_rojas_murua_vicente.do` prepara una base individual reducida y genera tablas descriptivas y un histograma en `output/`. Ejecútelo desde la raíz del repositorio con Stata 17. Revise la unidad de observación y los ponderadores antes de reutilizar una salida.

El flujo R de `scripts/01_data_analysis/r/` armoniza inicialmente los ingresos de las tres encuestas; el do-file Stata se mantiene para los descriptivos de CASEN.

## Revisión de literatura

Con los archivos de Web of Science instalados localmente en `data/raw/bib_raw/`, ejecute:

```r
source("scripts/00_lit_review/01_deduplicar.r")
```

El script escribe el corpus depurado en `zotero/` y las métricas en `output/`. Revise las métricas antes de ejecutar el generador PRISMA:

```r
source("scripts/00_lit_review/02_prisma_flowchart.R")
```

La selección automatizada por título/resumen no reemplaza la revisión cualitativa de elegibilidad ni justifica, por sí sola, un número final de estudios incluidos.

## Presentación

La presentación Quarto carga datos locales para mostrar resultados exploratorios de CASEN y EPF. Renderícela desde `presentaciones/` con `quarto render`. Antes de distribuir la versión HTML, vuelva a ejecutarla con las bases correctas y revise las tablas, períodos y mensajes de limitación.

## Incorporar una observación de canasta

Agregue a `data/metadata/canastas_y_precios.csv` únicamente valores documentados con una fuente verificable. Incluya país, institución, URL, período, territorio, nombre de la medida, unidad, moneda, valor y definición. Para Brasil, la cesta DIEESE es una fuente independiente y territorialmente específica; no la describa como estadística oficial del gobierno.

No calcule una razón de cobertura cuando el ingreso de la encuesta y el costo de la canasta no compartan una unidad, un período y una cobertura geográfica compatibles. Véanse las limitaciones en [DATOS.md](DATOS.md).
