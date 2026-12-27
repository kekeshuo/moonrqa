# 版本记录

## 0.1.11 — 2026-12-27

- 修复 Python 预言机漏检缺失或多余摘要的问题。每个矩阵必须恰有三份摘要，报告按实际比对通过的份数计数。
- 增加空列表、少一份和多一份摘要的反例自检；禁用 Python 断言时停止验证。MoonBit 库实现、公开接口与依赖不变。

## 0.1.10 — 2026-12-26

- 修复 CSV 和 JSON 中超长小数与指数相互抵消时可能读错数值的问题。
- CSV 拒绝单独的回车符，避免漏读记录；数值下划线仅允许出现在两个十进制数字之间。
- 收紧摘要与窗口报告的校验，拒绝线段、间隔或递归点数无法在相应矩阵中成立的结果。
- 增加十项回归测试，公开接口与依赖不变。

## 0.1.9 — 2026-12-25

- 修复混合量级信号去趋势时小幅变化被抹平的问题，避免后续递归计数失真。
- `best_lag` 跳过超出矩阵边长或面积限制的滞后计数，`lags_csv` 拒绝导出此类记录。
- 收紧外部摘要的线长熵校验，拒绝与整数频数、最长线或合格点数矛盾的结果。
- 增加五项回归测试，公开接口与依赖不变。

## 0.1.8 — 2026-12-25

- 修复标准化时异号大值掩盖细小差异的问题，避免中间除法提前舍去仍可表示的极小结果。
- 根据整数线长分布校验可确定的熵；根据竖线、对角线和窗口对称性排除不可能的回返间隔。
- 新增七项回归测试。公开接口不变，部分以往能导出的矛盾摘要现在会返回错误。

## 0.1.7 — 2026-12-25

- 修复线性趋势的舍入残差与混合量级信号丢失，改善换轴时距离并列的稳定性。
- 收紧摘要和窗口报告校验，按整数计数比较滞后比例。修正双向滞后切片，空并集输出 `null`。
- 缩短部分 CSV／JSON 数字表示，说明高精度轨迹的分段交换方式，保留输入资源限制。
- 补充数值、报告、交换和对齐回归测试；工具链配置更新为 MoonBit 1.0.0-rc3。

## 0.1.6 — 2026-12-15

- 将 CI 工具链升级到 MoonBit 1.0.0-rc2，并修复 JSON 解析参数迁移导致的严格检查失败。
- 保留 JSON 嵌套深度上限与重复键拒绝行为，新增深度扫描边界回归。
- 更新中文快速入门的可执行包声明，校验文档配置与实际编译的示例一致。

## 0.1.5 — 2026-12-05

- 修复 `Trajectory.values`、`Recurrence.bits` 与 `Recurrence.mask` 意外公开的可变数组别名；使用字段级 `priv`，防止绕过构造校验修改坐标、递归计数、统计分母或数组长度。
- 明确兼容性影响：不再支持直接读取这三个不安全字段；请用快照方法读取、通过校验构造函数修改数据。其他公开方法、标量字段和统计定义不变。
- 增加外部包正向所有权回归和 12 个编译负例，覆盖模式匹配、嵌套结果及记录更新；CI 对四后端运行该门禁。原有输入／输出复制测试没有覆盖公开字段，此门禁补齐此前遗漏。

## 0.1.4 — 2026-11-27

- 修复非恒定次正规数轨迹去趋势时均值下溢造成的伪残差；以平移、二次幂缩放的坐标拟合，保留既有线性数据行为。
- SVG 标题严格按 XML 1.0 字符范围验证，拒绝 U+FFFE/U+FFFF 等非法字符，保留中文和合法补充平面字符。
- 新增三个回归测试，覆盖极小线性/非线性数据、大偏移数据及 XML 字符边界；公共 API 与依赖保持不变。

## 0.1.3 — 2026-11-26

- 修复中文 README 安装命令仍指定旧版的问题，使版本说明、安装命令与模块版本一致。
- 增加 CI 文档版本检查；工具链与库 API 保持不变。

## 0.1.2 — 2026-11-26

- CI now asserts exact versions for `moon 0.1.20261119`, `moonc 0.10.22+124d61d05`, and `moonrun 0.1.20261119` on every target.
- Clarified that these are the project CI toolchain versions; the MoonCakes public manifest does not expose the server-side compiler version.
- No library API or algorithm changes.

## 0.1.1 — 2026-11-25

- Fixed population standardization underflow for minimum subnormal Double values and constant coordinates; detrending now zeros constant subnormal coordinates.
- Added five numerical regression tests covering subnormal, mixed-dimension, close-large, and single-sample inputs.
- Updated derived-trait syntax and CI pin for MoonBit 0.10.22+124d61d05 without changing the public API.

## 0.1.0 — 2026-11-11

首次发布：有限轨迹、前向嵌入与预处理，三种距离，自／交叉／联合递归，排除掩码，最大线直方图和有界回返间隔，RQA 摘要、目标率阈值、滞后／窗口／阈值扫描、矩形裁剪与分块密度、CSV／JSON 及静态 SVG。附三个完整工作流、25 项测试与独立枚举预言机。
