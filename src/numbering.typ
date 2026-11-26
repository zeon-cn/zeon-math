// ============================================================================
// numbering.typ —— 计数器、状态、结构登记与印刷页码
//
// 结构组件只负责“登记自己”；目录、页眉与页码从同一份登记表读取。
// 这里不画任何东西，也不决定任何间距。
//
// 约束：step/update 写在 context 之外，读取写在紧随其后的 context 之内。
// Typst 的计数器与状态需要多轮排版才收敛，改动调用位置会改变分页。
// ============================================================================

// ── 计数器 ────────────────────────────────────────────────────────────────
#let part-counter = counter("part")
#let chapter-counter = counter("chapter")
#let appendix-counter = counter("appendix")
#let section-counter = counter("section")
#let subsection-counter = counter("subsection")
#let definition-counter = counter("definition")
#let result-counter = counter("result")
#let example-counter = counter("example")
#let practice-counter = counter("practice")

// ── 章上下文 ──────────────────────────────────────────────────────────────
// 当前章的编号（"3"/"A"/"一"）、所属分区（front / main / back）、章类型
// （main / appendix）与“当前节是否有编号”的标记从这里派生；节号本身由
// section() 按 [numbering] 算出，习题按同一套配置重算，不再另拼一套。
#let chapter-number = state("chapter-number", "")
#let chapter-matter = state("chapter-matter", "main")
#let chapter-kind = state("chapter-kind", "main")     // "main" | "appendix"
#let chapter-numbered = state("chapter-numbered", true)  // 当前章是否有编号
#let chapter-number-pattern = state("chapter-number-pattern", "1")
#let section-numbered = counter("section-numbered")
#let chapter-uid-counter = counter("chapter-uid")
#let practice-uid-counter = counter("practice-uid")

#let reset-chapter-counters() = {
  for c in (
    section-counter,
    subsection-counter,
    definition-counter,
    result-counter,
    example-counter,
    practice-counter,
  ) {
    c.update(0)
  }
}

// 图、表、代码的编号在每章重新开始。Typst 按素材类型分别维护 figure 计数器，
// 这里在章首把三种计数器归零；否则前几章的编号会带进新章，出现“表 A.2”这类
// 与章号不符的编号。
#let reset-figure-counters() = {
  counter(figure.where(kind: image)).update(0)
  counter(figure.where(kind: table)).update(0)
  counter(figure.where(kind: "code")).update(0)
}

// ── 结构登记 ──────────────────────────────────────────────────────────────
// level：0 篇，1 章，2 节。目录与页眉都只读这一种登记，不再各自查询。
// running：是否允许进入奇数页书眉（章末单元为 false）；toc：是否进入目录。
#let record-outline-entry(
  level,
  title,
  number: none,
  matter: "main",
  toc: true,
  background: false,
  running: true,
) = [
  #metadata((
    level: level,
    title: title,
    number: number,
    matter: matter,
    toc: toc,
    background: background,
    running: running,
  )) <outline-entry>
]

// ── 正文分区 ──────────────────────────────────────────────────────────────
// 封面/扉页之后为 front（罗马页码），正文第一个结构组件标记 main（阿拉伯
// 页码），后记起为 back（不显示页码）。
#let mark-matter(kind) = [
  #metadata(kind) <matter-mark>
]

#let matter-page(kind) = {
  let marks = query(<matter-mark>).filter(m => m.value == kind)
  if marks.len() == 0 { none } else { marks.first().location().page() }
}

// 物理页 → 印刷页码。页码只在这里计算，页眉和目录共享同一结果。
#let folio(location) = {
  let page = location.page()
  let front-start = matter-page("front")
  let main-start = matter-page("main")
  let front-start = if front-start == none { 1 } else { front-start }

  if main-start != none and page >= main-start {
    numbering("1", page - main-start + 1)
  } else if page >= front-start {
    numbering("i", page - front-start + 1)
  } else {
    none
  }
}

// 分页到下一个奇数页。Typst 自动补出的空页由页眉的空页检测隐藏页眉，
// 这里不手动插空页：插页会改变页码，页码又决定是否插页，排版会来回摆动。
#let break-to-odd-page() = pagebreak(to: "odd", weak: true)

// ── 编号工具 ──────────────────────────────────────────────────────────────
// 命题、例题、练习的“章.序”编号。
#let chapter-scoped-number(counter) = {
  let chapter = chapter-number.get()
  let number = counter.display("1")
  if chapter == "" { number } else { chapter + "." + number }
}

#let figure-number(n) = context {
  let chapter = chapter-number.get()
  if chapter == "" { numbering("1", n) } else { chapter + "." + numbering("1", n) }
}
