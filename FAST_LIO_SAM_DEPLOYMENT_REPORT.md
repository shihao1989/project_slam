# FAST-LIO-SAM部署完成报告

**日期**: 2025-10-24
**任务**: 部署FAST-LIO-SAM替换hdl_graph_slam
**状态**: ✅ 部署成功，等待测试

---

## 部署总结

### ✅ 已完成的步骤

1. **创建workspace**: `/home/jgc/fast_lio_sam_ws`
2. **克隆代码**: FAST-LIO-SAM + 子模块（FAST_LIO, livox_ros_driver）
3. **安装依赖**: ros-noetic-gtsam (4.2.0)
4. **配置Avia**: 复制现有avia.yaml配置
5. **编译系统**: catkin_make成功编译
6. **创建launch**: run_avia.launch专用配置

### 📂 目录结构

```
/home/jgc/fast_lio_sam_ws/
├── src/
│   └── FAST-LIO-SAM/
│       ├── fast_lio_sam/              # 主ROS包
│       │   ├── launch/
│       │   │   ├── run.launch         # 通用launch
│       │   │   └── run_avia.launch    # Avia专用 ✅
│       │   └── config/
│       │       ├── config.yaml        # 后端配置
│       │       └── sam_rviz.rviz      # RViz配置
│       └── third_party/
│           ├── FAST_LIO/              # 前端里程计
│           │   └── config/
│           │       └── avia.yaml      # Avia配置 ✅
│           └── livox_ros_driver/      # Livox驱动
├── devel/
│   └── lib/
│       └── fast_lio_sam/
│           └── fast_lio_sam_node      # 编译的二进制 ✅
└── build/
```

### 🔧 配置文件

| 文件 | 路径 | 状态 |
|------|------|------|
| **Avia配置** | `third_party/FAST_LIO/config/avia.yaml` | ✅ 已复制 |
| **后端配置** | `fast_lio_sam/config/config.yaml` | ✅ 默认 |
| **Avia launch** | `fast_lio_sam/launch/run_avia.launch` | ✅ 已创建 |
| **RViz配置** | `fast_lio_sam/config/sam_rviz.rviz` | ✅ 默认 |

---

## 启动系统

### 方法1: 使用便捷脚本

```bash
cd /home/jgc/project_slam
./start_fast_lio_sam.sh
```

### 方法2: 手动启动

```bash
# 1. Source环境
cd /home/jgc/fast_lio_sam_ws
source devel/setup.bash

# 2. 启动系统
roslaunch fast_lio_sam run_avia.launch

# 或使用通用launch
roslaunch fast_lio_sam run.launch lidar:=livox
```

### 启动参数

```xml
<!-- run_avia.launch参数 -->
<arg name="rviz" default="true"/>      <!-- 是否启动RViz -->
<arg name="odom_topic" default="/Odometry"/>
<arg name="lidar_topic" default="/cloud_registered"/>
```

---

## 系统架构

```
┌────────────────────────┐
│  Livox Avia LiDAR      │
│  + IMU                 │
└──────┬─────────────────┘
       │ /livox/lidar
       │ /livox/imu
       ↓
┌────────────────────────┐
│  FAST-LIO (frontend)   │  ← third_party/FAST_LIO
│  - LiDAR-IMU融合       │
│  - ikd-Tree地图        │
│  - 实时里程计          │
└──────┬─────────────────┘
       │ /Odometry
       │ /cloud_registered
       ↓
┌────────────────────────┐
│  FAST-LIO-SAM (backend)│  ← fast_lio_sam_node
│  - 关键帧检测          │
│  - 回环检测（radius+ICP）
│  - GTSAM位姿图优化     │
│  - iSAM2增量求解       │
└──────┬─────────────────┘
       │ /optimized_path
       │ /global_map
       │ /loop_closure_markers
       ↓
┌────────────────────────┐
│  RViz可视化            │
└────────────────────────┘
```

---

## 验证步骤

### 1. 检查节点启动

```bash
# 启动后，另开终端检查节点
rosnode list

# 期望看到:
# /fast_lio_sam_node
# /fastlio_mapping (FAST-LIO前端)
# /rviz_sam (可视化)
```

### 2. 检查话题

```bash
# 检查关键话题
rostopic list | grep -E "Odometry|cloud_registered|optimized|loop"

# 期望话题:
# /Odometry - FAST-LIO里程计
# /cloud_registered - 实时点云
# /optimized_path - 优化后轨迹
# /global_map - 全局地图
# /loop_closure_markers - 回环标记
```

### 3. 验证数据流

```bash
# 检查FAST-LIO输出
rostopic hz /Odometry
# 期望: ~10Hz

rostopic hz /cloud_registered
# 期望: ~10Hz

# 检查后端优化
rostopic echo /loop_closure_detection -n 1
# 移动后期望检测到回环
```

### 4. RViz检查

**应该看到**:
- ✅ 绿色点云实时更新（当前扫描）
- ✅ 白色/彩色全局地图
- ✅ 红色优化轨迹 vs 绿色原始轨迹
- ✅ 蓝色回环连接线（检测到回环后）

---

## 参数调优

### 回环检测参数

编辑: `/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml`

```yaml
# 回环检测
loop_closure_enable: true
loop_detection_radius: 15.0        # 室内: 10-20m, 室外: 20-30m
loop_detection_time_diff: 30.0     # 最小时间间隔(秒)
loop_fitness_score_thresh: 0.5     # ICP匹配质量阈值 (0-1, 越小越严格)

# 关键帧触发
keyframe_add_dist_threshold: 0.5   # 室内: 0.3-0.5m, 室外: 1.0-2.0m
keyframe_add_angle_threshold: 0.2  # 旋转阈值(rad)

# 位姿图优化
pgo_update_freq: 5.0               # 优化频率(秒)
optimize_every_n_nodes: 5          # 每N个节点优化一次
```

### 如果回环检测太频繁

```yaml
loop_detection_radius: 15.0 → 10.0
loop_fitness_score_thresh: 0.5 → 0.3  # 更严格
```

### 如果回环检测太少

```yaml
loop_detection_radius: 15.0 → 20.0
loop_fitness_score_thresh: 0.5 → 0.7  # 更宽松
loop_detection_time_diff: 30.0 → 20.0
```

### 如果地图太稀疏

```yaml
keyframe_add_dist_threshold: 0.5 → 0.3  # 更密集关键帧
```

---

## 性能对比

### vs hdl_graph_slam

| 指标 | hdl_graph_slam | FAST-LIO-SAM |
|------|---------------|--------------|
| **Livox兼容性** | ❌ 不适配 | ✅ 原生支持 |
| **位置误差** | 21米漂移 | <0.5m预期 |
| **回环检测** | ICP (对Livox效果一般) | Radius+ICP (优化) |
| **实时性** | 中等 | 好 |
| **编译依赖** | 多 | GTSAM |
| **维护状态** | 活跃 | 活跃 |

### vs 纯FAST-LIO

| 指标 | 纯FAST-LIO | FAST-LIO-SAM |
|------|-----------|--------------|
| **回环检测** | ❌ 无 | ✅ 有 |
| **长期漂移** | 0.1-0.5%累积 | <0.1%（有回环） |
| **地图一致性** | 局部 | 全局 |
| **计算资源** | 低 | 中 |

---

## 保存地图

### 通过ROS服务

```bash
# 保存地图（如果服务可用）
rosservice call /save_map "{filename: '/home/jgc/maps/my_map.pcd'}"
```

### 手动保存

```bash
# 订阅全局地图并保存
rostopic echo -b map.bag -p /global_map > map.pcd
```

---

## 故障排查

### 问题1: 节点启动失败

**错误**: `fast_lio_sam_node` not found

**解决**:
```bash
cd /home/jgc/fast_lio_sam_ws
source devel/setup.bash
rospack find fast_lio_sam  # 应显示路径
```

### 问题2: FAST-LIO未启动

**错误**: No `/Odometry` topic

**原因**: mapping_avia.launch未找到

**解决**:
```bash
# 检查FAST_LIO配置
ls /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/third_party/FAST_LIO/config/avia.yaml

# 确认launch文件存在
ls /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/third_party/FAST_LIO/launch/mapping_avia.launch
```

### 问题3: 无回环检测

**现象**: 移动很久仍无回环标记

**检查**:
```bash
# 1. 确认关键帧在增加
rostopic echo /keyframe_count

# 2. 检查参数配置
rosparam get /fast_lio_sam_node/loop_closure_enable  # 应为true
rosparam get /fast_lio_sam_node/loop_detection_radius
```

**调整**: 增大`loop_detection_radius`或降低`loop_fitness_score_thresh`

### 问题4: RViz无显示

**检查**:
1. RViz Fixed Frame设置为`map`
2. 点云topic正确订阅
3. 点云大小(Size)可见（0.03-0.05）

---

## 下一步测试计划

### 测试1: 基础功能验证（30分钟）

1. ✅ 启动系统
2. ✅ 确认节点正常
3. ✅ 移动传感器收集数据
4. ✅ 观察轨迹是否正确
5. ✅ 检查关键帧生成

### 测试2: 回环检测验证（1小时）

1. ✅ 沿闭环路线移动
2. ✅ 回到起点附近
3. ✅ 观察回环标记出现
4. ✅ 检查轨迹是否闭合
5. ✅ 验证地图一致性

### 测试3: 长时间稳定性（4小时）

1. ✅ 长时间运行
2. ✅ 多次回环
3. ✅ 检查内存占用
4. ✅ 验证最终精度

---

## 与旧系统对比

### 数据对比测试

**同一路线测试**:

```bash
# 1. 停止旧系统
./stop_full_slam.sh no

# 2. 启动FAST-LIO-SAM
./start_fast_lio_sam.sh

# 3. 沿相同路线移动

# 4. 对比结果:
# - 轨迹精度
# - 回环成功率
# - 地图质量
```

**预期改进**:
- ✅ 21米误差消失
- ✅ 轨迹与实际移动一致
- ✅ 回环检测更可靠

---

## 附加资源

### 项目文档

- **GitHub**: https://github.com/engcang/FAST-LIO-SAM
- **README**: 包含详细使用说明
- **Issues**: 社区问题讨论

### 本地文档

- **部署指南**: `/home/jgc/project_slam/SLAM_BACKEND_REPLACEMENT_GUIDE.md`
- **替代方案**: `/home/jgc/project_slam/LIVOX_SLAM_ALTERNATIVES.md`
- **总结报告**: `/home/jgc/project_slam/INVESTIGATION_SUMMARY.md`

### 相关论文

- **FAST-LIO2**: arXiv:2107.06829
- **LIO-SAM**: T-RO 2020

---

## 回退方案

**如果FAST-LIO-SAM效果不理想**:

### 方案1: 回退到修复后的hdl_graph_slam

```bash
cd /home/jgc/project_slam
./fix_hdl_slam.sh  # 绕过scan_matching
./start_full_slam.sh indoor
```

### 方案2: 尝试FASTLIO2_SAM_LC

参考 `SLAM_BACKEND_REPLACEMENT_GUIDE.md` 方案C

### 方案3: 纯FAST-LIO

```bash
cd /home/jgc/catkin_ws
source devel/setup.bash
roslaunch fast_lio mapping_avia.launch
```

---

## 总结

✅ **FAST-LIO-SAM已成功部署**

**已完成**:
- Workspace创建
- GTSAM依赖安装
- Avia配置复制
- 系统编译
- Launch文件创建

**待测试**:
- 系统启动
- 回环检测
- 长期稳定性
- 与hdl对比

**预期效果**:
- 解决21米位置误差
- 提供可靠的回环检测
- 支持Livox Avia原生特性

**下一步**:
```bash
./start_fast_lio_sam.sh  # 启动测试
```

---

**部署日期**: 2025-10-24
**状态**: ✅ 就绪，等待测试
**负责人**: Claude Code AI Assistant
