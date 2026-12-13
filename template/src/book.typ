// ============================================================================
// book.typ —— 全书入口
//
// book 只做组合：页面、标题分派，然后按层级套用各模块的全局规则。
// 每个 *-rules(body) 都是作用域装饰器，自己维护 set/show；顺序即作用域顺序。
// ============================================================================

#import "theme.typ": theme
#import "page.typ": page-rules
#import "structure.typ": chapter
#import "sections.typ": section-heading, subsection, minor-heading
#import "inline.typ": inline-rules, math-rules
#import "bibliography.typ": bibliography-rules, citation-rules
#import "media.typ": table-rules, figure-rules
#import "code.typ": code-rules

// 把正文里的 `= 标题` 分派给各层组件。outlined 决定无编号标题是否进目录、
// 是否分页；`=== A组` 还要被练习题列表识别为答案分组标题，不能改映射。
#let heading-rules(body) = {
  set heading(numbering: none)
  show heading: set text(size: theme.text.size)
  show heading.where(level: 1): it => chapter(number: none, background: none)[#it.body]
  show heading.where(level: 2): it => section-heading(
    number: none,
    toc: it.outlined,
    break-page: it.outlined,
  )[#it.body]
  show heading.where(level: 3): it => subsection(number: none)[#it.body]
  show heading.where(level: 4): it => minor-heading[#it.body]
  show heading.where(level: 5): it => minor-heading[#it.body]
  show heading.where(level: 6): it => minor-heading[#it.body]

  body
}

#let book(body) = page-rules(
  heading-rules(
    inline-rules(
      citation-rules(
        bibliography-rules(
          table-rules(
            figure-rules(
              code-rules(
                math-rules(body)
              )
            )
          )
        )
      )
    )
  )
)
