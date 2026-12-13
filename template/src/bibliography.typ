// ============================================================================
// bibliography.typ —— 参考文献（尾注）的版式与引用样式预设
//
// 引用样式由 [citation] 配置决定，分两类书稿：
//   · numeric（默认，讲义/教材）：正文用 @key / #cite(<key>)，输出上标 [n]；
//     打开 locator 时在 [n] 内附带页码/章节（本地 numeric-locator.csl）。
//   · note（数学史/人文专著）：正文用 #cite(<key>, supplement: [页码])，
//     Typst 按 class="note" 的 CSL 自动生成脚注全引；内置 zh-note.csl。
//   · 自定义：直接给 bibliography(...) 传 style: path("xxx.csl") 覆盖。
//
// note 的文末书目不编号、按作者排序、悬挂缩进；numeric 的书目按 [n] 编号。
// 两种书目都用中文全角标点。西文书名由 zh-note.csl 输出成《...》后，再在这里
// 用正则把「含拉丁字母的《...》」替换成英文引号，避免西文书名带中文书名号。
//
// 只处理 Typst 内建 bibliography 的外观，不接管书目数据。约定：
//   · 作者写 #bibliography(path("refs.bib"))；
//   · 这里自动开一个后置章，默认标题取 [labels].bibliography（“参考文献”）；
//   · #set text(lang: "zh") 只作用于参考文献这一块。
//
// 路径必须用 path("refs.bib") 包一层：Typst 在函数内部解析字符串路径时，
// 会相对本文件（模板）而不是书稿目录；path(...) 在调用处求值，能把书稿
// 目录带进来。直接写字符串会在模板目录找不到 refs.bib。
// ============================================================================

#import "theme.typ": theme
#import "structure.typ": afterword

// 由 [citation] 配置解析出 CSL 样式。
#let citation-style() = {
  if theme.citation.style == "note" {
    return path("styles/zh-note.csl")
  }
  if theme.citation.locator {
    return path("styles/gb-7714-2015-numeric-locator.csl")
  }
  return "gb-7714-2015-numeric"
}

// 引用输出的共同排版：去掉中西文之间的自动空格；把「含拉丁字母的《...》」
// 换成英文引号（西文书名不带《》）。
#let citation-text-rules(body) = {
  set text(cjk-latin-spacing: none)
  show regex("《[^《》]*[A-Za-z][^《》]*》"): it => {
    let inner = it.text.replace("《", "").replace("》", "")
    [“#inner”]
  }
  body
}

#let bibliography-rules(body) = {
  show std.bibliography: it => {
    let numbered = theme.citation.style != "note"
    set text(size: theme.components.bibliography.size)
    // entry-spacing 是条目之间的最终段距，必须大于 leading；
    // 两者反过来时，条目之间会比行间还紧，整段挤成一块。
    set par(
      leading: theme.components.bibliography.leading,
      spacing: theme.components.bibliography.entry-spacing,
      first-line-indent: 0pt,
      hanging-indent: if numbered { 0pt } else { 2em },
    )

    // 数字制给 [1] 编号列；注释制不编号，直接去掉 [n]。show/set 不能写进
    // if/else 分支，所以编号列的取舍放进替换函数里。
    show regex("^\[\d+\]"): num => if numbered {
      box(
        width: theme.components.bibliography.number-column,
        align(right)[
          #text(
            font: theme.fonts.sans,
            weight: "semibold",
            fill: theme.colors.accent,
          )[#num]
        ],
      ) + h(theme.components.bibliography.number-gap)
    } else {
      none
    }

    citation-text-rules(pad(x: theme.components.bibliography.inset-x, it))
  }

  body
}

// 正文引用（numeric 模式）与脚注内联引用（note 模式）共用同样的文字规则。
// note 模式自动生成的脚注正文由 inline.typ 的 footnote.entry 规则处理。
#let citation-rules(body) = {
  show cite: citation-text-rules
  body
}

// 作者的入口：一行调用生成“参考文献”后置章、条目，并把中文语言环境
// 限制在参考文献内部。`title: none` 可关闭标题；`style:` 显式传入时覆盖
// [citation] 预设（可用 path("xxx.csl") 传自定义样式）。`full` 默认取
// [citation].full，避免未引用文献强行进入文末书目。
#let bibliography(
  sources,
  title: theme.labels.bibliography,
  style: none,
  full: theme.citation.full,
  ..args,
) = {
  set text(lang: "zh")
  let resolved = if style != none { style } else { citation-style() }
  if title != none {
    afterword(title)
  }
  std.bibliography(sources, title: none, style: resolved, full: full, ..args)
}
