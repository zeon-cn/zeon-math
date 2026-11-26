# tools — 视觉回归

模板用像素级比对确认“改动代码后，输出是否与已批准的样子完全一致”。工具只依赖
Python 3 标准库与 poppler（`pdfinfo` / `pdftoppm` / `pdftotext`）。

## verify.sh

```sh
tools/verify.sh                  # 与冻结基准比对（150 dpi）
tools/verify.sh --quick          # 100 dpi，快速检查
tools/verify.sh --ref other.pdf  # 与另一份 PDF 比对
```

脚本依次做四件事：编译 `main.typ`（有任何编译器诊断即失败）；对照基准检查页数；
用 `fontcheck.py` 检查内嵌字体白名单；用 poppler 把两份 PDF 逐页栅格化，比较像素
与文字抽取，报告写到 `build/verify/last/`。任一页出现任何像素差异都会失败。

基准文件是 `build/baseline/zeon-math-1.0.pdf`。只有“视觉变化是有意的、并且已经逐页
看过”时才更新基准：

```sh
cp build/main.pdf build/baseline/zeon-math-1.0.pdf
```

## fontcheck.py

```sh
python3 tools/fontcheck.py build/main.pdf
```

Typst 在缺字或字体缺失时会静默回退：它在整个系统字体库里按族名挑一个含该字的
字体（名字越短越优先），`weight` 也随之丢失，编译期不会有任何警告。这个脚本把
每个内嵌字面与 `config.toml [fonts]` 比对，出现名单之外的字体即 FAIL。

退出码：`0` 全部符合设计配置，`1` 出现了回退字体。

## pixdiff.py

```sh
python3 tools/pixdiff.py --ref build/baseline/zeon-math-1.0.pdf --new build/main.pdf \
    --dpi 150 --report build/verify/manual
```

- `--tol-frac`：每页允许的差异像素比例，默认 `5e-4`；严格比对应传 `0`。
- `--max-delta`：忽略的单通道色差，默认 `8`；严格比对应传 `0`。
- `--pdftoppm/--pdftotext/--pdfinfo PATH` 与 `--jobs N`：覆盖工具路径与并行度。
- `--report DIR`：写出 `report.json` 与 `summary.md`。

退出码：`0` PASS（页数、页面尺寸、每页像素与文字都一致），`1` FAIL 或工具错误。

## covermetrics.py

```sh
python3 tools/covermetrics.py build/main.pdf
python3 tools/covermetrics.py build/main.pdf --pages 3 --margin 24
python3 tools/covermetrics.py books/methods/vol1/main.pdf --config books/methods/vol1/package/config.toml
```

封面的横向度量（`[components.cover]` 的字距、间隙、光学对齐）都以“字号倍数”表示，
改完只能靠眼睛或靠量。这个脚本量：把前几页栅格化，逐行找**字面**（ink）像素，按块
报告 y 区间、x 区间、宽度，以及左边缘相对版心线的偏差 `Δ`；居中页（扉页）自动认出来，
改报 `Δcx`。

- `--pages SPEC`：默认 `1-3`（封面、封面后的空白页、扉页）；`,` 分隔或区间。
- `--dpi N`：默认 600（1px ≈ 0.04mm）。
- `--margin MM`：版心线；默认读 `--config` 的 `[components.cover] margin`，读不到用 24。
- `--config PATH`：默认本包根目录的 `config.toml`；量别的书时指向那本书的配置。
- `--pdftoppm PATH`：覆盖 poppler 路径。

它是量具不是检查：偏差大也返回 0。版式是否合格由 `verify.sh` 的逐像素比对与作者
的判断负责。块的顺序就是版面上的顺序：封面第 1 块是系列行（文字在色条与间隙之后），
第 2 块是版次胶囊（文字在内边距之后），其余各块的 `Δ` 都应当落在 0 附近。

## PASS 的含义与边界

PASS 表示在指定 DPI 下栅格完全一致：版式、字体、间距、图像与文字抽取都相同。
它不检查 PDF 内部结构（对象顺序、压缩方式、元数据），也看不到低于该 DPI 的
亚像素差异。因此它适合回答“这一页看起来是不是完全没变”，而不是“PDF 文件是否
逐字节相同”。
