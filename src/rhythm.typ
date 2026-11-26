// ============================================================================
// rhythm.typ —— 外部垂直间距的唯一出口
//
// 约定（详见 README「间距模型」）：
//   · 每个值都是“最终间隙”，不是增量：组件只写
//       block(above: rhythm.before(kind), below: rhythm.after(kind))
//     不再自己写数值，也不再同时用 inset / v() 补间距；
//   · 序列（答案区、目录）用 rhythm.gap(prev, next) 取得成对的最终间隙，
//     不再叠加 below + v() + above；
//   · 库代码禁止用 v() 或“拿 inset 当外边距”来补**外部**间距：v() 只会做加法，
//     inset 属于块内部高度，两者都会让间距失去折叠。唯一的例外是脚注分隔线
//     这类组件内部微调（inline.typ 中分隔线后的 v(rule-gap)）；
//   · 值的单位是 em，在使用点按当时字号解析（正文 10.5 pt → 1 em = 10.5 pt）。
//
// Typst 0.15.1 的折叠规则（实测）：相邻块之间的间隙 = 两侧显式间距的较大
// 者；两侧都未显式设置时取段距。显式间距会覆盖（而不是加上）段距。
// 分页处的边界只会丢弃一侧：页面顶部的 above 与页面底部的 below 不生效，
// 因此“可能落在分页处的边界”不能只依赖会被丢弃的那一侧。
// 章带 below 与章内首节 above 故意取同值，靠 max 生效，不会叠加。
// ============================================================================

#import "theme.typ": theme

// 组件上方的最终间隙（→ block(above:)）。
#let before(kind) = theme.rhythm.before.at(kind)

// 组件下方的最终间隙（→ block(below:)）。
#let after(kind) = theme.rhythm.after.at(kind)

// 序列中相邻两项之间的最终间隙（→ 下一项的 block(above:)）。
// 形如 rhythm.gap("chapter", "heading")；表在 config 的 [rhythm.sequence]。
#let gap(prev, next) = theme.rhythm.sequence.at(prev + "-" + next)
