# 参数调优追踪日志

**项目**: hdl_graph_slam + FAST-LIO 室内SLAM优化
**目标**: 提升关键帧密度 + 提升回环成功率至>85%
**配置文件**: `/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch`

---

## 📊 参数版本历史

### v0 - 原始配置（2025-10-17之前）

```yaml
# 关键帧生成
keyframe_delta_trans: 1.0         # 1m触发
keyframe_delta_angle: 0.5         # 0.5 rad (28.6°)

# 回环检测
distance_thresh: 10.0             # 10m搜索半径
fitness_score_thresh: 1.5         # 严格阈值
```

**性能表现**:
- 关键帧密度: 2.25个/分钟 (45个/20min)
- 回环成功率: ~60%
- 问题: 关键帧过稀疏，回环成功率不达标

**备份位置**: `hdl_fastlio_indoor.launch.backup_20251017_205801`

---

### v1 - 激进优化（2025-10-23 09:15）

```yaml
# 关键帧生成
keyframe_delta_trans: 0.25        # 降低75% ⬇️⬇️⬇️
keyframe_delta_angle: 0.2         # 降低60% ⬇️⬇️

# 回环检测
distance_thresh: 8.0              # 缩小20% ⬇️
fitness_score_thresh: 0.4         # 放宽73% ⬇️⬇️⬇️
```

**测试结果** (2025-10-23 09:15-09:39, 24分钟):
- ✅ 关键帧密度: 4.79个/分钟 (115个/24min) - **提升113%**
- ❌ 回环成功率: 2.78% (2/72) - **暴跌95%**

**分析**:
- ✅ 关键帧密度优化成功
- ❌ 回环检测失败，可能原因：
  1. keyframe_delta_trans=0.25m 过小，点云特征退化
  2. distance_thresh=8.0m 搜索范围太小
  3. fitness_score_thresh=0.4 理解有误或仍太严格

**备份位置**: `hdl_fastlio_indoor.launch.v1_keyframe_0.25`

**结论**: 需要平衡关键帧密度与回环成功率

---

### v2 - 平衡优化（2025-10-23 09:47）⭐ **当前版本**

```yaml
# 关键帧生成 - 适度放宽
keyframe_delta_trans: 0.35        # v1的1.4倍 ⬆️ (相比v0降低65%)
keyframe_delta_angle: 0.2         # 保持不变 ➡️

# 回环检测 - 扩大搜索+放宽阈值
distance_thresh: 12.0             # v1的1.5倍 ⬆️⬆️ (相比v0扩大20%)
fitness_score_thresh: 0.6         # v1的1.5倍 ⬆️⬆️ (相比v0放宽60%)
```

**调整理由**:
1. **keyframe_delta_trans: 0.25 → 0.35**
   - 平衡关键帧密度与点云质量
   - 预期关键帧数: 115 → 85-95个/24min (仍达标)

2. **distance_thresh: 8.0 → 12.0**
   - 扩大回环搜索范围50%
   - 覆盖更多潜在回环候选

3. **fitness_score_thresh: 0.4 → 0.6**
   - 进一步放宽判定条件
   - 测试fitness_score是否"值越大越宽松"

**预期效果**:
- 关键帧密度: 约3.5-4.0个/分钟 (目标5-7.5)
- 回环成功率: 目标30-50% (改善但可能仍不达标)

**测试结果** (2025-10-23 09:47-09:59, 12分钟):
- ✅ 关键帧密度: 9.33个/分钟 (112个/12min) - **超额达标**
- ❌ 回环成功率: 0% (0/58) - **完全失败，比v1更差！**

**分析**:
- ✅ 关键帧密度过高（9.33 > 目标7.5）
- ❌❌ 回环检测完全失败
- 🚨 **关键发现**: fitness_score_thresh理解错误！
  - fitness_score是"适配分数"，值越小质量越差
  - 从0.4提高到0.6实际上是**收紧了标准**（接受分数>0.6的回环）
  - 应该**降低阈值**才能放宽，或者理解为需要**远高于1.5**的值

**备份位置**: `hdl_fastlio_indoor.launch.v2_balance_fail`

**结论**: v2失败，参数调整方向错误，需要修正fitness_score语义理解

**状态**: ❌ 测试失败

---

### v3 - 修正优化（2025-10-23 10:12）⭐ **当前版本**

```yaml
# 关键帧生成 - 适度放宽
keyframe_delta_trans: 0.4         # 适中值 (v2:0.35, v1:0.25, v0:1.0)
keyframe_delta_angle: 0.2         # 保持不变 ➡️

# 回环检测 - 基于源码分析修正
distance_thresh: 12.0             # 保持v2 ➡️
fitness_score_thresh: 2.0         # 🚨修正！从0.6大幅提高到2.0 ⬆️⬆️⬆️
```

**调整理由（基于源码分析）**:
1. **fitness_score语义确认**:
   - 源码分析确认：`fitness_score = 平均最近邻距离（米）`
   - 判定逻辑：`if(best_score > thresh)` → 拒绝回环
   - **值越小 = 配准质量越好**
   - **降低阈值 = 收紧标准，提高阈值 = 放宽标准**

2. **参数修正**:
   - v0-v2一直在降低阈值（1.5 → 0.4 → 0.6），导致标准越来越严格
   - v3修正：大幅提高到2.0（比v0放宽33%）
   - 参考hdl_graph_slam官方：室外场景使用2.5，FAST-LIO使用1.0

3. **keyframe_delta_trans微调**:
   - v2的0.35导致密度9.33/min（超过上限7.5）
   - v3提高到0.4，预期降低密度到6-7/min（进入目标范围）

**预期效果**:
- 关键帧密度: 6-7个/分钟 (目标5-7.5) ✅
- 回环成功率: **50-70%** (显著改善) ⏳

**源码分析依据**:
- 文档: `fitness_score_source_analysis.md`
- 源码文件: `loop_detector.hpp:160`, `information_matrix_calculator.cpp:49-78`

**状态**: 🟡 等待测试验证

---

## 📋 参数变化对比表

| 参数名 | v0原始 | v1激进 | v2平衡 | v3修正 | 最终趋势 |
|--------|--------|--------|--------|--------|----------|
| `keyframe_delta_trans` | 1.0m | 0.25m ⬇️⬇️⬇️ | 0.35m ⬆️ | **0.4m** ⬆️ | 逐步放宽 |
| `keyframe_delta_angle` | 0.5 rad | 0.2 rad ⬇️⬇️ | 0.2 rad ➡️ | **0.2 rad** ➡️ | 保持 |
| `distance_thresh` | 10.0m | 8.0m ⬇️ | 12.0m ⬆️⬆️ | **12.0m** ➡️ | 保持 |
| `fitness_score_thresh` | 1.5 | 0.4 ⬇️⬇️⬇️ | 0.6 ⬆️ | **2.0** ⬆️⬆️⬆️ | **修正方向！** |
| `accum_distance_thresh` | 20.0m | 20.0m ➡️ | 20.0m ➡️ | **20.0m** ➡️ | 未改 |
| `min_edge_interval` | 5.0 | 5.0 ➡️ | 5.0 ➡️ | **5.0** ➡️ | 未改 |

---

## 🧪 测试结果对比

### 关键帧生成

| 版本 | 关键帧数 | 测试时长 | 密度 | 目标达成 |
|------|---------|---------|------|----------|
| v0 | 45 | 20min | 2.25/min | ❌ 太低 |
| v1 | 115 | 24min | 4.79/min | ✅ 接近 |
| v2 | 112 | 12min | 9.33/min | ⚠️ 超过上限 |
| v3 | 待测 | - | **预计6-7/min** | ⏳ 预期达标 |

**目标**: 5-7.5个/分钟

---

### 回环检测

| 版本 | 尝试次数 | 成功次数 | 成功率 | 目标达成 |
|------|---------|---------|--------|----------|
| v0 | ~18 | ~11 | **~60%** | ❌ 不达标 |
| v1 | 72 | 2 | **2.78%** | ❌ 严重下降 |
| v2 | 58 | **0** | **0%** | ❌❌ 完全失败 |
| v3 | 待测 | 待测 | **预计50-70%** | ⏳ 预期显著改善 |

**目标**: >85%

---

## 🔧 快速回滚指令

### 回滚到v0（原始配置）
```bash
cp /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch.backup \
   /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch
```

### 回滚到v1（激进优化）
```bash
cp /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch.v1_keyframe_0.25 \
   /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch
```

### 查看当前版本差异
```bash
diff /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch.backup \
     /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch
```

---

## 📈 下一步调参策略

### 如果v2测试成功率仍<50%

#### 选项A: 继续微调参数
```yaml
# A1: 进一步放宽fitness_score
fitness_score_thresh: 0.6 → 0.8

# A2: 继续扩大搜索范围
distance_thresh: 12.0 → 15.0

# A3: 再次放宽关键帧间距
keyframe_delta_trans: 0.35 → 0.4
```

#### 选项B: 检查fitness_score理解
- 阅读hdl_graph_slam源码，确认fitness_score含义
- fitness_score可能是：
  - **假设1**: 值越小越好（类似误差）→ 需要降低阈值
  - **假设2**: 值越大越好（类似分数）→ 需要提高阈值

#### 选项C: 进入方案2（混合优化）
- 实现Top-N候选回环验证
- 自适应fitness_score阈值
- 增强scan context参数

---

### 如果v2测试关键帧数<80

```yaml
# 再次降低关键帧间距
keyframe_delta_trans: 0.35 → 0.3
```

---

## 💾 数据归档

### v1测试数据
- 日志: `/tmp/hdl_graph_slam.log` (193KB, 2025-10-23 09:39)
- 报告: `/home/jgc/project_slam/test_results_analysis_20251023.md`
- PCD: `scans_1.pcd ~ scans_66.pcd`

### v2测试数据（待归档）
- 测试完成后归档到: `/home/jgc/data_sda/project_slam/tests/20251023_v2_test/`

---

## 📝 调参记录

### 2025-10-23 09:15 - v1测试
- **执行人**: Claude
- **测试时长**: 24分钟
- **结果**: 关键帧成功，回环失败
- **决策**: 进入方案A快速微调

### 2025-10-23 09:47 - v2参数应用
- **执行人**: Claude
- **修改内容**: 3个参数微调
- **状态**: 测试完成
- **预期**: 回环成功率改善至30-50%

### 2025-10-23 09:59 - v2测试完成 ❌
- **执行人**: User
- **测试时长**: 12分钟
- **结果**: 关键帧超额，回环完全失败（0%）
- **发现**: fitness_score_thresh理解错误
- **决策**: 需要修正参数调整方向，准备v3测试

### 2025-10-23 10:05 - 源码分析
- **执行人**: Claude
- **任务**: 深入分析hdl_graph_slam源码确认fitness_score语义
- **文件**: `loop_detector.hpp`, `information_matrix_calculator.cpp`
- **发现**: fitness_score = 平均最近邻距离（米），值越小越好
- **判定逻辑**: `if(best_score > thresh)` → 拒绝回环
- **结论**: 降低阈值 = 收紧标准，提高阈值 = 放宽标准
- **文档**: `fitness_score_source_analysis.md`

### 2025-10-23 10:12 - v3参数应用 ⏳
- **执行人**: Claude
- **修改内容**: 2个参数修正
  - `fitness_score_thresh: 0.6 → 2.0` (大幅提高，修正方向)
  - `keyframe_delta_trans: 0.35 → 0.4` (微调)
- **状态**: 等待测试
- **预期**: 关键帧6-7/min，回环成功率50-70%

### 2025-10-23 10:30 - v3-A首次测试 ❌
- **执行人**: User
- **测试结果**:
  - 关键帧数：116个 ✅
  - 回环成功率：2.81% (2/71) ❌
  - **问题发现**：参数未生效！
- **根因分析**:
  - launch文件设置：`fitness_score_thresh=2.0`
  - 实际运行参数：`fitness_score_thresh=0.8` (通过rosparam验证)
  - **系统未重启，使用了旧参数！**
- **数据验证**:
  - best_score ≤ 0.8: 2次接受 ✅
  - best_score 0.8-2.0: 17次拒绝 ❌ (如果阈值=2.0应该接受)
  - 外推：如果阈值=2.0，成功率应为26.76% (19/71)
- **决策**: 必须重启系统重新测试

---

## 🎯 最终目标

- ⏳ 关键帧密度: 5-7.5个/分钟 (v3实测: 116个，密度未知)
- ⏳ 回环成功率: >85% (v3首测失效: 2.81%，需重测)

**关键突破**: ✅ 通过源码分析修正了fitness_score语义理解

**关键教训**: ❌ 修改launch文件后必须重启系统以应用参数

**当前最佳**: v0原始配置（成功率~60%）

---

### 2025-10-23 11:00 - v3-A第二次测试 ⚠️
- **执行人**: User
- **测试结果**:
  - 关键帧数：241个
  - 回环成功率：34.48% (10/29) ✅ **显著改善！**
  - 参数验证：fitness_score_thresh=2.0 ✅ 正确应用
- **数据分析**:
  - 所有接受的回环best_score ≤ 2.0 ✅
  - 成功回环: 0.019, 0.078, 0.090, 0.240, 0.922, 1.056, 1.530, 1.541, 1.563, 1.684
  - 拒绝回环: 2.443, 2.601, 15.371, 16.751, 18.076 ✅ 正确拒绝
- **新问题发现**: 🚨 **轨迹出现严重偏差！**
  - chi2优化异常：`(before)33.9413 -> (after)35.6264` ❌
  - 多次出现inf和-nan
  - Lambda值暴涨：4.4e14
- **决策**: 进入v3-B诊断和修复

### 2025-10-23 11:15 - v3-B轨迹偏差诊断 🔍
- **执行人**: Claude
- **诊断文档**: `v3_trajectory_drift_diagnosis.md`
- **根因分析**:
  1. ⭐⭐⭐⭐⭐ **地面约束与回环约束冲突**
     - `floor_edge_robust_kernel=NONE` → 无鲁棒核保护
     - `floor_edge_stddev=5.0` → 约束较弱但仍存在
     - 地面检测误差导致与回环约束严重冲突
  2. 关键帧密度过高（241个，约12-16/min）
  3. 自适应信息矩阵可能计算不当
- **关键证据**:
  - 回环检测逻辑正常（阈值工作正确）
  - 图优化失败（chi2增加、inf/nan异常）
  - Lambda值暴涨（优化器陷入困境）

### 2025-10-23 11:20 - v3-B参数应用 ⭐ **当前版本**
- **执行人**: Claude
- **修改内容**: 1个关键参数
  ```yaml
  enable_floor_detection: true → false  # 禁用地面约束
  ```
- **理由**: 方案A - 快速验证地面约束是否是轨迹偏差的根本原因
- **优点**:
  - 快速验证
  - 无需修改其他参数
  - 回环检测仍然有效
- **缺点**: 失去Z轴约束，可能出现垂直漂移（但相比轨迹偏差是次要问题）
- **备份位置**: `hdl_fastlio_indoor_standard.launch.v3_floor_enabled`
- **状态**: ⏳ 等待测试验证
- **预期效果**:
  - chi2稳定下降，无inf/nan
  - 轨迹偏差消失
  - 回环成功率保持34%或更高

---

### 2025-10-23 12:00 - v4-激进参数应用 ⭐ **当前版本**
- **执行人**: Claude (Business Analyst Mary)
- **修改内容**: 7个关键参数（追求最佳性能）
  ```yaml
  # 1. 地面约束：启用+鲁棒核
  enable_floor_detection: false → true          # 重新启用
  floor_edge_robust_kernel: NONE → Huber        # 添加鲁棒核保护 ✅
  floor_edge_robust_kernel_size: 新增 2.0        # Huber核参数
  floor_edge_stddev: 5.0 → 15.0                 # 放宽3倍

  # 2. 回环检测：大幅放宽
  fitness_score_thresh: 2.0 → 3.0              # +50%
  distance_thresh: 12.0 → 15.0                 # +25%

  # 3. 关键帧密度：降低
  keyframe_delta_trans: 0.4 → 0.6              # 后端+50%
  (scan_matching_odometry): 0.5 → 0.6          # 前端同步
  ```
- **理由**:
  1. **Huber鲁棒核是关键**：自动降低地面检测outlier权重
     - kernel_size=2.0：误差<2m二次惩罚，>2m线性惩罚
     - 理论上可解决v3-A的约束冲突问题
  2. **大幅提高回环阈值**：
     - v3数据显示2.443, 2.601两个边界案例被拒绝
     - 提高到3.0可接纳更多有效回环
  3. **显著降低关键帧密度**：
     - v3的241个过多，导致数值不稳定
     - 提高到0.6m预计降至140-160个
- **备份位置**: `hdl_fastlio_indoor_standard.launch.v3b_tested`
- **状态**: ⏳ 等待测试验证
- **预期效果**:
  - ✅ 轨迹稳定（Huber核解决约束冲突）
  - ✅ 回环成功率：50-60% (vs v3的34%)
  - ✅ 关键帧数：140-160 (vs v3的241)
  - ✅ Z轴约束恢复（无垂直漂移）
- **风险评估**:
  - 中等风险：地面约束可能仍有问题
  - 缓解措施：Huber核+大stddev双重保护
  - 回退方案：如失败则采用v4-保守（禁用地面约束）

---

### 2025-10-23 14:21 - v4-激进首次测试 ⚠️ **参数未生效**
- **执行人**: User
- **测试时长**: 12分钟 (14:21-14:33)
- **关键发现**: 🚨 **v4参数未加载，系统运行v3-B配置！**
- **参数验证**:
  - fitness_score_thresh: 2.0 ❌ (期望3.0)
  - distance_thresh: 12.0 ❌ (期望15.0)
  - keyframe_delta_trans: 0.4 ❌ (期望0.6)
  - floor_edge_robust_kernel: NONE ❌ (期望Huber)
  - use_floor_plane: false ❌ (期望true)
- **测试结果**（基于v3-B配置）:
  - ✅ 轨迹稳定: Chi2正常下降，无inf/nan ⭐⭐⭐
  - 🎉 回环成功率: **77.41%** (24/31) - **超额达标！** ⭐⭐⭐⭐⭐
  - ❌ 关键帧数: 241个（与v3-A相同，参数未生效）
- **重大发现**: v3-B配置在本次测试中表现优异
  - 比v3-A回环成功率提升 **+42.93%** (34.48% → 77.41%)
  - 可能原因：测试路径差异（开阔场景 vs 复杂场景）
- **问题根因**: 修改launch文件后未完全重启系统
  - ROS参数服务器缓存了旧参数
  - 需要 killall roscore 清理环境
- **决策**: 需要严格按照重启流程重新测试v4
- **详细报告**: `v4_test_results_20251023.md`

---

**文档创建时间**: 2025-10-23 09:47
**最后更新**: 2025-10-23 14:40
**当前版本**: v4-激进（Launch文件已配置，等待正确加载验证）
**最佳实测版本**: v3-B（回环77.41%，轨迹稳定）
**下一步**:
1. **完全停止系统**: `./stop_full_slam.sh no`
2. **清理ROS环境**: `killall -9 roscore roslaunch; rm -rf ~/.ros/log/*`
3. **重新启动**: `./start_full_slam.sh indoor`
4. **⚠️ 关键验证**: `./verify_params.sh v4-aggressive` (必须全部✅)
5. 测试15-20分钟
6. 分析结果：`bash analyze_v4_aggressive.sh`
7. **对比v3-B结果**（77.41%成功率）

**关键教训**:
- ❌ 修改launch文件后必须**完全重启系统**（包括roscore）
- ❌ 不能依赖简单的节点重启（参数会被缓存）
- ✅ 必须使用verify_params.sh验证所有参数
- ✅ v3-B配置意外表现优异，可作为备选方案
