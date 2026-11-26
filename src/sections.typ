// ============================================================================
// sections.typ —— 节与小节
//
// 编号标题共用一条“悬挂”网格：编号退到页边，标题始终对齐版心。装饰线画在
// 标题之下：节号下一段实色粗线、节名下一段浅色细线，两段之间留出空隙。
// 这样节号、节名、行内公式与换行都不会让线错位。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ"
#import "numbering.typ": (
  appendix-counter,
  chapter-counter, section-counter, subsection-counter,
  chapter-number, chapter-matter, chapter-kind, section-numbered,
  record-outline-entry,
)

#let hanging-heading(
  number,
  title,
  above: 0pt,
  below: 0pt,
  ruled: false,
  shift: 0pt,
) = context {
  // 视错觉修正：把编号整体右移，而标题仍从版心左缘开始。
  let gap = theme.components.hanging-heading.gap - shift
  let number-width = measure(number).width
  let rule-rise = if ruled { theme.components.section.rule-inset-y } else { 0pt }

  block(
    above: above,
    below: below,
    breakable: false,
    sticky: true,
    width: 100%,
    inset: (left: -(number-width + gap), bottom: rule-rise),
  )[
    #if ruled [
      #place(bottom + left, dx: -theme.components.section.rule-pad-x, dy: rule-rise,
        line(
          length: number-width + 2 * theme.components.section.rule-pad-x,
          stroke: theme.components.section.rule-width + theme.colors.accent,
        ))
      #place(bottom + left, dx: number-width + gap, dy: rule-rise,
        line(
          length: 100% - (number-width + gap),
          stroke: theme.components.section.rule-light-width
            + theme.colors.accent.transparentize(theme.components.section.rule-tint),
        ))
    ]
    #grid(
      columns: (auto, 1fr),
      column-gutter: gap,
      align: (left + horizon, left + horizon),
      number,
      title,
    )
  ]
}

// ── 节 ────────────────────────────────────────────────────────────────────
// section-heading 是内部原语：running 只给章末单元用，公开的 section 不暴露
// 页眉开关。作者写 #section[...] 时永远走 running: true 的分支。
#let section-heading(
  title,
  number: theme.numbering.section,
  toc: true,
  break-page: true,
  running: true,
) = {
  subsection-counter.update(0)
  // 计数器 update 放在 context 之外：习题只读它判断当前节是否有编号。
  section-numbered.update(if number == none { 0 } else { 1 })

  if break-page {
    if number == none {
      pagebreak(weak: true)
    } else {
      context {
        if section-counter.get().first() > 0 { pagebreak(weak: true) }
      }
    }
  }

  if number == none {
    context {
      record-outline-entry(2, title, number: none, matter: chapter-matter.get(), toc: toc, running: running)

      block(
        above: rhythm.before("section"),
        below: rhythm.after("section"),
        breakable: false,
        inset: (y: theme.components.section.bar-inset-y),
        stroke: (left: theme.components.section.bar-width + theme.colors.accent),
        outset: (left: theme.components.section.bar-outset-left),
      )[
        #text(
          font: theme.fonts.heiti,
          size: theme.type-scale.section,
          weight: "semibold",
          fill: theme.colors.ink,
        )[#title]
      ]
    }
  } else {
    section-counter.step()

    context {
      if chapter-number.get() == "" {
        panic("section: 无编号章节（序言/前言/导言/后记）中的节不能编号；请改用无编号节（== 标题）。")
      }

      // 附录与正文的节号模板分开配置：正文用 [numbering].section（或内部
      // 调用传入的 number），附录用 appendix-section。
      let number-text = if chapter-kind.get() == "appendix" {
        numbering(
          theme.numbering.appendix-section,
          appendix-counter.get().first(),
          section-counter.get().first(),
        )
      } else {
        numbering(number, chapter-counter.get().first(), section-counter.get().first())
      }
      let first-in-chapter = section-counter.get().first() == 1

      record-outline-entry(2, title, number: number-text, matter: chapter-matter.get(), toc: toc, running: running)

      hanging-heading(
        text(
          font: theme.fonts.sans,
          size: theme.components.section.number-size,
          weight: "bold",
          fill: theme.colors.accent,
          baseline: theme.components.section.number-baseline,
        )[#number-text],
        text(
          font: theme.fonts.heiti,
          size: theme.type-scale.section,
          weight: "bold",
          fill: theme.colors.ink,
        )[#title],
        ruled: true,
        shift: theme.components.section.number-shift,
        // 章内首节与章带之间用 after.chapter（与章带 below 同值，靠 max 生效）；
        // 其余编号节落在页顶，before.section 会被分页丢弃。
        above: if first-in-chapter {
          rhythm.after("chapter")
        } else {
          rhythm.before("section")
        },
        below: rhythm.after("section"),
      )
    }
  }
}

#let section(
  title,
  toc: true,
  break-page: true,
) = section-heading(title, number: theme.numbering.section, toc: toc, break-page: break-page)

// ── 小节 ──────────────────────────────────────────────────────────────────
#let subsection(title, number: theme.numbering.subsection) = {
  let title-content = text(
    font: theme.fonts.heiti,
    size: theme.type-scale.subhead,
    weight: "bold",
    fill: theme.colors.ink,
  )[#title]

  if number == none {
    let marker = scale(
      x: theme.components.subsection.marker-scale-x,
      y: theme.components.subsection.marker-scale-y,
      origin: center,
    )[
      #text(
        font: theme.fonts.sans,
        size: theme.components.subsection.marker-size,
        fill: theme.colors.accent,
        baseline: theme.components.subsection.marker-baseline,
      )[#sym.triangle.filled.r]
    ]

    hanging-heading(
      marker,
      title-content,
      ruled: false,
      above: rhythm.before("subsection"),
      below: rhythm.after("subsection"),
    )
  } else {
    subsection-counter.step()

    context {
      if chapter-number.get() == "" {
        panic("subsection: 无编号章节中的小节不能编号；请改用无编号小节（=== 标题）。")
      }

      let index = subsection-counter.get().first()
      let number-text = if chapter-kind.get() == "appendix" {
        numbering(
          theme.numbering.appendix-subsection,
          appendix-counter.get().first(),
          section-counter.get().first(),
          index,
        )
      } else {
        numbering(
          number,
          chapter-counter.get().first(),
          section-counter.get().first(),
          index,
        )
      }

      hanging-heading(
        text(
          font: theme.fonts.sans,
          size: theme.components.subsection.number-size,
          weight: "semibold",
          fill: theme.colors.accent,
        )[#number-text],
        title-content,
        ruled: false,
        shift: theme.components.subsection.number-shift,
        above: rhythm.before("subsection"),
        below: rhythm.after("subsection"),
      )
    }
  }
}

// ── 五、六级标题 ──────────────────────────────────────────────────────────
// 与四级标题同款，序号由正文自己写。
#let minor-heading(title) = block(
  above: rhythm.before("minor-heading"),
  below: rhythm.after("minor-heading"),
  breakable: false,
  sticky: true,
)[
  #text(
    font: theme.fonts.heiti,
    size: theme.type-scale.normal,
    weight: "semibold",
    fill: theme.colors.accent,
  )[#title]
]
