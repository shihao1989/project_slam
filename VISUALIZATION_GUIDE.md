# hdl_graph_slam 建图可视化指南

**创建时间**: 2025-10-23
**适用版本**: v4-激进配置

---

## 📋 概述

本指南介绍如何使用RViz实时查看hdl_graph_slam的建图效果，以及如何保存和离线查看地图数据。

---

## 🎯 可视化内容

### 1. 多帧融合点云地图 (Map Points)

- **话题**: `/hdl_graph_slam/map_points`
- **颜色**: 白色或彩虹色（按高度）
- **说明**: hdl_graph_slam后端优化后的全局一致性点云地图
- **更新频率**: 每次图优化后更新（默认2秒）

**特点**:
- 包含所有关键帧的融合点云
- 经过回环检测优化，消除累积误差
- 显示完整的环境地图

---

### 2. FAST-LIO实时点云 (Cloud Registered)

- **话题**: `/cloud_registered`
- **颜色**: 彩色（按强度）
- **说明**: FAST-LIO前端实时配准的点云
- **更新频率**: 10Hz

**特点**:
- 显示当前扫描的点云
- 已配准到全局坐标系
- 可用于实时监控扫描质量

---

### 3. 运动轨迹 (Odom Path)

- **话题**: `/odom_hdl`
- **颜色**: 绿色轨迹线
- **说明**: 机器人经过位姿图优化后的全局轨迹

**特点**:
- 显示机器人完整运动路径
- 回环优化后轨迹会发生修正
- 可观察轨迹闭合情况

---

### 4. 位姿图可视化 (Graph Markers)

- **话题**: `/hdl_graph_slam/markers`
- **说明**: 位姿图的节点和边可视化

**显示内容**:
- 🔴 **红色圆球**: 关键帧节点位置
- ⚪ **灰色线**: 里程计约束边（相邻关键帧）
- 🔵 **蓝色粗线**: 回环约束边（回环检测成功）

**关键指标**:
- 关键帧密度: 观察红球分布间距
- 回环约束: 蓝色线条越多，地图一致性越好

---

## 🚀 使用方法

### 方法1: 实时可视化（推荐）

#### 步骤1: 启动SLAM系统并打开RViz

```bash
cd /home/jgc/project_slam

# 一键启动（自动启动系统和RViz）
./visualize_map.sh
```

**自动执行**:
1. 检查ROS系统状态
2. 如未运行，自动启动完整SLAM系统（PTP + Livox + FAST-LIO + hdl_graph_slam）
3. 等待30秒系统稳定
4. 启动RViz并加载配置

---

#### 步骤2: 移动机器人/播放数据

**选项A: 实时采集**
- 移动机器人进行扫描
- 观察RViz中地图逐渐生成

**选项B: 播放bag数据**（如有）
```bash
# 在新终端
rosbag play your_data.bag
```

---

#### 步骤3: 观察建图效果

**初始阶段（0-2分钟）**:
- 白色点云开始累积
- 绿色轨迹延伸
- 红色关键帧节点逐个出现

**探索阶段（2-10分钟）**:
- 地图点云越来越密集
- 轨迹覆盖更大区域
- 关键帧节点均匀分布

**回环阶段（机器人返回起点时）**:
- 🎉 **关键时刻**: 观察蓝色回环边出现
- 地图会发生微小跳变（优化修正）
- 轨迹闭合，消除累积误差

---

### 方法2: 保存地图后离线查看

#### 步骤1: 保存当前地图

```bash
# 在SLAM系统运行时执行
./save_map.sh
```

**保存内容**:
- `graph.g2o`: 位姿图文件（节点+边）
- `NNNNNN/cloud.pcd`: 每个关键帧的点云
- `NNNNNN/data`: 关键帧元数据
- `config_info.txt`: 配置和测试信息

**保存位置**:
```
/home/jgc/data_sda/project_slam/maps/v4_YYYYMMDD_HHMMSS/
```

---

#### 步骤2: 离线查看地图

```bash
./view_saved_map.sh /path/to/saved/map

# 或查看可用地图列表
./view_saved_map.sh
```

**查看选项**:
1. **g2o_viewer** (推荐)
   - 查看位姿图结构
   - 3D可视化关键帧节点和边
   - 可执行图优化实验

2. **PCL工具**
   - 查看单个关键帧点云
   - 验证点云质量

3. **导出完整地图**
   - 合并所有关键帧为单个PCD文件
   - 用于其他软件查看

---

## 📊 v4-激进配置预期效果

基于v4测试结果，您应该能观察到：

### ✅ 优秀的地图质量

**点云特征**:
- 清晰的墙壁、家具轮廓
- 无明显重影或漂移
- 地面平整（Huber核工作正常）

---

### ✅ 高密度回环约束

**回环指标**:
- 成功率: **77.41%** (v4实测)
- 表现: 大量蓝色回环边
- 分布: 返回已访问区域时频繁触发

**视觉效果**:
```
红色节点 ●————●————●————●
          |    |    |    |
灰色边    ●————●————●————●
          |  ／   ＼ |
蓝色边    ●／       ＼●  ← 这些是回环约束
```

---

### ✅ 稳定的轨迹优化

**轨迹特征**:
- 无明显跳变或撕裂
- 回环时平滑修正
- 起点和终点重合（如闭环路径）

---

### ⚠️ 关键帧分布

**当前状态** (v4):
- 关键帧数: 241个/12分钟
- 密度: 约20个/分钟
- 间距: 约0.6m

**视觉表现**:
- 红色节点分布较密集
- 可能出现局部节点聚集

---

## 🎨 RViz操作技巧

### 基础操作

| 操作 | 方法 |
|------|------|
| **旋转视角** | 鼠标左键拖动 |
| **缩放** | 鼠标滚轮 |
| **平移视角** | 鼠标中键拖动 |
| **重置视角** | 按 `r` 键 |

---

### 高级技巧

#### 1. 调整点云大小

**操作**:
- 左侧面板 → `Map Points`
- 修改 `Size (m)`: 0.05 → 0.1（更粗）

**用途**:
- 远距离观察时增大点云
- 近距离时减小以看清细节

---

#### 2. 切换颜色模式

**Map Points颜色选项**:
- `RGB8`: 真实颜色（如有）
- `Intensity`: 按反射强度着色
- `Z`: 按高度彩虹色（推荐）

**操作**:
- `Map Points` → `Color Transformer` → 选择 `Z`
- 调整 `Min/Max Value` 控制颜色范围

---

#### 3. 隐藏/显示图层

**场景**:
- 只看地图点云 → 隐藏 `FAST-LIO Cloud`
- 只看轨迹 → 隐藏点云，只显示 `Odom Path`
- 分析回环 → 只显示 `Graph Markers`

**操作**: 勾选/取消勾选左侧面板对应项

---

#### 4. 固定视角

**操作**:
- `Views` → `Current View` → 调整 `Distance`, `Pitch`, `Yaw`
- 或直接调整后点击 `Save` 保存视角

**推荐视角**:
```yaml
俯视图（查看平面布局）:
  Pitch: 1.57 (90度)
  Yaw: 0
  Distance: 20-50

侧视图（查看高度信息）:
  Pitch: 0
  Yaw: 0
  Distance: 20

鸟瞰图（整体概览）:
  Pitch: 0.785 (45度)
  Yaw: 0.785
  Distance: 30-50
```

---

## 📈 实时监控

### 监控回环检测

**新开终端执行**:
```bash
tail -f /tmp/hdl_graph_slam.log | grep -E "loop|best_score"
```

**观察输出**:
```
--- loop detection ---
best_score: 0.542    time: 3.317[sec]
loop found!!         ← 成功！应该能在RViz看到蓝色边
```

---

### 监控关键帧生成

```bash
tail -f /tmp/hdl_graph_slam.log | grep "flush_keyframe_queue"
```

**输出示例**:
```
flush_keyframe_queue - keyframes len:50   ← 关键帧数量
flush_keyframe_queue - keyframes len:51
...
```

---

### 监控图优化

```bash
tail -f /tmp/hdl_graph_slam.log | grep "chi2: (before)"
```

**健康输出**:
```
chi2: (before)1000.5 -> (after)95.3  ← 下降是好的
chi2: (before)1200.7 -> (after)96.1  ← 继续下降
```

**异常输出** (v3-A问题):
```
chi2: (before)33.9 -> (after)35.6   ← 增加！轨迹偏差
chi2: (before)inf -> (after)nan     ← 优化崩溃
```

---

## 🔍 地图质量评估

### 优秀地图的特征

✅ **点云质量**:
- 墙壁垂直、边缘清晰
- 地面水平、无波浪
- 无重影或模糊区域

✅ **轨迹质量**:
- 路径平滑连续
- 闭环路径起终点重合
- 无突变或跳跃

✅ **回环约束**:
- 蓝色边分布均匀
- 数量 > 10条（对于10分钟测试）
- 边长合理（不是超长连线）

---

### 常见问题诊断

#### 问题1: 点云有重影

**可能原因**:
- 回环检测失败
- 里程计漂移未修正

**检查方法**:
- 观察是否有蓝色回环边
- 检查日志: `grep "loop found" /tmp/hdl_graph_slam.log`

**解决方案**:
- 提高fitness_score_thresh
- 增加测试时间，让更多回环触发

---

#### 问题2: 地图扭曲或撕裂

**可能原因**:
- 地面约束冲突（v3-A问题）
- 回环误匹配

**检查方法**:
- 查看chi2变化: `grep "chi2: (before)" /tmp/hdl_graph_slam.log | tail -20`
- 检查参数: `rosparam get /hdl_graph_slam_nodelet/floor_edge_robust_kernel`

**解决方案**:
- 确认Huber核已启用
- 检查v4参数是否正确加载

---

#### 问题3: 关键帧密度过高

**表现**:
- 红色节点过于密集
- 局部区域节点聚集

**原因**:
- keyframe_delta_trans设置过小
- 机器人在原地旋转

**解决方案**:
- 提高keyframe_delta_trans到0.7-0.8
- 确保机器人有平移运动

---

## 📸 保存可视化截图

### 方法1: RViz内置截图

1. RViz菜单 → `File` → `Save Config As...`
2. 调整视角到最佳位置
3. 使用系统截图工具（如Flameshot）

---

### 方法2: 使用rosrun截图工具

```bash
# 保存点云话题为图像
rosrun image_view image_saver image:=/hdl_graph_slam/map_points
```

---

## 🎬 录制建图过程视频

### 使用ROS bag录制

```bash
# 录制关键话题
rosbag record -O mapping_demo.bag \
  /hdl_graph_slam/map_points \
  /cloud_registered \
  /odom_hdl \
  /hdl_graph_slam/markers \
  /tf
```

---

### 使用屏幕录制

```bash
# 安装SimpleScreenRecorder
sudo apt install simplescreenrecorder

# 或使用OBS Studio录制RViz窗口
```

---

## 💡 最佳实践

### 1. 测试前准备

- ✅ 确认v4参数已正确加载 (`./verify_params.sh v4-aggressive`)
- ✅ 清理旧日志 (`rm /tmp/*.log`)
- ✅ 规划测试路径（包含回环）

---

### 2. 测试中监控

- ✅ 实时观察RViz中回环边出现
- ✅ 监控日志输出
- ✅ 注意轨迹修正时刻

---

### 3. 测试后分析

- ✅ 保存地图 (`./save_map.sh`)
- ✅ 运行分析脚本 (`./analyze_v4_aggressive.sh`)
- ✅ 截图保存关键画面
- ✅ 归档测试数据

---

## 📁 相关文件

```
/home/jgc/project_slam/
├── visualize_map.sh          # 一键启动可视化
├── save_map.sh               # 保存当前地图
├── view_saved_map.sh         # 离线查看已保存地图
├── analyze_v4_aggressive.sh  # 分析v4测试结果
└── verify_params.sh          # 验证参数加载

/tmp/
├── hdl_slam_indoor.rviz      # RViz配置文件
├── hdl_graph_slam.log        # 后端日志
└── fast_lio.log              # 前端日志

/home/jgc/data_sda/project_slam/maps/
└── v4_YYYYMMDD_HHMMSS/       # 保存的地图数据
    ├── graph.g2o
    ├── config_info.txt
    └── NNNNNN/
        ├── cloud.pcd
        └── data
```

---

## ❓ 常见问题

### Q1: RViz启动后看不到点云？

**A**: 检查以下步骤：
1. 话题是否发布: `rostopic list | grep map_points`
2. 话题是否有数据: `rostopic hz /hdl_graph_slam/map_points`
3. RViz的Fixed Frame是否设置为`map`
4. 是否需要等待关键帧生成（通常需要移动机器人）

---

### Q2: 回环边（蓝色线）不出现？

**A**: 可能原因：
1. 机器人未返回已访问区域（未形成闭环）
2. 回环检测距离不够: 检查 `distance_thresh`
3. 回环阈值过严: 检查 `fitness_score_thresh`
4. 查看日志确认: `grep "loop found" /tmp/hdl_graph_slam.log`

---

### Q3: 地图保存失败？

**A**: 检查：
1. ROS服务是否可用: `rosservice list | grep save_map`
2. 目标目录是否有写权限
3. 磁盘空间是否充足: `df -h`
4. 查看错误日志: `tail -50 /tmp/hdl_graph_slam.log`

---

## 🎯 下一步

查看v4测试结果后，您可以：

1. **优化关键帧密度**
   - 修改keyframe_delta_trans到0.7-0.8
   - 重新测试并对比地图质量

2. **冲击85%回环目标**
   - 提高fitness_score_thresh到3.5
   - 在不同场景验证一致性

3. **生成最终地图**
   - 执行完整路径扫描
   - 保存高质量地图用于定位

---

**文档版本**: v1.0
**作者**: Claude (Business Analyst Mary)
**更新时间**: 2025-10-23 15:00
