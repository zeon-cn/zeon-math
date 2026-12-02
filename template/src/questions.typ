// ============================================================================
// questions.typ —— 题目与小问
//
// question / sub-question 都返回 enum.item；容器用 question-list 包成原生
// enum。题号由 Typst 列表排版生成，不依赖全局计数器，因此分页、重排和测量
// 都不会错位。答案由 answers.typ 在附录中按题聚合。
// ============================================================================

#import "theme.typ": theme

// ── 状态 ──────────────────────────────────────────────────────────────────
// 题号 / 小问号在 question / sub-question 里自增，answer() 记录时读取。
// 环境色：练习框里用练习色，其余情境用主色。
#let question-number = state("question-number", 0)
#let sub-question-number = state("sub-question-number", 0)
#let question-color = state("question-color", theme.colors.accent)

// answer-context 归这里所有：answers 读取它，practice / exercises 写入它。
// 字段：key（单元唯一登记键）、chapter-key（章 uid）、chapter-number（章号）、
// chapter-kind（main/appendix）、label（单元标题内容）、group（A/B 组标题或
// none）。通过同一个全局 state 键引用它：question-list 的“=== A组”
// 分组标题需要更新 group；answers.typ 又导入本文件的题号状态，Typst 禁止循环
// 导入，所以这里只能按 state 键复用同一个状态。
#let answer-context = state("answer-context", none)

#let question(body, numbered: true, keep: false) = {
  if not numbered { return body }

  // keep: true 让整道题（题干、选项、小问）不被分页拆开。选择题通常需要它：
  // 题干留在页底、选项翻页是明显的排版错误。
  let keep-together(content) = if keep { block(width: 100%, breakable: false, content) } else { content }

  let children = body.fields().at("children", default: none)
  if children == none {
    return enum.item(keep-together(body))
  }
  let subs = children.filter(child => child.func() == enum.item)
  let prompt = []
  let started = false
  for child in children {
    if child.func() == enum.item { continue }
    // 去掉题目正文开头的空白（源码换行缩进会留下一个空格）。
    if not started and repr(child.func()) == "space" { continue }
    started = true
    prompt += child
  }

  enum.item(keep-together(context {
    question-number.update(n => n + 1)
    sub-question-number.update(0)
    let tone = question-color.get()

    // 小问用两列 grid 排版：标记列固定宽度、左对齐，正文列对齐题目正文首字。
    let sub-rows = subs
      .enumerate()
      .map(((i, item)) => grid(
        columns: (theme.components.question.sub-marker-column, 1fr),
        column-gutter: theme.components.question.sub-gap,
        align: (left + top, left + top),
        text(font: theme.fonts.sans, weight: "medium", fill: tone)[
          #numbering(theme.numbering.sub-question, i + 1)
        ],
        item.body,
      ))

    prompt
    if sub-rows.len() > 0 {
      block(above: theme.components.question.sub-list-gap, below: 0pt)[
        #stack(dir: ttb, spacing: theme.components.question.sub-item-gap, ..sub-rows)
      ]
    }
  }))
}

#let sub-question(body) = enum.item(context {
  sub-question-number.update(n => n + 1)
  body
})

// 把题目元素收集成原生 enum：连续的 enum.item 包成一个 enum，题号由 Typst
// 的列表排版机制生成；非 item 内容（标题、说明文字）按原顺序插在 enum 之间。
#let question-list(
  body,
  marker,
  indent: 0em,
  body-indent: 0em,
  item-spacing: 0pt,
  group-headings: false,
) = {
  // 正文可能是单个文本元素（如 `……`），也可能是序列；统一成子元素列表再遍历。
  let children = body.fields().at("children", default: (body,))
  let out = []
  let items = ()

  for child in children {
    if child.func() == enum.item {
      items += (child,)
    } else if items.len() > 0 and repr(child.func()) == "space" {
      // 题目之间的换行（space 元素）不打断列表
      continue
    } else {
      if items.len() > 0 {
        out += {
          // 题目之间的间距要明显大于行距，否则整块会糊成一片。
          set enum(
            numbering: marker,
            indent: indent,
            body-indent: body-indent,
            spacing: item-spacing,
          )
          enum(..items.map(item => item.body))
        }
        items = ()
      }
      out += child
      // 复习题里的 `=== A组` 既作为正文的组标题，也把后续答案归到该组下。
      if group-headings and child.func() == heading and child.fields().at("depth", default: 0) == 3 {
        out += context {
          answer-context.update(scope => if scope == none {
            none
          } else {
            (..scope, group: child.body)
          })
        }
      }
    }
  }

  if items.len() > 0 {
    out += {
      set enum(
        numbering: marker,
        indent: indent,
        body-indent: body-indent,
        spacing: item-spacing,
      )
      enum(..items.map(item => item.body))
    }
  }

  out
}
