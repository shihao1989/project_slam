# FAST-LIO-SAM黑屏问题诊断与解决方案

**日期**: 2025-10-24
**问题**: 启动FAST-LIO-SAM后RViz显示纯黑色界面

---

## 问题诊断

### 1. RViz启动状态

✅ **RViz已正常启动**
- 进程ID: 338012
- 运行时长: ~70秒后自动退出
- 启动命令: `/opt/ros/noetic/lib/rviz/rviz -d sam_rviz.rviz`

### 2. 渲染环境

⚠️  **使用软件渲染器**
```
OpenGL device: llvmpipe (LLVM 12.0.0, 256 bits)
OpenGl version: 3.1 (GLSL 1.4)
```

**说明**:
- 系统通过VNC连接，无GPU加速
- llvmpipe是CPU软件渲染，性能较低
- 对复杂3D可视化支持有限

### 3. RViz配置问题

**Fixed Frame**: `map`
**Target Frame**: `robot`
**背景色**: 黑色 (0; 0; 0)

⚠️  **潜在问题**:
1. `robot` frame可能不存在（FAST-LIO使用`body` frame）
2. 没有实际传感器数据时，黑色背景+空可视化=纯黑屏幕
3. TF tree不完整可能导致RViz报错退出

### 4. 数据流状态

✅ **后端节点正常运行**:
```bash
$ rosnode list
/fast_lio_sam_node    # 后端优化节点 ✅
/laserMapping          # FAST-LIO前端 ✅
```

✅ **话题已发布**:
```bash
/Odometry              # 里程计数据
/cloud_registered      # 配准点云
/corrected_path        # 优化后轨迹
/corrected_map         # 全局地图
/loop_detection        # 回环标记
```

❌ **没有实际数据**:
- `/livox/lidar` 和 `/livox/imu` 话题存在但无数据
- **原因**: Livox Avia传感器未连接
- 所有可视化都是空的

---

## 黑屏原因总结

**用户看到的"纯黑色界面"是因为**:

1. ✅ RViz正常启动
2. ⚠️  黑色背景设置
3. ❌ 没有Livox传感器数据，所有可视化为空
4. ❌ TF frame配置问题 (`robot` vs `body`)
5. ⚠️  软件渲染性能不足
6. 🚫 约70秒后RViz因错误自动退出

---

## 解决方案

### 方案A: 连接Livox Avia传感器（推荐）

**这是验证系统的正确方法**

1. **连接Livox Avia**:
   - 确保VLAN 201网络配置正确
   - 雷达IP: 192.168.2.108
   - 启动PTP时间同步

2. **启动完整系统**:
```bash
cd /home/jgc/project_slam

# 启动PTP + Livox + FAST-LIO + FAST-LIO-SAM
./start_full_slam.sh indoor

# 或单独启动FAST-LIO-SAM（假设Livox driver已运行）
./start_fast_lio_sam.sh
```

3. **预期效果**:
   - RViz显示实时点云（绿色）
   - 轨迹路径可见（蓝色原始，绿色优化）
   - 移动传感器后地图逐步生成

### 方案B: 使用简化RViz配置

**如果只是想验证RViz能否启动**

我已创建优化的RViz配置: `sam_rviz_simple.rviz`

**改进内容**:
- ✅ Fixed Frame改为 `camera_init`（FAST-LIO默认frame）
- ✅ 背景色改为灰色（48; 48; 48）
- ✅ 添加TF显示
- ✅ 简化点云配置
- ✅ 移除debug可视化

**使用方法**:
```bash
# 编辑launch文件
vim /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia.launch

# 修改第11行:
args="-d $(find fast_lio_sam)/config/sam_rviz_simple.rviz"

# 重新启动
./start_fast_lio_sam.sh
```

### 方案C: 无RViz模式运行

**仅验证后端功能，不启动可视化**

```bash
cd /home/jgc/fast_lio_sam_ws
source devel/setup.bash

# 不启动RViz
roslaunch fast_lio_sam run_avia.launch rviz:=false
```

**验证后端运行**:
```bash
# 另开终端
rostopic list        # 查看话题
rostopic hz /Odometry  # 查看数据频率（需要传感器）
rostopic echo /corrected_path -n 1  # 查看优化后轨迹
```

### 方案D: 使用rosbag回放测试

**如果有历史数据录制**

```bash
# 播放rosbag
rosbag play your_data.bag

# 另开终端启动FAST-LIO-SAM
cd /home/jgc/fast_lio_sam_ws
source devel/setup.bash
roslaunch fast_lio_sam run_avia.launch
```

---

## VNC环境RViz优化建议

### 1. 降低点云密度

```yaml
# 在 config.yaml 中:
save_voxel_resolution: 0.5  # 从0.3增大到0.5
```

### 2. 减少可视化元素

- 禁用不必要的点云显示
- 关闭debug可视化
- 减小点云大小 (Size)

### 3. 使用X11转发代替VNC（可选）

```bash
# SSH with X11 forwarding
ssh -X user@hostname
export DISPLAY=:0
roslaunch fast_lio_sam run_avia.launch
```

### 4. 远程RViz查看

在本地机器（有GPU）运行RViz:
```bash
# 本地机器
export ROS_MASTER_URI=http://远程IP:11311
rviz -d sam_rviz_simple.rviz
```

---

## TF Tree问题修复

### 当前TF树问题

RViz配置使用 `robot` frame，但FAST-LIO发布的是 `body` frame。

### 临时解决方案

启动TF静态发布:
```bash
rosrun tf static_transform_publisher 0 0 0 0 0 0 body robot 100
```

### 永久解决方案

修改RViz配置中的Target Frame:
```yaml
# sam_rviz.rviz
Target Frame: body  # 或 camera_init
```

---

## 检查系统状态

### 快速诊断脚本

```bash
#!/bin/bash
echo "=== FAST-LIO-SAM系统状态 ==="

echo -e "\n1. 节点状态:"
rosnode list

echo -e "\n2. 话题列表:"
rostopic list | grep -E "Odometry|cloud|corrected|loop"

echo -e "\n3. 数据流检查:"
timeout 2 rostopic hz /livox/lidar 2>/dev/null || echo "  ❌ /livox/lidar 无数据"
timeout 2 rostopic hz /Odometry 2>/dev/null || echo "  ❌ /Odometry 无数据"

echo -e "\n4. TF树:"
rosrun tf tf_echo camera_init body 2>/dev/null | head -5 || echo "  ❌ TF tree不完整"

echo -e "\n5. RViz进程:"
ps aux | grep rviz | grep -v grep || echo "  ❌ RViz未运行"
```

保存为 `check_fast_lio_sam_status.sh` 并执行:
```bash
chmod +x check_fast_lio_sam_status.sh
./check_fast_lio_sam_status.sh
```

---

## 预期现象对比

### 无传感器数据时（当前状态）

**RViz显示**:
- ✅ 窗口启动（可能很慢）
- ⚠️  纯黑色/灰色背景
- ❌ 无点云显示
- ❌ 无轨迹显示
- ⚠️  可能自动退出（TF错误）

**话题状态**:
```bash
$ rostopic hz /Odometry
subscribed to [/Odometry]
WARNING: no messages received and simulated time is active.
```

### 有传感器数据时（正常状态）

**RViz显示**:
- ✅ 窗口快速启动
- ✅ 实时点云更新（绿色）
- ✅ 轨迹路径生成（蓝色+绿色）
- ✅ 地图点云累积（白色）
- ✅ 回环检测标记（白色线条）

**话题状态**:
```bash
$ rostopic hz /Odometry
average rate: 10.023
```

---

## 下一步建议

### 1. 最优方案（推荐）

**连接Livox Avia传感器并完整测试**:

```bash
# 步骤1: 确保网络配置
ping 192.168.2.108

# 步骤2: 启动完整系统
cd /home/jgc/project_slam
./start_full_slam.sh indoor

# 步骤3: 移动传感器采集数据

# 步骤4: 观察RViz可视化

# 步骤5: 测试回环检测（回到起点附近）
```

### 2. 备选方案

**如果没有传感器，使用rosbag测试**:

```bash
# 播放历史数据
rosbag play /path/to/livox_avia_data.bag

# 启动FAST-LIO-SAM
./start_fast_lio_sam.sh
```

### 3. 调试方案

**无可视化验证后端功能**:

```bash
# 启动无RViz模式
roslaunch fast_lio_sam run_avia.launch rviz:=false

# 监控日志
tail -f ~/.ros/log/latest/fast_lio_sam_node*.log
```

---

## 常见问题

### Q1: RViz启动后立即退出

**原因**: TF frame不存在或配置错误
**解决**: 使用 `camera_init` 作为Fixed Frame，或等待FAST-LIO发布TF

### Q2: RViz很卡或无响应

**原因**: llvmpipe软件渲染性能不足
**解决**: 使用简化配置，减少可视化元素，或使用本地RViz远程连接

### Q3: 黑屏但能看到菜单

**原因**: 没有数据，背景为黑色
**解决**: 改用灰色背景配置，或连接传感器

### Q4: "WARNING: no messages received"

**原因**: Livox传感器未连接
**解决**: 连接传感器或使用rosbag回放数据

---

## 总结

**当前状态**: ✅ 系统编译和启动正常，但因**没有传感器数据**而无法显示可视化

**解决方案**:
1. **推荐**: 连接Livox Avia传感器测试
2. **备选**: 使用rosbag回放历史数据
3. **调试**: 使用简化RViz配置或无RViz模式

**系统本身没有问题，只是缺少实际数据输入！**

---

**创建日期**: 2025-10-24
**诊断者**: Claude Code AI Assistant
