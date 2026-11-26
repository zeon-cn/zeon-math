// ============================================================================
// code.typ —— 代码块与行内代码
//
// 行号槽由 number-width + gutter-gap 决定；代码块与行内代码共用 mono 字体。
// 每行代码先按“逻辑行”独立排版，再由 Typst 在代码列内自然折行：折行后的
// 续行仍由同一次 raw 解析，因此语法着色（例如注释）跨行不变；行号只标在
// 逻辑行首行上，续行保持空位。
// ============================================================================

#import "theme.typ": theme

// 代码面板正在排版的标记：防止 show 规则把面板内部的 raw 再包一层。
// 只被本模块的 show 规则读写，因此留作本文件局部状态（不进 numbering.typ）。
#let inside-code-panel = state("inside-code-panel", false)

#let code-panel(it, numbered: false) = context {
  let lines = it.text.split("\n")
  let digits = calc.max(theme.components.code.min-digits, str(lines.len()).len())
  let lang = it.fields().at("lang", default: none)
  let size = theme.components.code.size
  let mono = (font: theme.fonts.mono, size: size)
  // 行号槽必须是绝对长度：相对长度在 raw 的 show 规则里会解析为 0。
  let digit-width = measure(text(..mono)[#("0" * digits)]).width
  let gutter-gap = theme.components.code.gutter-gap.to-absolute()
  let gutter = digit-width + gutter-gap
  let line-height = theme.components.code.line-height.to-absolute()

  block(
    width: 100%,
    fill: theme.colors.ink.transparentize(theme.components.code.fill-tint),
    stroke: theme.components.code.border-width
      + theme.colors.ink.transparentize(theme.components.code.border-tint),
    radius: theme.components.radius,
    inset: (
      left: theme.components.code.pad-left,
      right: theme.components.code.pad-right,
      top: if lang != none { theme.components.code.pad-top-lang } else { theme.components.code.pad-top },
      bottom: theme.components.code.pad-bottom,
    ),
    breakable: false,
  )[
    #if lang != none [
      #place(top + right, dx: theme.components.code.lang-offset-x, dy: theme.components.code.lang-offset-y,
        text(..mono, fill: theme.colors.muted)[#lang])
    ]
    #inside-code-panel.update(true)
    // 代码列宽度取当前可用宽度：练习框、注记框、表格单元格里的 #code 都比
    // 版心窄，不能再用 theme.page.text-width 假定宽度。layout 在 block 的
    // inset 内运行，size.width 已经是代码面板的内容宽度。
    #layout(size => {
      let code-width = size.width - (if numbered { gutter } else { 0pt })
      let cells = ()
      for (i, line) in lines.enumerate() {
        // 单行自然高度：把整行放在无限宽处量，避免长行现场折行。
        let single = measure(block(width: 10000pt)[
          #set par(justify: false, first-line-indent: 0pt, spacing: 0pt)
          #raw(line, lang: lang, block: false)
        ]).height.to-absolute()
        let leading = calc.max(0pt, line-height - single)
        let wrapped = block(width: code-width)[
          #set par(justify: false, leading: leading, first-line-indent: 0pt, spacing: 0pt)
          #raw(line, lang: lang, block: false)
        ]
        let height = measure(wrapped).height.to-absolute()
        let visual-lines = calc.max(1, calc.round((height - single) / line-height) + 1)
        let row-height = visual-lines * line-height
        if numbered {
          cells.push(block(
            height: row-height,
            align(right + top, text(..mono, fill: theme.colors.muted)[#(i + 1)]),
          ))
        }
        cells.push(block(height: row-height)[#wrapped])
      }
      grid(
        columns: if numbered { (digit-width, 1fr) } else { (1fr,) },
        column-gutter: if numbered { gutter-gap } else { 0pt },
        row-gutter: 0pt,
        align: if numbered { (right + top, left + top) } else { (left + top,) },
        ..cells,
      )
    })
    #inside-code-panel.update(false)
  ]
}

// 从代码块内容里取出 raw 元素。`#code(...)[```...```]` 的内容通常是一个
// 序列（raw 加上首尾换行），这里取其中最后一个 raw。
#let as-raw(body) = {
  if body.func() == raw { return body }
  let children = body.fields().at("children", default: ())
  children.filter(child => child.func() == raw).last(default: none)
}

#let code(
  body,
  numbered: false,
  caption: none,
) = {
  let raw = as-raw(body)
  let panel = if raw == none { body } else { code-panel(raw, numbered: numbered) }
  figure(
    panel,
    caption: caption,
    kind: "code",
    supplement: [#theme.labels.code],
  )
}

#let code-rules(body) = {
  show raw: set text(font: theme.fonts.mono)
  // 代码面板内部取消行内代码的底色框，只保留语法着色。
  show raw.where(block: false): it => context {
    if inside-code-panel.get() {
      it
    } else {
      box(
        fill: theme.colors.ink.transparentize(theme.transparency.mark),
        radius: theme.components.radius,
        outset: (y: theme.components.raw.padding),
        inset: (x: theme.components.raw.padding),
      )[
        #text(
          font: theme.fonts.mono,
          size: theme.components.raw.size,
          // 行内代码文字用实色墨（原来是 88% 墨色，印刷下发灰）。
          fill: theme.colors.ink,
        )[#it.text]
      ]
    }
  }
  // 面板内部再次显示 raw 时不要再套一层面板，否则行号会被第二层面板吃掉。
  show raw.where(block: true): it => context {
    if inside-code-panel.get() { it } else { code-panel(it) }
  }

  body
}
