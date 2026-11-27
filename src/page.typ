// ============================================================================
// page.typ —— 页面设置与书眉
//
// 页面只负责版心、底色、页眉与页码的绘制；分页与分区由结构组件调用
// numbering.typ 的 break/mark 完成。
// ============================================================================

#import "theme.typ": theme
#import "numbering.typ": folio

// ── 书眉 ──────────────────────────────────────────────────────────────────
// 偶数页跟章，奇数页跟节；章首页由色带承担页眉，不再单独绘制。
// 由 pagebreak(to: "odd") 自动补出的空页上没有任何正文元素，据此判断空页
// 并隐藏页眉——这个选择器集合是分页不动点的一部分，改动会影响页数与目录页码。
#let content-selectors = (
  selector(par)
    .or(selector(heading))
    .or(selector(figure))
    .or(selector(raw))
    .or(selector(enum))
    .or(selector(list))
    .or(selector(table))
    .or(selector(math.equation))
    .or(selector(quote))
)

#let running-head = context {
  let page = here().page()
  let odd = calc.odd(page)

  let entries = query(<outline-entry>)
  // 空白页由 pagebreak(to: "odd") 自动补出，没有正文元素，也没有结构登记。
  // 节标题渲染成块而不是 heading，所以“只有节标题的页面”不能只看正文元素，
  // 否则会被误判为空白页，连页码一起丢掉。
  let blank = query(content-selectors).all(e => e.location().page() != page)
  let structural = entries.all(e => e.location().page() != page)
  if blank and structural { return }

  let chapter = entries
    .filter(e => e.value.level == 1 and e.location().page() <= page)
    .last(default: none)

  // 当前节只能从当前章开始算，不能把上一章的节带进附录。
  let chapter-page = if chapter == none { 0 } else { chapter.location().page() }
  let sections = entries.filter(e =>
    e.value.level == 2
      and chapter-page <= e.location().page()
      and e.location().page() <= page
  )
  let latest-section = sections.last(default: none)
  // 只有编号节的起始页隐藏标题（节号与标题就在正文里）；无编号节没有可显示的
  // 节号，应回退到章名，否则奇数页会只剩页码。
  let section-here = sections.any(e => e.location().page() == page and e.value.number != none)

  if chapter != none and chapter.location().page() == page and chapter.value.background {
    return
  }

  let entry-title(entry) = {
    let number = entry.value.number
    if number == none {
      entry.value.title
    } else {
      [#number #h(theme.components.header.number-gap) #entry.value.title]
    }
  }

  let head = none
  if chapter != none and chapter.location().page() != page {
    if odd {
      // 奇数页跟节：显示当前章内最近的“编号节”。本节起始页只留页码（标题
      // 就在正文里）；章末的小结/复习题（running: false）所在页及其后不显示
      // 节信息；无编号节（如“写作检查清单”）回退到章名。
      if not section-here {
        if latest-section != none and latest-section.value.at("running") == false {
          head = none
        } else if latest-section != none and latest-section.value.number != none {
          head = entry-title(latest-section)
        } else {
          head = entry-title(chapter)
        }
      }
    } else {
      head = entry-title(chapter)
    }
  }

  let folio-number = folio(here())
  let folio-text = if folio-number == none {
    none
  } else {
    text(
      font: theme.fonts.sans,
      size: theme.components.header.folio-size,
      weight: "semibold",
      fill: theme.colors.paper,
    )[#folio-number]
  }

  let head-text = if head == none {
    none
  } else {
    text(
      // 章/节标题是中文：西文字体只覆盖 Latin，必须显式接上中文字体，
      // 否则 Typst 会全局回退（按族名最短挑字体，落到无关的 MiSans）。
      font: (theme.fonts.sans, theme.fonts.heiti),
      size: theme.components.header.size,
      weight: "medium",
      fill: theme.colors.paper,
      tracking: theme.components.header.tracking,
    )[#head]
  }

  let divider = box(
    width: theme.components.header.divider-width,
    height: theme.components.header.divider-height,
    fill: theme.colors.paper.transparentize(theme.components.header.divider-tint),
  )

  // 整幅主色带，左右各出血，盖住页面上边距。空白页没有页码与标题，不绘色带。
  if head-text != none or folio-text != none {
    place(
      top + left,
      dx: -(theme.page.margin.inside + theme.components.header.bleed),
      rect(
        width: theme.page.width + 2 * theme.components.header.bleed,
        height: theme.components.header.height,
        fill: theme.colors.accent,
      ),
    )
  }

  let center-y(content) = (theme.components.header.height - measure(content).height) / 2
  let head-y = if head-text == none { 0pt } else { center-y(head-text) }
  let folio-y = if folio-text == none { 0pt } else { center-y(folio-text) }
  let divider-y = (theme.components.header.height - theme.components.header.divider-height) / 2
  let folio-width = if folio-text == none { 0pt } else { measure(folio-text).width }

  if odd {
    if head-text != none {
      place(top + right, dx: -theme.components.header.gap, dy: head-y, head-text)
      place(top + left, dx: theme.page.text-width, dy: divider-y, divider)
    }
    if folio-text != none {
      place(top + left, dx: theme.page.text-width + theme.components.header.gap, dy: folio-y, folio-text)
    }
  } else {
    if head-text != none {
      place(top + left, dx: theme.components.header.gap, dy: head-y, head-text)
      place(top + left, dx: 0pt, dy: divider-y, divider)
    }
    if folio-text != none {
      place(top + left, dx: -(theme.components.header.gap + folio-width), dy: folio-y, folio-text)
    }
  }
}

// ── 页面与正文 ────────────────────────────────────────────────────────────
#let page-rules(body) = {
  set page(
    width: theme.page.width,
    height: theme.page.height,
    margin: (
      inside: theme.page.margin.inside,
      outside: theme.page.margin.outside,
      top: theme.page.margin.top,
      bottom: theme.page.margin.bottom,
    ),
    fill: theme.colors.paper,
    header: running-head,
    footer: none,
    numbering: none,
  )

  set par(
    leading: theme.text.leading,
    spacing: theme.text.spacing,
    first-line-indent: (amount: theme.text.indent, all: true),
    justify: theme.text.justify,
  )
  set text(font: theme.fonts.songti, size: theme.text.size)

  body
}
