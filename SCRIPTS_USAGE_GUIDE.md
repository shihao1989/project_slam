# SLAM系统管理脚本使用说明

**创建日期**: 2025-10-02
**版本**: v2.0
**系统**: FAST-LIO + hdl_graph_slam 集成

---

## 📋 脚本列表

### 核心脚本

| 脚本名称 | 功能 | 用途 |
|---------|------|------|
| `start_full_slam.sh` | 完整启动脚本 | 启动FAST-LIO + hdl_graph_slam全系统 |
| `stop_full_slam.sh` | 完整停止脚本 | 安全停止所有SLAM组件 |
| `check_slam_status.sh` | 状态检查脚本 | 全面检查系统运行状态 |
| `check_map_generation.sh` | 地图生成检查 | 专门检查地图生成情况 |

### 旧版脚本（保留）

| 脚本名称 | 功能 | 说明 |
|---------|------|------|
| `start_slam_system.sh` | 基础启动（仅FAST-LIO） | 原始版本，不包含hdl_graph_slam |
| `stop_slam_system.sh` | 基础停止 | 对应的停止脚本 |

---

## 🚀 使用指南

### 1. 启动完整SLAM系统

#### 室内模式（默认）
```bash
cd /home/fuxin/data_sda/project_slam
./start_full_slam.sh
# 或者
./start_full_slam.sh indoor
```

#### 室外模式
```bash
./start_full_slam.sh outdoor
```

**启动流程**:
1. ✅ PTP时间同步
2. ✅ ROS Master
3. ✅ Livox Driver (15秒初始化)
4. ✅ FAST-LIO前端 (8秒初始化)
5. ✅ 验证FAST-LIO Topics
6. ✅ hdl_graph_slam后端 (10秒初始化)
7. ✅ 验证地图生成

**预计耗时**: 约50-60秒

### 2. 停止SLAM系统

#### 普通停止
```bash
./stop_full_slam.sh
```

#### 停止并保存地图
```bash
./stop_full_slam.sh yes
```

**停止流程**:
1. 停止hdl_graph_slam（可选保存地图）
2. 停止FAST-LIO
3. 停止Livox Driver
4. 停止ROS Master
5. 停止PTP
6. 清理残留进程
7. 可选日志归档

### 3. 检查系统状态

#### 完整状态检查
```bash
./check_slam_status.sh
```

**检查内容**:
- ✅ 核心进程状态（CPU/内存占用）
- ✅ hdl_graph_slam Nodelets
- ✅ ROS Topics发布状态和频率
- ✅ 数据采集统计
- ✅ 日志文件状态
- ✅ 系统资源占用
- ✅ 网络连接状态

**退出码**:
- `0`: 系统完全正常
- `1`: 有警告但可正常运行
- `2`: 存在错误

#### 持续监控
```bash
watch -n 2 ./check_slam_status.sh
```

### 4. 检查地图生成

#### 一次性检查
```bash
./check_map_generation.sh
```

**检查内容**:
- ✅ Topics状态
- ✅ 地图点云数据
- ✅ 关键帧统计
- ✅ FAST-LIO点云采集
- ✅ Topic发布频率
- ✅ 系统资源占用

#### 持续监控地图生成
```bash
watch -n 2 ./check_map_generation.sh
```

---

## 📊 典型工作流程

### 场景1: 日常建图任务

```bash
# 1. 启动系统（室内模式）
./start_full_slam.sh indoor

# 2. 检查系统状态
./check_slam_status.sh

# 3. 开始移动机器人进行建图
#    （移动 >1m 触发关键帧）

# 4. 持续监控地图生成
watch -n 2 ./check_map_generation.sh

# 5. 完成后停止并保存地图
./stop_full_slam.sh yes
```

### 场景2: 室外大范围建图

```bash
# 1. 启动系统（室外模式）
./start_full_slam.sh outdoor

# 2. 验证启动成功
./check_slam_status.sh

# 3. 开始室外巡航
#    （移动 >5m 触发关键帧）

# 4. 定期检查
./check_map_generation.sh

# 5. 停止系统
./stop_full_slam.sh yes
```

### 场景3: 故障排查

```bash
# 1. 检查完整状态
./check_slam_status.sh

# 2. 如果有错误，查看日志
tail -f /tmp/fast_lio.log
tail -f /tmp/hdl_graph_slam.log

# 3. 检查特定组件
rostopic list
rosnode list

# 4. 重启系统
./stop_full_slam.sh
sleep 5
./start_full_slam.sh
```

---

## 🔧 室内 vs 室外配置差异

| 参数 | 室内 (indoor) | 室外 (outdoor) |
|------|--------------|----------------|
| 关键帧触发距离 | 0.5m - 1m | 3m - 5m |
| 回环检测距离 | 10m | 20m |
| 点云降采样 | 0.1m (精细) | 0.3m (粗糙) |
| 配准分辨率 | 0.5m | 2.0m |
| 地面约束 | 启用 | 禁用 |
| IMU方向约束 | 禁用 (磁场干扰) | 禁用 |
| IMU加速度约束 | 启用 | 启用 |

---

## 📁 文件位置

### 脚本目录
```
/home/fuxin/data_sda/project_slam/
├── start_full_slam.sh              # 完整启动脚本
├── stop_full_slam.sh               # 完整停止脚本
├── check_slam_status.sh            # 系统状态检查
├── check_map_generation.sh         # 地图生成检查
├── start_slam_system.sh            # 旧版：仅FAST-LIO
└── stop_slam_system.sh             # 旧版：停止FAST-LIO
```

### 日志文件
```
/tmp/
├── ptp4l.log                       # PTP时间同步日志
├── roscore.log                     # ROS Master日志
├── livox_driver.log                # Livox驱动日志
├── fast_lio.log                    # FAST-LIO前端日志
└── hdl_graph_slam.log              # hdl_graph_slam后端日志
```

### 数据文件
```
~/catkin_ws/src/FAST_LIO/PCD/       # FAST-LIO点云扫描
├── scans_001.pcd
├── scans_002.pcd
└── ...
```

### 配置文件
```
/home/fuxin/slam_ws/src/hdl_graph_slam/launch/
├── hdl_fastlio_indoor.launch      # 室内配置
└── hdl_fastlio_outdoor.launch     # 室外配置
```

---

## ⚠️ 常见问题

### 1. hdl_graph_slam 启动失败

**症状**: hdl_graph_slam nodelets未启动
**原因**: TF坐标系问题或ROS环境未source
**解决方案**:
```bash
# 检查TF树
rostopic echo /tf -n 10

# 确认slam_ws已编译
cd ~/slam_ws
catkin_make

# 重新启动
./stop_full_slam.sh
./start_full_slam.sh
```

### 2. 地图不生成

**症状**: `/hdl_graph_slam/map_points` 无数据
**原因**: 机器人静止，未触发关键帧
**解决方案**:
- 室内模式: 移动机器人 >1m
- 室外模式: 移动机器人 >5m
- 检查日志: `grep "keyframe" /tmp/hdl_graph_slam.log`

### 3. PTP时间同步失败

**症状**: `timestamp_type[0]` 而非 `[1]`
**原因**: VLAN 201配置错误或雷达未连接
**解决方案**:
```bash
# 检查VLAN接口
ip link show ens49f1.201

# 检查雷达连接
ping 192.168.2.108

# 重新配置VLAN
sudo ip link add link ens49f1 name ens49f1.201 type vlan id 201
sudo ip link set ens49f1.201 up
```

### 4. CPU占用过高

**症状**: FAST-LIO CPU > 80%
**原因**: 点云密度过高或降采样参数不当
**解决方案**:
- 调整降采样分辨率（increase downsample_resolution）
- 减少点云处理频率
- 检查系统负载: `htop`

---

## 🔍 调试命令参考

### ROS相关
```bash
# 查看所有topics
rostopic list

# 查看topic频率
rostopic hz /cloud_registered
rostopic hz /odom_hdl

# 查看topic内容
rostopic echo /odom_hdl -n 1

# 查看所有节点
rosnode list

# 查看节点信息
rosnode info /hdl_graph_slam_nodelet

# 查看TF树
rosrun tf view_frames
evince frames.pdf
```

### 系统监控
```bash
# 查看进程
ps aux | grep -E "fast|hdl|livox"

# 实时监控资源
htop

# 查看日志
tail -f /tmp/fast_lio.log
tail -f /tmp/hdl_graph_slam.log | grep -E "keyframe|loop"

# 查看点云数量
ls ~/catkin_ws/src/FAST_LIO/PCD/*.pcd | wc -l

# 查看最新点云
ls -lht ~/catkin_ws/src/FAST_LIO/PCD/*.pcd | head -5
```

### 网络诊断
```bash
# 测试雷达连接
ping 192.168.2.108

# 查看网络接口
ip addr show

# 查看VLAN配置
ip link show ens49f1.201
```

---

## 📈 性能指标参考

### 正常运行指标

| 组件 | CPU占用 | 内存占用 | 频率 |
|------|---------|---------|------|
| FAST-LIO | 30-50% | <1% | 10 Hz点云 |
| hdl_graph_slam | 0.2-5% | <1% | 稀疏优化 |
| Livox Driver | 3-6% | <0.5% | 100 Hz IMU |

### Topics发布频率

| Topic | 预期频率 | 说明 |
|-------|---------|------|
| /cloud_registered | ~10 Hz | FAST-LIO配准点云 |
| /Odometry | ~10 Hz | FAST-LIO里程计 |
| /odom_hdl | 0.1-1 Hz | hdl后端优化 |
| /hdl_graph_slam/map_points | 0.1-0.5 Hz | 全局地图更新 |

---

## 🎯 最佳实践

1. **启动前检查**:
   - 确认雷达电源
   - 确认网络连接
   - 清理旧日志文件

2. **运行期间**:
   - 定期检查系统状态
   - 监控地图生成
   - 观察CPU/内存占用

3. **停止时**:
   - 选择是否保存地图
   - 归档重要日志
   - 备份关键数据

4. **数据管理**:
   - 定期清理PCD文件
   - 归档重要地图
   - 记录建图参数

---

**文档维护**: 如发现问题或需要更新，请修改本文档
**技术支持**: 参考 week2_day3-4_integration_test_summary.md
