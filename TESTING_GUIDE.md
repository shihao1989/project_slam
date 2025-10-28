# SLAM系统测试指南

**版本**: v1.0
**日期**: 2025-10-23
**适用系统**: FAST-LIO + hdl_graph_slam (v4-aggressive配置)

---

## 📋 目录

1. [快速测试](#快速测试)
2. [话题验证](#话题验证)
3. [建图质量测试](#建图质量测试)
4. [RViz可视化](#rviz可视化)
5. [性能监控](#性能监控)
6. [常见问题](#常见问题)

---

## 🚀 快速测试

### 1. 验证系统状态

```bash
# 一键检查所有状态
./check_slam_status.sh
```

**期望输出**:
- ✅ 所有节点运行中
- ✅ 话题正常发布
- ✅ TF树完整

### 2. 验证话题配置（修复后）

```bash
# 检查odom话题（确认无冲突）
rostopic list | grep odom

# 期望输出:
# /Odometry                    ← FAST-LIO
# /odom_hdl                    ← scan_matching
# /odom_optimized              ← hdl_graph_slam (开始建图后才发布)
# /hdl_graph_slam/odom2pub
```

### 3. 验证位置数据

```bash
# 对比三个里程计的位置（应该都接近）
echo "=== FAST-LIO /Odometry ===" && \
rostopic echo /Odometry -n 1 | grep -A 3 "position:" && \
echo "" && \
echo "=== scan_matching /odom_hdl ===" && \
rostopic echo /odom_hdl -n 1 | grep -A 3 "position:"
```

**期望结果**:
- 两个话题的x, y, z坐标差异 < 0.5米
- 如果差异 > 5米，说明仍有问题

### 4. 快速建图测试

```bash
# 手持或移动机器人，走一个小回环（约5米x5米）
# 持续30-60秒
# 然后检查关键帧数量

tail -50 /tmp/hdl_graph_slam.log | grep -i keyframe
```

**期望输出**:
```
flush_keyframe_queue - keyframes len: 10-20
# 数字逐渐增加，说明在正常建图
```

---

## 🔍 话题验证

### 检查发布者和订阅者

```bash
# 1. 检查 /odom_hdl（scan_matching发布）
rostopic info /odom_hdl

# 期望:
# Publishers:
#  * /velodyne_nodelet_manager (scan_matching_odometry)  ✅ 只有一个
# Subscribers: None 或 hdl_graph_slam

# 2. 检查 /Odometry（FAST-LIO发布）
rostopic info /Odometry

# 期望:
# Publishers:
#  * /laserMapping (FAST-LIO)  ✅ 只有一个
# Subscribers: None

# 3. 检查点云
rostopic info /cloud_registered

# 期望:
# Publishers:
#  * /laserMapping
# Subscribers:
#  * /velodyne_nodelet_manager (prefiltering, scan_matching, hdl)
```

### 检查话题频率

```bash
# FAST-LIO点云（应该~10Hz）
rostopic hz /cloud_registered

# FAST-LIO里程计（应该~10Hz）
rostopic hz /Odometry

# scan_matching里程计（应该~10Hz）
rostopic hz /odom_hdl

# hdl地图点云（应该0.2Hz，每5秒）
rostopic hz /hdl_graph_slam/map_points
```

---

## 📊 建图质量测试

### 测试1: 静止测试（基线）

**目的**: 验证无漂移

```bash
# 1. 确保机器人/传感器完全静止
# 2. 观察30秒
# 3. 检查位置变化

# 记录初始位置
rostopic echo /Odometry -n 1 | grep -A 3 "position:" > /tmp/pos_start.txt

# 等待30秒（不要移动！）
sleep 30

# 记录结束位置
rostopic echo /Odometry -n 1 | grep -A 3 "position:" > /tmp/pos_end.txt

# 对比
diff /tmp/pos_start.txt /tmp/pos_end.txt
```

**期望结果**:
- 位置变化 < 0.05米
- 如果 > 0.1米，说明有严重漂移

### 测试2: 小回环测试

**目的**: 验证回环检测和优化

**步骤**:
1. 从起点出发，走一个矩形回环（约5m x 5m）
2. 返回起点（尽量精确）
3. 在起点停留5秒
4. 检查日志

```bash
# 实时监控回环检测
tail -f /tmp/hdl_graph_slam.log | grep -E "loop|fitness|keyframe"
```

**期望输出**:
```
keyframe added (XX)           # 关键帧逐渐增加
fitness: 0.5-2.0              # fitness分数（越小越好）
loop detected between XX-YY   # 检测到回环
optimization time: XXms       # 优化完成
```

**评价标准**:
- 关键帧数: 约8-15个（0.6m间隔 → 5m回环）
- 回环检测: 应该至少检测到1个回环
- fitness分数: < 3.0（v4配置阈值）
- 返回起点误差: < 0.3米

### 测试3: 长距离测试

**目的**: 验证长时间稳定性

**步骤**:
1. 持续移动5-10分钟
2. 覆盖约100-200米距离
3. 如果可能，多次经过相同位置

```bash
# 测试前记录
echo "开始时间: $(date)" > /tmp/test_log.txt
rostopic echo /Odometry -n 1 | grep -A 3 "position:" >> /tmp/test_log.txt

# 移动10分钟...

# 测试后记录
echo "结束时间: $(date)" >> /tmp/test_log.txt
tail -100 /tmp/hdl_graph_slam.log | grep -E "keyframe|loop" >> /tmp/test_log.txt
```

**评价标准**:
- 关键帧数: 约100-200个（0.6m间隔）
- 回环数量: > 10个（取决于重复路径）
- 系统无崩溃
- 内存使用 < 2GB

---

## 🎨 RViz可视化

### 启动RViz

```bash
# 使用修复后的配置
rosrun rviz rviz -d /tmp/hdl_slam_indoor.rviz
```

**注意**: 如果看到错误，需要更新RViz配置（见下文）

### 验证显示内容

在RViz中应该看到：

1. **Grid（灰色网格）** - ✅ 参考框架
2. **TF（坐标系箭头）** - ✅ 显示所有坐标变换
3. **Map Points（白色/彩色点云）** - ✅ 全局地图
   - 颜色: RGB8或intensity
   - 点大小: 0.05m
4. **FAST-LIO Cloud（实时点云）** - ✅ 当前扫描
   - 颜色: Intensity
   - 点大小: 0.03m
5. **Odom Path（绿色轨迹）** - ✅ 里程计路径
   - 话题: `/Odometry`（修复后）
   - 颜色: 绿色
6. **Graph Markers（节点和边）** - ✅ 姿态图
   - 红色球: 关键帧节点
   - 蓝色线: 回环边

### 检查轨迹是否正确

**判断标准**:
- ✅ 绿色Odom Path跟随实际运动
- ✅ 无大幅跳变（< 1米）
- ✅ 无突然错位
- ✅ 回环时轨迹平滑修正

**错误示例**:
- ❌ 轨迹与实际完全不符（25米差异）→ 话题冲突未修复
- ❌ 轨迹剧烈抖动 → 配准失败或参数问题
- ❌ 轨迹螺旋飘移 → IMU外参或时间同步问题

---

## 📈 性能监控

### CPU和内存

```bash
# 监控SLAM进程
watch -n 2 'ps aux | grep -E "laserMapping|hdl_graph_slam|scan_matching" | grep -v grep'
```

**期望值**:
- FAST-LIO: CPU 50-100%, MEM 200-500MB
- hdl_graph_slam: CPU 20-80%, MEM 300-800MB
- scan_matching: CPU 10-30%, MEM 100-300MB

### 关键帧速率

```bash
# 每30秒统计一次关键帧数
watch -n 30 'tail -100 /tmp/hdl_graph_slam.log | grep -c "keyframe added"'
```

**期望值**:
- 静止: 0个/30秒
- 缓慢移动: 5-10个/30秒（0.3-0.6 m/s）
- 快速移动: 15-25个/30秒（0.9-1.5 m/s）

### 回环检测率

```bash
# 统计回环数
KEYFRAMES=$(tail -100 /tmp/hdl_graph_slam.log | grep -c "keyframe added")
LOOPS=$(tail -100 /tmp/hdl_graph_slam.log | grep -c "loop detected")
echo "回环检测率: $LOOPS / $KEYFRAMES = $(echo "scale=2; $LOOPS*100/$KEYFRAMES" | bc)%"
```

**期望值**:
- 新区域探索: 0-20%
- 重复路径: 30-80%（v4-aggressive配置）
- 目标: > 50%（如之前测试的77.41%）

---

## ⚠️ 常见问题

### Q1: RViz显示"No map received"

**原因**: hdl还没开始发布地图（需要关键帧）

**解决**:
```bash
# 移动传感器 > 0.6米，触发第一个关键帧
# 等待5-10秒后地图会出现
rostopic hz /hdl_graph_slam/map_points
```

### Q2: Odom Path不显示或乱跳

**原因**: RViz配置错误，订阅了错误的话题

**解决**:
```bash
# 检查RViz的Path订阅话题
# 应该是: /Odometry（不是 /odom_hdl）
# 如果错误，需要更新RViz配置
```

### Q3: "Client wants topic to have datatype..."错误

**原因**: RViz配置的消息类型与实际不符

**解决**:
```bash
# 删除旧配置，使用修复后的配置
rm ~/.rviz/default.rviz
rosrun rviz rviz -d /tmp/hdl_slam_indoor.rviz
```

### Q4: 建图混乱/漂移严重

**可能原因**:
1. 话题冲突未修复 → 检查 `rostopic info /odom_hdl`
2. IMU时间未同步 → 检查PTP状态 `sudo ptp4l -i ens49f1.201 -m -S`
3. 外参标定错误 → 检查 `~/catkin_ws/src/FAST_LIO/config/avia.yaml`
4. 点云质量差 → 检查环境（避免纯白墙、玻璃）

### Q5: 关键帧太少

**原因**: 移动距离不足，未触发关键帧阈值（0.6m）

**解决**:
```bash
# 检查当前关键帧参数
rosparam get /hdl_graph_slam_nodelet/keyframe_delta_trans
# 应该是: 0.6

# 移动 > 0.6米才会生成关键帧
```

### Q6: 回环检测失败

**可能原因**:
1. fitness_score超过阈值（3.0）→ 点云质量差或环境变化大
2. 距离超过阈值（15m）→ 走太远了才回来
3. 累积距离不足（20m）→ 刚开始建图，还没走够

**调试**:
```bash
# 查看fitness分数
tail -100 /tmp/hdl_graph_slam.log | grep fitness
# 如果所有分数都 > 3.0，考虑放宽阈值到4.0或5.0
```

---

## 📝 测试报告模板

### 基本信息
```
测试日期: 2025-XX-XX
测试环境: 室内/室外
测试时长: XX分钟
移动距离: 约XXX米
配置版本: v4-aggressive
```

### 系统状态
```
FAST-LIO状态: ✅ 正常 / ❌ 异常
hdl_graph_slam状态: ✅ 正常 / ❌ 异常
话题发布频率: XX Hz
CPU使用率: XX%
内存使用: XXX MB
```

### 建图质量
```
关键帧数量: XXX
回环检测次数: XXX
回环成功率: XX%
平均fitness分数: X.XX
最终位置误差: X.XX米
```

### 可视化验证
```
Odom Path准确性: ✅ 正常 / ❌ 异常
地图完整性: ✅ 完整 / ⚠️ 部分缺失 / ❌ 严重错误
回环修正效果: ✅ 平滑 / ❌ 跳变
```

### 问题记录
```
遇到的问题:
1. [问题描述]
2. [问题描述]

解决方法:
1. [解决步骤]
2. [解决步骤]
```

---

## 🎯 测试检查清单

**启动前**:
- [ ] PTP时间同步正常
- [ ] Livox驱动连接成功
- [ ] FAST-LIO发布点云和里程计
- [ ] hdl_graph_slam启动无错误

**测试中**:
- [ ] 话题频率正常（~10Hz）
- [ ] RViz显示正确
- [ ] 无明显漂移
- [ ] 关键帧正常生成
- [ ] 回环检测工作

**测试后**:
- [ ] 保存地图
- [ ] 查看地图质量
- [ ] 记录测试数据
- [ ] 备份日志文件

---

## 🚀 高级测试

### A. 地图质量定量评估

```bash
# 使用PCL工具评估地图点云质量
pcl_viewer /path/to/map/XXXXXX/cloud.pcd

# 检查地图g2o文件
g2o_viewer /path/to/map/graph.g2o

# 统计关键帧和边数量
echo "节点数: $(grep -c "VERTEX_SE3" /path/to/map/graph.g2o)"
echo "边数: $(grep -c "EDGE_SE3" /path/to/map/graph.g2o)"
echo "回环边数: $(grep "EDGE_SE3" /path/to/map/graph.g2o | wc -l)"
```

### B. 对比测试不同参数

```bash
# 测试v3参数（fitness_score_thresh=2.0）
# vs v4参数（fitness_score_thresh=3.0）

# 对比回环成功率和地图质量
```

### C. Bag文件回放测试

```bash
# 录制bag
rosbag record /livox/lidar /livox/imu -O test_indoor.bag

# 回放测试
rosbag play test_indoor.bag --clock

# 可以多次回放测试不同参数
```

---

## 📚 相关文档

- `ODOM_TOPIC_FIX_APPLIED.md` - 话题冲突修复报告
- `VISUALIZATION_GUIDE.md` - RViz详细使用指南
- `check_slam_status.sh` - 系统状态检查工具
- `verify_params.sh v4-aggressive` - 参数验证工具

---

**测试提示**:
1. **从简单到复杂**: 先静止测试 → 小回环 → 长距离
2. **记录数据**: 保存日志和地图用于对比
3. **重复测试**: 同一路线测试多次，验证一致性
4. **环境选择**: 避免纯白墙、玻璃、动态物体密集区域

**安全提示**:
- 手持测试注意传感器方向一致
- 移动速度 < 1m/s（匀速最好）
- 避免剧烈旋转和快速加速

---

**创建时间**: 2025-10-23 15:50
**最后更新**: 2025-10-23 15:50
