// ============================================================================
// inline.typ —— 行内标记与行内级规则
//
// term / highlight / inline-display-math 使用主色；inline-rules 集中处理
// 强调、列表、脚注、上下标的全局外观；math-rules 单独一层，保证它对表格、
// 图注与代码之后仍然生效。
// ============================================================================

#import "theme.typ": theme
#import "bibliography.typ": citation-text-rules

#let noindent(body) = {
  set par(first-line-indent: 0pt)
  body
}

// 行内公式按行间公式排版，但字号略小。
#let inline-display-math(body) = math.equation(
  block: false,
  text(size: theme.components.math.dmath-size, math.display(body)),
)

#let term(body) = text(
  font: theme.fonts.heiti,
  fill: theme.colors.accent,
  weight: "medium",
)[#body]

#let list-mark(glyph) = text(
  fill: theme.colors.accent,
  size: theme.components.list.mark-size,
  baseline: theme.components.list.mark-baseline,
)[#glyph]

// 高亮底色覆盖正文与公式，左右留白，上下略微溢出。
#let highlight(body) = box(
  fill: theme.colors.accent.transparentize(theme.transparency.mark),
  outset: (y: theme.components.inline.highlight-pad),
  inset: (x: theme.components.inline.highlight-pad),
  radius: theme.components.radius,
)[#body]

// 在环境色作用域内，强调用环境色而不是主色。
#let with-tone(color, body) = {
  show strong: it => text(fill: color, weight: "bold")[#it.body]
  body
}

// ── 全局行内规则 ──────────────────────────────────────────────────────────
#let inline-rules(body) = {
  // 正文里的强调用主色。框内由 with-tone 的局部规则覆盖成环境色。
  show strong: it => text(
    fill: theme.colors.accent,
    weight: "bold",
  )[#it.body]

  show emph: it => text(
    // 强调可能落在中文上：西文斜体没有汉字字形，接宋体而不是让 Typst 全局回退。
    font: (theme.fonts.serif, theme.fonts.songti),
    style: "italic",
  )[#it.body]

  // 列表项与编号项不再吃正文的首行缩进，否则编号与文字之间会空出一大段。
  show list.item: it => {
    set par(first-line-indent: 0pt)
    it
  }
  show enum.item: it => {
    set par(first-line-indent: 0pt)
    it
  }
  set list(
    indent: theme.components.list.indent,
    body-indent: theme.components.list.body-indent,
    marker-align: center,
    marker: (
      list-mark[●],
      list-mark[○],
      list-mark[■],
      list-mark[□],
      list-mark[▶],
      list-mark[▷],
    ),
  )

  set enum(
    full: true,
    indent: theme.components.list.indent,
    body-indent: theme.components.list.body-indent,
    number-align: center,
    numbering: (..nums) => context {
      let values = nums.pos()
      let depth = values.len()
      let value = values.last()
      let label = if depth == 1 {
        numbering("1", value) + "."
      } else if depth == 2 {
        numbering("a", value) + "."
      } else if depth == 3 {
        numbering("i", value) + "."
      } else {
        numbering("1", value) + "."
      }
      text(font: theme.fonts.sans, weight: "semibold", fill: theme.colors.accent)[#label]
    },
  )

  set footnote(numbering: n => text(
    font: theme.fonts.sans,
    size: theme.components.footnote.number-size,
    weight: "semibold",
    fill: theme.colors.accent,
  )[#numbering("1", n)])
  set footnote.entry(
    separator: {
      line(
        length: theme.components.footnote.rule-length,
        stroke: theme.line-widths.hair + theme.colors.accent.transparentize(theme.components.footnote.rule-tint),
      )
      v(theme.components.footnote.rule-gap)
    },
    clearance: theme.components.footnote.clearance,
    gap: theme.components.footnote.entry-gap,
    indent: theme.components.footnote.number-column + theme.components.footnote.number-gap,
  )
  set super(
    typographic: false,
    size: theme.components.math.sup-size,
    baseline: theme.components.math.sup-baseline,
  )
  show super: it => text(
    font: theme.fonts.sans,
    size: theme.components.math.sup-size,
    baseline: theme.components.math.sup-baseline,
    weight: "semibold",
    fill: theme.colors.accent,
  )[#it.body]

  // 脚注：编号占固定宽度的一列，正文从第二列开始，折行与编号左对齐。
  show footnote.entry: it => context {
    let num = counter(footnote).display(at: it.note.location(), "1")
    set par(
      justify: true,
      first-line-indent: 0pt,
      leading: theme.components.footnote.entry-leading,
      spacing: theme.components.footnote.entry-spacing,
    )
    // 印刷物不用灰字：脚注正文用墨色，字号已经比正文小一号。
    set text(font: theme.fonts.songti, size: theme.type-scale.small, fill: theme.colors.ink)
    grid(
      columns: (theme.components.footnote.number-column, 1fr),
      column-gutter: theme.components.footnote.number-gap,
      align: (right + top, left + top),
      text(
        font: theme.fonts.sans,
        size: theme.components.footnote.number-size,
        weight: "semibold",
        fill: theme.colors.accent,
      )[#num],
      citation-text-rules(it.note.body),
    )
  }

  body
}

#let math-rules(body) = {
  show math.equation: set text(
    font: theme.fonts.math,
    size: theme.components.math.inline-size,
  )
  show math.equation.where(block: true): set text(
    size: theme.components.math.display-size,
  )
  body
}
