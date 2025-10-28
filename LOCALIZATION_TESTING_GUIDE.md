# FAST-LIO-LOCALIZATION 系统测试指南

**日期**: 2025-10-24
**系统**: FAST-LIO-LOCALIZATION for Livox Avia
**测试阶段**: 阶段1 - 基础定位功能验证（Day 3-5）

---

## 📋 测试前检查清单

### 1. 系统状态确认

```bash
# 检查编译结果
ls -lh /home/jgc/localization_ws/devel/lib/fast_lio_localization/
# 预期: 看到 fastlio_mapping 可执行文件 (76MB)

# 检查地图文件
ls -lh /home/jgc/maps/localization/global_map.pcd
# 预期: 2.0MB 点云地图文件

# 检查配置文件
cat /home/jgc/localization_ws/src/FAST_LIO_LOCALIZATION-ROS-NOETIC/launch/localization_avia.launch | grep map
# 预期: 看到正确的地图路径 /home/jgc/maps/localization/global_map.pcd
```

✅ **检查结果**: 所有文件已就绪

---

## 🧪 测试1: 静态初始化测试（30分钟）

### 目标
验证定位系统能够成功初始化并稳定输出位姿。

### 测试步骤

#### 步骤1: 启动定位系统

**终端1**: 启动定位系统
```bash
# 进入工作空间
cd /home/jgc/localization_ws

# 加载环境
source /opt/ros/noetic/setup.bash
source /home/jgc/catkin_ws/devel/setup.bash
source devel/setup.bash

# 启动定位系统（带RViz可视化）
roslaunch fast_lio_localization localization_avia.launch

# 如果不需要RViz（节省资源）
roslaunch fast_lio_localization localization_avia.launch rviz:=false
```

**预期输出**:
```
[ INFO] Loading map from: /home/jgc/maps/localization/global_map.pcd
[ INFO] Map loaded successfully: 200000+ points
[ INFO] Waiting for LiDAR data...
[ INFO] Initialization started...
```

#### 步骤2: 启动Livox驱动

**终端2**: 启动Livox Avia驱动
```bash
# 进入catkin_ws
cd /home/jgc/catkin_ws
source devel/setup.bash

# 启动Livox驱动
roslaunch livox_ros_driver livox_lidar_msg.launch
```

**预期输出**:
```
[ INFO] Livox Ros Driver Version: 2.6.0
[ INFO] Data Handler Init Succeeded
[ INFO] Publish Livox LiDAR CustomMsg
```

#### 步骤3: 监控初始化过程

**终端3**: 监控系统状态
```bash
# 检查ROS节点
rosnode list
# 预期节点:
# /laserMapping            (FAST-LIO里程计)
# /global_localization     (全局定位)
# /transform_fusion        (位姿融合)
# /map_publishe            (地图发布)
# /livox_lidar_publisher   (Livox驱动)

# 检查话题列表
rostopic list | grep -E "Odometry|livox|map"
# 预期话题:
# /livox/lidar
# /livox/imu
# /Odometry
# /map

# 监控定位频率
rostopic hz /Odometry
# 预期: average rate: 10.000 (目标: ≥10Hz)

# 查看单帧位姿
rostopic echo /Odometry -n 1
```

#### 步骤4: 观察RViz

如果启动了RViz，应该看到：

**RViz显示内容**:
1. **红色点云**: 全局地图 (/map)
2. **彩色点云**: 当前扫描 (/cloud_registered)
3. **绿色轨迹**: 里程计轨迹 (/path)
4. **坐标轴**: TF坐标系

**检查点**:
- [ ] 当前扫描点云与地图基本对齐
- [ ] 坐标轴位置合理（在地图范围内）
- [ ] 点云颜色变化正常（无大片黑色或白色）

#### 步骤5: 静止稳定性测试

**保持传感器静止5-10分钟**，观察位姿漂移：

**终端4**: 记录位姿轨迹
```bash
# 启动位姿记录
rostopic echo /Odometry | tee /tmp/static_pose_test.log
```

**预期结果**:
- 位置变化 < 5cm (x, y, z)
- 姿态变化 < 2° (roll, pitch, yaw)

**分析脚本**:
```python
# analyze_static_drift.py
import numpy as np

# 从日志中提取位姿数据
positions = []
with open('/tmp/static_pose_test.log', 'r') as f:
    # 解析位姿数据...
    pass

positions = np.array(positions)
drift = np.std(positions, axis=0)
print(f"静态漂移标准差: x={drift[0]:.4f}m, y={drift[1]:.4f}m, z={drift[2]:.4f}m")
```

### 验收标准 ✅

- [x] 系统成功启动，无错误
- [ ] 定位频率 ≥ 10Hz
- [ ] 点云与地图基本对齐（目视检查）
- [ ] 静态位姿稳定（5分钟漂移 < 5cm）
- [ ] RViz显示正常（如果启用）

**测试结果**: ⏳ 待测试

---

## 🧪 测试2: 短距离定位测试（1小时）

### 目标
验证动态场景下的定位精度和鲁棒性。

### 测试步骤

#### 步骤1: 准备测试环境

```bash
# 选择已建图的50米路径
# 建议: 室内走廊或户外直线路径

# 记录测试参数
echo "测试日期: $(date)" > /tmp/test_50m_report.txt
echo "测试路径: 室内走廊A到B" >> /tmp/test_50m_report.txt
echo "预期距离: 50m" >> /tmp/test_50m_report.txt
```

#### 步骤2: 启动数据记录

**终端5**: 录制rosbag
```bash
# 创建测试数据目录
mkdir -p /home/jgc/test_data/localization_test_$(date +%Y%m%d)

# 录制关键话题
rosbag record \
  /Odometry \
  /localization/pose \
  /cloud_registered \
  /livox/lidar \
  /livox/imu \
  -O /home/jgc/test_data/localization_test_$(date +%Y%m%d)/test_50m.bag

# 预期: 开始录制
```

#### 步骤3: 执行移动测试

**移动要求**:
1. 沿已建图路径缓慢移动（步行速度: ~1m/s）
2. 保持传感器稳定（避免剧烈晃动）
3. 观察RViz中的定位效果
4. 移动总距离: 50米
5. 预计时间: 1-2分钟

**实时监控**:
```bash
# 终端6: 监控定位频率
rostopic hz /Odometry

# 终端7: 监控CPU/内存
top -p $(pgrep -f fastlio_mapping)
# 预期: CPU 30-50%, 内存 1-2GB
```

#### 步骤4: 停止测试并分析

```bash
# 停止rosbag录制 (Ctrl+C)

# 检查数据文件
rosbag info /home/jgc/test_data/localization_test_$(date +%Y%m%d)/test_50m.bag
# 预期: 看到所有话题的消息数量

# 播放数据验证
rosbag play /home/jgc/test_data/localization_test_$(date +%Y%m%d)/test_50m.bag --pause
```

#### 步骤5: 精度分析

**方法1: 目视检查（快速）**
- 在RViz中播放rosbag
- 观察轨迹是否平滑连续
- 检查是否有跳变或发散

**方法2: 数据分析（详细）**

```python
# analyze_trajectory.py
import rosbag
import numpy as np
import matplotlib.pyplot as plt

def analyze_trajectory(bag_file):
    bag = rosbag.Bag(bag_file)

    positions = []
    timestamps = []

    for topic, msg, t in bag.read_messages(topics=['/Odometry']):
        pos = msg.pose.pose.position
        positions.append([pos.x, pos.y, pos.z])
        timestamps.append(t.to_sec())

    positions = np.array(positions)
    timestamps = np.array(timestamps)

    # 计算总距离
    distances = np.sqrt(np.sum(np.diff(positions, axis=0)**2, axis=1))
    total_distance = np.sum(distances)

    # 计算速度
    velocities = distances / np.diff(timestamps)

    # 绘图
    plt.figure(figsize=(12, 8))

    plt.subplot(2, 2, 1)
    plt.plot(positions[:, 0], positions[:, 1])
    plt.title('Trajectory (Top View)')
    plt.xlabel('X (m)')
    plt.ylabel('Y (m)')
    plt.axis('equal')
    plt.grid(True)

    plt.subplot(2, 2, 2)
    plt.plot(timestamps - timestamps[0], velocities)
    plt.title('Velocity over Time')
    plt.xlabel('Time (s)')
    plt.ylabel('Velocity (m/s)')
    plt.grid(True)

    plt.subplot(2, 2, 3)
    plt.plot(timestamps - timestamps[0], positions[:, 2])
    plt.title('Height over Time')
    plt.xlabel('Time (s)')
    plt.ylabel('Z (m)')
    plt.grid(True)

    plt.subplot(2, 2, 4)
    plt.text(0.1, 0.8, f'Total Distance: {total_distance:.2f} m', fontsize=12)
    plt.text(0.1, 0.6, f'Average Velocity: {np.mean(velocities):.2f} m/s', fontsize=12)
    plt.text(0.1, 0.4, f'Max Velocity: {np.max(velocities):.2f} m/s', fontsize=12)
    plt.text(0.1, 0.2, f'Duration: {timestamps[-1] - timestamps[0]:.1f} s', fontsize=12)
    plt.axis('off')

    plt.tight_layout()
    plt.savefig('/tmp/trajectory_analysis.png', dpi=150)
    plt.close()

    print(f"\n=== 轨迹分析结果 ===")
    print(f"总距离: {total_distance:.2f} m")
    print(f"平均速度: {np.mean(velocities):.2f} m/s")
    print(f"测试时长: {timestamps[-1] - timestamps[0]:.1f} s")
    print(f"分析图已保存: /tmp/trajectory_analysis.png")

# 运行分析
analyze_trajectory('/home/jgc/test_data/localization_test_YYYYMMDD/test_50m.bag')
```

### 验收标准 ✅

- [ ] 定位连续无跳变（轨迹平滑）
- [ ] 点云持续与地图对齐（目视检查）
- [ ] 动态定位精度 < 30cm（与真值对比，如果有）
- [ ] 无错误日志输出
- [ ] CPU使用率 < 60%

**测试结果**: ⏳ 待测试

---

## 🧪 测试3: 参数调优测试（2小时）

### 目标
根据测试1和测试2的结果，调整参数以优化性能。

### 关键参数

**launch文件参数** (`localization_avia.launch`):

```xml
<!-- 点云下采样 -->
<param name="filter_size_surf" type="double" value="0.5" />
<!-- 当前: 0.5m, 如果性能不足可增大到0.8m -->

<param name="filter_size_map" type="double" value="0.5" />
<!-- 当前: 0.5m, 如果性能不足可增大到0.8m -->

<!-- 局部地图范围 -->
<param name="cube_side_length" type="double" value="1000" />
<!-- 当前: 1000m, 室内可减小到500m -->

<!-- ICP迭代次数 -->
<param name="max_iteration" type="int" value="3" />
<!-- 当前: 3次, 如果精度不足可增加到5次 -->
```

### 调优策略

| 问题 | 参数调整 | 预期效果 |
|------|---------|---------|
| 定位频率过低 (< 5Hz) | `filter_size_surf: 0.5 → 0.8` | 提升速度 |
| 定位精度不足 (> 50cm) | `max_iteration: 3 → 5` | 提高精度 |
| 内存占用过高 (> 3GB) | `cube_side_length: 1000 → 500` | 降低内存 |
| 初始化失败 | 手动设置初始位姿（RViz） | 辅助初始化 |

### 测试流程

1. **修改参数**
```bash
cd /home/jgc/localization_ws/src/FAST_LIO_LOCALIZATION-ROS-NOETIC/launch
vi localization_avia.launch
# 修改参数后保存
```

2. **重新测试**
```bash
# 重启定位系统
roslaunch fast_lio_localization localization_avia.launch
```

3. **对比结果**
   - 记录性能变化（频率、CPU、内存）
   - 记录精度变化（静态漂移、动态误差）
   - 选择最优参数组合

### 验收标准 ✅

- [ ] 找到平衡性能和精度的参数组合
- [ ] 定位频率 ≥ 10Hz
- [ ] 静态精度 < 10cm
- [ ] 动态精度 < 30cm
- [ ] CPU使用率 < 50%

**测试结果**: ⏳ 待测试

---

## 📊 测试报告模板

### 测试摘要

```markdown
## FAST-LIO-LOCALIZATION 测试报告

**测试日期**: 2025-10-XX
**测试人员**:
**系统版本**: FAST-LIO-LOCALIZATION-ROS-NOETIC

---

### 测试1: 静态初始化 ✅/❌

- 启动时间: X秒
- 初始化成功: 是/否
- 定位频率: X Hz
- 静态漂移: X cm (5分钟)

**问题**:
**解决方案**:

---

### 测试2: 短距离定位 ✅/❌

- 测试距离: X m
- 测试时长: X 秒
- 平均速度: X m/s
- 定位精度: X cm

**问题**:
**解决方案**:

---

### 测试3: 参数调优 ✅/❌

| 参数 | 初始值 | 优化值 | 效果 |
|------|--------|--------|------|
| filter_size_surf | 0.5 | X | X |
| max_iteration | 3 | X | X |

**最优配置**:

---

### 下一步计划

- [ ] 长距离测试（500m）
- [ ] 长时间测试（2小时）
- [ ] 防漂移增强（阶段2）
```

---

## 🛠️ 故障排查

### 问题1: 初始化失败

**现象**: "Waiting for initialization" 持续输出

**检查**:
```bash
# 检查传感器数据
rostopic hz /livox/lidar
rostopic hz /livox/imu

# 检查地图加载
rostopic echo /map -n 1
```

**解决方案**:
1. 确保传感器在地图覆盖范围内
2. 保持传感器静止5-10秒
3. 使用RViz手动设置初始位姿（2D Pose Estimate工具）

### 问题2: 定位频率过低

**现象**: `rostopic hz /Odometry` 显示 < 5Hz

**解决方案**:
```bash
# 降低点云密度
# 修改 filter_size_surf: 0.5 → 0.8
# 修改 filter_size_map: 0.5 → 0.8
```

### 问题3: 点云不对齐

**现象**: RViz中当前扫描与地图错位明显

**检查**:
```bash
# 检查TF树
rosrun tf view_frames
evince frames.pdf

# 检查地图发布
rostopic echo /map -n 1
```

**解决方案**:
1. 确认地图文件正确
2. 检查初始位姿是否合理
3. 重新进行初始化

---

## 📝 测试日志

### Day 3: 静态测试
- **日期**:
- **结果**: ⏳ 待测试
- **备注**:

### Day 4: 短距离测试
- **日期**:
- **结果**: ⏳ 待测试
- **备注**:

### Day 5: 参数调优
- **日期**:
- **结果**: ⏳ 待测试
- **备注**:

---

## ✅ 阶段1验收

所有测试通过后，标记以下验收标准：

- [ ] 定位系统稳定运行
- [ ] 定位频率 ≥ 10Hz
- [ ] 静态精度 < 10cm
- [ ] 动态精度 < 30cm (50m路径)
- [ ] 无系统崩溃或错误
- [ ] 参数已优化

**阶段1状态**: ⏳ 进行中

**下一步**: 阶段2 - 防漂移增强（3-4天）

---

**文档创建时间**: 2025-10-24
**最后更新**: 2025-10-24
**版本**: 1.0
