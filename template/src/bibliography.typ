// ============================================================================
// bibliography.typ —— 参考文献（尾注）的版式
//
// 只处理 Typst 内建 bibliography 的外观，不接管书目数据。约定：
//   · 作者写 #bibliography(path("refs.bib"), style: "...")；
//   · 这里自动开一个后置章，默认标题取 [labels].bibliography（“参考文献”）；
//   · #set text(lang: "zh") 只作用于参考文献这一块；
//   · 条目用数字制（[1]、[2]…），编号列宽与编号后的间距由
//     [components.bibliography] 控制；
//   · 编号用和脚注编号同一套字体/字重/主色，右侧留出与正文的距离。
//
// 路径必须用 path("refs.bib") 包一层：Typst 在函数内部解析字符串路径时，
// 会相对本文件（模板）而不是书稿目录；path(...) 在调用处求值，能把书稿
// 目录带进来。直接写字符串会在模板目录找不到 refs.bib。
// ============================================================================

#import "theme.typ": theme
#import "structure.typ": afterword

#let bibliography-rules(body) = {
  show std.bibliography: it => {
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

// 作者的入口：一行调用生成“参考文献”后置章、条目，并把中文语言环境
// 限制在参考文献内部。`title: none` 可关闭标题；其余参数原样传给内建
// bibliography。sources 请用 path("refs.bib")，原因见文件顶部。
#let bibliography(
  sources,
  title: theme.labels.bibliography,
  style: "gb-7714-2015-numeric",
  ..args,
) = {
  set text(lang: "zh")
  if title != none {
    afterword(title)
  }
  std.bibliography(sources, title: none, style: style, ..args)
}
