# v3-A参数测试指导

**测试日期**: 2025-10-23
**参数版本**: v3-A (修正优化)
**核心修正**: fitness_score_thresh 从0.6大幅提高到2.0

---

## 🎯 测试目标

### 预期指标

| 指标 | v2实际 | v3目标 | 达成标准 |
|------|--------|--------|----------|
| 关键帧密度 | 9.33/min | **6-7/min** | 进入目标范围(5-7.5) |
| 回环成功率 | 0% | **50-70%** | 显著改善（最终目标>85%） |
| 测试时长 | - | **20分钟** | 确保足够数据量 |

---

## 📋 v3-A参数配置

```yaml
# hdl_graph_slam_nodelet
keyframe_delta_trans: 0.4         # v2: 0.35
keyframe_delta_angle: 0.2         # 保持
distance_thresh: 12.0             # 保持
fitness_score_thresh: 2.0         # ✅ 关键修正！v2: 0.6
```

**理论依据** (源码分析):
- `fitness_score = 平均最近邻距离（米）`
- 判定逻辑: `if(best_score > 2.0)` → 拒绝回环
- 含义: 接受配准后平均点距离 ≤ 2.0米的回环
- v2的0.6过于严格，v3的2.0比v0(1.5)放宽33%

---

## 🚀 测试流程

### Step 1: 准备测试环境

```bash
# 1. 确认当前系统状态
cd /home/jgc/project_slam
./check_slam_status.sh

# 2. 如果系统正在运行，先停止
./stop_full_slam.sh

# 3. 清理旧数据（可选，推荐）
rm /tmp/hdl_graph_slam.log
rm /tmp/fast_lio.log
rm /home/jgc/catkin_ws/src/FAST_LIO/PCD/*.pcd
```

### Step 2: 启动v3系统

```bash
# 启动完整SLAM系统
./start_full_slam.sh indoor

# 等待系统初始化（约60秒）
sleep 60

# 验证所有节点正常
./check_slam_status.sh
```

### Step 3: 执行建图任务

**路线要求** ⚠️ 重要：
- ✅ **明确的闭环路线** - 必须返回起点
- ✅ **返回路径与去程接近** - 偏差应<5m
- ✅ **包含转弯和直线** - 测试不同场景
- ✅ **移动速度适中** - 0.3-0.5 m/s
- ✅ **测试时长20分钟** - 确保足够数据

**建议路线示例**:
```
起点 → 走廊A（30m）→ 右转 → 走廊B（20m）→
右转 → 走廊C（30m）→ 右转 → 走廊B返回（20m）→
右转 → 走廊A返回（30m）→ 回到起点
```

### Step 4: 实时监控（可选）

在另一个终端运行监控：

```bash
# 打开新终端
cd /home/jgc/project_slam

# 实时监控（每2秒刷新）
watch -n 2 "./check_slam_status.sh | grep -E 'keyframe|loop'"

# 或者查看详细日志
tail -f /tmp/hdl_graph_slam.log | grep -E "keyframe|loop"
```

### Step 5: 停止并保存

```bash
# 测试完成后停止系统并保存地图
./stop_full_slam.sh yes

# 地图将保存到默认位置
```

---

## 📊 数据采集

### 自动分析脚本

```bash
#!/bin/bash
# v3测试结果快速分析

echo "=== v3-A测试结果 ==="
echo ""

# 关键帧统计
KEYFRAMES=$(grep "flush_keyframe_queue" /tmp/hdl_graph_slam.log | tail -1 | awk '{print $NF}' | sed 's/len://g')
SCANS=$(find /home/jgc/catkin_ws/src/FAST_LIO/PCD -name "*.pcd" -newermt "2025-10-23 10:12" | wc -l)
echo "关键帧数量: $KEYFRAMES"
echo "FAST-LIO扫描: $SCANS"

if [ -n "$KEYFRAMES" ] && [ -n "$SCANS" ] && [ "$SCANS" -gt 0 ]; then
    RATE=$(echo "scale=2; $KEYFRAMES * 100 / $SCANS" | bc)
    echo "关键帧接受率: $RATE%"
fi

echo ""

# 回环统计
LOOP_ATTEMPTS=$(grep -c "loop detection" /tmp/hdl_graph_slam.log)
LOOP_FOUND=$(grep -c "loop found" /tmp/hdl_graph_slam.log)
LOOP_NOT_FOUND=$(grep -c "loop not found" /tmp/hdl_graph_slam.log)

echo "回环检测尝试: $LOOP_ATTEMPTS"
echo "回环成功: $LOOP_FOUND"
echo "回环失败: $LOOP_NOT_FOUND"

if [ "$LOOP_ATTEMPTS" -gt 0 ]; then
    SUCCESS_RATE=$(echo "scale=2; $LOOP_FOUND * 100 / $LOOP_ATTEMPTS" | bc)
    echo "回环成功率: $SUCCESS_RATE%"
fi

echo ""

# Pose Graph统计
LAST_GRAPH=$(grep "nodes:" /tmp/hdl_graph_slam.log | tail -1)
echo "最终Pose Graph: $LAST_GRAPH"

echo ""

# 对比v2
echo "=== 与v2对比 ==="
echo "v2: 关键帧112个/12min (9.33/min), 回环0% (0/58)"
echo "v3: 关键帧${KEYFRAMES}个, 回环${SUCCESS_RATE}%"
```

保存为 `/home/jgc/project_slam/analyze_v3_test.sh` 并执行：

```bash
chmod +x /home/jgc/project_slam/analyze_v3_test.sh
bash /home/jgc/project_slam/analyze_v3_test.sh
```

---

## ✅ 成功标准

### 关键帧密度
- ✅ **达标**: 80-140个/20分钟 (4-7/min)
- ⚠️ **可接受**: 60-80个 (3-4/min)
- ❌ **不达标**: <60个 或 >160个

### 回环成功率
- ✅ **达标**: ≥50%
- ⚠️ **改善**: 20-50%（比v2的0%显著改善）
- ❌ **失败**: <20%

### 系统稳定性
- ✅ 无崩溃
- ✅ 无大量Transform错误
- ✅ CPU占用<80%

---

## 📝 测试后行动

### 场景A: v3达到预期（关键帧6-7/min，回环50-70%）

✅ **成功！**

下一步：
1. 微调参数争取更高成功率
2. 或进入方案B（代码级优化）追求85%目标

```yaml
# 微调建议
fitness_score_thresh: 2.0 → 2.5  # 进一步放宽
```

---

### 场景B: v3部分达标（关键帧达标，回环20-50%）

⚠️ **改善但仍不足**

下一步：
```yaml
# 选项1: 继续放宽阈值
fitness_score_thresh: 2.0 → 3.0

# 选项2: 扩大搜索范围
distance_thresh: 12.0 → 15.0
```

---

### 场景C: v3回环成功率仍<20%

❌ **修正方向可能仍有问题**

下一步：
1. 检查测试路线是否真的形成闭环
2. 查看best_score实际值（从日志）
3. 考虑源码中是否有其他限制条件
4. 进入方案B（代码级优化）

---

### 场景D: v3关键帧密度过高（>10/min）

⚠️ **需要放宽关键帧间距**

```yaml
keyframe_delta_trans: 0.4 → 0.5
```

---

## 🔬 调试技巧

### 查看实际fitness_score值

```bash
# 查看回环尝试的best_score
grep "best_score:" /tmp/hdl_graph_slam.log | tail -20

# 示例输出：
# best_score: 2.341    # >2.0 被拒绝
# best_score: 1.856    # ≤2.0 接受
# best_score: 0.923    # 优秀配准
```

如果看到大量 `best_score: 2.1 ~ 2.5` 被拒绝，说明阈值2.0略紧，可以提高到2.5-3.0

---

## 📋 测试检查清单

测试前：
- [ ] 系统已停止
- [ ] 旧日志已清理
- [ ] launch文件确认为v3配置
- [ ] 测试路线已规划

测试中：
- [ ] 系统正常启动
- [ ] 所有节点运行正常
- [ ] 按照规划路线移动
- [ ] 移动速度适中
- [ ] 确保返回起点

测试后：
- [ ] 系统安全停止
- [ ] 地图已保存
- [ ] 日志已采集
- [ ] 运行分析脚本
- [ ] 记录测试结果

---

## 💾 数据归档

```bash
# 归档v3测试数据
ARCHIVE_DIR=/home/jgc/data_sda/project_slam/tests/20251023_v3_corrected
mkdir -p $ARCHIVE_DIR

cp /tmp/hdl_graph_slam.log $ARCHIVE_DIR/
cp /tmp/fast_lio.log $ARCHIVE_DIR/
cp /home/jgc/project_slam/parameter_tuning_log.md $ARCHIVE_DIR/
cp /home/jgc/project_slam/fitness_score_source_analysis.md $ARCHIVE_DIR/

echo "v3 test data archived to $ARCHIVE_DIR"
```

---

**文档生成时间**: 2025-10-23 10:14
**预计测试时长**: 30-40分钟（含准备和分析）
**关键修正**: fitness_score_thresh修正方向，预期显著改善回环成功率

**祝测试成功！** 🚀
