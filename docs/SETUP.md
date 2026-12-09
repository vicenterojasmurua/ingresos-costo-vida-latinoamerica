# Instalación y ejecución

## Requisitos

- Windows, macOS o Linux.
- Git.
- R 4.6.1 (versión registrada en `renv.lock`) y los paquetes fijados allí.
- Stata 17 para el procesamiento CASEN existente.
- Quarto y una distribución de LaTeX (con `latexmk` y Biber) para los productos editoriales.

RStudio y Visual Studio Code son opcionales; el proyecto no depende de una ruta local específica ni de un archivo de proyecto de RStudio.

## Preparar el entorno R

Desde la raíz del repositorio, ejecute en la consola de R:

```r
install.packages("renv")
renv::restore()
```

El archivo `.Rprofile` configura opciones al abrir una sesión interactiva. No contiene credenciales ni sustituye la restauración de paquetes.

## Ubicar datos

Descargue los archivos originales desde sus instituciones y respete sus términos de uso. Consulte [DATOS.md](DATOS.md) para la estructura local, los períodos disponibles y los metadatos necesarios. Las bases bajo `data/raw/` y `data/processed/` se excluyen de Git intencionalmente.

No use las salidas locales procesadas de Argentina como sustituto de sus bases originales para reproducibilidad; mantenga una copia de trabajo local con su procedencia anotada.

## Ejecutar las tareas actuales

### Procesamiento CASEN (Stata)

Desde la raíz del repositorio, abra Stata y ejecute:

```stata
do scripts/01_data_analysis/stata/proc_rojas_murua_vicente.do
```

El do-file disponible actualmente procesa CASEN 2024. No realiza aún la armonización de PNAD Contínua y EPH.

### Armonización inicial de hogares (R)

Desde la raíz del repositorio, ejecute:

```powershell
Rscript scripts/01_data_analysis/r/01_harmonize_households.R
```

El flujo requiere los archivos locales indicados en [DATOS.md](DATOS.md) y guarda una base RDS por país bajo `data/processed/`. Su alcance empírico es CASEN 2024, EPH 2T 2026 (Gran Buenos Aires, `REGION=1`) y PNAD Contínua trimestral 3T 2026 (`PNADC_032026.txt`), limitada a los códigos de las 27 capitales compatibles con DIEESE. Brasil se armoniza como ingreso laboral efectivo agregado del hogar (`VD4020`), no como ingreso total. No se procesan archivos anuales de visita 1.

Después de armonizar, ejecute los controles y pruebas desde la raíz del repositorio:

```powershell
Rscript scripts/01_data_analysis/r/03_validate_inputs.R
Rscript tests/test_quality_checks.R
```

Los controles rechazan identificadores duplicados, valores inválidos y discrepancias en el ingreso per cápita; el validador del catálogo exige fuente, moneda, unidad, geografía y mes documentados. Un año o trimestre coincidente no se considera una correspondencia mensual validada. Los controles de rango del ponderador no certifican que sea apropiado para inferencia.

### Resultados preliminares en datos locales

Para reproducir los descriptivos de CASEN 2024 y el análisis complementario de gasto observado en la IX EPF chilena, ejecute:

```powershell
Rscript scripts/01_data_analysis/r/02_preliminary_raw_results.R
```

La IX EPF se limita a describir gasto observado y no se transforma en canasta normativa ni se combina con CASEN por hogar. Los archivos EPH y PNAD disponibles no contienen gastos de consumo para un cruce equivalente.

### Cobertura de canastas 2024–2026

Ejecute `Rscript scripts/01_data_analysis/r/05_preliminary_basket_coverage.R` para calcular tasas y promedios con errores estándar e intervalos al 95 % mediante `survey`. CASEN incorpora `varstrat` y `varunit`; PNAD, `Estrato` y `UPA`. Los TXT EPH suministrados no contienen identificadores explícitos de estrato y UPM, por lo que su varianza usa ponderación sin conglomeración ni estratificación y debe interpretarse como aproximada. Los resultados incluyen media, mediana, P25 y P75 de la razón de cobertura. Las estimaciones brasileñas son de ingreso laboral efectivo agregado del hogar (`VD4020`), cota inferior de capacidad adquisitiva laboral; se reportan separadas del ingreso total de Chile y Argentina.

### Estadísticos para la tesis de avance

Desde la raíz del repositorio, ejecute:

```powershell
Rscript scripts/01_data_analysis/r/04_advance_descriptive_statistics.R
```

Este flujo requiere CASEN 2024, las bases de personas y gastos de la IX EPF, y los paquetes `haven`, `survey` y `tidyselect`. Genera CSV agregados en `output/tables/avance_*.csv` y el capítulo `SEMINARIO_GRADO_VICENTE_ROJAS_MURUA/capitulos/08_resultados_exploratorios.tex`. Luego compile el documento desde su propia carpeta:

```powershell
cd SEMINARIO_GRADO_VICENTE_ROJAS_MURUA
latexmk -pdf -interaction=nonstopmode -halt-on-error SEMINARIO_GRADO_VICENTE_ROJAS_MURUA.tex
```

El análisis es exploratorio: no estima cobertura de canasta, no combina CASEN con EPF y no convierte el gasto observado de EPF en una canasta normativa.

### Revisión bibliográfica (R)

Ejecute primero el cribado:

```r
source("scripts/00_lit_review/01_deduplicar.r")
```

El script necesita los registros `wos_*.bib` en `data/raw/bib_raw/`. Después de verificar el archivo de métricas generado, puede construir el diagrama:

```r
source("scripts/00_lit_review/02_prisma_flowchart.R")
```

El diagrama reporta 56 estudios WoS incluidos y 19 documentos de literatura gris, para un total de 75 textos. El Anexo I de la tesis concilia estos mismos conteos.

### Presentación (Quarto)

Desde `presentaciones/`:

```powershell
quarto render seminario-ingresos-costo-vida-latinoamerica.qmd
```

La fuente reproducible es el `.qmd`; el `.html` es un producto generado. Algunos bloques usan microdatos locales, por lo que su ejecución depende de tener los archivos y paquetes disponibles.

### Presentación (LaTeX)

Desde `presentaciones/`, compile dos veces para actualizar el total de diapositivas:

```powershell
pdflatex -interaction=nonstopmode -halt-on-error presentacion-proyecto.tex
pdflatex -interaction=nonstopmode -halt-on-error presentacion-proyecto.tex
```

El archivo fuente y el PDF resultante quedan en esa carpeta.

### Tesis (LaTeX)

Abra `latex/main.tex` con LaTeX Workshop o compile desde `latex/`:

```powershell
latexmk -pdf main.tex
```

Si `latexmk` no puede ejecutarse porque falta Perl, compile desde `latex/` en este orden:

```powershell
pdflatex -interaction=nonstopmode -halt-on-error main.tex
biber main
pdflatex -interaction=nonstopmode -halt-on-error main.tex
pdflatex -interaction=nonstopmode -halt-on-error main.tex
```

Los archivos auxiliares de compilación se regeneran y están excluidos de Git. Mantenga los capítulos `.tex`, la bibliografía, las figuras y el PDF final que desee distribuir.

## Actualizar dependencias

Cuando agregue o actualice un paquete R:

```r
renv::snapshot()
```

Revise el cambio en `renv.lock` y asegúrese de no incluir bibliotecas locales, microdatos, credenciales o archivos temporales.

## Antes de publicar resultados

1. Confirme que el período, la geografía y el universo de cada canasta coincidan con los ingresos comparados.
2. Verifique la unidad de análisis, el ponderador y el diseño muestral de cada encuesta.
3. Rotule explícitamente la fuente y el período en tablas y gráficos.
4. No presente el índice IPCA como un precio de canasta ni una encuesta de gasto como una canasta oficial.
5. Revise que los productos publicados no incluyan identificadores ni microdatos sujetos a restricciones.
