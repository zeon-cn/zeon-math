// ============================================================================
// exercises.typ —— 章末单元与节末习题
//
// 层次：
//   练习（practice）—— 随时安排，可在小节内任意位置，一节可以有多组；
//   习题（exercises）—— 小节层级，每节末尾一组，题号“习题 章.节”；
//   小结 / 复习题       —— 节层级，作为章末部分，不进入书眉，但进入目录。
//
// 编号不在这里手拼：章号来自 chapter-number-pattern，节号来自
// [numbering].section / appendix-section（正文“3.1”、附录“A.1”）。小结与复习题
// 走 section-heading(number: none)，不登记为书眉的当前节。
// ============================================================================

#import "theme.typ": theme
#import "numbering.typ": (
  chapter-counter, appendix-counter, chapter-kind, chapter-numbered,
  chapter-number-pattern, chapter-uid-counter,
  section-counter, section-numbered,
)
#import "sections.typ": section-heading
#import "questions.typ": question-list, question-color, answer-context

// 单元标题：显式空格在中文里会被 CJK-Latin 间距吸收，西文标签也不会粘住数字。
// 编号（1.4 / A.1 / 3）属于“数字”，走 sans；标题本身留在所在标题的字体里。
#let unit-label(title, number) = [#title #text(font: theme.fonts.sans)[#number]]

// 题目标记：与正文列表一致的“1.”，字体与颜色走全局列表规则。
#let exercise-marker(..nums) = {
  let n = nums.pos().last()
  let label = numbering(theme.numbering.question, n)
  text(font: theme.fonts.sans, weight: "medium", fill: theme.colors.accent)[#label]
}

// 同一位置重复登记是内容错误：同一节两组习题、同一章两组复习题都会让答案
// 区出现两个同名单元，宁可直接报错。
#let unit-keys = state("unit-keys", ())
#let register-unit(key, message) = context {
  let seen = unit-keys.get()
  if key in seen { panic(message) }
  unit-keys.update(keys => keys + (key,))
}

// 章末小结：节层级的无编号标题，另起一页，不进入书眉，但进入目录。
#let chapter-summary(body, title: theme.labels.chapter-summary) = {
  section-heading(number: none, break-page: true, running: false)[#title]
  body
}

// 章末复习题：节层级的无编号标题，不进入书眉；题号按章（复习题 3、复习题 A）。
#let review-questions(body, title: theme.labels.review-questions) = {
  context {
    if not chapter-numbered.get() {
      panic("review-questions: 复习题需要编号章；无编号章请用 chapter-summary。")
    }
    let chapter = numbering(
      chapter-number-pattern.get(),
      if chapter-kind.get() == "appendix" {
        appendix-counter.get().first()
      } else {
        chapter-counter.get().first()
      },
    )

    let label = unit-label(title, chapter)
    section-heading(number: none, break-page: false, running: false)[#label]

    let uid = str(chapter-uid-counter.get().first())
    let key = "review-" + uid
    register-unit(key, "review-questions: 同一章只能有一组复习题。")

    question-color.update(theme.colors.accent)
    answer-context.update((
      key: key,
      chapter-key: uid,
      chapter-number: chapter,
      chapter-kind: chapter-kind.get(),
      label: label,
      group: none,
    ))

    question-list(
      body,
      exercise-marker,
      indent: theme.components.question.indent,
      body-indent: theme.components.question.number-gap,
      item-spacing: theme.components.question.item-spacing,
      group-headings: true,
    )
  }
}

// 节末习题：小节层级，题号“习题 章.节”（例如 习题 3.5、习题 A.1）。
// 必须放在编号节（== 标题之后的 #section）内容之后；每节至多一组。
#let exercises(body, title: theme.labels.exercises) = {
  context {
    if section-numbered.get().first() == 0 or not chapter-numbered.get() {
      panic("exercises: 习题属于节末单元，请放在编号节的内容之后；无编号节请用 review-questions 或普通小节。")
    }

    let chapter = numbering(
      chapter-number-pattern.get(),
      if chapter-kind.get() == "appendix" {
        appendix-counter.get().first()
      } else {
        chapter-counter.get().first()
      },
    )
    // 节号只由 [numbering].section / appendix-section 决定；#section 不接受
    // 逐次覆盖编号格式，避免正文与习题各说一套数字。
    let section-number = if chapter-kind.get() == "appendix" {
      numbering(
        theme.numbering.appendix-section,
        appendix-counter.get().first(),
        section-counter.get().first(),
      )
    } else {
      numbering(
        theme.numbering.section,
        chapter-counter.get().first(),
        section-counter.get().first(),
      )
    }

    let label = unit-label(title, section-number)
    // 习题标题复用无编号小节的三角标与 subsection 节奏；这是 book.typ 里
    // level 3 的映射，改动那层映射会同时改变习题标题。
    heading(level: 3, numbering: none, outlined: false)[#label]

    let uid = str(chapter-uid-counter.get().first())
    let key = "exercise-" + uid + "-" + section-number
    register-unit(key, "exercises: 同一节只能有一组习题。")

    question-color.update(theme.colors.accent)
    answer-context.update((
      key: key,
      chapter-key: uid,
      chapter-number: chapter,
      chapter-kind: chapter-kind.get(),
      label: label,
      group: none,
    ))

    question-list(
      body,
      exercise-marker,
      indent: theme.components.question.indent,
      body-indent: theme.components.question.number-gap,
      item-spacing: theme.components.question.item-spacing,
      group-headings: true,
    )
  }
}
