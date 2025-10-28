# RViz 地图查看与验证完整流程

**创建时间**: 2025-10-16
**适用系统**: FAST-LIO + hdl_graph_slam
**服务器**: jgc@82.157.121.38:6411

---

## 🎯 快速启动（推荐）

### 方法1：使用预配置RViz文件

```bash
# 确保SLAM系统已启动
cd ~/project_slam
./check_slam_status.sh  # 验证系统运行

# 启动RViz（使用预配置文件）
source ~/catkin_ws/devel/setup.bash
rviz -d ~/project_slam/rviz_slam_map.rviz
```

### 方法2：命令行一键启动

```bash
# 在新终端执行
export DISPLAY=:1  # 如果使用VNC，设置正确的DISPLAY
source ~/catkin_ws/devel/setup.bash && rviz -d ~/project_slam/rviz_slam_map.rviz
```

---

## 📊 RViz配置说明

### 已配置的显示项

预配置文件 `~/project_slam/rviz_slam_map.rviz` 包含以下显示：

| 显示项 | Topic | 颜色 | 说明 |
|--------|-------|------|------|
| **Grid** | - | 灰色 | 网格参考（1m间距） |
| **TF** | /tf | - | 坐标系变换树 |
| **FAST-LIO Local Map** | `/Laser_map` | 彩虹色 | FAST-LIO局部地图（实时） |
| **FAST-LIO Registered Cloud** | `/cloud_registered` | 红色 | 配准后的点云（实时） |
| **HDL Global Map** ⭐ | `/hdl_graph_slam/map_points` | 绿色 | **全局优化地图（最重要）** |
| **FAST-LIO Odometry Path** | `/path` | 黄绿色 | FAST-LIO轨迹路径 |
| **HDL Optimized Pose** | `/odom_hdl` | 橙红色 | 后端优化位姿 |
| **Loop Closure Markers** | `/hdl_graph_slam/markers` | - | 回环闭合标记 |

### 关键配置参数

```yaml
Fixed Frame: camera_init  # 固定参考坐标系
Target Frame: <Fixed Frame>
View Type: Orbit  # 轨道视图
Distance: 30m  # 默认视距
```

---

## 🖥️ RViz界面操作指南

### 基本操作

| 操作 | 鼠标/键盘 | 说明 |
|------|----------|------|
| **旋转视角** | 鼠标左键拖动 | 围绕焦点旋转 |
| **平移视图** | Shift + 鼠标左键 | 平移相机 |
| **缩放** | 鼠标滚轮 | 拉近/拉远 |
| **重置视图** | 按 `R` 键 | 重置到初始视角 |
| **聚焦** | 双击点云 | 聚焦到点击位置 |

### 工具栏

- **Interact**: 交互模式（默认）
- **Move Camera**: 移动相机视角
- **Select**: 选择显示对象
- **2D Pose Estimate**: 设置初始位姿
- **2D Nav Goal**: 设置导航目标

---

## 📍 手动配置RViz步骤

如果需要从头配置RViz（或配置文件不可用）：

### 步骤1：启动RViz
```bash
source ~/catkin_ws/devel/setup.bash
rviz
```

### 步骤2：设置固定坐标系
1. 在左侧 **Displays** 面板
2. 找到 **Global Options** → **Fixed Frame**
3. 选择或输入：`camera_init`

### 步骤3：添加网格
1. 点击左下角 **Add** 按钮
2. 选择 **By display type** → **rviz** → **Grid**
3. 配置：
   - Reference Frame: `camera_init`
   - Cell Size: `1`
   - Plane Cell Count: `100`

### 步骤4：添加TF坐标系
1. Add → **rviz** → **TF**
2. 配置：
   - Frame Timeout: `15`
   - Show Axes: ✅
   - Show Names: ✅

### 步骤5：添加地图点云（最重要）⭐

#### 5.1 添加FAST-LIO局部地图
1. Add → **rviz** → **PointCloud2**
2. 配置：
   - Topic: `/Laser_map`
   - Size (m): `0.05`
   - Color Transformer: `Intensity`
   - Use rainbow: ✅

#### 5.2 添加HDL全局地图（关键！）
1. Add → **rviz** → **PointCloud2**
2. 配置：
   - Topic: `/hdl_graph_slam/map_points`
   - Size (m): `0.05`
   - Color Transformer: `Intensity`
   - Use rainbow: ✅
   - **名称改为**: "HDL Global Map"

#### 5.3 添加实时配准点云
1. Add → **rviz** → **PointCloud2**
2. 配置：
   - Topic: `/cloud_registered`
   - Size (m): `0.03`
   - Color Transformer: `FlatColor`
   - Color: 红色 (255, 0, 0)

### 步骤6：添加轨迹路径
1. Add → **rviz** → **Path**
2. 配置：
   - Topic: `/path`
   - Color: 绿色
   - Line Width: `0.1`

### 步骤7：添加回环标记
1. Add → **rviz** → **Marker**
2. 配置：
   - Marker Topic: `/hdl_graph_slam/markers`

### 步骤8：保存配置
1. File → **Save Config As**
2. 保存到：`~/project_slam/my_slam_map.rviz`

---

## ✅ 地图验证检查清单

### 1. 系统运行检查

```bash
# 检查所有节点是否运行
source ~/catkin_ws/devel/setup.bash
rosnode list

# 应该看到：
# /laserMapping          - FAST-LIO节点
# /hdl_graph_slam_nodelet - 后端优化节点
# /livox_lidar_publisher  - Livox驱动
```

### 2. Topics数据检查

```bash
# 检查关键Topics是否发布
rostopic list | grep -E "cloud|map|odom"

# 检查Topics发布频率
rostopic hz /cloud_registered     # 应该 ~10 Hz
rostopic hz /Laser_map            # 应该 ~10 Hz
rostopic hz /hdl_graph_slam/map_points  # 0.1-1 Hz（稀疏）

# 查看单个消息（验证数据格式）
rostopic echo /hdl_graph_slam/map_points -n 1
```

### 3. 地图点云数量检查

```bash
# 查看地图topic中的点数
rostopic echo /hdl_graph_slam/map_points -n 1 | grep "width:"

# 示例输出：
# width: 245678  # 点云总数
```

### 4. 已保存地图文件检查

```bash
# 查看FAST-LIO保存的扫描
ls -lh ~/catkin_ws/src/FAST_LIO/PCD/*.pcd | tail -10

# 统计扫描总数
ls ~/catkin_ws/src/FAST_LIO/PCD/*.pcd | wc -l

# 查看最新扫描
pcl_viewer ~/catkin_ws/src/FAST_LIO/PCD/scans_latest.pcd  # 需要GUI
```

### 5. RViz可视化检查

在RViz中验证以下内容：

#### ✅ TF坐标系正确
- 应看到：`camera_init` → `body` 变换
- 坐标轴显示正常，无红色错误提示

#### ✅ FAST-LIO局部地图显示
- Topic: `/Laser_map`
- 应显示：当前雷达视野内的地图（滑动窗口）
- 颜色：彩虹色（根据高度或强度）
- 更新频率：实时（~10 Hz）

#### ✅ HDL全局地图显示（最重要）⭐
- Topic: `/hdl_graph_slam/map_points`
- 应显示：全局累积的优化地图
- 特点：
  - 包含所有历史关键帧
  - 经过回环优化
  - 更新较慢（关键帧触发时）
  - **这是最终的建图结果！**

#### ✅ 实时点云配准
- Topic: `/cloud_registered`
- 应显示：当前帧配准后的点云
- 红色高亮显示

#### ✅ 轨迹路径
- Topic: `/path`
- 应显示：机器人行走轨迹
- 连续的绿色线段

#### ✅ 回环闭合标记（如果有回环）
- Topic: `/hdl_graph_slam/markers`
- 应显示：绿色线段连接回环位置
- 只在检测到回环时出现

### 6. 地图质量评估

#### 6.1 视觉检查
- [ ] 墙壁是否平直？（无锯齿、重影）
- [ ] 地面是否平坦？（无明显波动）
- [ ] 物体形状是否清晰？（桌子、椅子轮廓）
- [ ] 全局是否一致？（没有明显的拼接缝隙）

#### 6.2 数值检查
```bash
# 查看关键帧数量
tail -f /tmp/hdl_graph_slam.log | grep "keyframe"

# 查看回环检测
tail -f /tmp/hdl_graph_slam.log | grep "loop"

# 查看优化误差
tail -f /tmp/hdl_graph_slam.log | grep "chi2"
```

---

## 🔍 常见问题排查

### 问题1：RViz中看不到点云

**检查步骤**:
```bash
# 1. 确认Topic是否发布
rostopic list | grep map_points

# 2. 查看Topic消息类型
rostopic info /hdl_graph_slam/map_points

# 3. 检查是否有数据
rostopic echo /hdl_graph_slam/map_points -n 1

# 4. 检查Fixed Frame设置
# 在RViz中确认Fixed Frame = camera_init
```

**可能原因**:
- ✗ hdl_graph_slam未启动 → 检查 `rosnode list`
- ✗ 还未生成关键帧 → 移动机器人 >1m
- ✗ Fixed Frame错误 → 改为 `camera_init`
- ✗ Topic名称错误 → 确认是 `/hdl_graph_slam/map_points`

### 问题2：地图显示但很稀疏

**原因分析**:
- hdl_graph_slam的地图是**关键帧地图**，不是实时地图
- 只在触发关键帧时添加点云
- 室内模式：移动 >1m 触发
- 室外模式：移动 >5m 触发

**解决方法**:
```bash
# 查看FAST-LIO局部地图（更密集）
# 在RViz中启用 /Laser_map

# 或者查看实时点云
# 在RViz中启用 /cloud_registered
```

### 问题3：地图有重影或偏移

**原因**:
- 里程计漂移
- 回环检测误匹配
- IMU-LiDAR外参不准确

**解决方法**:
```bash
# 1. 检查回环是否触发
tail -f /tmp/hdl_graph_slam.log | grep "loop"

# 2. 使用g2o_viewer检查pose graph
# （需要先保存地图）
./stop_full_slam.sh yes
LATEST_MAP=$(ls -td ~/project_slam/maps/*/ 2>/dev/null | head -1)
g2o_viewer "${LATEST_MAP}graph.g2o"

# 3. 调整参数（如需要）
vim ~/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch
```

### 问题4：TF树显示错误

**错误信息**:
```
No transform from [body] to [camera_init]
```

**检查TF**:
```bash
# 查看TF树
source ~/catkin_ws/devel/setup.bash
rosrun tf tf_echo camera_init body

# 应该看到：
# Translation: [x, y, z]
# Rotation: [x, y, z, w]
```

**如果没有TF**:
```bash
# 检查FAST-LIO是否发布TF
rostopic echo /tf -n 10 | grep frame_id

# 重启系统
./stop_full_slam.sh
./start_full_slam.sh indoor
```

### 问题5：RViz启动失败

**错误**: `Could not connect to display`

**解决方法**:
```bash
# 检查DISPLAY环境变量
echo $DISPLAY

# 如果使用VNC
export DISPLAY=:1

# 如果使用SSH X11转发
ssh -X -p 6411 jgc@82.157.121.38

# 如果使用远程桌面
# 在VNC viewer中启动RViz
```

---

## 📊 性能优化建议

### RViz显示优化

如果RViz运行卡顿：

```yaml
# 减少点云显示数量
点云 → Queue Size: 1
点云 → Decay Time: 0

# 降低点云渲染质量
点云 → Size (Pixels): 2  # 从3降低到2
点云 → Style: Points  # 使用Points而非Flat Squares

# 禁用不需要的显示
取消勾选：FAST-LIO Registered Cloud（实时点云）
只保留：HDL Global Map（全局地图）
```

### 系统资源监控

```bash
# 监控RViz资源占用
top -p $(pgrep rviz)

# 预期值：
# CPU: 30-50%（渲染时）
# MEM: 200-500MB

# 监控SLAM系统
./check_slam_status.sh
```

---

## 📁 相关文件位置

```
~/project_slam/
├── rviz_slam_map.rviz          # RViz配置文件 ⭐
├── start_full_slam.sh          # 启动脚本
├── check_slam_status.sh        # 状态检查脚本
└── check_map_generation.sh     # 地图生成检查脚本

~/catkin_ws/src/FAST_LIO/PCD/
├── scans_001.pcd               # FAST-LIO扫描文件
├── scans_002.pcd
└── ...

/tmp/
├── fast_lio.log                # FAST-LIO日志
├── hdl_graph_slam.log          # hdl后端日志
└── roscore.log                 # ROS Master日志
```

---

## 🎯 完整验证流程总结

### 步骤1：启动系统
```bash
cd ~/project_slam
./start_full_slam.sh indoor
```

### 步骤2：验证系统状态
```bash
./check_slam_status.sh
./check_map_generation.sh
```

### 步骤3：启动RViz
```bash
source ~/catkin_ws/devel/setup.bash
rviz -d ~/project_slam/rviz_slam_map.rviz
```

### 步骤4：在RViz中验证
- ✅ 查看 "HDL Global Map" 是否显示
- ✅ 查看 "FAST-LIO Local Map" 实时更新
- ✅ 查看轨迹路径是否正常
- ✅ 移动机器人，观察地图累积

### 步骤5：地图质量检查
- ✅ 墙壁平直
- ✅ 地面平坦
- ✅ 物体清晰
- ✅ 无重影

### 步骤6：保存地图
```bash
# 停止并保存
./stop_full_slam.sh yes

# 查看保存的地图
ls -lh ~/project_slam/maps/*/
```

---

## 📞 获取帮助

### 检查日志
```bash
# FAST-LIO日志
tail -f /tmp/fast_lio.log

# hdl_graph_slam日志
tail -f /tmp/hdl_graph_slam.log

# ROS日志
tail -f ~/.ros/log/latest/roslaunch-*.log
```

### 相关文档
- `~/project_slam/SCRIPTS_USAGE_GUIDE.md` - 脚本使用指南
- `~/project_slam/Guide.md` - 完整文档导航
- `~/PROJECT_STATUS_AND_NEXT_STEPS.md` - 项目状态

### 命令速查
```bash
# 系统控制
./start_full_slam.sh indoor    # 启动（室内）
./check_slam_status.sh         # 检查状态
./stop_full_slam.sh yes        # 停止并保存

# RViz启动
rviz -d ~/project_slam/rviz_slam_map.rviz

# Topics检查
rostopic list                  # 列出所有topics
rostopic hz /hdl_graph_slam/map_points  # 检查频率
rostopic echo /odom_hdl -n 1   # 查看位姿
```

---

**文档版本**: 1.0
**最后更新**: 2025-10-16
**作者**: Claude Code
**状态**: ✅ 已验证
