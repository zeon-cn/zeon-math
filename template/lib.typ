// ============================================================================
// lib.typ —— 唯一公共门面
//
// 使用者只需：
//   #import "lib.typ": *
//   #show: book
//
// 这里只导出“写书的人会用到”的名字；内部状态、注册表、间距表都不导出。
// 实现位于 src/：theme / rhythm / numbering → 页面与结构 → 组件。
// ============================================================================

// 设计令牌（作者偶尔需要取颜色、字体，例如在图示里）
#import "src/theme.typ": theme

// 引用入口：可选手写短引；@key 仍是内建 [n]
#import "src/cite.typ": cite

// 全书入口
#import "src/book.typ": book
#import "src/cover.typ": cover, titlepage

// 篇、章与目录
#import "src/structure.typ": (
  part, chapter, appendix, appendices,
  foreword, preface, introduction, afterword,
)
#import "src/toc.typ": contents

// 节与小节
#import "src/sections.typ": section, subsection, minor-heading

// 章末
#import "src/exercises.typ": chapter-summary, review-questions, exercises

// 注记与命题
#import "src/panels.typ": (
  note, tip, caution,
  definition, axiom, theorem, proposition, lemma, corollary,
  example, approach, solution, proof,
)

// 练习、题目与答案
#import "src/practice.typ": practice
#import "src/questions.typ": question, sub-question
#import "src/choices.typ": choices
#import "src/answers.typ": answer, answers

// 参考文献（自带“参考文献”后置章与中文语言环境）
#import "src/bibliography.typ": bibliography

// 表格、代码与行内标记
#import "src/media.typ": table-top-rule, table-header-rule, table-bottom-rule
#import "src/code.typ": code
#import "src/inline.typ": term, highlight, inline-display-math, noindent
