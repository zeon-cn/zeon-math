// ============================================================================
// practice.typ —— 练习框
//
// 练习框内统一使用小一号字，题目由 questions.typ 排版，答案由 answers.typ
// 在附录中按题聚合。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ"
#import "numbering.typ": (
  practice-counter, practice-uid-counter, chapter-uid-counter,
  chapter-counter, appendix-counter, chapter-kind, chapter-numbered,
  chapter-number-pattern,
  chapter-scoped-number,
)
#import "inline.typ": with-tone
#import "questions.typ": question-list, question-color
#import "questions.typ": answer-context

#let practice(number: auto, body) = {
  if number == auto { practice-counter.step() }
  // 答案身份用独立 uid：同一节可以有多组练习，自定义 number 也不会撞 key。
  practice-uid-counter.step()

  context {
    let num = if number == auto { chapter-scoped-number(practice-counter) } else { number }
    let label = if num == none { [#theme.labels.practice] } else { [#theme.labels.practice #num] }
    let chapter-key = str(chapter-uid-counter.get().first())
    // 章号在单元位置从计数器直接算，不经过中间 state：state 里存 counter
    // 派生值会让答案区的跨页渲染在两次布局之间摆动。
    let chapter = if not chapter-numbered.get() {
      ""
    } else {
      numbering(
        chapter-number-pattern.get(),
        if chapter-kind.get() == "appendix" {
          appendix-counter.get().first()
        } else {
          chapter-counter.get().first()
        },
      )
    }

    question-color.update(theme.colors.practice)
    answer-context.update((
      key: "practice-" + chapter-key + "-" + str(practice-uid-counter.get().first()),
      chapter-key: chapter-key,
      chapter-number: chapter,
      chapter-kind: chapter-kind.get(),
      label: label,
      group: none,
    ))

    with-tone(theme.colors.practice, block(
      width: 100%,
      fill: theme.colors.practice.transparentize(theme.components.practice.fill-tint),
      stroke: theme.components.practice.stroke-width + theme.colors.practice,
      radius: theme.components.radius,
      above: rhythm.before("panel"),
      below: rhythm.after("panel"),
      breakable: false,
    )[
      #block(
        width: 100%,
        fill: theme.colors.practice,
        radius: (top-left: theme.components.radius, top-right: theme.components.radius),
        inset: (x: theme.components.practice.header-pad-x, y: theme.components.practice.header-pad-y),
      )[
        #grid(
          columns: (auto, auto, 1fr),
          column-gutter: theme.components.practice.header-gap,
          align: (left + horizon, left + horizon, left + horizon),
          // “练习”是中文，西文字体只覆盖 Latin。
          text(font: (theme.fonts.sans, theme.fonts.heiti), size: theme.type-scale.small, weight: "bold", fill: theme.colors.paper)[#theme.labels.practice],
          if num != none [
            #text(font: theme.fonts.sans, size: theme.type-scale.small, weight: "bold", fill: theme.colors.paper)[#num]
          ],
          [],
        )
      ]
      #block(
        width: 100%,
        inset: (
          left: theme.components.practice.body-pad-x,
          right: theme.components.practice.body-pad-x,
          top: -theme.components.practice.body-top-trim,
          bottom: theme.components.practice.body-pad-bottom,
        ),
      )[
        #set text(size: theme.type-scale.small)
        #set par(
          first-line-indent: 0pt,
          leading: theme.components.practice.body-leading,
          spacing: theme.components.practice.body-spacing,
        )
        #question-list(
          body,
          n => text(
            font: theme.fonts.sans,
            weight: "medium",
            fill: theme.colors.practice,
          )[#numbering(theme.numbering.question, n)],
          indent: theme.components.question.indent,
          body-indent: theme.components.question.number-gap,
          item-spacing: theme.components.practice.item-spacing,
          group-headings: true,
        )
      ]
    ])
  }
}
