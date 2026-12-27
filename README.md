# MoonRQA：MoonBit 递归定量分析

MoonRQA 将有限时间序列或多维状态轨迹转换为递归矩阵，计算连续对角线、竖线与有界回返间隔，并输出可复现的统计报告。适合设备信号工程师、时间序列研究者和多传感器系统开发者。这里的 recurrence 指状态空间中的再次邻近；不处理日历重复规则。

本项目是独立实现的通用离线分析库。数学定义参考 RQA 文献与 pyunicorn；不宣称新算法、与 pyunicorn 全接口兼容或适用于临床判断。查询范围与相邻项目差异见[查重记录](docs/competition/duplicate-check.md)。

## 安装与环境

版本 `0.1.11`，模块 `kekeshuo/moonrqa`，MIT 许可。预言机摘要计数的修复详见[版本记录](CHANGELOG.md)。

当前源码和 CI 配置固定使用 `moon 0.1.20261218`、`moonc 1.0.0-rc3+59b6157b9`、`moonrun 0.1.20261218`，不代表 MoonCakes 服务端实际版本。生产库只依赖该工具链的官方 core。CI 在 Ubuntu 24.04 分别检查、构建、测试并运行 wasm-gc、wasm、js、native；JS 需要 Node.js 22，native 需要平台 C 编译器。Windows 没有 C 编译器时仍可使用前三种目标。

在一个空目录初始化消费者，安装精确版本：

```sh
moon new demo
cd demo
moon add kekeshuo/moonrqa@0.1.11
```

将示例项目根目录的 `moon.pkg` 替换为：

```moonbit
import {
  "kekeshuo/moonrqa" @rqa,
}

pkgtype(kind: "executable")
```

在新建的 `demo` 中移出初始化模板的示例源码、测试、`README.mbt.md` 和 `cmd` 目录，保留 `moon.mod`。将下面代码保存为根目录的 `main.mbt`，执行 `moon run .`：

```moonbit
fn main {
  let t = @rqa.embed([0.0, 1.0, 0.0, 1.0, 0.0], 2, 1).unwrap()
  let r = @rqa.recurrence(t, 0.0, @rqa.Chebyshev, 0, 16).unwrap()
  let q = r.quantify(2, 2).unwrap()
  println(q.to_json().stringify())
}
```

这里得到 4 个二维嵌入点；12 个可比较位置中 4 个递归，RR 为 `1/3`。对角线长度下限为 2，DET 为 1。示例为了简洁使用 `unwrap`；业务程序应匹配 `Result` 并处理 `Invalid`、`Limit`、`Numeric`。

## 已实现的能力

- 轨迹拥有自己的数据快照；检查非空、矩形、有限坐标和资源上限。支持前向延迟嵌入、切片、坐标投影、抽取、去线性趋势和总体标准差缩放。
- Chebyshev、Manhattan、Euclidean 三种距离；自递归、矩形交叉递归、联合交集及共同可比较域上的并集／一致性分析。
- 独立保存“排除”掩码。三值矩阵中 `-1` 表示排除、`0` 表示可比较但不递归、`1` 表示递归。
- 最长对角线、竖线、横线直方图，以及两次递归之间完整观测到的白色间隔；RR、DET、LAM、均线长、发散度、自然对数熵、捕获时间和平均回返间隔。
- 目标递归率阈值选择（包含相等距离，不拆分并列点）、滞后剖面、完整滑窗分析、阈值敏感性扫描、局部矩形裁剪和分块密度。
- 有界数值 CSV／JSON 输入，参数明确的 JSON 报告，数值 CSV 汇总，静态 SVG 递归图。

完整公开接口见 [pkg.generated.mbti](pkg.generated.mbti)，数据模型和复杂度见[设计说明](docs/architecture.md)。

## 三个可运行工作流

克隆仓库后运行：

```sh
git clone https://github.com/kekeshuo/moonrqa.git
cd moonrqa
moon run examples/signal
moon run examples/regime
moon run examples/coupling
```

1. **设备信号**：工程师读取一列周期电压 CSV，前向嵌入成二维轨迹，生成自递归矩阵、参数化 JSON 统计和 SVG。示例将 SVG 文本作为 JSON 字段输出，调用方可将其写入文件。
2. **区间变化**：研究者读取 JSON 轨迹，分别对常值段和漂移段计算完整窗口 RQA，导出窗口与阈值扫描 CSV，比较 RR 的变化；不输出未经验证的异常概率。
3. **多传感器对齐**：集成程序计算交叉滞后剖面。对滞后 `k`，从两条轨迹的 `max(0, -k)` 和 `max(0, k)` 开始，取剩余长度的较小值对齐。输出联合递归摘要和共同可比较域 Jaccard 系数；并集为空时系数为 `null`。

Python 3.8 及以上可自动检查三个流程的结构化输出、数值结果及 SVG XML：

```sh
python scripts/verify_workflows.py --target wasm-gc
```

## 核心 API 示例

CSV 是受限的数值方言：逗号分隔、可选首行标题，换行可以用 LF 或 CRLF，允许末尾一个换行。标题和数据都拒绝单独的 CR、引号、空字段、空记录和不等宽行。数值中的下划线仅可放在两个十进制数字之间；JSON 不接受下划线。它不实现完整 RFC 4180。

CSV 和 JSON 导出对部分带连续零的数字使用科学计数法。高精度大轨迹的导出文本仍可能超过单次导入上限。需要回读时，用 `slice(start, min(1024, remaining))` 每次导出至多 1,024 行，分别解析，再按顺序拼接各段 `rows()` 并重建轨迹后分析。分段独立分析会漏掉跨段的递归点和线段。

```moonbit
let t = @rqa.trajectory_csv("x,y\n0,1\n1,0\n0,1\n", true).unwrap()
let scaled = t.standardize().unwrap()
let chosen = @rqa.recurrence_at_rate(scaled, 0.4, @rqa.Euclidean, 0, 9).unwrap()
let summary = chosen.matrix.quantify(2, 2).unwrap()
let svg = chosen.matrix.to_svg(8, "观测状态", 9).unwrap()
ignore(summary)
ignore(svg)
```

`recurrence_at_rate` 在可比较距离中选出达到请求比例的最小观测阈值。包含所有相等距离，因此实际比例可能超过目标；目标 0 选择最小观测距离，也可能有递归点。没有可比较点时返回错误。

```moonbit
let a = @rqa.embed([0.0, 1.0, 2.0], 1, 1).unwrap()
let b = @rqa.embed([9.0, 0.0, 1.0, 2.0], 1, 1).unwrap()
let cross = @rqa.cross_recurrence(a, b, 0.0, @rqa.Chebyshev, 12).unwrap()
let profile = cross.lag_profile(-3, 3).unwrap()
let best = @rqa.best_lag(profile) // Some(1)
ignore(best)
```

正滞后 `k` 比较 `A[i]` 与 `B[i+k]`。`best_lag` 用递归点数和可比较点数的整数交叉乘积比较比例，不按浮点近似值排序。并列时先选支持点更多的滞后，再选绝对值更小、最后有符号值更小的滞后；无有效可比较点则返回 `None`。超出矩阵边长或总格数限制的滞后计数不参与选择，`lags_csv` 对这类记录返回错误。交叉分析不自动推断时钟、采样率、插值或因果关系。

## 所有权与升级说明

`Trajectory` 与 `Recurrence` 是经校验的只读快照：内部 `values`、`bits`、`mask` 使用字段级 `priv` 隐藏，外部包不能读取、模式匹配或通过嵌套 `RateSelection.matrix` 取得底层可变数组。只读的尺寸标量仍可读取；外部包不能构造或用记录更新伪造这两个类型。

**从 0.1.4 及以前升级**：以前这些数组字段意外可见，调用者可静默破坏轨迹、递归点和统计分母；本版有意封闭该不安全访问。读取坐标请用 `rows()` / `point()`，读取矩阵请用 `rows()` / `cell()` / `shape()`，修改数据后须重新调用 `trajectory()` 或 `recurrence_from_rows()` 校验。数组输入、上述数组输出、距离矩阵及直方图均是独立快照；修改、缩短或清空它们不改变已构造对象及其统计。无需修改使用公开方法的代码。此修复不改变数学定义或统计算法。

`tools/ownership` 是独立包边界的可运行回归；`verify_public_ownership.py` 在临时模块中先检查、构建和运行正例，再检查 12 个负例的明确编译诊断，覆盖直接读取、改写／缩短、模式匹配、嵌套掩码及记录更新，不把任意编译失败当作通过。

```sh
moon run tools/ownership --target wasm-gc --deny-warn
python scripts/verify_public_ownership.py --target wasm-gc
```

## 统计约定与已知限制

- 阈值判断为 `distance <= threshold`。自递归排除 `abs(i-j) <= theiler`，所以 `theiler=0` 也排除主对角线；交叉矩阵默认不排除任何位置，需要时显式调用 `exclude_band`。
- RR 分母仅包含未排除位置；DET／LAM 分母为全部可比较递归点。无递归点时 DET／LAM 为 0；没有可比较点的 RR、没有合格线的均值／发散度为 `None`，JSON 中表示为 `null`。
- 每条最大连续黑线只计一次；排除位置中断线段。白间隔只统计被两个黑点包围且不含排除位置的竖向间隔，首尾不完整间隔被删失，不是无偏回返时间估计。
- `validate()` 和 CSV 导出会检查摘要的计数、线长熵与间隔约束。没有原矩阵时无法证明摘要来自某个具体排列；大范围直方图只做必要条件检查，详见[算法说明](docs/architecture.md)。
- 总体标准化逐坐标处理，常值坐标映射为 0。去趋势逐列拟合最小二乘直线，在计算残差时保留乘法和求和余项，避免混合量级的小信号提前消失。欧氏与曼哈顿距离保留求和余项，极小欧氏距离先按二次幂放大再平方。阈值按实际 Double 值包含等号，不用容差合并相邻距离。计算不提供任意精度或误差区间。
- 每条轨迹至多 4,096 行、64 维，坐标绝对值不超过 `1e100`；矩阵至多 1,048,576 格，且每边至多 4,096。每次分配还受调用方 `max_cells` 约束；不是所有最大行数都能组成最大方阵。
- 目标率选择至多 262,144 格，保存并排序可比较距离；窗口／阈值扫描累计访问至多 16,777,216 格。SVG 至多 65,536 格；数值输入文本至多 2 Mi 个 UTF-16 代码单元。详见[资源与输入边界](docs/security.md)。
- 不支持缺失值插补、不规则时间重采样、GPU、流式无限输入、显著性检验、Lyapunov 指数拟合或医疗解释；发散度只是最长合格对角线长度的倒数。

## 检查、构建与测试

```sh
moon info
moon fmt --check
moon check --deny-warn
moon build --deny-warn
moon test --deny-warn
python scripts/verify_release_docs.py
python scripts/verify_workflows.py --target wasm-gc
python scripts/verify_oracle.py --target wasm-gc
```

使用 `--target wasm-gc`、`wasm`、`js`、`native` 选择后端。CI 覆盖四个后端的 check/build/test、三个完整工作流、独立预言机、公开所有权边界（含编译负例）和格式／接口检查，见 [ci.yml](.github/workflows/ci.yml)。

当前源码的 72 项 MoonBit 测试覆盖正常路径、数值与资源边界、输入所有权、三值掩码、线段端点、统计分母及报告格式。独立 Python 预言机不调用库实现作为预期值：穷举 21,297 个 1×1 至 3×3 的三值矩阵，比较四种直方图及线长下限为 1、2、4 时的 63,891 份摘要，另验证 384 个轨迹／距离／目标阈值案例。

预言机先用 0、2、4 份摘要的反例自检，再核对每个矩阵是否恰有 3 份摘要。报告的 `summaries` 只统计实际比对通过的摘要，不含自检。请勿使用 `python -O` 禁用断言。这些检查是有界正确性证据，不是全输入证明或代码覆盖率百分比。

## 许可、参考与 AI 使用

项目采用 [MIT](LICENSE)。数学行为参考 Marwan 等人的 RQA 综述和 BSD-3-Clause 的 pyunicorn；没有复制其实现或测试素材。依赖、许可边界见 [THIRD_PARTY.md](THIRD_PARTY.md)。本项目使用 AI 辅助调研、实现、测试和文档，具体责任与验证范围见 [AI_USE.md](AI_USE.md)。
