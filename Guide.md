# SLAM项目文档导航指南 (Guide.md)

> **文档版本**: 1.1
> **创建日期**: 2025-10-02
> **最后更新**: 2025-10-03
> **项目路径**: `/home/fuxin/data_sda/project_slam`

---

## 📑 目录

1. [快速开始](#快速开始)
2. [项目总览文档](#项目总览文档)
3. [硬件与网络配置](#硬件与网络配置)
4. [软件环境配置](#软件环境配置)
5. [系统集成与测试](#系统集成与测试)
6. [地图管理与回环闭合](#地图管理与回环闭合)
7. [操作脚本](#操作脚本)
8. [依赖关系图](#依赖关系图)

---

## 🚀 快速开始

### 对于新手
1. 首先阅读 → **[README.md](#1-readmemd)** - 了解整个项目
2. 然后查看 → **[Project-slam-detection.md](#2-project-slam-detectionmd)** - 深入理解项目架构
3. 配置硬件 → **[H3C_config.md](#1-h3c_configmd)** - 网络配置
4. 启动系统 → **[SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd)** - 脚本使用指南

### 对于开发者
1. 环境问题 → **[conda_cmake_fix_summary.md](#4-conda_cmake_fix_summarymd)**
2. 集成测试 → **[week2_day3-4_integration_test_summary.md](#3-week2_day3-4_integration_test_summarymd)**
3. 任务规划 → **[week2-3_remaining_tasks.md](#3-week2-3_remaining_tasksmd)** ⭐
4. 地图处理 → **[loop_closure_analysis.md](#1-loop_closure_analysismd)**
5. 可视化工具 → **[g2o_viewer_installation_summary.md](#2-g2o_viewer_installation_summarymd)**

---

## 📚 项目总览文档

### 1. README.md
**大小**: 31K | **类型**: 项目总览

**用途**:
- 项目的主入口文档
- 包含项目整体介绍、目标、架构概览
- 提供快速启动指南
- 列出关键配置文件位置

**适用场景**:
- 首次接触项目
- 快速了解项目结构
- 查找关键配置路径

**相关文档**:
- [Project-slam-detection.md](#2-project-slam-detectionmd) - 详细技术分析
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 脚本使用

---

### 2. Project-slam-detection.md
**大小**: 98K | **类型**: 深度技术分析

**用途**:
- 项目的完整技术文档（最详细）
- SLAM系统架构深度分析
- 源码结构解析
- 技术方案选型说明
- 故障诊断指南

**主要内容**:
- LiDAR-Inertial SLAM原理
- FAST-LIO技术解析
- hdl_graph_slam后端优化
- TF坐标系统详解
- ROS通信架构
- 故障排查树

**适用场景**:
- 深入理解SLAM算法
- 修改或扩展功能
- 解决复杂技术问题
- 学习SLAM理论

**相关文档**:
- [README.md](#1-readmemd) - 快速概览
- [loop_closure_analysis.md](#1-loop_closure_analysismd) - 回环闭合专题

---

### 3. week2-3_remaining_tasks.md
**大小**: 27.3K | **类型**: 任务规划与执行指南

**用途**:
- Week 2-3剩余任务的完整清单
- 每日任务的详细执行步骤
- 里程碑1验收标准和测试方法
- 三种执行方案对比

**主要内容**:
```
当前状态:
- Week 2 完成度: 60% (Day 1, 3-4已完成)
- 已完成: 环境配置、hdl_graph_slam编译集成、g2o_viewer安装

剩余任务:
Week 2:
  - Day 2: LiDAR-IMU外参校准 (可选)
  - Day 5: 回环检测测试 (必需) ⭐⭐⭐

Week 3:
  - Day 10-12: 回环深度测试 (3天)
  - Day 13-14: 地图管理流程 (2天)
  - Day 15: 里程碑1验收 (1天)

执行方案:
  - 方案A: 标准完整路径 (8-9天) - 推荐
  - 方案B: 快速验证路径 (2天)
  - 方案C: 无硬件环境方案
```

**重点任务: Day 5 回环检测测试**
```bash
步骤1: 录制回环轨迹
  - 室内小场景 (累积 > 20m)
  - 室内大场景 (累积 > 100m)

步骤2: 实时监控
  - rostopic echo /hdl_graph_slam/markers
  - 查看回环边可视化

步骤3: g2o_viewer分析
  - 查看pose graph结构
  - 检查回环质量
  - 手动优化测试

步骤4: 参数调优
  - fitness_score_thresh
  - distance_thresh
  - min_edge_interval

步骤5: 创建测试报告
```

**里程碑1验收标准**:
```
✅ FAST-LIO + hdl_graph_slam运行稳定
✅ 回环检测功能验证
✅ 地图保存和加载流程
✅ 长距离建图(>500m)漂移 < 1m
✅ 回环闭合成功率 > 90%
✅ 地图质量目视检查通过
```

**适用场景**:
- 规划Week 2-3的工作安排
- 执行回环检测测试
- 进行地图管理操作
- 准备里程碑1验收
- 了解Week 4准备工作

**相关文档**:
- [week2_day3-4_integration_test_summary.md](#2-week2_day3-4_integration_test_summarymd) - 集成测试结果
- [loop_closure_analysis.md](#1-loop_closure_analysismd) - 回环闭合技术分析
- [g2o_viewer_installation_summary.md](#2-g2o_viewer_installation_summarymd) - 可视化工具
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 脚本使用

**立即可执行**:
- 如有硬件: Day 5回环检测测试
- 无需硬件: Day 13地图工具验证或Week 4环境准备

---

### 4. repositories_summary.md
**大小**: 7.7K | **类型**: 代码仓库说明

**用途**:
- 列出项目中所有Git仓库
- 说明每个仓库的来源和版本
- 记录修改历史和分支信息

**主要内容**:
- FAST-LIO仓库信息
- hdl_graph_slam仓库信息
- 第三方依赖库列表
- 自定义修改记录

**适用场景**:
- 代码版本管理
- 追踪修改历史
- 更新依赖库

**相关文档**:
- [week2_day1_dependency_check.md](#1-week2_day1_dependency_checkmd) - 依赖检查

---

## 🔌 硬件与网络配置

### 1. H3C_config.md
**大小**: 11K | **类型**: 网络配置指南

**用途**:
- H3C交换机完整配置教程
- VLAN 201配置（Livox专用网段）
- PTP精确时间同步配置
- 网络故障诊断

**主要内容**:
```
第1章: 基础配置 (接口、VLAN、IP)
第2章: PTP时间同步配置
第3章: 网络优化 (QoS、Jumbo Frame)
第4章: 故障诊断和验证
附录A: 完整配置脚本
附录B: 恢复出厂设置
```

**配置示例**:
```bash
# VLAN 201: 192.168.201.0/24
# 主机IP: 192.168.201.100
# Livox IP: 192.168.201.12
# 交换机管理IP: 192.168.201.1
```

**适用场景**:
- 初次配置交换机
- 网络问题排查
- PTP同步异常

**相关文档**:
- [LIVOX_PORT_ANALYSIS.md](#2-livox_port_analysismd) - 端口分析
- [start_slam_system.sh](#3-start_slam_systemsh) - 启动脚本会检查网络

**验证命令**:
```bash
# 检查网络连接
ping 192.168.201.12

# 检查PTP同步
sudo ptp4l -i eno1 -m

# 检查Livox数据流
tcpdump -i eno1 host 192.168.201.12
```

---

### 2. LIVOX_PORT_ANALYSIS.md
**大小**: 4.0K | **类型**: 硬件通信分析

**用途**:
- Livox Avia通信端口详解
- 数据流分析
- 端口占用排查

**主要内容**:
- 控制端口: 56000, 56001
- 数据端口: 56100~56103
- IMU数据端口: 57000
- 端口开放检查方法

**适用场景**:
- Livox连接失败
- 数据丢包问题
- 防火墙配置

**相关文档**:
- [H3C_config.md](#1-h3c_configmd) - 网络配置
- [start_livox_only.sh](#4-start_livox_onlysh) - Livox启动脚本

**验证命令**:
```bash
# 检查端口占用
sudo netstat -tulpn | grep 56

# 测试端口连通性
nc -zv 192.168.201.12 56100
```

---

## ⚙️ 软件环境配置

### 1. conda_cmake_fix_summary.md
**大小**: 5.8K | **类型**: 问题解决记录

**用途**:
- Conda环境下CMake编译问题解决方案
- ld-linux.so.2链接错误修复
- lidar_imu_init编译问题

**关键问题和解决方案**:

#### 问题1: ld-linux.so.2缺失
```bash
错误: /lib/ld-linux.so.2: bad ELF interpreter
原因: Conda环境缺少32位动态链接器
解决: sudo ln -s /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /lib/ld-linux.so.2
```

#### 问题2: CMake找不到系统库
```bash
错误: Could NOT find OpenCV, PCL, Eigen3
原因: Conda环境变量覆盖系统路径
解决: 在CMakeLists.txt中强制指定系统路径
```

**修复后的配置**:
```cmake
# 强制使用系统库路径
set(CMAKE_PREFIX_PATH "/usr" "/usr/local" ${CMAKE_PREFIX_PATH})
set(CMAKE_FIND_ROOT_PATH "/usr" "/usr/local")
```

**适用场景**:
- Conda环境下编译ROS包失败
- 系统库路径冲突
- CMake配置错误

**相关文档**:
- [week2_day1_dependency_check.md](#1-week2_day1_dependency_checkmd) - 依赖检查
- [week2_day1_summary.md](#2-week2_day1_summarymd) - Day1总结

---

### 2. week2_day1_dependency_check.md
**大小**: 6.9K | **类型**: 依赖检查清单

**用途**:
- ROS依赖包完整性检查
- 缺失依赖自动检测脚本
- 编译前置条件验证

**检查项**:
```
✅ ROS Melodic安装
✅ PCL 1.8+
✅ OpenCV 3.x/4.x
✅ Eigen3 3.3+
✅ g2o
✅ GTSAM
✅ livox_ros_driver
```

**使用脚本**:
```bash
# 执行依赖检查
./scripts/check_dependencies.sh

# 自动安装缺失依赖
./scripts/install_missing_deps.sh
```

**适用场景**:
- 新环境部署
- 编译失败排查
- 环境迁移

**相关文档**:
- [conda_cmake_fix_summary.md](#1-conda_cmake_fix_summarymd) - 编译问题
- [repositories_summary.md](#3-repositories_summarymd) - 仓库信息

---

### 3. week2_day1_summary.md
**大小**: 8.6K | **类型**: 工作日志

**用途**:
- Week 2 Day 1的完整工作记录
- 环境配置步骤
- 遇到的问题和解决方案

**主要内容**:
- Conda环境冲突问题
- CMake配置修复过程
- lidar_imu_init编译成功
- 经验教训总结

**关键经验**:
```
1. Conda环境需要谨慎使用，避免与系统库冲突
2. 使用CMake系统路径优先级设置
3. 验证编译产物的动态链接库依赖
```

**适用场景**:
- 了解项目开发历史
- 学习问题解决思路
- 避免重复踩坑

**相关文档**:
- [conda_cmake_fix_summary.md](#1-conda_cmake_fix_summarymd) - 详细修复方案
- [week2_day1_dependency_check.md](#1-week2_day1_dependency_checkmd) - 依赖检查

---

## 🔗 系统集成与测试

### 1. week2_day3-4_summary.md
**大小**: 8.7K | **类型**: 集成计划

**用途**:
- Day 3-4的集成任务规划
- FAST-LIO + hdl_graph_slam集成方案
- 测试计划和验证指标

**集成架构**:
```
Livox Avia LiDAR + IMU
        ↓
    FAST-LIO (前端)
        ↓ /cloud_registered
  hdl_graph_slam (后端)
        ↓
    优化后的地图
```

**关键配置修改**:
- 修改hdl_graph_slam订阅FAST-LIO的点云话题
- 调整TF坐标系对齐
- 优化室内/室外参数

**适用场景**:
- 理解系统集成方案
- 复现集成步骤
- 规划类似集成任务

**相关文档**:
- [week2_day3-4_integration_test_summary.md](#2-week2_day3-4_integration_test_summarymd) - 实际测试结果

---

### 2. week2_day3-4_integration_test_summary.md
**大小**: 12K | **类型**: 测试报告

**用途**:
- 集成测试的详细执行记录
- 问题发现和解决过程
- 性能测试数据

**测试内容**:
```
第1部分: 环境准备
- PTP时间同步验证
- 网络连接测试
- ROS环境检查

第2部分: FAST-LIO测试
- 单独启动验证
- 数据质量检查
- 资源使用监控

第3部分: hdl_graph_slam集成
- 话题连接验证
- TF树一致性检查
- 回环检测测试

第4部分: 问题修复
- TF坐标系冲突解决
- 参数调优
```

**关键问题和解决**:

#### 问题: TF树分裂
```
错误: Could not find connection between 'base_link' and 'camera_init'
原因: static_transform_publisher创建了独立的TF树
解决: 修改launch文件，直接使用FAST-LIO的'body'frame
```

**性能数据**:
- FAST-LIO CPU使用: ~35%
- hdl_graph_slam CPU使用: ~15%
- 内存占用: ~2.5GB
- 点云发布频率: 10Hz

**适用场景**:
- 验证系统集成成功
- 性能基准参考
- 故障排查

**相关文档**:
- [week2_day3-4_summary.md](#1-week2_day3-4_summarymd) - 集成计划
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 使用集成后的脚本

---

### 3. SCRIPTS_USAGE_GUIDE.md
**大小**: 8.2K | **类型**: 脚本使用手册

**用途**:
- 所有操作脚本的使用说明
- 典型工作流程示例
- 参数配置对比表

**包含的脚本**:
1. `start_full_slam.sh` - 完整系统启动
2. `stop_full_slam.sh` - 安全停止并保存地图
3. `check_slam_status.sh` - 系统状态检查
4. `check_map_generation.sh` - 地图生成验证
5. `start_slam_system.sh` - 基础启动（仅FAST-LIO）
6. `stop_slam_system.sh` - 基础停止

**典型工作流**:

**流程1: 日常室内建图**
```bash
# 1. 启动系统（室内模式）
./start_full_slam.sh indoor

# 2. 机器人移动进行建图...

# 3. 检查地图生成状态
./check_map_generation.sh

# 4. 停止并保存地图
./stop_full_slam.sh yes
```

**流程2: 室外大范围建图**
```bash
# 1. 启动系统（室外模式）
./start_full_slam.sh outdoor

# 2. 机器人移动（需要更大范围才能触发关键帧）

# 3. 停止并保存
./stop_full_slam.sh yes
```

**参数对比表**:

| 参数 | 室内模式 | 室外模式 | 说明 |
|------|---------|---------|------|
| keyframe_delta_trans | 0.5m | 3.0m | 关键帧触发距离 |
| distance_thresh | 10m | 20m | 回环搜索半径 |
| downsample_resolution | 0.1m | 0.3m | 点云下采样 |
| enable_floor_detection | true | false | 地面检测 |

**适用场景**:
- 日常操作参考
- 脚本参数说明
- 工作流程指导

**相关文档**:
- [start_full_slam.sh](#1-start_full_slamsh) - 启动脚本
- [check_slam_status.sh](#2-check_slam_statussh) - 状态检查脚本

---

## 🗺️ 地图管理与回环闭合

### 1. loop_closure_analysis.md
**大小**: 43K | **类型**: 技术深度分析 + 工具集

**用途**:
- 回环闭合机制深度解析
- 手动合并多个地图的方法
- 手动修正错误回环的工具
- 地图质量检查和优化

**主要章节**:
```
第1章: 回环闭合机制
  - 自动回环检测原理
  - LoopDetector源码分析
  - 参数调优指南

第2章: 地图保存与加载机制
  - 数据组织结构
  - g2o文件格式详解
  - ROS服务接口

第3章: 手动合并多个地图
  - 方法1: g2o文件编辑法（推荐）
  - 方法2: ICP点云配准法
  - 完整Python脚本

第4章: 手动修正回环
  - 删除错误回环
  - 添加缺失回环
  - 修改约束权重
  - CLI工具: fix_loop_closure.py

第5章: 实用工具脚本
  - check_map_quality.sh
  - visualize_map.sh

第6章: 实际操作步骤
  - 场景1: 合并两个独立地图
  - 场景2: 修正单个错误回环
  - 场景3: 添加缺失的回环

第7章: 常见问题解决

第8章: 参考资源
附录A: g2o文件格式详解
```

**核心工具**:

#### 1. merge_maps.py - 地图合并工具
```python
# 合并两个独立建图会话
python3 merge_maps.py

# 功能:
# - 合并graph.g2o文件
# - 自动重新编号顶点ID
# - 添加回环约束连接
# - 复制关键帧数据
```

#### 2. fix_loop_closure.py - 回环修正工具
```bash
# 列出所有回环边
python3 fix_loop_closure.py list map/graph.g2o --loops-only

# 删除错误回环
python3 fix_loop_closure.py remove input.g2o output.g2o --pairs 10-150

# 添加新回环
python3 fix_loop_closure.py add input.g2o output.g2o 15 160 \
    --transform 0.5 0.3 0.0 0.0 0.0 0.1 0.995

# 修改回环权重
python3 fix_loop_closure.py modify input.g2o output.g2o \
    --pairs 25-200 --weight 50.0
```

#### 3. check_map_quality.sh - 地图质量检查
```bash
./check_map_quality.sh /path/to/map

# 输出:
# - 顶点/边/回环统计
# - 数据完整性检查
# - 优化建议
```

**关键技术点**:

**g2o文件结构**:
```g2o
# 顶点 (位姿节点)
VERTEX_SE3:QUAT 0 0.0 0.0 0.0 0.0 0.0 0.0 1.0

# 边 (约束)
EDGE_SE3:QUAT 0 1 dx dy dz qx qy qz qw [信息矩阵21个值]
EDGE_SE3:QUAT 0 150 ... [回环约束]
```

**数据目录结构**:
```
map_directory/
├── graph.g2o              # Pose graph
├── graph.g2o.kernels      # Robust kernels
├── 000000/data            # 关键帧元数据
├── 000000/cloud.pcd       # 点云
├── 000001/
...
```

**适用场景**:
- 合并多次建图结果
- 修正回环检测错误
- 优化地图质量
- 学习SLAM后端原理

**相关文档**:
- [Project-slam-detection.md](#2-project-slam-detectionmd) - SLAM理论基础
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 地图保存脚本

**实际案例**:

**案例1: 合并办公室A和办公室B的地图**
```bash
# 1. 导出两个地图
rosservice call /hdl_graph_slam/dump "destination: 'maps/office_A'"
rosservice call /hdl_graph_slam/dump "destination: 'maps/office_B'"

# 2. 识别重叠关键帧
# office_A的关键帧120在走廊
# office_B的关键帧15在同一走廊

# 3. 执行合并
python3 merge_maps.py
# 修改参数: keyframe_A_id=120, keyframe_B_id=15

# 4. 重新优化
./start_full_slam.sh indoor
rosservice call /hdl_graph_slam/load "path: 'maps/merged_map'"
sleep 15
rosservice call /hdl_graph_slam/dump "destination: 'maps/merged_optimized'"
```

**案例2: 删除错误回环**
```bash
# 1. 列出回环边
python3 fix_loop_closure.py list maps/error/graph.g2o --loops-only

# 2. 删除位移异常的回环
python3 fix_loop_closure.py remove \
    maps/error/graph.g2o maps/error/graph_fixed.g2o \
    --pairs 25-180

# 3. 重新加载优化
cp maps/error/graph_fixed.g2o maps/error/graph.g2o
rosservice call /hdl_graph_slam/load "path: 'maps/error'"
```

---

### 2. g2o_viewer_installation_summary.md
**大小**: 6.4K | **类型**: 工具安装指南 + 使用手册

**用途**:
- g2o_viewer可视化工具完整安装教程
- 从源码编译g2o及viewer工具
- g2o_viewer使用方法和快捷键说明
- 故障排查和常见问题解决

**主要内容**:
```
安装结果:
- ✅ g2o_viewer安装位置: /usr/local/bin/g2o_viewer
- ✅ g2o库文件: /usr/local/lib/libg2o_*.so (30+个)
- ✅ g2o头文件: /usr/local/include/g2o/
- ✅ QGLViewer依赖: libqglviewer-dev-qt5 2.6.3
- ✅ g2o版本: 20230223_git

安装脚本:
- install_g2o_viewer.sh - 自动化安装脚本

验证命令:
- which g2o_viewer
- ldd /usr/local/bin/g2o_viewer
```

**GUI操作说明**:
```
鼠标操作:
- 左键拖动: 旋转视角
- 滚轮: 缩放
- 右键拖动: 平移
- 双击顶点: 选中

键盘快捷键:
- Ctrl+O: 打开g2o文件
- O: 执行一次优化迭代
- Shift+O: 执行多次优化
- Ctrl+S: 保存优化后的图
- H: 显示帮助
- Space: 切换相机模式
```

**使用场景**:

**场景1: 查看建图结果**
```bash
# 1. 完成建图后导出graph
rosservice call /hdl_graph_slam/dump "destination: '~/maps/test1'"

# 2. 可视化查看
g2o_viewer ~/maps/test1/graph.g2o

# 3. 检查轨迹和回环
# - 顶点: 机器人位姿
# - 红色边: 里程计约束
# - 绿色边: 回环约束
```

**场景2: 对比优化前后**
```bash
# 修正回环后对比
g2o_viewer ~/maps/before_fix/graph.g2o &
g2o_viewer ~/maps/after_fix/graph.g2o &

# 观察顶点位置变化
# 评估修正效果
```

**场景3: 手动优化调试**
```bash
# 1. 打开地图
g2o_viewer ~/maps/test/graph.g2o

# 2. 在GUI中按 'O' 键执行优化
# 3. 观察chi-squared误差变化
# 4. Ctrl+S保存优化后的结果
```

**故障排查**:

**问题1: g2o_viewer找不到**
```bash
# 检查PATH
echo $PATH | grep /usr/local/bin

# 临时添加
export PATH=/usr/local/bin:$PATH

# 永久添加到~/.bashrc
echo 'export PATH=/usr/local/bin:$PATH' >> ~/.bashrc
```

**问题2: 库文件找不到**
```bash
# 查看依赖
ldd /usr/local/bin/g2o_viewer

# 如果显示"not found"，更新库缓存
sudo ldconfig

# 检查库路径配置
echo "/usr/local/lib" | sudo tee /etc/ld.so.conf.d/local.conf
sudo ldconfig
```

**问题3: Qt库冲突**
```bash
# 如果在Conda环境中遇到问题
conda deactivate

# 或设置Qt插件路径
export QT_QPA_PLATFORM_PLUGIN_PATH=/usr/lib/x86_64-linux-gnu/qt5/plugins
g2o_viewer file.g2o
```

**问题4: 显示"cannot open display"**
```bash
# 检查DISPLAY环境变量
echo $DISPLAY

# SSH时启用X11转发
ssh -X user@host

# 测试X11是否工作
xeyes
```

**注意事项**:
- g2o_viewer需要图形界面，SSH连接需要X11转发
- 大型地图(>10000顶点)可能卡顿，建议先下采样
- 支持.g2o和.g2o.gz格式
- 无头服务器可使用命令行工具`g2o`替代

**适用场景**:
- 可视化查看pose graph结构
- 检查回环闭合质量
- 手动执行图优化
- 对比优化前后效果
- 教学和调试

**相关文档**:
- [loop_closure_analysis.md](#1-loop_closure_analysismd) - 回环闭合和地图处理
- [install_g2o_viewer.sh](#安装脚本) - 自动化安装脚本
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 地图导出脚本

**相关工具**:
- `g2o` - 命令行优化工具
- `pcl_viewer` - 点云可视化工具
- `RViz` - ROS可视化工具

**卸载方法**:
```bash
# 方法1: 使用make卸载
cd /home/fuxin/slam_ws/src/g2o/build
sudo make uninstall

# 方法2: 手动删除
sudo rm -rf /usr/local/bin/g2o*
sudo rm -rf /usr/local/lib/libg2o*
sudo rm -rf /usr/local/include/g2o
sudo ldconfig
```

---

## 🛠️ 操作脚本

### 核心启动脚本

#### 1. start_full_slam.sh
**大小**: 6.1K | **功能**: 完整SLAM系统启动

**用法**:
```bash
# 室内模式（默认）
./start_full_slam.sh
./start_full_slam.sh indoor

# 室外模式
./start_full_slam.sh outdoor
```

**启动流程**:
```
1. PTP时间同步
2. ROS Master
3. Livox Driver (with PTP)
4. FAST-LIO
5. hdl_graph_slam (indoor/outdoor配置)
6. 验证所有4个nodelets
7. 检查地图生成
```

**验证检查**:
- ✅ PTP同步状态
- ✅ Livox连接和数据流
- ✅ FAST-LIO话题发布
- ✅ hdl_graph_slam运行
- ✅ Map点云生成

**相关文档**:
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 详细使用说明
- [H3C_config.md](#1-h3c_configmd) - PTP配置

---

#### 2. stop_full_slam.sh
**大小**: 5.2K | **功能**: 安全停止系统并保存地图

**用法**:
```bash
# 不保存地图
./stop_full_slam.sh
./stop_full_slam.sh no

# 保存地图
./stop_full_slam.sh yes
```

**停止流程**:
```
1. 调用SaveMap服务（可选）
2. 停止hdl_graph_slam
3. 停止FAST-LIO
4. 停止Livox Driver
5. 停止ROS Master
6. 停止PTP
7. 清理nodelets
8. 归档日志（可选）
```

**地图保存位置**:
```
~/data_sda/project_slam/maps/YYYYMMDD_HHMMSS/
```

**关键修复** (from stop_full_slam.sh):
```bash
# 正确的SaveMap服务调用
rosservice call /hdl_graph_slam/save_map "utm: false
resolution: 0.1
destination: '$MAP_DIR'"
```

**相关文档**:
- [loop_closure_analysis.md](#1-loop_closure_analysismd) - 地图格式和处理

---

#### 3. start_slam_system.sh
**大小**: ~4K | **功能**: 基础启动（仅FAST-LIO）

**用法**:
```bash
./start_slam_system.sh
```

**启动组件**:
- PTP时间同步
- ROS Master
- Livox Driver
- FAST-LIO

**不包含**:
- hdl_graph_slam后端

**适用场景**:
- 仅需要前端里程计
- 测试FAST-LIO性能
- 调试Livox连接

**相关脚本**:
- [stop_slam_system.sh](#6-stop_slam_systemsh) - 对应的停止脚本

---

#### 4. start_livox_only.sh
**大小**: ~3K | **功能**: 仅启动Livox驱动

**用法**:
```bash
./start_livox_only.sh
```

**启动组件**:
- PTP时间同步
- ROS Master
- Livox Driver

**适用场景**:
- 测试Livox硬件连接
- 调试PTP同步
- 查看原始点云数据

**验证命令**:
```bash
# 查看点云话题
rostopic echo /livox/lidar -n 1

# 查看IMU数据
rostopic echo /livox/imu -n 1
```

**相关文档**:
- [LIVOX_PORT_ANALYSIS.md](#2-livox_port_analysismd) - 端口配置
- [H3C_config.md](#1-h3c_configmd) - PTP配置

---

#### 5. stop_slam_system.sh
**大小**: ~3K | **功能**: 停止基础SLAM系统

**用法**:
```bash
./stop_slam_system.sh
```

**停止组件**:
- FAST-LIO
- Livox Driver
- ROS Master
- PTP

**相关脚本**:
- [start_slam_system.sh](#3-start_slam_systemsh) - 对应的启动脚本

---

#### 6. stop_livox_only.sh
**大小**: ~2K | **功能**: 停止Livox驱动

**用法**:
```bash
./stop_livox_only.sh
```

**停止组件**:
- Livox Driver
- ROS Master
- PTP

**相关脚本**:
- [start_livox_only.sh](#4-start_livox_onlysh) - 对应的启动脚本

---

### 状态检查脚本

#### 1. check_slam_status.sh
**大小**: 6.5K | **功能**: 综合系统状态检查

**用法**:
```bash
./check_slam_status.sh
```

**检查内容**:
```
1. 核心进程状态 (CPU/MEM)
   - ptp4l
   - rosmaster
   - livox_ros_driver
   - fast_lio
   - hdl_graph_slam

2. ROS Nodelets验证
   - prefiltering_nodelet
   - scan_matching_odometry_nodelet
   - floor_detection_nodelet
   - hdl_graph_slam_nodelet

3. Topics发布状态
   - /livox/lidar
   - /cloud_registered
   - /odom_hdl
   - /hdl_graph_slam/map_points

4. 数据统计
   - FAST-LIO PCD文件数
   - 关键帧数量

5. 日志文件分析
   - 错误和警告统计

6. 系统资源
   - CPU/内存/磁盘使用

7. 网络连接
   - Livox连接状态

8. 综合状态
   - 退出码 (0=正常, 1=警告, 2=错误)
```

**输出示例**:
```
=== SLAM系统状态检查 ===

1. 核心进程状态
✅ PTP (PID:1234 CPU:0.5% MEM:0.1%)
✅ ROS Master (PID:5678 CPU:1.2% MEM:0.3%)
✅ Livox Driver (PID:9012 CPU:8.5% MEM:1.2%)
✅ FAST-LIO (PID:3456 CPU:35.2% MEM:15.8%)
✅ hdl_graph_slam (PID:7890 CPU:12.3% MEM:8.5%)

2. ROS Nodelets
✅ prefiltering_nodelet
✅ scan_matching_odometry_nodelet
✅ floor_detection_nodelet
✅ hdl_graph_slam_nodelet

3. Topics状态
✅ /livox/lidar (10.2 Hz)
✅ /cloud_registered (9.8 Hz)
✅ /odom_hdl (9.9 Hz)
✅ /hdl_graph_slam/map_points (0.1 Hz)

4. 数据统计
📊 FAST-LIO PCD文件: 156
📊 关键帧数量: 45

5. 系统资源
💻 CPU总使用: 58.3%
💾 内存使用: 3.2GB / 16GB
💿 磁盘空间: 123GB / 500GB

=== 综合状态: ✅ 所有系统正常运行 ===
```

**退出码**:
- `0` - 一切正常
- `1` - 有警告（如某些话题频率较低）
- `2` - 有错误（如进程未运行）

**适用场景**:
- 启动后验证
- 定期健康检查
- 故障排查

**相关文档**:
- [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 使用指南

---

#### 2. check_map_generation.sh
**大小**: 5.3K | **功能**: 地图生成状态检查

**用法**:
```bash
./check_map_generation.sh
```

**检查内容**:
```
1. Topics状态
   - /hdl_graph_slam/map_points
   - /odom_hdl

2. 地图点云数据
   - 点数量
   - frame_id
   - 时间戳

3. 关键帧统计
   - 从日志提取关键帧数

4. FAST-LIO PCD文件计数

5. Topic发布频率

6. 资源使用监控
```

**输出示例**:
```
=== 地图生成状态检查 ===

📡 Topics状态:
✅ /hdl_graph_slam/map_points (活跃)
✅ /odom_hdl (活跃)

🗺️ 地图数据:
   地图点数: 125843
   Frame ID: map
   最新时间戳: 1633024856.123

📊 统计信息:
   关键帧数: 45
   FAST-LIO PCD文件: 156

📈 发布频率:
   /hdl_graph_slam/map_points: 0.1 Hz
   /odom_hdl: 9.8 Hz

💡 提示:
   ✅ 地图正在生成
   ℹ️  移动机器人以触发更多关键帧

=== 检查完成 ===
```

**无地图数据的诊断**:
```
⚠️ 未检测到地图数据

可能原因:
1. 机器人未移动（关键帧需要>0.5m移动触发）
2. hdl_graph_slam未启动
3. 回环检测未触发

建议操作:
1. 检查系统状态: ./check_slam_status.sh
2. 移动机器人超过1m
3. 等待10秒后重新检查
```

**适用场景**:
- 验证地图是否生成
- 调试建图问题
- 评估建图进度

**相关文档**:
- [loop_closure_analysis.md](#1-loop_closure_analysismd) - 地图格式详解

---

## 📊 依赖关系图

### 文档依赖关系

```
README.md (入口)
    ├─→ Project-slam-detection.md (深度技术)
    ├─→ SCRIPTS_USAGE_GUIDE.md (操作指南)
    └─→ H3C_config.md (硬件配置)
        └─→ LIVOX_PORT_ANALYSIS.md (端口详解)

repositories_summary.md
    └─→ week2_day1_dependency_check.md (依赖检查)
        └─→ conda_cmake_fix_summary.md (编译问题)
            └─→ week2_day1_summary.md (Day1总结)

week2_day3-4_summary.md (集成计划)
    └─→ week2_day3-4_integration_test_summary.md (测试结果)
        └─→ SCRIPTS_USAGE_GUIDE.md (脚本使用)
            └─→ loop_closure_analysis.md (地图管理)
```

### 脚本依赖关系

```
start_full_slam.sh (完整系统)
    ├─→ start_slam_system.sh (基础系统)
    │   └─→ start_livox_only.sh (仅Livox)
    └─→ 启动hdl_graph_slam

stop_full_slam.sh (完整停止)
    ├─→ 调用SaveMap服务
    └─→ stop_slam_system.sh (基础停止)
        └─→ stop_livox_only.sh (停止Livox)

check_slam_status.sh (系统检查)
    └─→ check_map_generation.sh (地图检查)
```

### 配置文件关系

```
H3C交换机配置
    └─→ VLAN 201 (192.168.201.0/24)
        └─→ PTP时间同步
            └─→ Livox Avia (192.168.201.12)
                └─→ livox_avia.json
                    └─→ hdl_fastlio_indoor.launch
                        ├─→ hdl_graph_slam_fastlio.launch
                        └─→ FAST-LIO配置文件
```

---

## 🔍 快速查找

### 按问题类型查找

#### 任务规划
- Week 2-3任务清单 → [week2-3_remaining_tasks.md](#3-week2-3_remaining_tasksmd)
- 回环检测测试 → [week2-3_remaining_tasks.md](#3-week2-3_remaining_tasksmd) Day 5
- 里程碑1验收 → [week2-3_remaining_tasks.md](#3-week2-3_remaining_tasksmd) Day 15

#### 启动问题
- Livox连接失败 → [LIVOX_PORT_ANALYSIS.md](#2-livox_port_analysismd)
- PTP同步失败 → [H3C_config.md](#1-h3c_configmd)
- ROS节点启动失败 → [check_slam_status.sh](#1-check_slam_statussh)

#### 编译问题
- CMake错误 → [conda_cmake_fix_summary.md](#1-conda_cmake_fix_summarymd)
- 缺失依赖 → [week2_day1_dependency_check.md](#1-week2_day1_dependency_checkmd)

#### 运行问题
- 地图不生成 → [check_map_generation.sh](#2-check_map_generationsh)
- TF坐标错误 → [week2_day3-4_integration_test_summary.md](#2-week2_day3-4_integration_test_summarymd)
- 回环检测问题 → [loop_closure_analysis.md](#1-loop_closure_analysismd)

#### 地图管理
- 合并地图 → [loop_closure_analysis.md](#1-loop_closure_analysismd) 第3章
- 修正回环 → [loop_closure_analysis.md](#1-loop_closure_analysismd) 第4章
- 地图质量检查 → [loop_closure_analysis.md](#1-loop_closure_analysismd) 第5章
- 可视化pose graph → [g2o_viewer_installation_summary.md](#2-g2o_viewer_installation_summarymd)

### 按角色查找

#### 系统管理员
1. [H3C_config.md](#1-h3c_configmd) - 网络配置
2. [LIVOX_PORT_ANALYSIS.md](#2-livox_port_analysismd) - 端口管理
3. [check_slam_status.sh](#1-check_slam_statussh) - 系统监控

#### SLAM工程师
1. [Project-slam-detection.md](#2-project-slam-detectionmd) - 技术深度
2. [loop_closure_analysis.md](#1-loop_closure_analysismd) - 地图处理
3. [week2_day3-4_integration_test_summary.md](#2-week2_day3-4_integration_test_summarymd) - 集成经验

#### 操作人员
1. [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 操作指南
2. [start_full_slam.sh](#1-start_full_slamsh) - 启动系统
3. [check_map_generation.sh](#2-check_map_generationsh) - 验证地图

#### 新手入门
1. [README.md](#1-readmemd) - 项目概览
2. [SCRIPTS_USAGE_GUIDE.md](#8-scripts_usage_guidemd) - 快速上手
3. [H3C_config.md](#1-h3c_configmd) - 环境配置

---

## 📝 文档维护

### 文档更新原则
1. 每次重大修改后更新相关文档
2. 保持文档与代码同步
3. 记录所有配置变更
4. 添加时间戳和版本号

### 新增文档规范
1. 在本Guide.md中添加索引
2. 标注文档类型和用途
3. 说明与其他文档的关系
4. 提供使用场景说明

### 命名规范
- 总结性文档: `*_summary.md`
- 配置指南: `*_config.md`
- 分析报告: `*_analysis.md`
- 使用指南: `*_guide.md` 或 `*_GUIDE.md`
- 脚本: `*.sh` 或 `*.py`

---

## 🆘 获取帮助

### 遇到问题时的查找顺序
1. 在本Guide.md中查找相关主题
2. 阅读对应的详细文档
3. 运行相关的检查脚本
4. 查看历史工作日志（week2_day*）

### 常用命令速查

```bash
# 系统状态检查
./check_slam_status.sh

# 地图生成检查
./check_map_generation.sh

# 查看所有ROS话题
rostopic list

# 查看某个话题的频率
rostopic hz /cloud_registered

# 查看TF树
rosrun rqt_tf_tree rqt_tf_tree

# 查看计算图
rqt_graph

# 查看日志
tail -f /tmp/slam_*.log
```

---

**文档创建者**: Claude
**创建日期**: 2025-10-02
**最后更新**: 2025-10-03
**更新内容**: 添加g2o_viewer可视化工具安装指南
**文档路径**: `/home/fuxin/data_sda/project_slam/Guide.md`

**💡 提示**: 使用Markdown目录功能可以快速跳转到任意章节！
