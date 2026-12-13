// ============================================================================
// theme.typ —— 唯一的换算层
//
//   1. 读入 config.default.toml 与 config.toml 并深合并；
//   2. 用 check() 校验“缺键 / 多余键”，缺了就报可读错误；
//   3. 把裸数字显式换算成 Typst 的 length / color / ratio；
//   4. 派生量只算一次（leading = line-gap × size 等）。
//
// 约定：theme 字典的顶层分组与 config.toml 的段落同名（kebab-case）。
// 组件代码只读 theme.<group>.<key>，不再出现单位换算。
// [rhythm] 的值也在这一层换算成 em 长度，rhythm.typ 只读 theme.rhythm。
// ============================================================================

// ── 配置：模板默认值 + 本书差异 ────────────────────────────────────────────
// config.default.toml 是模板默认配置（随模板发布，只读参考）；config.toml 是
// 本书配置，只写要覆盖的键。theme 把后者深合并到前者之上：字典逐层合并，
// 数组与标量整体替换。默认值只有一份，多本书各自只维护自己的差异。
#let deep-merge(base, over) = {
  let out = (:)
  for (key, value) in base {
    out.insert(key, value)
  }
  for (key, value) in over {
    let merged = value
    if key in out and type(out.at(key)) == dictionary and type(value) == dictionary {
      merged = deep-merge(out.at(key), value)
    }
    out.insert(key, merged)
  }
  out
}

#let conf = deep-merge(
  toml("../config.default.toml"),
  toml("../config.toml"),
)

// ── 单位换算（每个值一眼看出单位）──────────────────────────────────────────
#let pt(v) = v * 1pt
#let mm(v) = v * 1mm
#let em(v) = v * 1em
#let pct(v) = v * 1%
#let hex(v) = rgb(v)

// ── 校验：缺键 / 多余键都报可读错误 ────────────────────────────────────────
#let check(section, table, known) = {
  let actual = table.keys()
  let unknown = actual.filter(k => k not in known)
  if unknown.len() > 0 {
    panic(
      "theme: unknown key(s) in [" + section + "]: " + unknown.sorted().join(", ")
        + ". Allowed: " + known.sorted().join(", "),
    )
  }
  let missing = known.filter(k => k not in table)
  if missing.len() > 0 {
    panic(
      "theme: missing key(s) in [" + section + "]: " + missing.sorted().join(", "),
    )
  }
}

// 覆盖表（目前只有扉页）只写差异项：未知键报错，缺键合法——缺的项继承封面。
#let check-override(section, table, known) = {
  let unknown = table.keys().filter(k => k not in known)
  if unknown.len() > 0 {
    panic(
      "theme: unknown key(s) in [" + section + "]: " + unknown.sorted().join(", ")
        + ". Allowed: " + known.sorted().join(", "),
    )
  }
}

// ── 顶层段落校验 ────────────────────────────────────────────────────────────
#check("", conf, (
  "book", "page", "text", "type-scale", "line-widths",
  "transparency", "fonts", "colors", "labels", "numbering",
  "citation", "rhythm", "components",
))

#check("book", conf.book, (
  "series", "title", "subtitle", "volume", "edition", "authors", "publishers",
))

#check("page", conf.page, ("width", "height", "margin"))
#check("page.margin", conf.page.margin, ("inside", "outside", "top", "bottom"))
#check("text", conf.text, ("size", "line-gap", "paragraph-gap", "indent", "justify"))
#check("type-scale", conf.type-scale, (
  "fine", "small", "normal", "subhead", "section", "chapter", "part",
))
#check("line-widths", conf.line-widths, ("hair", "rule"))
#check("transparency", conf.transparency, ("table", "mark", "leader", "faint"))
#check("fonts", conf.fonts, ("songti", "serif", "heiti", "sans", "math", "mono"))
#check("colors", conf.colors, (
  "paper", "ink", "muted", "accent", "definition", "theorem", "axiom",
  "lemma", "proposition", "corollary", "example", "process", "note", "tip",
  "caution", "practice", "number-on-accent", "number-on-paper",
))
#check("labels", conf.labels, (
  "part-prefix", "part-suffix", "chapter-prefix", "chapter-suffix",
  "appendix-prefix", "definition", "axiom", "theorem", "proposition", "lemma",
  "corollary", "example", "approach", "solution", "proof", "note",
  "tip", "caution", "practice", "chapter-summary", "review-questions",
  "exercises", "figure", "table", "code", "contents", "bibliography",
))
#check("numbering", conf.numbering, (
  "part", "chapter", "appendix", "section", "subsection",
  "appendix-section", "appendix-subsection",
  "question", "sub-question", "choice",
))
#check("citation", conf.citation, ("style", "locator", "full"))

#let c = conf.components
#check("components", c, (
  "radius", "cover", "list", "table", "figure", "footnote", "bibliography",
  "inline", "raw", "math", "header", "hanging-heading", "part", "chapter", "toc",
  "section", "subsection", "callout", "statement", "process", "practice",
  "question", "choice", "code", "answer",
))

// ── 组件子段校验 ────────────────────────────────────────────────────────────
#check("components.list", c.list, ("indent", "body-indent", "mark-size", "mark-baseline"))
#check("components.table", c.table, ("inset-x", "inset-y", "leading", "spacing"))
#check("components.figure", c.figure, ("caption-gap", "caption-leading", "caption-number-gap"))
#check("components.footnote", c.footnote, (
  "clearance", "rule-length", "rule-tint", "rule-gap", "entry-gap",
  "entry-leading", "entry-spacing", "number-gap", "number-column", "number-size",
))
if c.footnote.clearance < 0 {
  panic(
    "theme: [components.footnote] clearance (" + str(c.footnote.clearance)
      + ") must not be negative",
  )
}
#check("components.bibliography", c.bibliography, (
  "size", "leading", "entry-spacing", "number-column", "number-gap", "inset-x",
))
if c.bibliography.entry-spacing <= c.bibliography.leading {
  panic(
    "theme: [components.bibliography] entry-spacing (" + str(c.bibliography.entry-spacing)
      + ") must be greater than leading (" + str(c.bibliography.leading) + ")",
  )
}
#check("components.inline", c.inline, ("highlight-pad",))
#check("components.raw", c.raw, ("size", "padding"))
#check("components.math", c.math, (
  "inline-size", "display-size", "dmath-size", "sup-size", "sup-baseline",
))
#check("components.header", c.header, (
  "height", "bleed", "gap", "size", "folio-size", "divider-width",
  "divider-height", "tracking", "divider-tint", "number-gap",
))
#check("components.hanging-heading", c.at("hanging-heading"), ("gap",))
#check("components.part", c.part, (
  "number-size", "number-tracking", "title-tracking", "rule-width", "rule-tint",
  "title-pad-x", "title-pad-bottom", "number-gap",
))
#check("components.chapter", c.chapter, (
  "title-tracking", "band-pad-top", "band-pad-bottom", "number-gap",
  "title-pad-bottom", "number-shift",
))
#check("components.toc", c.toc, (
  "indent", "badge", "page-size", "page-size-plain", "part-number-gap",
  "part-tracking-pt", "chapter-number-gutter-em", "chapter-number-trim-pt",
  "section-number-gap", "section-leader-gap", "page-gap",
))
#check("components.section", c.section, (
  "number-size", "number-baseline", "number-shift", "rule-width",
  "rule-light-width", "rule-tint", "rule-inset-y", "rule-pad-x", "bar-width",
  "bar-outset-left", "bar-inset-y",
))
#check("components.subsection", c.subsection, (
  "number-size", "number-shift", "marker-scale-x", "marker-scale-y",
  "marker-size", "marker-baseline",
))
#check("components.callout", c.callout, (
  "fill-tint", "stroke-width", "stroke-tint", "pad-x", "pad-y", "label-gap",
  "body-leading", "body-spacing",
))
#check("components.statement", c.statement, (
  "fill-tint", "stroke-width", "label-pad-x", "label-pad-y", "tab-gap",
  "title-lighten", "title-darken", "body-leading", "body-spacing", "pad-x",
  "pad-y", "inner-gap", "label-inset",
))
#check("components.process", c.process, (
  "fill-tint", "bar-width", "pad-x", "pad-y", "pad-y-compact", "label-gap",
  "body-leading", "body-spacing", "body-size", "qed-size",
))
#check("components.practice", c.practice, (
  "item-spacing", "fill-tint", "stroke-width", "header-pad-x", "header-pad-y", "header-gap",
  "body-pad-x", "body-pad-bottom", "body-top-trim", "body-leading",
  "body-spacing",
))
#check("components.question", c.question, (
  "item-spacing", "indent", "number-gap", "sub-marker-column", "sub-gap",
  "sub-list-gap", "sub-item-gap",
))
#check("components.choice", c.choice, ("above", "gap", "leading", "marker-gap"))
#check("components.code", c.code, (
  "min-digits", "size", "gutter-gap", "pad-left", "pad-right", "pad-top",
  "pad-top-lang", "pad-bottom", "line-height-of-size", "fill-tint",
  "border-tint", "border-width", "lang-offset-x", "lang-offset-y",
))
#check("components.answer", c.answer, (
  "number-column", "part-column", "gap", "row-gap", "chapter-size",
  "heading-bar", "heading-bar-outset", "heading-bar-inset",
))

// 封面/扉页的横向度量。这些值全是“字号倍数”，theme 不换算成长度：
// 只有 cover.typ 知道每一行的字号，乘法在那里做（详见 cover.typ 顶部注释）。
#let cover-track-keys = (
  "series", "edition", "title", "subtitle", "volume", "author", "role", "publisher",
)
#let cover-gap-keys = (
  "series-bar", "edition-pad", "title-volume", "author-name", "author-role",
)
#let cover-optical-keys = ("title", "subtitle", "author", "publisher")

#check("components.cover", c.cover, ("margin", "tracking", "gap", "optical", "titlepage"))
#check("components.cover.tracking", c.cover.tracking, cover-track-keys)
#check("components.cover.gap", c.cover.gap, cover-gap-keys)
#check("components.cover.optical", c.cover.optical, cover-optical-keys)
#check("components.cover.titlepage", c.cover.titlepage, ("tracking", "gap", "optical"))
#check-override(
  "components.cover.titlepage.tracking",
  c.cover.titlepage.tracking,
  cover-track-keys,
)
#check-override("components.cover.titlepage.gap", c.cover.titlepage.gap, cover-gap-keys)
#check-override(
  "components.cover.titlepage.optical",
  c.cover.titlepage.optical,
  cover-optical-keys,
)

// ── 派生量：只算一次 ────────────────────────────────────────────────────────
#let text-size = pt(conf.text.size)
#let text-leading = conf.text.line-gap * text-size
#let text-spacing = conf.text.paragraph-gap * text-size
#let text-indent = conf.text.indent * text-size

#let page-width = mm(conf.page.width)
#let page-height = mm(conf.page.height)
#let page-margin = (
  inside: mm(conf.page.margin.inside),
  outside: mm(conf.page.margin.outside),
  top: mm(conf.page.margin.top),
  bottom: mm(conf.page.margin.bottom),
)

#let code-size = em(c.code.size)
#let code-line-height = c.code.line-height-of-size * code-size

#let toc-gutter = em(c.toc.chapter-number-gutter-em) - pt(c.toc.chapter-number-trim-pt)

// ── [rhythm] 校验与换算（全部是 em；rhythm.typ 只读这里）──────────────────
#let rh = conf.rhythm
#check("rhythm", rh, ("before", "after", "sequence"))
#check("rhythm.before", rh.before, (
  "section", "subsection", "minor-heading", "panel", "figure",
  "toc-part", "toc-chapter", "toc-section",
))
#check("rhythm.after", rh.after, (
  "chapter", "section", "subsection", "minor-heading", "panel", "figure",
  "toc-part", "toc-chapter", "toc-section",
))
#check("rhythm.sequence", rh.sequence, (
  "start-chapter", "chapter-heading", "chapter-group", "chapter-item",
  "heading-group", "heading-item", "heading-chapter", "group-group",
  "group-item", "group-heading", "group-chapter", "item-item", "item-heading",
  "item-group", "item-chapter", "matter-change",
))


// ── theme 字典 ──────────────────────────────────────────────────────────────
#let theme = (
  book: conf.book,

  page: (
    width: page-width,
    height: page-height,
    margin: page-margin,
    text-width: page-width - page-margin.inside - page-margin.outside,
  ),

  text: (
    size: text-size,
    leading: text-leading,
    spacing: text-spacing,
    indent: text-indent,
    justify: conf.text.justify,
  ),

  type-scale: (
    fine: em(conf.type-scale.fine),
    small: em(conf.type-scale.small),
    normal: em(conf.type-scale.normal),
    subhead: em(conf.type-scale.subhead),
    section: em(conf.type-scale.section),
    chapter: em(conf.type-scale.chapter),
    part: em(conf.type-scale.part),
  ),

  line-widths: (
    hair: pt(conf.line-widths.hair),
    rule: pt(conf.line-widths.rule),
  ),

  transparency: (
    table: pct(conf.transparency.table),
    mark: pct(conf.transparency.mark),
    leader: pct(conf.transparency.leader),
    faint: pct(conf.transparency.faint),
  ),

  // 字体：songti/serif/heiti/sans/math/mono 中，serif 与 sans 只提供西文字形。
  // 任何可能含中文的 text() 都必须写成 (theme.fonts.sans, theme.fonts.heiti)
  // 或 (theme.fonts.serif, theme.fonts.songti)；只给西文字体时 Typst 会做全局
  // 回退，按“字族名最短”在系统里随便挑一套中文字体（本机是 MiSans），
  // 连 weight 也会一起丢掉。
  fonts: conf.fonts,

  colors: (
    paper: hex(conf.colors.paper),
    ink: hex(conf.colors.ink),
    muted: hex(conf.colors.muted),
    accent: hex(conf.colors.accent),
    definition: hex(conf.colors.definition),
    theorem: hex(conf.colors.theorem),
    axiom: hex(conf.colors.axiom),
    lemma: hex(conf.colors.lemma),
    proposition: hex(conf.colors.proposition),
    corollary: hex(conf.colors.corollary),
    example: hex(conf.colors.example),
    process: hex(conf.colors.process),
    note: hex(conf.colors.note),
    tip: hex(conf.colors.tip),
    caution: hex(conf.colors.caution),
    practice: hex(conf.colors.practice),
    number-on-accent: hex(conf.colors.number-on-accent),
    number-on-paper: hex(conf.colors.number-on-paper),
  ),

  labels: conf.labels,

  numbering: conf.numbering,

  citation: conf.citation,

  rhythm: (
    before: (
      section: em(rh.before.section),
      subsection: em(rh.before.subsection),
      minor-heading: em(rh.before.minor-heading),
      panel: em(rh.before.panel),
      figure: em(rh.before.figure),
      toc-part: em(rh.before.toc-part),
      toc-chapter: em(rh.before.toc-chapter),
      toc-section: em(rh.before.toc-section),
    ),
    after: (
      chapter: em(rh.after.chapter),
      section: em(rh.after.section),
      subsection: em(rh.after.subsection),
      minor-heading: em(rh.after.minor-heading),
      panel: em(rh.after.panel),
      figure: em(rh.after.figure),
      toc-part: em(rh.after.toc-part),
      toc-chapter: em(rh.after.toc-chapter),
      toc-section: em(rh.after.toc-section),
    ),
    sequence: (
      start-chapter: em(rh.sequence.start-chapter),
      chapter-heading: em(rh.sequence.chapter-heading),
      chapter-group: em(rh.sequence.chapter-group),
      chapter-item: em(rh.sequence.chapter-item),
      heading-group: em(rh.sequence.heading-group),
      heading-item: em(rh.sequence.heading-item),
      heading-chapter: em(rh.sequence.heading-chapter),
      group-group: em(rh.sequence.group-group),
      group-item: em(rh.sequence.group-item),
      group-heading: em(rh.sequence.group-heading),
      group-chapter: em(rh.sequence.group-chapter),
      item-item: em(rh.sequence.item-item),
      item-heading: em(rh.sequence.item-heading),
      item-group: em(rh.sequence.item-group),
      item-chapter: em(rh.sequence.item-chapter),
      matter-change: em(rh.sequence.matter-change),
    ),
  ),

  components: (
    radius: pt(c.radius),

    // 封面/扉页：除 margin 外都是“字号倍数”，原样透传（见 cover.typ）。
    // 扉页只覆盖差异项，其余继承封面。
    cover: (
      margin: mm(c.cover.margin),
      tracking: (
        series: c.cover.tracking.series,
        edition: c.cover.tracking.edition,
        title: c.cover.tracking.title,
        subtitle: c.cover.tracking.subtitle,
        volume: c.cover.tracking.volume,
        author: c.cover.tracking.author,
        role: c.cover.tracking.role,
        publisher: c.cover.tracking.publisher,
      ),
      gap: (
        series-bar: c.cover.gap.at("series-bar"),
        edition-pad: c.cover.gap.at("edition-pad"),
        title-volume: c.cover.gap.at("title-volume"),
        author-name: c.cover.gap.at("author-name"),
        author-role: c.cover.gap.at("author-role"),
      ),
      optical: (
        title: c.cover.optical.title,
        subtitle: c.cover.optical.subtitle,
        author: c.cover.optical.author,
        publisher: c.cover.optical.publisher,
      ),
      titlepage: (
        tracking: (: ..c.cover.tracking, ..c.cover.titlepage.tracking),
        gap: (: ..c.cover.gap, ..c.cover.titlepage.gap),
        optical: (: ..c.cover.optical, ..c.cover.titlepage.optical),
      ),
    ),

    list: (
      indent: em(c.list.indent),
      body-indent: em(c.list.body-indent),
      mark-size: em(c.list.mark-size),
      mark-baseline: pt(c.list.mark-baseline),
    ),
    table: (
      inset-x: em(c.table.inset-x),
      inset-y: em(c.table.inset-y),
      leading: em(c.table.leading),
      spacing: em(c.table.spacing),
    ),
    figure: (
      caption-gap: em(c.figure.caption-gap),
      caption-leading: em(c.figure.caption-leading),
      caption-number-gap: em(c.figure.caption-number-gap),
    ),
    footnote: (
      clearance: em(c.footnote.clearance),
      rule-length: mm(c.footnote.rule-length),
      rule-tint: pct(c.footnote.rule-tint),
      rule-gap: em(c.footnote.rule-gap),
      entry-gap: em(c.footnote.entry-gap),
      entry-leading: em(c.footnote.entry-leading),
      entry-spacing: em(c.footnote.entry-spacing),
      number-gap: em(c.footnote.number-gap),
      number-column: em(c.footnote.number-column),
      number-size: em(c.footnote.number-size),
    ),
    bibliography: (
      size: em(c.bibliography.size),
      leading: em(c.bibliography.leading),
      entry-spacing: em(c.bibliography.entry-spacing),
      number-column: em(c.bibliography.number-column),
      number-gap: em(c.bibliography.number-gap),
      inset-x: em(c.bibliography.inset-x),
    ),
    inline: (highlight-pad: em(c.inline.highlight-pad)),
    raw: (
      size: em(c.raw.size),
      padding: em(c.raw.padding),
    ),
    math: (
      inline-size: em(c.math.inline-size),
      display-size: em(c.math.display-size),
      dmath-size: em(c.math.dmath-size),
      sup-size: em(c.math.sup-size),
      sup-baseline: pt(c.math.sup-baseline),
    ),
    header: (
      height: mm(c.header.height),
      bleed: mm(c.header.bleed),
      gap: mm(c.header.gap),
      size: pt(c.header.size),
      folio-size: pt(c.header.folio-size),
      divider-width: pt(c.header.divider-width),
      divider-height: mm(c.header.divider-height),
      tracking: em(c.header.tracking),
      divider-tint: pct(c.header.divider-tint),
      number-gap: em(c.header.number-gap),
    ),
    hanging-heading: (gap: em(c.at("hanging-heading").gap)),
    part: (
      number-size: em(c.part.number-size),
      number-tracking: em(c.part.number-tracking),
      title-tracking: em(c.part.title-tracking),
      rule-width: pt(c.part.rule-width),
      rule-tint: pct(c.part.rule-tint),
      title-pad-x: em(c.part.title-pad-x),
      title-pad-bottom: em(c.part.title-pad-bottom),
      number-gap: em(c.part.number-gap),
    ),
    chapter: (
      title-tracking: em(c.chapter.title-tracking),
      band-pad-top: em(c.chapter.band-pad-top),
      band-pad-bottom: em(c.chapter.band-pad-bottom),
      number-gap: em(c.chapter.number-gap),
      title-pad-bottom: em(c.chapter.title-pad-bottom),
      number-shift: em(c.chapter.number-shift),
    ),
    toc: (
      indent: em(c.toc.indent),
      badge: em(c.toc.badge),
      page-size: em(c.toc.page-size),
      page-size-plain: em(c.toc.page-size-plain),
      part-number-gap: em(c.toc.part-number-gap),
      part-tracking: pt(c.toc.part-tracking-pt),
      chapter-number-gutter: toc-gutter,
      section-number-gap: em(c.toc.section-number-gap),
      section-leader-gap: em(c.toc.section-leader-gap),
      page-gap: em(c.toc.page-gap),
    ),
    section: (
      number-size: em(c.section.number-size),
      number-baseline: pt(c.section.number-baseline),
      number-shift: em(c.section.number-shift),
      rule-width: pt(c.section.rule-width),
      rule-light-width: pt(c.section.rule-light-width),
      rule-tint: pct(c.section.rule-tint),
      rule-inset-y: pt(c.section.rule-inset-y),
      rule-pad-x: pt(c.section.rule-pad-x),
      bar-width: pt(c.section.bar-width),
      bar-outset-left: em(c.section.bar-outset-left),
      bar-inset-y: em(c.section.bar-inset-y),
    ),
    subsection: (
      number-size: em(c.subsection.number-size),
      number-shift: em(c.subsection.number-shift),
      marker-scale-x: pct(c.subsection.marker-scale-x),
      marker-scale-y: pct(c.subsection.marker-scale-y),
      marker-size: em(c.subsection.marker-size),
      marker-baseline: pt(c.subsection.marker-baseline),
    ),
    callout: (
      fill-tint: pct(c.callout.fill-tint),
      stroke-width: pt(c.callout.stroke-width),
      stroke-tint: pct(c.callout.stroke-tint),
      pad-x: em(c.callout.pad-x),
      pad-y: em(c.callout.pad-y),
      label-gap: em(c.callout.label-gap),
      body-leading: em(c.callout.body-leading),
      body-spacing: em(c.callout.body-spacing),
    ),
    statement: (
      fill-tint: pct(c.statement.fill-tint),
      stroke-width: pt(c.statement.stroke-width),
      label-pad-x: em(c.statement.label-pad-x),
      label-pad-y: em(c.statement.label-pad-y),
      tab-gap: em(c.statement.tab-gap),
      title-lighten: pct(c.statement.title-lighten),
      title-darken: pct(c.statement.title-darken),
      body-leading: em(c.statement.body-leading),
      body-spacing: em(c.statement.body-spacing),
      pad-x: em(c.statement.pad-x),
      pad-y: em(c.statement.pad-y),
      inner-gap: em(c.statement.inner-gap),
      label-inset: em(c.statement.label-inset),
    ),
    process: (
      fill-tint: pct(c.process.fill-tint),
      bar-width: pt(c.process.bar-width),
      pad-x: em(c.process.pad-x),
      pad-y: em(c.process.pad-y),
      pad-y-compact: em(c.process.pad-y-compact),
      label-gap: em(c.process.label-gap),
      body-leading: em(c.process.body-leading),
      body-spacing: em(c.process.body-spacing),
      body-size: em(c.process.body-size),
      qed-size: em(c.process.qed-size),
    ),
    practice: (
      item-spacing: em(c.practice.item-spacing),
      fill-tint: pct(c.practice.fill-tint),
      stroke-width: pt(c.practice.stroke-width),
      header-pad-x: em(c.practice.header-pad-x),
      header-pad-y: em(c.practice.header-pad-y),
      header-gap: em(c.practice.header-gap),
      body-pad-x: em(c.practice.body-pad-x),
      body-pad-bottom: em(c.practice.body-pad-bottom),
      body-leading: em(c.practice.body-leading),
      body-spacing: em(c.practice.body-spacing),
      body-top-trim: em(c.practice.body-top-trim),
    ),
    question: (
      item-spacing: em(c.question.item-spacing),
      indent: em(c.question.indent),
      number-gap: em(c.question.number-gap),
      sub-marker-column: em(c.question.sub-marker-column),
      sub-gap: em(c.question.sub-gap),
      sub-list-gap: em(c.question.sub-list-gap),
      sub-item-gap: em(c.question.sub-item-gap),
    ),
    choice: (
      above: em(c.choice.above),
      gap: em(c.choice.gap),
      leading: em(c.choice.leading),
      marker-gap: em(c.choice.at("marker-gap")),
    ),
    code: (
      min-digits: c.code.min-digits,
      size: code-size,
      gutter-gap: em(c.code.gutter-gap),
      pad-left: em(c.code.pad-left),
      pad-right: em(c.code.pad-right),
      pad-top: em(c.code.pad-top),
      pad-top-lang: em(c.code.pad-top-lang),
      pad-bottom: em(c.code.pad-bottom),
      line-height: code-line-height,
      fill-tint: pct(c.code.fill-tint),
      border-tint: pct(c.code.border-tint),
      border-width: pt(c.code.border-width),
      lang-offset-x: em(c.code.lang-offset-x),
      lang-offset-y: em(c.code.lang-offset-y),
    ),
    answer: (
      number-column: em(c.answer.number-column),
      part-column: em(c.answer.part-column),
      gap: em(c.answer.gap),
      row-gap: em(c.answer.row-gap),
      chapter-size: em(c.answer.chapter-size),
      heading-bar: pt(c.answer.heading-bar),
      heading-bar-outset: em(c.answer.heading-bar-outset),
      heading-bar-inset: em(c.answer.heading-bar-inset),
    ),
  ),
)
