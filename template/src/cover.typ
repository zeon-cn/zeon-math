// ============================================================================
// cover.typ —— 封面与扉页
//
// 封面：渐变底色、正弦波底纹、左对齐的书名层级。
// 扉页：同一组信息的克制版本，白底、居中、字号更小。
//
// 著者与出版社都按列表读取：同一角色的著者合并成一行，不同角色分行；
// 出版社可以是文字、艺术字（自定义字体）或 logo。
//
// 两类数据，分界很清楚：
//
//   · 横向度量（字距 tracking、水平间隙 gap、光学对齐 optical、版心距离 margin）
//     来自 config.toml 的 [components.cover]，全部是“字号倍数”。每个函数拿到
//     自己的 size 之后才相乘——这是刻意的：em 会绑定到读取点的环境字号，而封面
//     各行的字号是 56/20/12pt，环境字号却是正文的 10.5pt。旧版把 em 写死在
//     模块里，结果所有间隙都比配置值小 12.5%，4pt 的光学修正也同时套给了
//     20pt 与 12pt 两种字号。倍数 + 就地相乘，这类错误在结构上不可能再发生。
//
//   · 纵向位置、字号与波形/渐变美术数据由参考稿逐像素拟合而来，是固定版式，
//     留在本模块（design / art），不进入 config.toml。
// ============================================================================

#import "theme.typ": theme

// ── 封面固定版式（私有，不在 config.toml）──────────────────────────────────
#let pt(v) = v * 1pt
#let mm(v) = v * 1mm
#let pct(v) = v * 1%

// 横向度量：配置原样读出，乘字号的事在下面各函数里做。
#let metrics = theme.components.cover

#let design = (
  position: (
    series-y: mm(25),
    edition-ratio: 0.252,
    title-ratio: 0.317,
    subtitle-ratio: 0.43,
    author-ratio: 0.522,
    author-ratio-compact: 0.455,
  ),
  type: (
    series-size: pt(12),
    edition-size: pt(12),
    title-size: pt(56),
    subtitle-size: pt(20),
    author-size: pt(12),
    publisher-size: pt(12),
    volume-scale: 1.15,
    volume-baseline: pt(1.75),
    // 印刷物不用半透明字：卷次与副标题的“浅色”直接给实色（原 alpha 0.42 / 0.88 的叠底结果）。
    volume-color: rgb("#749ca1"),
    subtitle-color: rgb("#dee7e8"),
  ),
  decoration: (
    series-bar-width: pt(3),
    series-bar-height: mm(5),
    series-bar-tint: pct(60),
    series-line-length: mm(36),
    series-line-width: pt(1),
    series-line-tint: pct(60),
    edition-pad-y: 0.45,          // 版次胶囊上下内边距（字号倍数）
    edition-tint: pct(84),
    author-row-gap: 1.3,          // 著者行距（字号倍数）
    author-role-color: rgb("#a9c1c4"),
    publisher-gap: 1.1,           // 出版社行距（字号倍数）
    publisher-color: rgb("#e3eaeb"),
  ),
  titlepage: (
    series-y: mm(30),
    edition-y: mm(46),
    title-y: mm(58),
    subtitle-y: mm(80),
    author-y: mm(100.5),
    publisher-y: mm(24),
    title-size: pt(40),
    author-row-gap: 1.1,
    publisher-gap: 0.9,
  ),
)

// ── 封面美术数据（私有，不在 config.toml）──────────────────────────────────
// 44 条波纹 + 径向渐变，共 20 个常数。这些是设计稿的拟合结果，不得重新拟合、
// 取整、换单位或“顺手归一化”：
//   · wave-* 除 wave-stroke(pt) / wave-tint(%) 外均为页高/页宽的无名比例；
//   · gradient-*-x/y 是页宽/页高比例（%），radius/lighten/darken 是 %；
//   · pt / % 的换算在这里一次完成。
#let art = (
  wave-count: 44,
  wave-samples: 170,
  wave-top: 0.6435,
  wave-step: 0.0071,
  wave-spacing-amp: 0.0023,
  wave-spacing-period: 2.1,
  wave-amplitude: 0.0072,
  wave-growth: 0.0004,
  wave-phase0: 0.52,
  wave-phase: 0.295,
  wave-harmonic2: 0.15,
  wave-harmonic3: 0.05,
  wave-stroke: 0.2pt,
  wave-tint: 60%,
  gradient-center-x: 86%,
  gradient-center-y: 26%,
  gradient-radius: 135%,
  gradient-lighten: 9%,
  gradient-base-darken: 3%,
  gradient-darken: 17%,
)

#let present(value) = value != none and value != "" and value != []

// [book] 的著者与出版者都是数组，结构由 theme 的配置校验保证。
#let meta-fields = (
  series: theme.book.series,
  edition: theme.book.edition,
  title: theme.book.title,
  volume: theme.book.volume,
  subtitle: theme.book.subtitle,
  authors: theme.book.authors,
  publishers: theme.book.publishers,
)

// 按角色分组，并保持角色首次出现的顺序。
#let author-groups = {
  let groups = ()
  for author in meta-fields.authors {
    let role = author.at("role", default: "")
    let index = none
    for (i, group) in groups.enumerate() {
      if group.role == role { index = i }
    }

    if index == none {
      groups += ((role: role, names: (author.name,)),)
    } else {
      let group = groups.at(index)
      groups = (
        groups.slice(0, index)
          + ((..group, names: group.names + (author.name,)),)
          + groups.slice(index + 1)
      )
    }
  }
  groups
}

// ── 封面图形 ──────────────────────────────────────────────────────────────
#let cover-gradient() = {
  let base = theme.colors.accent.darken(art.gradient-base-darken)
  gradient.radial(
    center: (art.gradient-center-x, art.gradient-center-y),
    radius: art.gradient-radius,
    base.lighten(art.gradient-lighten),
    base,
    base.darken(art.gradient-darken),
  )
}

// 用 Catmull–Rom 把采样点连成平滑曲线：折线在低频大振幅下会露出棱角。
#let smooth-curve(points, stroke) = {
  let n = points.len()
  curve(
    stroke: stroke,
    curve.move(points.at(0)),
    ..range(1, n).map(i => {
      let p0 = points.at(calc.max(i - 2, 0))
      let p1 = points.at(i - 1)
      let p2 = points.at(i)
      let p3 = points.at(calc.min(i + 1, n - 1))
      let c1 = (
        p1.at(0) + (p2.at(0) - p0.at(0)) / 6,
        p1.at(1) + (p2.at(1) - p0.at(1)) / 6,
      )
      let c2 = (
        p2.at(0) - (p3.at(0) - p1.at(0)) / 6,
        p2.at(1) - (p3.at(1) - p1.at(1)) / 6,
      )
      curve.cubic(c1, c2, p2)
    }),
  )
}

#let cover-art() = {
  let width = theme.page.width
  let height = theme.page.height

  place(top + left, box(width: width, height: height)[
    #for j in range(art.wave-count) {
      let base = (
        height * art.wave-top
          + height * art.wave-step * j
          + height * art.wave-spacing-amp
            * calc.sin(2 * calc.pi * art.wave-spacing-period * j / art.wave-count + 1)
      )
      let amplitude = height * (art.wave-amplitude + art.wave-growth * j)
      let phase = art.wave-phase0 + art.wave-phase * j
      let points = range(art.wave-samples + 1).map(i => {
        let s = i / art.wave-samples
        let t = 2 * calc.pi * s + phase
        let y = (
          base
            + amplitude * calc.sin(t)
            + amplitude * art.wave-harmonic2 * calc.sin(2 * t)
            + amplitude * art.wave-harmonic3 * calc.sin(3 * t)
        )
        (width * s, y)
      })
      place(top + left, smooth-curve(
        points,
        art.wave-stroke + theme.colors.paper.transparentize(art.wave-tint),
      ))
    }
  ])
}

// ── 信息块 ────────────────────────────────────────────────────────────────
// 每个信息块都拿到所在页的横向度量表 m（封面 metrics / 扉页 metrics.titlepage）
// 和自己的 size，在函数内部做 size × 倍数。这样调用点不可能用错字号，覆盖表
// （扉页）也能对同一个块生效。
#let series-block(f, size, m, fill, bar-tint, line-tint) = grid(
  columns: (
    design.decoration.series-bar-width,
    auto,
    design.decoration.series-line-length,
  ),
  column-gutter: size * m.gap.series-bar,
  align: (left + horizon, left + horizon, left + horizon),
  rect(
    width: design.decoration.series-bar-width,
    height: design.decoration.series-bar-height,
    fill: fill.transparentize(bar-tint),
  ),
  text(
    font: theme.fonts.heiti,
    size: size,
    weight: "medium",
    tracking: size * m.tracking.series,
    fill: fill,
  )[#f.series],
  line(
    length: design.decoration.series-line-length,
    stroke: design.decoration.series-line-width
      + fill.transparentize(line-tint),
  ),
)

#let cover-title(f, size, m, fill, volume-color) = {
  let title = text(
    font: theme.fonts.heiti,
    size: size,
    weight: "bold",
    tracking: size * m.tracking.title,
    fill: fill,
  )[#f.title]

  if not present(f.volume) { return title }

  let volume-size = size * design.type.volume-scale

  grid(
    columns: (auto, auto),
    column-gutter: size * m.gap.title-volume,
    align: (left + horizon, left + horizon),
    title,
    text(
      // 卷次可能是“上/中/下”这样的中文，西文字体接不住。
      font: (theme.fonts.sans, theme.fonts.heiti),
      size: volume-size,
      weight: "bold",
      tracking: volume-size * m.tracking.volume,
      baseline: design.type.volume-baseline,
      fill: volume-color,
    )[#f.volume],
  )
}

#let author-block(font, size, m, fill, role-fill, row-gap) = {
  if author-groups.len() == 0 { return none }

  let name-row(names) = {
    let row = []
    for (i, name) in names.enumerate() {
      if i > 0 { row += h(size * m.gap.author-name) }
      row += text(
        font: font,
        size: size,
        tracking: size * m.tracking.author,
        fill: fill,
      )[#name]
    }
    row
  }

  let rows = author-groups.map(group => grid(
    columns: (auto, auto),
    column-gutter: size * m.gap.author-role,
    align: (left + horizon, left + horizon),
    name-row(group.names),
    if group.role != "" {
      text(
        font: font,
        size: size,
        tracking: size * m.tracking.role,
        fill: role-fill,
      )[#group.role]
    } else {
      []
    },
  ))

  stack(dir: ttb, spacing: size * row-gap, ..rows)
}

#let publisher-block(font, size, m, fill, row-gap) = {
  if meta-fields.publishers.len() == 0 { return none }

  let rows = meta-fields.publishers.map(publisher => {
    let logo = publisher.at("logo", default: "")
    if logo != "" {
      // 1.8 是设计稿中 logo 高度相对字号的比例，config 无对应令牌。
      box(height: size * 1.8, image(logo, height: size * 1.8))
    } else {
      let publisher-size = publisher.at("size", default: size)
      text(
        font: publisher.at("font", default: font),
        size: publisher-size,
        fill: fill,
        tracking: publisher-size * m.tracking.publisher,
      )[#publisher.name]
    }
  })

  stack(dir: ttb, spacing: size * row-gap, ..rows)
}

// ── 封面 ──────────────────────────────────────────────────────────────────
#let cover() = {
  let f = meta-fields
  let page-height = theme.page.height
  let margin = metrics.margin
  let edition-y = page-height * design.position.edition-ratio
  let title-y = page-height * design.position.title-ratio
  let subtitle-y = page-height * design.position.subtitle-ratio
  let author-ratio = if present(f.subtitle) {
    design.position.author-ratio
  } else {
    design.position.author-ratio-compact
  }
  let author-y = page-height * author-ratio

  page(
    width: theme.page.width,
    height: page-height,
    margin: 0mm,
    fill: cover-gradient(),
    header: none,
    footer: none,
    numbering: none,
  )[
    #cover-art()

    #if present(f.series) [
      #place(top + left, dx: margin,
        dy: design.position.series-y,
        series-block(
          f,
          design.type.series-size,
          metrics,
          theme.colors.paper,
          design.decoration.series-bar-tint,
          design.decoration.series-line-tint,
        ))
    ]

    #if present(f.edition) [
      #place(top + left, dx: margin, dy: edition-y, box(
        radius: theme.components.radius,
        fill: theme.colors.paper.transparentize(design.decoration.edition-tint),
        inset: (
          x: design.type.edition-size * metrics.gap.edition-pad,
          y: design.type.edition-size * design.decoration.edition-pad-y,
        ),
      )[
        #text(
          font: theme.fonts.heiti,
          size: design.type.edition-size,
          tracking: design.type.edition-size * metrics.tracking.edition,
          fill: theme.colors.paper,
        )[#f.edition]
      ])
    ]

    #place(top + left,
      dx: margin + design.type.title-size * metrics.optical.title,
      dy: title-y,
      cover-title(
        f,
        design.type.title-size,
        metrics,
        theme.colors.paper,
        design.type.volume-color,
      ))

    #if present(f.subtitle) [
      #place(top + left,
        dx: margin + design.type.subtitle-size * metrics.optical.subtitle,
        dy: subtitle-y, text(
        font: theme.fonts.songti,
        weight: "bold",
        size: design.type.subtitle-size,
        tracking: design.type.subtitle-size * metrics.tracking.subtitle,
        // 实色（原 12% 透明度叠在封面渐变上的结果）。
        fill: design.type.subtitle-color,
      )[#f.subtitle])
    ]

    #let authors = author-block(
      theme.fonts.heiti,
      design.type.author-size,
      metrics,
      theme.colors.paper,
      design.decoration.author-role-color,
      design.decoration.author-row-gap,
    )
    #if authors != none [
      #place(top + left,
        dx: margin + design.type.author-size * metrics.optical.author,
        dy: author-y, authors)
    ]

    #let publishers = publisher-block(
      theme.fonts.heiti,
      design.type.publisher-size,
      metrics,
      design.decoration.publisher-color,
      design.decoration.publisher-gap,
    )
    #if publishers != none [
      #place(bottom + left,
        dx: margin + design.type.publisher-size * metrics.optical.publisher,
        dy: -margin, publishers)
    ]
  ]

  // 封面之后固定跟一张空白页，使扉页自然地落在奇数页（右页）。
  page(
    width: theme.page.width,
    height: theme.page.height,
    margin: 0mm,
    fill: white,
    header: none,
    footer: none,
    numbering: none,
  )[]
}

// ── 扉页 ──────────────────────────────────────────────────────────────────
// 与封面共用 [components.cover] 的度量，只在需要的地方覆盖（theme 里已经合并）。
#let titlepage() = {
  let f = meta-fields
  let tp = metrics.titlepage

  page(
    width: theme.page.width,
    height: theme.page.height,
    margin: 0mm,
    // 扉页保持纯白，不用 theme.colors.paper（与封面/正文底色刻意不同）。
    fill: white,
    header: none,
    footer: none,
    numbering: none,
  )[
    #if present(f.series) [
      #place(top + center, dy: design.titlepage.series-y, text(
        font: theme.fonts.songti,
        size: design.type.series-size,
        tracking: design.type.series-size * tp.tracking.series,
        fill: theme.colors.ink,
      )[#f.series])
    ]

    #if present(f.edition) [
      #place(top + center, dy: design.titlepage.edition-y, text(
        font: theme.fonts.songti,
        size: design.type.edition-size,
        tracking: design.type.edition-size * tp.tracking.edition,
        fill: theme.colors.ink,
      )[#f.edition])
    ]

    // 居中排版：光学修正是“整组横移”，补偿行内首末字面边距的不对称
    // （西文数字的左右字面边距比汉字宽得多，会把整组带偏）。
    #place(top + center,
      dx: design.titlepage.title-size * tp.optical.title,
      dy: design.titlepage.title-y,
      cover-title(
        f,
        design.titlepage.title-size,
        tp,
        theme.colors.ink,
        theme.colors.ink,
      ))

    #if present(f.subtitle) [
      #place(top + center, dy: design.titlepage.subtitle-y, text(
        font: theme.fonts.songti,
        weight: "bold",
        size: design.type.subtitle-size,
        tracking: design.type.subtitle-size * tp.tracking.subtitle,
        fill: theme.colors.ink,
      )[#f.subtitle])
    ]

    #let authors = author-block(
      theme.fonts.songti,
      design.type.author-size,
      tp,
      theme.colors.ink,
      theme.colors.ink,
      design.titlepage.author-row-gap,
    )
    #if authors != none [
      #place(top + center, dy: design.titlepage.author-y, authors)
    ]

    #let publishers = publisher-block(
      theme.fonts.songti,
      design.type.publisher-size,
      tp,
      theme.colors.ink,
      design.titlepage.publisher-gap,
    )
    #if publishers != none [
      #place(bottom + center, dy: -design.titlepage.publisher-y, publishers)
    ]
  ]
}
