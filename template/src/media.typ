// ============================================================================
// media.typ —— 三线表与图表题注
//
// 表格的全局外观与三条横线都在这里；正文中的表格只需调用
// table-top-rule / table-header-rule / table-bottom-rule。
// 图与表共用一条编号规则；题注编号用无衬线体，正文用宋体。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ": before, after
#import "numbering.typ": figure-number

// ── 三线表 ────────────────────────────────────────────────────────────────
#let table-top-rule() = table.hline(stroke: theme.line-widths.rule + theme.colors.accent)
#let table-header-rule() = table.hline(
  stroke: theme.line-widths.hair + theme.colors.accent.transparentize(theme.transparency.faint),
)
#let table-bottom-rule() = table.hline(stroke: theme.line-widths.rule + theme.colors.accent)

#let table-rules(body) = {
  set table(
    stroke: none,
    inset: (x: theme.components.table.inset-x, y: theme.components.table.inset-y),
    align: left,
  )
  show table: set text(size: theme.type-scale.small)
  show table: set par(leading: theme.components.table.leading, spacing: theme.components.table.spacing)
  show table.cell.where(y: 0): set table.cell(
    fill: theme.colors.accent.transparentize(theme.transparency.table),
  )
  show table.cell.where(y: 0): set text(
    font: theme.fonts.songti,
    weight: "extrabold",
    fill: theme.colors.accent,
  )

  body
}

// ── 图与题注 ──────────────────────────────────────────────────────────────
#let figure-rules(body) = {
  set figure(
    numbering: figure-number,
    supplement: [#theme.labels.figure],
    gap: theme.components.figure.caption-gap,
  )
  show figure.where(kind: table): set figure(supplement: [#theme.labels.table])
  // 图前/图后都归 rhythm；相邻块的 below 更大时仍按 max 折叠，不会叠加。
  show figure: set block(above: before("figure"), below: after("figure"))

  // 图体↔题注的间距由 figure.gap 控制；题注内部只负责对齐与字号。
  show figure.caption: it => block(width: 100%)[
    #set par(
      justify: false,
      leading: theme.components.figure.caption-leading,
      spacing: 0pt,
      first-line-indent: 0pt,
    )
    #align(center)[
      #if it.numbering != none [
        // “图 / 表 / 代码”+ 编号：中文补充词要用中文字体，编号仍走西文字体。
        #text(
          font: (theme.fonts.sans, theme.fonts.heiti),
          size: theme.type-scale.fine,
          weight: "semibold",
          fill: theme.colors.accent,
        )[#it.supplement #it.counter.display(it.numbering)]
        #h(theme.components.figure.caption-number-gap)
      ]
      #text(
        // 印刷物不用灰字：题注正文与正文同墨色，靠字号与位置区分层次。
        font: theme.fonts.songti,
        size: theme.type-scale.small,
        fill: theme.colors.ink,
      )[#it.body]
    ]
  ]

  body
}
