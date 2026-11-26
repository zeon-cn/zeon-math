// ============================================================================
// structure.typ —— 篇、章与附录
//
// 篇是整页色底分隔；章是正文的起始单元。目录在 toc.typ。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ"
#import "numbering.typ": (
  part-counter, chapter-counter, appendix-counter,
  chapter-number, chapter-matter, chapter-kind, chapter-numbered,
  chapter-number-pattern, section-numbered,
  chapter-uid-counter,
  record-outline-entry, reset-chapter-counters,
  reset-figure-counters,
  mark-matter, break-to-odd-page,
)

// ── 篇 ────────────────────────────────────────────────────────────────────
#let part(
  title,
  number: theme.numbering.part,
  prefix: theme.labels.part-prefix,
  suffix: theme.labels.part-suffix,
) = {
  let numbered = number != none
  if numbered { part-counter.step() }

  // 篇页落在奇数页（右页），章页同样从奇数页开始。
  break-to-odd-page()
  mark-matter("main")

  context {
    let number-value = if numbered {
      [#prefix#part-counter.display(number)#suffix]
    } else {
      none
    }

    let number-text = if numbered {
      text(
        // “第 X 篇”整串都是中文，西文字体接不住。
        font: (theme.fonts.sans, theme.fonts.heiti),
        size: theme.components.part.number-size,
        weight: "semibold",
        tracking: theme.components.part.number-tracking,
        fill: theme.colors.number-on-accent,
      )[#number-value]
    } else {
      none
    }

    let number-cells = if numbered { (number-text,) } else { () }

    page(
      width: theme.page.width,
      height: theme.page.height,
      margin: 0mm,
      fill: theme.colors.accent,
      header: none,
      footer: none,
      numbering: none,
    )[
      #record-outline-entry(0, title, number: number-value, matter: "main", background: true)

      #align(center + horizon)[
        #grid(
          columns: (auto,),
          row-gutter: if numbered { theme.components.part.number-gap } else { 0pt },
          ..number-cells,
          block(
            inset: (bottom: theme.components.part.title-pad-bottom, x: theme.components.part.title-pad-x),
            stroke: (bottom: theme.components.part.rule-width + theme.colors.paper.transparentize(theme.components.part.rule-tint)),
          )[
            #text(
              font: theme.fonts.heiti,
              size: theme.type-scale.part,
              weight: "bold",
              tracking: theme.components.part.title-tracking,
              fill: theme.colors.paper,
            )[#title]
          ],
        )
      ]
    ]
  }
}

#let appendices() = part(theme.labels.appendix-prefix, number: none)

// ── 章 ────────────────────────────────────────────────────────────────────
#let chapter(
  title,
  number: (
    number: theme.numbering.chapter,
    prefix: theme.labels.chapter-prefix,
    suffix: theme.labels.chapter-suffix,
  ),
  counter: chapter-counter,
  background: true,
  toc: true,
  matter: "main",
  kind: "main",
  break-odd: true,
  new-page: true,
) = {
  let numbered = number != none
  let has-band = background == true
  if numbered { counter.step() }
  // 每个章（含无编号的前置/后置章）都拿一个唯一 uid，答案区按它分组，
  // 不再用“第几章”的裸数字作身份。
  chapter-uid-counter.step()

  // 分页放在 context 之外：空页插入只依赖 here() 的页码，不再嵌套在
  // 计数器 context 里，避免排版在两次迭代之间来回摆动。
  if new-page {
    if break-odd { break-to-odd-page() } else { pagebreak(weak: true) }
  }
  // 第一个前置/正文章节自动标记页码分段，作者无需手动调用。
  if matter != none { mark-matter(matter) }

  context {
    let index = if numbered { counter.get().first() } else { none }
    let badge = if numbered { numbering(number.number, index) } else { none }
    let number-text = if numbered {
      [#number.prefix#numbering(number.number, index)#number.suffix]
    } else {
      none
    }

    chapter-number.update(if numbered { badge } else { "" })
    chapter-matter.update(matter)
    chapter-kind.update(kind)
    chapter-numbered.update(numbered)
    chapter-number-pattern.update(if numbered { number.number } else { "" })
    reset-chapter-counters()
    section-numbered.update(0)
    reset-figure-counters()

    record-outline-entry(1, title, number: badge, matter: matter, toc: toc, background: has-band)

    if has-band {
      let outer = calc.max(theme.page.margin.inside, theme.page.margin.outside)
      let number-cells = if numbered {
        (
          block(inset: (left: theme.components.chapter.number-shift))[
            #text(
              font: (theme.fonts.sans, theme.fonts.heiti),
              size: theme.type-scale.subhead,
              weight: "semibold",
              fill: theme.colors.number-on-accent,
            )[#number-text]
          ],
        )
      } else {
        ()
      }
      block(
        width: 100%,
        fill: theme.colors.accent,
        inset: (top: theme.components.chapter.band-pad-top, bottom: theme.components.chapter.band-pad-bottom),
        outset: (left: outer, right: outer, top: theme.page.margin.top),
        below: rhythm.after("chapter"),
      )[
        #grid(
          columns: (auto,),
          row-gutter: if numbered { theme.components.chapter.number-gap } else { 0pt },
          ..number-cells,
          block(inset: (bottom: theme.components.chapter.title-pad-bottom))[
            #text(
              font: theme.fonts.heiti,
              size: theme.type-scale.chapter,
              weight: "bold",
              tracking: theme.components.chapter.title-tracking,
              fill: theme.colors.paper,
            )[#title]
          ],
        )
      ]
    } else {
      // 无底色章：编号用主色。带编号的章通常走上面的色带分支；这里用 grid
      // 的 row-gutter 分隔编号与标题，不额外叠加 v()。
      block(
        width: 100%,
        above: 0pt,
        below: rhythm.after("chapter"),
        breakable: false,
      )[
        #grid(
          columns: (auto,),
          row-gutter: if numbered { theme.components.chapter.number-gap } else { 0pt },
          ..(if numbered {
            (
              block(inset: (left: theme.components.chapter.number-shift))[
                #text(
                  font: (theme.fonts.sans, theme.fonts.heiti),
                  size: theme.type-scale.subhead,
                  weight: "semibold",
                  fill: theme.colors.number-on-paper,
                )[#number-text]
              ],
            )
          } else {
            ()
          }),
          text(
            font: theme.fonts.heiti,
            size: theme.type-scale.chapter,
            weight: "bold",
            tracking: theme.components.chapter.title-tracking,
            fill: theme.colors.accent,
          )[#title],
        )
      ]
    }
  }
}

// 前置/后置章节与正文导言共用 chapter 的版式，只用 matter 区分页码分段与目录分组。
// 序言（foreword，他人作序）与前言（preface，作者自述）版式相同，可各写一篇。
#let foreword(title) = chapter(title, number: none, background: false, matter: "front")
#let preface(title) = foreword(title)
#let introduction(title) = chapter(title, number: none, matter: "main")
#let afterword(title) = chapter(title, number: none, background: false, matter: "back")

#let appendix(title) = {
  chapter(
    title,
    number: (prefix: theme.labels.appendix-prefix, number: theme.numbering.appendix, suffix: ""),
    counter: appendix-counter,
    kind: "appendix",
    background: true,
    break-odd: true,
    new-page: true,
  )
}
