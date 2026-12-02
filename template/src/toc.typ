// ============================================================================
// toc.typ —— 目录
//
// 目录只读 <outline-entry>，不关心正文如何分页；印刷页码由 numbering.typ
// 统一计算。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ"
#import "numbering.typ": folio
#import "structure.typ": chapter

#let page-text(page, size: theme.components.toc.page-size) = if page == none {
  none
} else {
  text(font: theme.fonts.sans, size: size, fill: theme.colors.accent)[#page]
}

// matter-change 时，序列间隙成为下一项的完整 above:，不再用 v() 叠加。
#let toc-part(value, above: none) = block(
  above: if above == none { rhythm.before("toc-part") } else { above },
  below: rhythm.after("toc-part"),
  breakable: false,
  sticky: true,
  width: 100%,
)[
  #align(center)[
    #if value.number != none [
      #text(
        // 篇号用中文数字（一、二…），西文字体没有这些字形。
        font: (theme.fonts.sans, theme.fonts.heiti),
        size: theme.type-scale.normal,
        weight: "semibold",
        fill: theme.colors.accent,
        tracking: theme.components.toc.part-tracking,
      )[#value.number]
      #h(theme.components.toc.part-number-gap)
    ]
    #text(
      font: theme.fonts.heiti,
      size: theme.type-scale.normal,
      weight: "semibold",
      fill: theme.colors.ink,
      tracking: theme.components.toc.part-tracking,
    )[#value.title]
  ]
]

#let toc-chapter(value, page, above: none) = if value.number != none {
  block(
    above: if above == none { rhythm.before("toc-chapter") } else { above },
    below: rhythm.after("toc-chapter"),
    breakable: false,
    sticky: true,
  )[
    #grid(
      columns: (auto, 1fr, auto),
      column-gutter: theme.components.toc.chapter-number-gutter,
      align: (left + horizon, left + horizon, right + horizon),
      block(
        width: theme.components.toc.badge,
        height: theme.components.toc.badge,
        fill: theme.colors.accent,
        radius: theme.components.radius,
      )[
        #align(center + horizon,
          text(
            font: theme.fonts.sans,
            size: theme.type-scale.fine,
            weight: "bold",
            fill: theme.colors.paper,
          )[#value.number],
        )
      ],
      text(font: theme.fonts.heiti, size: theme.type-scale.normal, weight: "semibold", fill: theme.colors.ink)[#value.title],
      page-text(page),
    )
  ]
} else {
  block(
    above: if above == none { rhythm.before("toc-section") } else { above },
    below: rhythm.after("toc-section"),
    breakable: false,
    sticky: true,
    inset: (left: theme.components.toc.indent),
  )[
    #grid(
      columns: (1fr, auto),
      column-gutter: theme.components.toc.page-gap,
      align: (left + horizon, right + horizon),
      text(font: theme.fonts.heiti, size: theme.type-scale.normal, weight: "semibold", fill: theme.colors.ink)[#value.title],
      page-text(page, size: theme.components.toc.page-size-plain),
    )
  ]
}

#let toc-section(value, page, leader, above: none) = block(
  above: if above == none { rhythm.before("toc-section") } else { above },
  below: rhythm.after("toc-section"),
  breakable: false,
  inset: (left: theme.components.toc.indent),
)[
  #if value.number != none {
    grid(
      columns: (auto, auto, 1fr, auto),
      column-gutter: theme.components.toc.section-number-gap,
      align: (left + horizon, left + horizon, left + horizon, right + horizon),
      text(font: theme.fonts.sans, size: theme.type-scale.normal, weight: "medium", fill: theme.colors.accent)[#value.number],
      text(font: theme.fonts.songti, size: theme.type-scale.normal, fill: theme.colors.ink)[#value.title],
      leader,
      page-text(page),
    )
  } else {
    grid(
      columns: (auto, 1fr, auto),
      column-gutter: theme.components.toc.section-leader-gap,
      align: (left + horizon, left + horizon, right + horizon),
      text(font: theme.fonts.songti, size: theme.type-scale.normal, weight: "medium", fill: theme.colors.accent)[#value.title],
      leader,
      page-text(page),
    )
  }
]

#let contents() = {
  chapter(theme.labels.contents, number: none, toc: false, background: none, matter: "front")

  context {
    let entries = query(<outline-entry>).filter(e => e.value.toc)
    let leader = line(
      length: 100%,
      stroke: (
        paint: theme.colors.accent.transparentize(theme.transparency.leader),
        thickness: theme.line-widths.hair,
        dash: "dotted",
      ),
    )
    let last-matter = none

    for entry in entries {
      let value = entry.value
      let matter = value.matter
      let page = if matter == "back" { none } else { folio(entry.location()) }

      // 前置/正文/后置切换：用“下一项完整的 above:”一次给出边界间隙，
      // 不叠加。该 above 取代下一项自身的 above（单一边界，靠 max 只取其一）。
      let matter-change = last-matter != none and matter != last-matter
      let above = if matter-change { rhythm.gap("matter", "change") } else { none }
      last-matter = matter

      if value.level == 0 {
        toc-part(value, above: above)
      } else if value.level == 1 {
        toc-chapter(value, page, above: above)
      } else {
        toc-section(value, page, leader, above: above)
      }
    }
  }
}
