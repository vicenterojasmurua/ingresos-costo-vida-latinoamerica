required_packages <- c("DiagrammeR", "DiagrammeRsvg", "rsvg")
missing_packages <- required_packages[
  !vapply(required_packages, requireNamespace, logical(1), quietly = TRUE)
]
if (length(missing_packages) > 0) {
  stop(
    "Restaure las dependencias del proyecto; faltan: ",
    paste(missing_packages, collapse = ", "),
    call. = FALSE
  )
}

library(DiagrammeR)
library(DiagrammeRsvg)
library(rsvg)

# 1. Cargar métricas exportadas por 01_deduplicar.r
metrics <- readRDS("output/prisma_metrics.rds")

# 2. Definir conteos finales de curaduría manual y literatura gris
n_wos_incluidos    <- 63L
n_literatura_gris  <- 22L
n_total_incluidos  <- n_wos_incluidos + n_literatura_gris # 75
n_excluidos_manual <- metrics$n_retenidos_automatizacion - n_wos_incluidos

# Actualizar objeto RDS para mantener consistencia en el repositorio
metrics$n_wos_incluidos    <- n_wos_incluidos
metrics$n_literatura_gris  <- n_literatura_gris
metrics$n_excluidos_manual <- n_excluidos_manual
metrics$n_incluidos_final  <- n_total_incluidos
saveRDS(metrics, "output/prisma_metrics.rds")

# 3. Construir diagrama Graphviz con dos ramas paralelas (PRISMA 2020)
dot_code <- sprintf("
digraph prisma {
  graph [layout = dot, rankdir = TB, nodesep = 0.45, ranksep = 0.45, splines = ortho]
  node [shape = rectangle, style = filled, fillcolor = White, fontname = Helvetica, fontsize = 10, width = 3.2, height = 0.65]
  edge [color = '#333333', penwidth = 1.1]

  subgraph cluster_wos {
    label = 'Identificación y cribado vía Web of Science (WoS)';
    style = dashed; color = '#777777'; fontname = Helvetica; fontsize = 11;

    node1 [label = 'Registros identificados en\\nWeb of Science (n = %d)'];
    node2 [label = 'Registros duplicados eliminados\\n(n = %d)'];
    node3 [label = 'Registros examinados por título/resumen\\n(n = %d)'];
    node4 [label = 'Registros excluidos por filtro automatizado\\n(n = %d)'];
    node5 [label = 'Registros retenidos para revisión manual\\n(n = %d)'];
    node6 [label = 'Registros excluidos tras lectura completa\\n(n = %d)'];
    node7 [label = 'Estudios de WoS incluidos\\n(n = %d)'];

    { rank = same; node1; node2; }
    { rank = same; node3; node4; }
    { rank = same; node5; node6; }

    node1 -> node2;
    node1 -> node3;
    node3 -> node4;
    node3 -> node5;
    node5 -> node6;
    node5 -> node7;
  }

subgraph cluster_gris {
    label = 'Otras fuentes (Literatura adicional)';
    style = dashed; color = '#777777'; fontname = Helvetica; fontsize = 11;

    node_gris [label = 'Documentos técnicos, institucionales y otros\\nincluidos (n = %d)', fillcolor = '#F7F9FA'];
  }
  
  subgraph cluster_total {
    label = 'Síntesis Bibliográfica Final';
    style = solid; color = '#444444'; fontname = Helvetica; fontsize = 11;

    node_total [label = 'Total de estudios incluidos en la revisión\\n(n = %d)', style = 'filled,bold', fillcolor = '#EEF3F7', penwidth = 1.5];
  }

  node7 -> node_total;
  node_gris -> node_total;
}
",
  metrics$n_identificados,
  metrics$n_duplicados,
  metrics$n_cribados_tit_abs,
  metrics$n_excluidos_tit_abs,
  metrics$n_retenidos_automatizacion,
  n_excluidos_manual,
  n_wos_incluidos,
  n_literatura_gris,
  n_total_incluidos
)

# 4. Renderizar y guardar gráficos
graph <- grViz(dot_code)
svg_code <- export_svg(graph)

if (!dir.exists("images")) dir.create("images", recursive = TRUE)

rsvg_png(charToRaw(svg_code), "images/prisma-flowchart.png", width = 2200, height = 1800)
rsvg_pdf(charToRaw(svg_code), "images/prisma-flowchart.pdf")

cat("Diagrama PRISMA actualizado en 'images/prisma-flowchart.png' y 'images/prisma-flowchart.pdf'\n")