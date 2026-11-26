// ============================================================================
// choices.typ —— 选择题选项
//
// 选项按可用宽度自适应：一行排满时等宽分栏（A B C D），宽度不足时退到
// 两行两列（A B / C D），仍不足则单列四行；每栏内部都是“标记列 + 正文列”
// 的悬挂结构，长选项换行时正文与首行文字对齐。
// 选项正文按行内内容处理：可以有行内公式、行内代码与强调，不要放行间公式。
// ============================================================================

#import "theme.typ": theme
#import "questions.typ": question-color

#let choice-marker(tone, label) = text(
  font: theme.fonts.sans,
  weight: "medium",
  fill: tone,
)[#label.]

#let choices(..items) = {
  let bodies = items.pos()
  context {
    if bodies.len() == 0 { return }
    // 练习框里题号是练习色，选项标记也应跟随同一环境色。
    let tone = question-color.get()
    let labels = bodies.enumerate().map(((i, _)) => numbering(theme.numbering.choice, i + 1))
    let marker-column = labels.map(label => measure(choice-marker(tone, label)).width).fold(
      0pt,
      (acc, w) => calc.max(acc, w),
    )
    let marker-gap = theme.components.choice.marker-gap.to-absolute()
    let option-gap = theme.components.choice.gap.to-absolute()
    // 选项内行距与选项行距共用同一个令牌，保证「行距 = 段距」。
    let leading = theme.components.choice.leading
    let above = theme.components.choice.above
    let make-cell(body, label) = grid(
      columns: (marker-column, 1fr),
      column-gutter: marker-gap,
      align: (left + top, left + top),
      choice-marker(tone, label),
      block(width: 100%)[
        #set par(leading: leading, first-line-indent: 0pt, spacing: 0pt)
        #body
      ],
    )
    layout(size => {
      let n = bodies.len()
      // 每个选项在自然宽度（不折行）下需要的宽度；宽到超过候选列宽就降一档。
      let natural = bodies.map(body => marker-column + marker-gap + measure(box(body)).width)
      let widest = natural.fold(0pt, (a, b) => calc.max(a, b))
      let width-of(cols) = (size.width - (cols - 1) * option-gap) / cols
      let fits(cols) = width-of(cols) >= widest
      let columns = if fits(n) {
        n
      } else if n > 1 and fits(calc.ceil(n / 2)) {
        calc.ceil(n / 2)
      } else {
        1
      }
      let cells = bodies.enumerate().map(((i, body)) => make-cell(body, labels.at(i)))
      // 补齐最后一行，保证网格列数稳定。
      let rows = calc.ceil(n / columns)
      let missing = rows * columns - n
      for i in range(missing) { cells.push([]) }
      block(above: above, below: 0pt, width: 100%, breakable: false)[
        #grid(
          columns: (1fr,) * columns,
          column-gutter: option-gap,
          row-gutter: leading,
          ..cells,
        )
      ]
    })
  }
}
