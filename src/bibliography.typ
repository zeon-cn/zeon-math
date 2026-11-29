// ============================================================================
// bibliography.typ —— 参考文献（尾注）的版式
//
// 只处理 Typst 内建 bibliography 的外观，不接管书目数据。约定：
//   · 标题由调用方的无编号后置章提供（如 #afterword[参考文献]），
//     #bibliography(title: none) 只排条目；
//   · 条目用数字制（[1]、[2]…），编号列宽与编号后的间距由
//     [components.bibliography] 控制；
//   · 编号用和脚注编号同一套字体/字重/主色，右侧留出与正文的距离。
// ============================================================================

#import "theme.typ": theme

#let bibliography-rules(body) = {
  show bibliography: it => {
    set text(size: theme.components.bibliography.size)
    // entry-spacing 是条目之间的最终段距，必须大于 leading；
    // 两者反过来时，条目之间会比行间还紧，整段挤成一块。
    set par(
      leading: theme.components.bibliography.leading,
      spacing: theme.components.bibliography.entry-spacing,
    )

    // 数字制的条目以 [1] 开头。把编号放进一个固定宽度的右对齐列，
    // 再留出 number-gap；编号左侧的空白由列宽自然形成。
    show regex("^\[\d+\]"): num => box(
      width: theme.components.bibliography.number-column,
      align(right)[
        #text(
          font: theme.fonts.sans,
          weight: "semibold",
          fill: theme.colors.accent,
        )[#num]
      ],
    ) + h(theme.components.bibliography.number-gap)

    pad(x: theme.components.bibliography.inset-x, it)
  }

  body
}
