# v4-保守优化方案

**适用场景**：v3-B测试成功，优先保证稳定性
**预期效果**：轨迹稳定，回环成功率温和提升至40-45%

---

## 设计理念

**保守原则**：
1. 保持地面约束禁用（避免重复v3-A问题）
2. 小幅提高fitness_score阈值
3. 优化关键帧密度
4. 不引入新的风险因素

---

## 参数修改清单

### 1. 地面约束：保持禁用

```xml
<!-- 第12行：保持v3-B设置 -->
<arg name="enable_floor_detection" default="false" />
```

**理由**：
- v3-B已验证无轨迹偏差
- 室内场景Z轴漂移影响小
- 避免引入新的不确定性

---

### 2. 回环检测：温和提高

```xml
<!-- 第142行：小幅提高阈值 -->
<param name="fitness_score_thresh" value="2.5" />  <!-- 2.0→2.5，+25% -->

<!-- 第138行：保持搜索范围 -->
<param name="distance_thresh" value="12.0" />  <!-- 不变 -->
```

**理由**：
- 2.443, 2.601两个边界案例可被接受
- 增幅保守（25% vs 激进方案50%）
- 降低假阳性风险

**预期提升**：
- 成功率：34% → 40-45%
- 新增接受：2-3个边界回环

---

### 3. 关键帧密度：适度降低

```xml
<!-- 第134行：后端关键帧间距 -->
<param name="keyframe_delta_trans" value="0.5" />  <!-- 0.4→0.5m，+25% -->

<!-- 第68行：前端关键帧间距 -->
<param name="keyframe_delta_trans" value="0.5" />  <!-- 保持不变 -->
```

**理由**：
- 降低密度 → 提高数值稳定性
- 变化温和（25% vs 激进方案50%）
- 241个 → 预计降至180-200个

---

### 4. 信息矩阵：保持自适应

```xml
<!-- 第189行：保持v3设置 -->
<param name="use_const_inf_matrix" value="false" />  <!-- 不变 -->
```

**理由**：
- 自适应策略在v3-B中表现正常
- 不引入新变量

---

## 完整修改的launch文件部分

```xml
<?xml version="1.0"?>
<launch>
  <!-- 约束配置（室内场景） -->
  <arg name="enable_floor_detection" default="false" />  <!-- v4-保守: 保持禁用 -->
  <arg name="enable_gps" default="false" />
  <arg name="enable_imu_acc" default="true" />
  <arg name="enable_imu_ori" default="false" />

  <!-- ... 前面部分保持不变 ... -->

  <!-- hdl_graph_slam_nodelet -->
  <node pkg="nodelet" type="nodelet" name="hdl_graph_slam_nodelet"
        args="load hdl_graph_slam/HdlGraphSlamNodelet $(arg nodelet_manager)">

    <!-- 关键帧生成 -->
    <param name="keyframe_delta_trans" value="0.5" />     <!-- v4-保守: 0.4→0.5 -->
    <param name="keyframe_delta_angle" value="0.2" />

    <!-- 回环检测 -->
    <param name="distance_thresh" value="12.0" />         <!-- 保持不变 -->
    <param name="accum_distance_thresh" value="20.0" />
    <param name="fitness_score_thresh" value="2.5" />     <!-- v4-保守: 2.0→2.5 ⬆️ -->

    <!-- 地面边（保持禁用） -->
    <param name="use_floor_plane" value="$(arg enable_floor_detection)" />
    <param name="floor_edge_robust_kernel" value="NONE" />  <!-- 保持 -->
    <param name="floor_edge_stddev" value="5.0" />          <!-- 保持 -->

    <!-- 信息矩阵（保持自适应） -->
    <param name="use_const_inf_matrix" value="false" />  <!-- 保持 -->
    <param name="const_stddev_x" value="0.2" />
    <param name="var_gain_a" value="20.0" />

    <!-- ... 其他参数保持v3-B设置 ... -->
  </node>
</launch>
```

---

## 实施步骤

### 1. 备份当前配置
```bash
cd /home/jgc/slam_ws/src/hdl_graph_slam/launch
cp hdl_fastlio_indoor_standard.launch hdl_fastlio_indoor_standard.launch.v3b_backup
```

### 2. 应用v4-保守参数
只修改3个参数：
```bash
# 使用编辑器修改
nano hdl_fastlio_indoor_standard.launch

# 修改点1（第134行）：
keyframe_delta_trans: 0.4 → 0.5

# 修改点2（第142行）：
fitness_score_thresh: 2.0 → 2.5

# 保存退出
```

### 3. 重启系统
```bash
cd /home/jgc/project_slam
./stop_full_slam.sh no
./start_full_slam.sh indoor
```

### 4. 验证参数
```bash
rosparam get /hdl_graph_slam_nodelet/fitness_score_thresh
# 期望: 2.5

rosparam get /hdl_graph_slam_nodelet/keyframe_delta_trans
# 期望: 0.5
```

### 5. 测试15-20分钟

### 6. 分析结果
```bash
bash analyze_v3_test.sh
```

---

## 预期结果

### 成功标准
- ✅ chi2持续下降（与v3-B一致）
- ✅ 无inf/nan异常
- ✅ 回环成功率：40-45%（vs v3-B的34%）
- ✅ 轨迹稳定（无偏差）
- ✅ 关键帧数：180-200个（vs v3-B的241个）

### 性能对比预期

| 指标 | v3-B | v4-保守 | 改善 |
|------|------|---------|------|
| 回环成功率 | 34.48% | 40-45% | +15-30% |
| 关键帧密度 | 241个 | 180-200个 | -20% |
| 轨迹稳定性 | ✅ | ✅ | 保持 |
| Z轴漂移 | 可能微小 | 可能微小 | 保持 |

---

## 风险评估

| 风险 | 概率 | 影响 | 缓解措施 |
|------|------|------|----------|
| 回环提升不明显 | 中 | 低 | 可升级到激进方案 |
| 关键帧过稀 | 低 | 低 | 0.5m仍足够密集 |
| Z轴漂移 | 低 | 低 | 室内影响小 |

**总体风险**: ⭐ 低（几乎无新增风险）

---

## 优势对比

### vs v4-激进方案

| 方面 | v4-保守 | v4-激进 |
|------|---------|---------|
| **修改参数数量** | 2个 ✅ | 7个 |
| **风险程度** | 低 ✅ | 中 |
| **地面约束** | 禁用（稳妥）✅ | 启用+鲁棒核（需验证）|
| **回环提升** | +6-11% | +15-25% ⭐ |
| **实施复杂度** | 简单 ✅ | 中等 |
| **适用场景** | 稳定性优先 | 性能优先 |

---

## 后续优化路径

### 如果v4-保守成功
1. 可尝试进一步提高`fitness_score_thresh`到2.8或3.0
2. 或逐步引入地面约束（先测试Huber核）
3. 或尝试扩大`distance_thresh`到15.0

### 如果回环提升不明显
1. 升级到v4-激进方案
2. 或分析失败回环的best_score分布
3. 或考虑代码级优化（Top-N候选）

---

## 推荐决策树

```
v3-B测试完成
    │
    ├─ 轨迹稳定 ✅
    │   └─ 用户需求
    │       ├─ 稳定性优先 → v4-保守 ✅
    │       └─ 性能优先   → v4-激进
    │
    └─ 轨迹仍偏差 ❌
        └─ 深入诊断
            ├─ 检查TF tree冲突
            ├─ 分析里程计质量
            └─ 考虑降低关键帧密度
```

---

**版本**: v4-保守
**创建时间**: 2025-10-23
**修改参数**: 仅2个（最小变更）
**推荐度**: ⭐⭐⭐⭐⭐（稳定性优先场景）
