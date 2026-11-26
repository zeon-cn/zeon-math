// ============================================================================
// panels.typ —— 框式环境：注记 / 命题 / 过程
//
// 三种面板的几何全部来自 theme.components.{callout,statement,process}，
// 颜色来自 theme.colors，固定文案来自 theme.labels；外侧间距一律来自
// rhythm.before/after("panel")。命题的标签胶囊凸出面板上边界，所以它把
// 胶囊实测高度的一半加进 above（见 statement-block）。
// ============================================================================

#import "theme.typ": theme
#import "rhythm.typ" as rhythm
#import "numbering.typ": (
  definition-counter, result-counter, example-counter,
  chapter-scoped-number,
)
#import "inline.typ": with-tone

// ── 注记框 ────────────────────────────────────────────────────────────────
// 一个 callout 原语 + 三种语义：注记、提示、注意。

#let callout(label, tone, body) = with-tone(tone, block(
  width: 100%,
  fill: tone.transparentize(theme.components.callout.fill-tint),
  stroke: theme.components.callout.stroke-width + tone.transparentize(theme.components.callout.stroke-tint),
  radius: theme.components.radius,
  inset: (x: theme.components.callout.pad-x, y: theme.components.callout.pad-y),
  above: rhythm.before("panel"),
  below: rhythm.after("panel"),
  breakable: false,
)[
  #grid(
    columns: 1fr,
    row-gutter: theme.components.callout.label-gap,
    text(font: theme.fonts.heiti, size: theme.type-scale.small, weight: "bold", fill: tone)[#label],
    {
      set par(
        first-line-indent: 0pt,
        leading: theme.components.callout.body-leading,
        spacing: theme.components.callout.body-spacing,
      )
      set text(size: theme.type-scale.small)
      body
    },
  )
])

#let note(body) = callout([#theme.labels.note], theme.colors.note, body)
#let tip(body) = callout([#theme.labels.tip], theme.colors.tip, body)
#let caution(body) = callout([#theme.labels.caution], theme.colors.caution, body)

// ── 命题环境 ──────────────────────────────────────────────────────────────
// 定义、公理、定理、命题、引理、推论共用同一种标签胶囊与面板；差异只在
// statement-kinds 表里。

#let statement-kinds = (
  definition: (label: theme.labels.definition, tone: theme.colors.definition, counter: definition-counter),
  axiom: (label: theme.labels.axiom, tone: theme.colors.axiom, counter: result-counter),
  theorem: (label: theme.labels.theorem, tone: theme.colors.theorem, counter: result-counter),
  proposition: (label: theme.labels.proposition, tone: theme.colors.proposition, counter: result-counter),
  lemma: (label: theme.labels.lemma, tone: theme.colors.lemma, counter: result-counter),
  corollary: (label: theme.labels.corollary, tone: theme.colors.corollary, counter: result-counter),
)

#let statement-block(kind, title: none, body) = {
  let spec = statement-kinds.at(kind)
  spec.counter.step()

  context {
    let number = chapter-scoped-number(spec.counter)

    let label-tab = box(
      fill: spec.tone,
      inset: (x: theme.components.statement.label-pad-x, y: theme.components.statement.label-pad-y),
    )[
      #grid(
        columns: (auto, auto),
        column-gutter: theme.components.statement.tab-gap,
        align: (left + horizon, left + horizon),
        // 标签是中文（定义/定理/…），西文字体只覆盖 Latin。
        text(font: (theme.fonts.sans, theme.fonts.heiti), size: theme.type-scale.small, weight: "bold", fill: theme.colors.paper)[#spec.label],
        text(font: theme.fonts.sans, size: theme.type-scale.small, weight: "bold", fill: theme.colors.paper)[#number],
      )
    ]

    let title-tab = if title != none {
      box(
        fill: spec.tone.lighten(theme.components.statement.title-lighten),
        inset: (x: theme.components.statement.label-pad-x, y: theme.components.statement.label-pad-y),
      )[
        #text(
          font: theme.fonts.heiti,
          size: theme.type-scale.small,
          weight: "semibold",
          fill: spec.tone.darken(theme.components.statement.title-darken),
        )[#title]
      ]
    }

    let tab = box(radius: theme.components.radius, clip: true)[
      #grid(
        columns: (auto, auto),
        column-gutter: 0pt,
        label-tab,
        if title-tab != none { title-tab } else { [] },
      )
    ]

    let tab-height = measure(tab).height

    with-tone(spec.tone, block(
      width: 100%,
      fill: spec.tone.transparentize(theme.components.statement.fill-tint),
      stroke: theme.components.statement.stroke-width + spec.tone,
      radius: theme.components.radius,
      // 胶囊凸出面板上边界一半，外侧间距补上这一半，胶囊顶边才落在 rhythm 的间隙上。
      above: rhythm.before("panel") + tab-height / 2,
      below: rhythm.after("panel"),
      breakable: false,
    )[
      // 标签与内文首字对齐：胶囊右移 pad.x，再退掉自身内边距与一点视觉余量。
      #place(
        top + left,
        dx: theme.components.statement.pad-x - theme.components.statement.label-pad-x - theme.components.statement.label-inset,
        dy: -tab-height / 2,
        tab,
      )
      #block(
        width: 100%,
        inset: (
          left: theme.components.statement.pad-x,
          right: theme.components.statement.pad-x,
          top: tab-height / 2 + theme.components.statement.inner-gap,
          bottom: theme.components.statement.pad-y,
        ),
      )[
        #set par(
          leading: theme.components.statement.body-leading,
          spacing: theme.components.statement.body-spacing,
          first-line-indent: 0pt,
        )
        #body
      ]
    ])
  }
}

#let definition(title: none, body) = statement-block("definition", title: title, body)
#let axiom(title: none, body) = statement-block("axiom", title: title, body)
#let theorem(title: none, body) = statement-block("theorem", title: title, body)
#let proposition(title: none, body) = statement-block("proposition", title: title, body)
#let lemma(title: none, body) = statement-block("lemma", title: title, body)
#let corollary(title: none, body) = statement-block("corollary", title: title, body)

// ── 过程环境 ──────────────────────────────────────────────────────────────
// 例题、思路、解、证明共用左侧色条；差异只在 process-kinds 表里。

#let process-kinds = (
  example: (label: theme.labels.example, tone: theme.colors.example, fill: true, numbered: true, qed: false),
  approach: (label: theme.labels.approach, tone: theme.colors.process, fill: false, numbered: false, qed: false),
  solution: (label: theme.labels.solution, tone: theme.colors.process, fill: false, numbered: false, qed: false),
  proof: (label: theme.labels.proof, tone: theme.colors.process, fill: false, numbered: false, qed: true),
)

#let process-block(kind, title: none, body) = {
  let spec = process-kinds.at(kind)
  if spec.numbered { example-counter.step() }

  context {
    let number = if spec.numbered { chapter-scoped-number(example-counter) } else { none }
    let label = if number == none { spec.label } else { [#spec.label #number] }

    with-tone(spec.tone, block(
      width: 100%,
      fill: if spec.fill { spec.tone.transparentize(theme.components.process.fill-tint) },
      radius: theme.components.radius,
      above: rhythm.before("panel"),
      below: rhythm.after("panel"),
      breakable: false,
    )[
      #box(
        width: 100%,
        radius: (top-left: theme.components.radius, bottom-left: theme.components.radius),
        clip: true,
      )[
        #grid(
          columns: (theme.components.process.bar-width, 1fr),
          column-gutter: 0pt,
          grid.cell(fill: spec.tone)[],
          block(
            width: 100%,
            inset: (
              left: theme.components.process.pad-x,
              right: theme.components.process.pad-x,
              top: if spec.fill { theme.components.process.pad-y } else { theme.components.process.pad-y-compact },
              bottom: if spec.fill { theme.components.process.pad-y } else { theme.components.process.pad-y-compact },
            ),
          )[
            #grid(
              columns: (auto, 1fr),
              column-gutter: theme.components.process.label-gap,
              align: (left + horizon, left + horizon),
              // 过程标签与标题都是中文（思路/解/证明 + 标题）。
              text(font: (theme.fonts.sans, theme.fonts.heiti), size: theme.type-scale.small, weight: "bold", fill: spec.tone)[#label],
              if title != none [
                #text(font: (theme.fonts.sans, theme.fonts.heiti), size: theme.type-scale.small, weight: "medium", fill: theme.colors.ink)[#title]
              ],
            )
            #set par(
              leading: theme.components.process.body-leading,
              spacing: theme.components.process.body-spacing,
              first-line-indent: 0pt,
            )
            #set text(size: theme.components.process.body-size)
            #body
            #if spec.qed [
              #place(bottom + right, box(
                width: theme.components.process.qed-size,
                height: theme.components.process.qed-size,
                fill: spec.tone,
              ))
            ]
          ]
        )
      ]
    ])
  }
}

#let example(title: none, body) = process-block("example", title: title, body)
#let approach(title: none, body) = process-block("approach", title: title, body)
#let solution(title: none, body) = process-block("solution", title: title, body)
#let proof(title: none, body) = process-block("proof", title: title, body)
