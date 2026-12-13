# zeon-math 1.1.0

面向中文数学教材的 Typst 模板。它把页面、字号、间距、编号、书眉、定理与练习等
排版决定收拢到一份配置里，并用一组语义化的组件组织正文；作者只写内容，需要调整
风格时改配置，不必在正文里做局部补丁。

- Typst 0.15.1
- 包名：`zeon-math`（包清单见 `typst.toml`，entrypoint 为 `template/lib.typ`）
- 安装：`typst init @local/zeon-math:1.1.0 项目名`（本地包，见「安装与快速开始」）
- 字体依赖：Source Han Serif SC / Source Serif 4 / Source Han Sans SC / Roboto /
  New Computer Modern Math / Sarasa Mono SC
- 构建：`typst compile main.typ build/main.pdf`
- 校验：`tools/verify.sh`（编译、诊断、页数、字体白名单与逐页像素/文字比对）

## 版本

- 未发布：配置拆成 `config.default.toml`（模板默认，只读参考）与 `config.toml`（本书差异，只写要覆盖的键），由 `theme.typ` 深合并；默认值只有一份，多本书各自只维护差异。
- 1.1.0：支持 `typst init`。`typst.toml` 新增 `[template]`；模板源文件（`lib.typ`、`config.toml`、`src/`、起始 `main.typ` 与样书 `example.typ`）统一收进 `template/`，初始化后得到一个自带全部源码、可独立编译与改配置的书稿项目。
- 1.0.1：修复无编号章中 `#section` / `#subsection` 报错；修复只有节标题的页面丢失书眉；无编号节起始页回退到章名。
- 1.0：首个版本。

## 安装与快速开始

模板以本地包安装：把仓库放到 Typst 的本地包目录
（Windows 为 `%APPDATA%\typst\packages\local\zeon-math\1.1.0`，macOS/Linux 为
`~/.local/share/typst/packages/local/zeon-math/1.1.0`），然后：

```bash
typst init @local/zeon-math:1.1.0 mybook
cd mybook
typst compile main.typ
```

`typst init` 会把 `template/` 整份复制到 `mybook/`：`lib.typ`、`config.default.toml`、
`config.toml`、`src/` 和起始 `main.typ` 都成为项目自己的文件，之后编写不再依赖已安装
的包，也不会被包的后续版本覆盖。`config.default.toml` 是模板默认值（只读参考），
`config.toml` 只写本书要覆盖的键；先在 `config.toml` 里改书名、著者与版式，再照下面
的骨架写正文。`example.typ` 是随项目复制的完整样书，可以随时参考或整份改写：

```typst
#import "lib.typ": *
#show: book

#cover()
#titlepage()

#foreword[序言]
#preface[前言]
#contents()

#introduction[引言]

#part[数学分析]
#chapter[实数]
#section[实数的公理]
#subsection[序关系]

#definition(title: [上确界])[……]
#theorem[……]
#example(title: [确界的计算])[……]
#approach[……]
#solution[……]
#practice[
  #question[
    求数列 $1 - 1/n$（$n in NN$）的上确界．
    #answer([$sup A = 1$．])
  ]
]
#exercises[……]

#chapter-summary[……]
#review-questions[……]
#appendices()
#appendix[常用公式]
#answers()
#afterword[后记]
```

正文里的 `= / == / === / ====` 会被自动分派到章 / 节 / 小节 / 四级小标题；
需要无编号标题时写 `== 标题`（进目录、分页）或 `=== 标题`（不进目录）。编号标题
建议用组件写：`#part`、`#chapter`、`#section`、`#subsection`、`#minor-heading`。

## 样书：使用说明与排版示例

`template/example.typ`（`typst init` 之后位于项目根目录的 `example.typ`）是随模板
分发的样书《使用说明与排版示例》的源文件，共 69 页。它既是模板的使用手册，也是组件
图鉴：段落与多级列表、行内与行间公式、定理与证明、例题与解答、注记与练习、三线表与
插图、代码块、节末习题、章末单元与参考答案都能在书中找到实例。

这份样书只使用 `lib.typ` 的公开 API，可以直接复制、删改，作为自己书稿的起点。

## 目录结构

```
.
├── typst.toml          # 包清单：[package] 与 [template]
├── main.typ            # 仓库自用入口：套用全书样式并包含样书
├── template/           # typst init 时整份复制的模板
│   ├── main.typ        # 起始书稿（初始化后的入口）
│   ├── lib.typ         # 唯一公共门面（作者只 import 它）
│   ├── config.default.toml # 模板默认设计参数（只读参考）
│   ├── config.toml     # 本书差异：只写要覆盖的键
│   ├── example.typ     # 样书正文（使用说明与模板展示）
│   └── src/
│       ├── theme.typ   # 唯一换算层：config → 带单位令牌（含配置校验）
│       ├── rhythm.typ  # 唯一的外部垂直间距出口
│       ├── numbering.typ # 计数器、状态、结构登记、印刷页码
│       ├── page.typ    # 页面设置与书眉
│       ├── book.typ    # 全书组合：页面 + 全局 show/set 规则
│       ├── structure.typ # 篇、章、附录、前置/后置章节
│       ├── sections.typ  # 节、小节、四级小标题
│       ├── exercises.typ # 小结、复习题、习题
│       ├── toc.typ     # 目录
│       ├── panels.typ  # 注记 / 命题 / 过程三类框式环境
│       ├── questions.typ # 题目列表机制 + 题目/小问
│       ├── choices.typ # 选择题选项，按可用宽度自适应分栏
│       ├── practice.typ # 练习框
│       ├── answers.typ # 答案收集与答案区排版
│       ├── code.typ    # 代码块与行内代码
│       ├── media.typ   # 三线表与图/题注
│       ├── inline.typ  # 行内标记 + 行内/数学全局规则
│       └── cover.typ   # 封面、扉页；横向度量读配置，纵向版式与美术数据留在这里
└── tools/              # 视觉回归：verify.sh / pixdiff.py / fontcheck.py / png.py
```

`template/` 内部的依赖方向：`config → theme → rhythm / numbering → 组件 → book → lib`。
组件之间只允许单向引用；`lib.typ` 只做导出，不含逻辑。仓库根目录的 `main.typ` 只把
样式套在 `template/example.typ` 上，用于跑样书与视觉回归。

## 公开 API

| 类别 | 名称 |
| --- | --- |
| 全书 | `book`、`cover`、`titlepage`、`contents` |
| 结构 | `part`、`chapter`、`appendix`、`appendices`、`foreword`、`preface`、`introduction`、`afterword` |
| 标题 | `section`、`subsection`、`minor-heading` |
| 章末 | `chapter-summary`、`review-questions` |
| 节末 | `exercises` |
| 命题 | `definition`、`axiom`、`theorem`、`proposition`、`lemma`、`corollary` |
| 过程 | `example`、`approach`、`solution`、`proof` |
| 注记 | `note`、`tip`、`caution` |
| 练习 / 答案 | `practice`、`question`、`sub-question`、`choices`、`answer`、`answers` |
| 表格 | `table-top-rule`、`table-header-rule`、`table-bottom-rule` |
| 代码 | `code` |
| 行内 | `term`、`highlight`、`inline-display-math`、`noindent` |
| 令牌 | `theme`（作者偶尔在图示里取颜色/字体时使用，如 `theme.colors.accent`） |

前置与后置章节按英文出版惯例命名：`foreword` 是他人所作的序，`preface` 是作者
自述的前言，`introduction` 是正文前的导言（无编号、用阿拉伯页码），`afterword`
是作者后记。`foreword` / `preface` / `afterword` 版式相同（无编号、无底色带），
区别只在页码分段与目录分组。

题目与小问：

```typst
#practice[
  #question[
    求 $z = 2 - 3 i$ 的模与共轭．
    #sub-question[求模．#answer([$abs(z) = sqrt(13)$．])]
    #sub-question[求共轭．#answer([$overline(z) = 2 + 3 i$．])]
  ]
]
```

选择题用 `#choices` 排版：它按当前可用宽度自动在“四列一行 / 两行两列 / 单列四行”
之间选择，列位置固定（两行时 C 对齐 A、D 对齐 B），每个选项内部是“标记 + 悬挂
正文”，长选项折行后与首行文字对齐。题干与选项同页的问题用 `#question(keep: true)`：

```typst
#question(keep: true)[
  下列环境中，会自动编号的是（　）
  #choices([`#proof`], [`#example`], [`#approach`], [`#note`])
  #answer([选 B．四个过程环境中只有例题自动编号．])
]
```

`answer` 只登记答案、不就地排版；`answers()` 在附录中按「章 → 练习/习题/复习题 →
A/B 组」重新编号排版。`answer` 也支持变参 `#answer([答案1], [答案2])` 与
`#answer(body: [...], parts: ([...], [...]))`。

练习、习题、复习题的层次不同，位置也不同：

- `#practice[...]`：练习框，随时安排；可以在小节内、小节末，也可以一节里放多组；
- `#exercises[...]`：习题，**小节层级**，放在每节末尾，题号按节（`习题 3.5`），不进目录；
  标题复用无编号小节的三角标与节奏（与 `===` 同级），不参与书眉；
- `#chapter-summary[...]` / `#review-questions[...]`：小结与复习题，**节层级**，作为
  章末部分；复习题题号按章（`复习题 3`、附录 `复习题 A`）。它们不进入书眉：所在
  奇数页只保留页码，偶数页仍按“偶数页跟章”显示章名；两者仍进入目录。

`solution` 是正文中的“解”过程块（与 `example`、`proof` 同一套版式）；`answer`
只登记题目答案、由 `answers()` 在附录统一排版。两者职责不同，名字也不冲突。

## 间距模型（读这一节就够）

1. **所有外部垂直间距只来自 `template/src/rhythm.typ`**。组件写
   `block(above: rhythm.before("panel"), below: rhythm.after("panel"))`，
   不再自己写数值、不用 `v()`、不拿 `inset` 当外边距。
2. 配置里的 `[rhythm]` 全是**最终间隙**，不是增量；Typst 相邻块之间取较大者，
   显式间距覆盖（不是加上）段距。
3. 序列（答案区、目录）用 `rhythm.gap(前一类型, 后一类型)` 一次给出整段间隙，
   不再出现 `below + v() + above` 的叠加。
4. 盒内间距（padding、grid gutter、行距）留在 `[components.*]`，命名一律
   `pad` / `gap` / `row-gap`，不叫 `margin`。
5. 分页只丢弃一侧（页顶的 `above`、页底的 `below`），所以可能落在分页处的
   边界保留 `before` / `after` 两个名字。
6. **同一序列里，行距与段距同值**：段落、列表、题目、选项、答案、脚注这些序列的
   行距（`par.leading`）与该序列的项间距（`enum.spacing`、grid `row-gap`、
   `[rhythm.sequence]` 的条目间隙）取同一个值。无论哪一侧偏大，都会让读者
   分不清“换行”和“换项”；调整其中一项时必须成对调整另一项。

`[text]` 的 `line-gap` 与 `paragraph-gap` 都是“正文字号的倍数”：
Typst 的 `leading` 是**行盒之外的额外空隙**（不是 CSS 行高），`paragraph-gap`
是段间距。两者共同决定正文节奏，改之前先读 `template/src/rhythm.typ` 顶部注释。

`#noindent` 只用来处理一种情况：行间公式把原来的自然段从版面上断开，公式之后
仍然是同一段话的延续，此时取消该段的首行缩进。列表、代码块、图之后的文字在中文
排版里属于新的一段，应当保留两格缩进；章导语是否取消缩进由作者决定，模板不强制。

## 配置

配置分两层：`config.default.toml` 是模板默认值（只读参考），`config.toml` 写本书
差异。值全是裸数字，单位在每段标题处注明并由 `template/src/theme.typ` 显式换算。
分组：

| 节 | 内容 |
| --- | --- |
| `[book]` | 书名、卷次、版次、著者与出版社 |
| `[page]` | 纸张、页边距（mm） |
| `[text]` | 正文字号、行距、段距、缩进 |
| `[type-scale]` | 字号阶梯（相对正文字号） |
| `[line-widths]` | 线宽阶梯（pt） |
| `[transparency]` | 透明度阶梯（% 透明度损失量） |
| `[fonts]` / `[colors]` | 字体族与配色 |
| `[labels]` / `[numbering]` | 固定文案与编号格式 |
| `[rhythm]` | 全部外部垂直间距（最终间隙，em） |
| `[components.*]` | 各组件的视觉参数（内边距、线宽、字号、颜色） |
| `[components.cover]` | 封面/扉页的横向度量（字距、水平间隙、光学对齐、版心距离） |

`theme.typ` 会校验配置：**缺键或拼错键会直接报错**，不会静默回退。

### 两份配置

`config.default.toml` 是模板默认值，保留完整键名、单位与注释，只读参考；
`config.toml` 是本书配置，只写要覆盖的键。`theme.typ` 把后者深合并到前者之上：
字典逐层合并，数组（如 `[[book.authors]]`）与标量整体替换。

```toml
# config.toml —— 本书只写差异
[book]
title = "计算方法"

[[book.authors]]
name = "庞承宙"
role = "编"

[components.footnote]
clearance = 0.8
```

没写的键一律继承 `config.default.toml`；合并后的配置仍走同一套校验：缺键由默认值
补齐，拼错键会报错并指出所在段。默认值只有一份，多本书共用时不必各存一份完整的
配置文件。

脚注区与正文的距离在 `[components.footnote].clearance`（em，相对正文字号）。
默认 `0.9`，即正文段距（`[text].paragraph-gap`，默认 `1.5`）的 60%；调大让脚注
离正文更远，调小则更贴近。`rule-gap` 只管分隔线到脚注正文的距离，不影响正文。

参考文献只需一行
`#bibliography(path("refs.bib"), style: "gb-7714-2015-numeric")`：
模板会自动开一个“参考文献”后置章，标题取 `[labels].bibliography`（默认
“参考文献”），并把 `#set text(lang: "zh")` 限制在参考文献内部；`title: none`
可以关闭标题。`path(...)` 不能省：Typst 在模板函数内部解析字符串路径时，会相对
模板文件而不是书稿目录；`path("refs.bib")` 在调用处求值，才能找到书稿的 `.bib`。
条目样式在 `[components.bibliography]`：`size` 是相对正文字号的
倍数，默认 `0.95`，介于正文与脚注（`0.9`）之间；`number-column` / `number-gap`
控制数字制编号的列宽与编号后的间距；`inset-x` 让整块左右各缩进，形成比正文窄的
版心；`leading` / `entry-spacing` 控制条目间的最终段距，必须大于 `leading`
（行间额外空隙），否则条目会挤成一段。作者—年份制没有编号，`number-*` 不参与。

### 引用样式预设

引用样式由 `[citation]` 配置，配合 Typst 内建 `cite` / `@key` / `footnote`：

```toml
[citation]
style   = "numeric"   # numeric | note
locator = false       # 仅 numeric：在 [n] 内附带页码/章节
full    = false       # 文末是否列出未引用的文献
```

- `numeric`（默认，讲义/教材）：正文与脚注按语统一用 `@key`，输出上标 `[n]`。
  需要页码时把 `locator = true`，再写 `@key` 或 `#cite(<key>, supplement: [第 12 页])`，
  显示 `[n, 第 12 页]`。
- `note`（数学史/人文专著）：正文写 `#cite(<key>, supplement: [第 12 页])`，
  由内置的中文脚注样式自动生成页下全引（无 `[M]/[J]`，西文姓氏不大写），
  重复引用显示“同上”；需要“按语 + 引文”时在 `#footnote[...]` 内写
  `#cite(<key>, form: "full")`。
- 自定义：给 `#bibliography(...)` 传 `style: path("xxx.csl")` 覆盖预设。

`[numbering]` 里 `section` / `subsection` 是正文章节号，附录用
`appendix-section` / `appendix-subsection`；改 `chapter` / `appendix` 的编号风格时，
这几组要一起改。节号只由配置决定，`#section` 不接受逐次覆盖；习题与复习题的标题
读取同一组模式，不会另拼一套数字。

### 封面与扉页的横向度量

封面与扉页的**纵向**是固定美术稿：位置、字号、装饰、44 条波形与渐变都放在
`template/src/cover.typ`，作者只需在 `[book]` 里写书名、著者和出版社。**横向**则在
`[components.cover]` 一节：

```toml
[components.cover]
margin = 24                  # mm：封面版心到页边的距离
[components.cover.tracking]  # 字距 = 该行字号 × 本值
title     = 0.15
[components.cover.gap]       # 水平间隙 = 该行字号 × 本值
title-volume = 0.25          # 书名 ↔ 卷次
author-name  = 1.0           # 同一行内著者名之间
[components.cover.optical]   # 光学对齐 = 该行字号 × 本值，正数右移、负数左移
title     = -0.03
```

三条约定：

1. **这些数是“字号倍数”，不是 em。** 封面各行的字号是 56 / 20 / 12pt，而环境
   字号是正文的 10.5pt；写成 em 就等于让 20pt 的副标题去乘 10.5pt。`template/src/cover.typ`
   在拿到每一行的 `size` 之后才相乘，倍数与字号因此始终绑在一起。
2. **字距、间隙、光学对齐都按角色给**（`series` / `edition` / `title` / `subtitle` /
   `volume` / `author` / `role` / `publisher`），`0` 表示不加字距。著者行的字距与
   名与名之间的间隙原来写死在一个全角空格里，现在分别是 `tracking.author` 与
   `gap.author-name`。
3. **`optical` 补偿的是“字面”与“字身框”的边距。** 汉字字面的左缘并不落在字身框
   上，字号越大偏得越多，所以补偿量只能按各自字号的比例给。旧版在这里对 20pt
   副标题与 12pt 著者共用同一个 4pt：书名、副标题、著者、出版社的左缘分别落在版心线
   右侧 1.1 / 1.5 / 1.5 / 1.6mm，而色条与版次胶囊的外缘正好压在 0 上——同一列里
   并存两套边缘。封面是左对齐，负值让字面左缘悬挂到版心线上（与色条、版次胶囊的
   外缘同一条线）；扉页是居中，正值把整组横移，补偿首末字面边距的不对称（西文数字
   的边距远宽于汉字，卷次写 `1` 时整组会偏左 1.1mm，写“上/中/下”时几乎不用补偿）。

`[components.cover.titlepage]` 只写差异项，缺的键继承封面。换书名首字、换卷次写法
（阿拉伯数字 ↔ 上/中/下）或改字号之后，字面边距会变：重新编译并量一次——

```bash
python3 tools/covermetrics.py build/main.pdf      # 逐块印出封面的字面横坐标
python3 tools/covermetrics.py build/main.pdf --margin 24
```

测量的是**字面**（ink）而不是字身框，`Δ` 一列是左边缘相对 `margin` 的偏差：封面
上前几块应当都落在 0 附近；扉页看 `cx` 是否等于页宽的一半。

## 编号、分页与书眉

- 篇页、章页、前置部分都从奇数页（右页）开始（附录章紧随附录分隔页，不强制奇数页）；自动补出的空页由书眉的空页检测隐藏页眉。
- 前置部分从第一个 `#foreword[...]` / `#preface[...]` 自动开始（罗马页码），正文从第一个
  `#introduction` / `#part` / `#chapter` 自动切换到阿拉伯页码；
  `#afterword[...]` 之后不再显示页码。
- `#cover()` 末尾自带一张空白页，扉页自然落在奇数页。
- 页码不靠页面自带的 numbering：`numbering.typ` 从 `<matter-mark>` 计算分区起点，
  书眉与目录共享 `folio()`。
- 书眉规则：偶数页跟章，奇数页跟节（只显示有编号的节）；编号节若起于奇数页，本节起始页只留页码，无编号节回退到章名；章末小结/复习题所在奇数页也不显示节信息。
- 序言、前言、导言、后记等无编号章中的节不编号：`#section` / `#subsection` 会按无编号节排版，也可以直接写 `==` / `===`；正文与附录的节号分别由 `[numbering].section` / `appendix-section` 控制。
- 目录按文档顺序列出前置、正文与后置条目，分区切换处留出额外间距；篇条目无页码，
  后记条目无页码。
- 图、表、代码的编号按章重新开始，与正文的章号对应。
- 习题按节编号（`习题 3.5`），位于每节末尾；复习题按章编号（`复习题 3`），与小
  结一起作为章末部分。小结与复习题不进入书眉：它们所在的奇数页只留页码。
- 答案区标题：练习/习题/复习题为“左侧色条 + 粗标题”，A/B 组为粗体标签。

## 校验与视觉回归

```bash
typst compile main.typ build/main.pdf
tools/verify.sh                    # 与 build/baseline/zeon-math-1.0.pdf 比对
tools/verify.sh --ref other.pdf    # 与任意基准比对
tools/verify.sh --quick            # 100 dpi，快速检查
```

`tools/verify.sh` 会：编译（必须零诊断）→ 对照基准检查页数 → 用 `fontcheck.py`
检查内嵌字体是否都在 `config.toml [fonts]` 里 → 用 `pixdiff.py`
在 150 dpi 下逐页比对像素（阈值 0：任何一页任何像素不同都失败）并比对文字抽取。
基准是当前模板的已批准渲染，默认 `build/baseline/zeon-math-1.0.pdf`；故意改动版式后
重新冻结：

```bash
cp build/main.pdf build/baseline/zeon-math-1.0.pdf
```

日常写作、增删章节、改文字都不应该更新基准；如果回归工具报告差异，先判断差异是否
来自预期改动，再决定是修代码还是更新基准。
