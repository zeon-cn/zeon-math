// ============================================================================
// answers.typ —— 参考答案
//
// 题目处的 answer(...) 只把“答案 + 所属练习/习题/复习题 + 题号 + 小问号”写进
// 隐藏状态；answers() 在附录中按“章 → 练习/习题/复习题 → 组”重新排版，
// 题号在每一组内从 1 重新开始。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ"
#import "questions.typ": question-number, sub-question-number, answer-context

// answer-context 由 questions.typ 定义（组标题也要更新它），这里只读：
// practice / exercises / question-list 写入，answer() 读取。

// 内部记录表：answer() 按文档顺序追加，answers() 读取并按章聚合。
#let answer-records = state("answer-records", ())

#let answer(body: none, parts: (), ..items) = context {
  let entries = items.pos()
  if entries.len() == 0 and body == none and parts.len() == 0 { return }

  let records = if entries.len() > 0 {
    entries.map(item => (body: item, parts: ()))
  } else {
    ((body: body, parts: parts),)
  }

  let scope = answer-context.get()
  let qid = question-number.get()
  let sub = sub-question-number.get()

  answer-records.update(list => list + records.map(record => (
    ..record,
    scope: scope,
    qid: qid,
    sub: sub,
  )))
}

// ── 排版 ──────────────────────────────────────────────────────────────────
#let answer-marker(content) = text(
  font: theme.fonts.sans,
  weight: "medium",
  fill: theme.colors.accent,
)[#content]

#let answer-item(number, record, above: none) = {
  let number-text = numbering(theme.numbering.question, number)
  let parts = record.parts
  let plain-parts = parts.enumerate().map(((j, part)) => (
    label: numbering(theme.numbering.sub-question, j + 1),
    body: part,
  ))

  let rows = ()
  if record.body != none {
    if plain-parts.len() > 0 {
      rows.push(answer-marker([#number-text]))
      rows.push([])
      rows.push(record.body)
    } else {
      rows.push(answer-marker([#number-text]))
      rows.push(record.body)
    }
  }

  for (j, part) in plain-parts.enumerate() {
    rows.push(if record.body == none and j == 0 { answer-marker([#number-text]) } else { [] })
    rows.push(answer-marker(part.label))
    rows.push(part.body)
  }

  if record.body == none and plain-parts.len() == 0 {
    rows.push(answer-marker([#number-text]))
    rows.push([])
  }

  block(
    above: above,
    width: 100%,
  )[
    #set par(first-line-indent: 0pt)
    #grid(
      columns: if plain-parts.len() > 0 {
        (theme.components.answer.number-column, theme.components.answer.part-column, 1fr)
      } else {
        (theme.components.answer.number-column, 1fr)
      },
      column-gutter: theme.components.answer.gap,
      row-gutter: theme.components.answer.row-gap,
      align: if plain-parts.len() > 0 {
        (left + top, left + top, left + top)
      } else {
        (left + top, left + top)
      },
      ..rows,
    )
  ]
}

// 合并同一道题的多条记录：正文答案一条，各小问答案各一条。
#let merge-question(records) = {
  let body = none
  let parts = ()
  for record in records {
    for part in record.parts { parts.push(part) }
    if record.sub > 0 {
      parts.push(record.body)
    } else if body == none {
      body = record.body
    } else {
      parts.push(record.body)
    }
  }
  (body: body, parts: parts)
}

#let answer-chapter(number, kind, above: none) = if number == "" {
  none
} else {
  block(
    above: above,
    width: 100%,
    // 章标题必须和后面的内容同页，不能孤零零落在页脚。
    sticky: true,
    breakable: false,
  )[
    #align(center, text(
      font: (theme.fonts.sans, theme.fonts.heiti),
      size: theme.components.answer.chapter-size,
      weight: "bold",
      fill: theme.colors.accent,
      tracking: 0.08em,
    )[
      #if kind == "appendix" {
        [#theme.labels.appendix-prefix#number]
      } else {
        [#theme.labels.chapter-prefix#number#theme.labels.chapter-suffix]
      }
    ])
  ]
}

// 练习/习题/复习题用“左侧色条 + 粗标题”，与正文的无编号节同一套视觉语言。
#let answer-heading(label, above: none) = block(
  above: above,
  stroke: (left: theme.components.answer.heading-bar + theme.colors.accent),
  outset: (left: theme.components.answer.heading-bar-outset),
  inset: (y: theme.components.answer.heading-bar-inset),
  sticky: true,
  breakable: false,
)[
  #text(
    font: (theme.fonts.sans, theme.fonts.heiti),
    size: theme.type-scale.subhead,
    weight: "bold",
    fill: theme.colors.ink,
    tracking: 0.02em,
  )[#label]
]

// A组/B组只做小一号的粗体标签，不加标记、不缩进。
#let answer-group(name, above: none) = block(
  above: above,
  sticky: true,
  breakable: false,
)[
  #text(
    font: (theme.fonts.sans, theme.fonts.heiti),
    size: theme.type-scale.normal,
    weight: "bold",
    fill: theme.colors.accent,
    tracking: 0.04em,
  )[#name]
]

#let answers() = context {
  let records = answer-records.get()
  if records.len() == 0 { return }

  // 按“章 → 题型/练习”首次出现的顺序分组；组内再按 A组/B组 分段。
  let groups = ()
  let index = (:)
  for record in records {
    let scope = record.scope
    if scope == none { continue }
    let key = scope.key
    if key not in index {
      index.insert(key, groups.len())
      groups.push((
        chapter-key: scope.chapter-key,
        chapter-number: scope.chapter-number,
        chapter-kind: scope.chapter-kind,
        label: scope.label,
        records: (),
      ))
    }
    groups.at(index.at(key)).records.push(record)
  }

  let last-chapter = none
  let prev-kind = "start"
  for entry in groups {
    if entry.chapter-key != last-chapter {
      answer-chapter(entry.chapter-number, entry.chapter-kind, above: rhythm.gap(prev-kind, "chapter"))
      prev-kind = "chapter"
      last-chapter = entry.chapter-key
    }
    if entry.label != none {
      answer-heading(entry.label, above: rhythm.gap(prev-kind, "heading"))
      prev-kind = "heading"
    }

    // 组内按 group 分段，遇到新的组名先出组标题。
    let items = ()
    let current-qid = none
    let current = ()
    let current-group = none
    for record in entry.records {
      let group = record.scope.group
      if group != current-group {
        if current.len() > 0 { items.push((kind: "question", records: current)) }
        current = ()
        current-qid = none
        current-group = group
        if group != none { items.push((kind: "group", name: group)) }
      }
      if current-qid != none and record.qid == current-qid {
        current.push(record)
      } else {
        if current.len() > 0 { items.push((kind: "question", records: current)) }
        current = (record,)
        current-qid = record.qid
      }
    }
    if current.len() > 0 { items.push((kind: "question", records: current)) }

    let number = 0
    for item in items {
      if item.kind == "group" {
        answer-group(item.name, above: rhythm.gap(prev-kind, "group"))
        prev-kind = "group"
        number = 0
      } else {
        number += 1
        answer-item(number, merge-question(item.records), above: rhythm.gap(prev-kind, "item"))
        prev-kind = "item"
      }
    }
  }
}
