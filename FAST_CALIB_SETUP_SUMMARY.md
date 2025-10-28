# FAST-Calib标定系统配置完成报告

**日期**: 2025-10-27
**状态**: ✓ 配置完成，准备开始标定
**硬件**: Hikvision MV-CU013-A0UC (USB 3.0) + Livox Avia LiDAR

---

## 已完成工作

### 1. FAST-Calib工具安装 ✓

**安装位置**: `/home/jgc/catkin_ws/src/FAST-Calib`

**构建修复**:
- 问题: libusb链接错误 (`undefined reference to libusb_set_option`)
- 解决: 在CMakeLists.txt中添加 `usb-1.0` 库链接
- 结果: 编译成功，生成两个可执行文件:
  - `fast_calib` (629KB) - 单场景标定
  - `multi_fast_calib` (420KB) - 多场景标定

**验证**:
```bash
$ rospack find fast_calib
/home/jgc/catkin_ws/src/FAST-Calib

$ ls -lh /home/jgc/catkin_ws/devel/lib/fast_calib/
-rwxrwxr-x 1 jgc jgc 629K fast_calib
-rwxrwxr-x 1 jgc jgc 420K multi_fast_calib
```

---

### 2. 配置文件创建 ✓

**主配置文件**: `/home/jgc/project_slam/config/fast_calib_camera1.yaml`

**内容概要**:
- 相机内参: 占位符值 (需要完成相机内参标定后更新)
- 标定板参数: 基于FAST-Calib示例的默认值 (需要根据实际标定板测量后更新)
- ROS话题配置:
  - LiDAR: `/livox/lidar`
  - Camera: `/hikrobot_camera/rgb`
- 距离过滤器: 3-5米标定距离 (可调整)
- 输出路径: `/home/jgc/project_slam/calib_results/camera1`

**需要用户完成的配置更新**:
1. 相机内参标定后，填入fx, fy, cx, cy, k1, k2, p1, p2
2. 测量标定板尺寸后，更新marker_size, circle_radius等参数

---

### 3. 文档系统建立 ✓

创建了三份核心文档:

#### 3.1 详细工作流程 (FAST_CALIB_WORKFLOW.md)
- 5个阶段完整流程:
  1. 相机内参标定 (使用ROS camera_calibration)
  2. 标定板参数验证
  3. FAST-Calib外参标定 (单/多场景)
  4. 标定结果验证
  5. 标定结果集成到ROS系统
- 包含常见问题排查
- 批量标定14台相机的方案

#### 3.2 快速检查清单 (FAST_CALIB_CHECKLIST.md)
- 5个步骤的快速操作指南
- 每个步骤的预期耗时
- 关键命令速查表
- 故障排查速查

#### 3.3 USB相机配置指南 (CAMERA_USB_GUIDE.md)
- USB vs GigE相机对比
- MVS配置流程 (已完成)
- hikrobot_camera ROS驱动使用

---

### 4. 目录结构准备 ✓

已创建标定相关目录:

```
/home/jgc/
├── calib_data/                    # 标定数据存储
│   └── (准备存放rosbag和图像)
│
├── project_slam/
│   ├── config/
│   │   └── fast_calib_camera1.yaml    # 主配置文件
│   │
│   ├── calib_results/
│   │   └── camera1/                   # 标定结果输出
│   │       └── (将包含extrinsic.txt, result_img.jpg等)
│   │
│   ├── FAST_CALIB_WORKFLOW.md         # 详细流程
│   ├── FAST_CALIB_CHECKLIST.md        # 快速清单
│   └── CAMERA_USB_GUIDE.md            # USB相机指南
│
└── catkin_ws/
    └── src/
        ├── FAST-Calib/                # 标定工具
        └── hikrobot_camera/           # 相机驱动
```

---

### 5. 硬件架构更新 ✓

**重要发现**: 实际使用USB相机而非原计划的GigE网络相机

**影响**:
- ✓ 简化: 无需配置VLAN 301网络
- ✓ 性能: 更高帧率 (10 FPS vs 5 FPS)
- ✓ 易用: 即插即用，无需IP配置
- ✗ 限制: 连接距离≤5米
- ✗ 限制: 每个USB 3.0控制器建议2-3个相机

**批量部署考量** (14台相机):
- 需要7-14个USB 3.0控制器
- 建议方案:
  - 方案A: 多台服务器分布式部署
  - 方案B: PCIe USB 3.0扩展卡

---

## 下一步操作 (按顺序执行)

### 步骤1: 相机内参标定 ⏱️ 15-20分钟

**目标**: 获取相机的fx, fy, cx, cy, k1, k2, p1, p2参数

**操作**:
```bash
# 1. 准备棋盘格标定板 (8×6，方格边长30-50mm)

# 2. 启动系统
roscore &
rosrun hikrobot_camera hikrobot_camera &

# 3. 启动标定工具
rosrun camera_calibration cameracalibrator.py \
  --size 8x6 --square 0.030 \
  image:=/hikrobot_camera/rgb camera:=/hikrobot_camera

# 4. 移动标定板采集数据 → CALIBRATE → SAVE → COMMIT

# 5. 提取结果
cd /tmp
tar -xzf calibrationdata.tar.gz
cat ost.yaml  # 查看内参
```

**输出**: 更新 `/home/jgc/project_slam/config/fast_calib_camera1.yaml` 中的内参

---

### 步骤2: 测量标定板尺寸 ⏱️ 5分钟

**工具**: 卷尺

**测量项**:
1. ArUco marker边长 → `marker_size`
2. 水平marker中心距离的一半 → `delta_width_qr_center`
3. 垂直marker中心距离的一半 → `delta_height_qr_center`
4. 圆孔半径 → `circle_radius`
5. 水平圆孔中心距离 → `delta_width_circles`
6. 垂直圆孔中心距离 → `delta_height_circles`

**验证**: 标定板满足要求:
- 4个ArUco markers (字典: 6×6, ID: 1-4)
- 4个圆孔 (清晰，供LiDAR检测)

**输出**: 更新 `fast_calib_camera1.yaml` 中的标定板参数

---

### 步骤3: 录制标定数据 ⏱️ 5分钟

**准备**:
- 放置标定板在传感器前方3-5米
- 确保光照充足且均匀

**操作**:
```bash
# 1. 启动完整系统
/home/jgc/project_slam/start_fast_lio_sam.sh indoor

# 2. 启动相机
rosrun hikrobot_camera hikrobot_camera &

# 3. 验证数据流
rostopic hz /livox/lidar
rostopic hz /hikrobot_camera/rgb

# 4. 可视化确认 (可选)
rviz  # 查看点云能否看到标定板
rqt_image_view /hikrobot_camera/rgb  # 查看相机能否看到markers

# 5. 录制数据
cd /home/jgc/calib_data
rosbag record -O camera1_calib.bag \
  /livox/lidar /hikrobot_camera/rgb /livox/imu \
  --duration=15

# 6. 保存一帧参考图像
rqt_image_view /hikrobot_camera/rgb
# 右键 -> Save As -> camera1_calib.jpg
```

**输出**:
- `/home/jgc/calib_data/camera1_calib.bag`
- `/home/jgc/calib_data/camera1_calib.jpg`

---

### 步骤4: 运行FAST-Calib标定 ⏱️ 1分钟

**操作**:
```bash
# 方法1: 使用rosbag (推荐)
rosrun fast_calib fast_calib \
  /home/jgc/project_slam/config/fast_calib_camera1.yaml

# 方法2: 实时标定 (如果传感器仍在运行)
roslaunch fast_calib calib.launch \
  config_file:=/home/jgc/project_slam/config/fast_calib_camera1.yaml
```

**预期终端输出**:
```
[FAST-Calib] Loading configuration...
[FAST-Calib] Detecting ArUco markers...
[FAST-Calib] Found 4 markers: IDs [1, 2, 3, 4]
[FAST-Calib] Detecting LiDAR circles...
[FAST-Calib] Found 4 circles
[FAST-Calib] Optimizing extrinsic parameters...
[FAST-Calib] Iteration 1: error = X.XX mm
[FAST-Calib] Calibration completed!
[FAST-Calib] Average error: X.XX mm
[FAST-Calib] Max error: X.XX mm
[FAST-Calib] Results saved to: /home/jgc/project_slam/calib_results/camera1/
```

**输出文件** (在 `/home/jgc/project_slam/calib_results/camera1/`):
- `extrinsic.txt` - 4×4外参变换矩阵
- `result_img.jpg` - 可视化结果 (点云投影到图像)
- `calib_result.yaml` - ROS格式标定结果
- `lidar_corners.txt` - 检测到的圆孔3D坐标
- `image_corners.txt` - 检测到的marker 2D坐标

---

### 步骤5: 验证标定精度 ⏱️ 5分钟

**检查项**:

1. **查看外参矩阵**:
```bash
cat /home/jgc/project_slam/calib_results/camera1/extrinsic.txt
```

2. **视觉检查**:
```bash
eog /home/jgc/project_slam/calib_results/camera1/result_img.jpg
```
   - 点云应准确投影到标定板平面
   - 圆孔区域点云应与图像对齐
   - 偏差应<10像素

3. **定量检查**:
```bash
cat /home/jgc/project_slam/calib_results/camera1/*.log | grep -i error
```
   - 目标: 平均误差 <6.5mm
   - 目标: 最大误差 <10mm

**质量判断**:
- ✓ 合格: 误差<6.5mm，视觉对齐良好 → 继续下一步
- ✗ 不合格: 误差>10mm → 检查问题原因:
  - 相机内参不准确 → 重新标定内参
  - 标定板尺寸测量错误 → 重新测量
  - 数据质量差 → 重新采集数据
  - 单场景不够鲁棒 → 尝试多场景标定

---

## 常见问题快速排查

### Q1: 检测不到ArUco markers

**症状**:
```
[FAST-Calib] Detecting ArUco markers...
[FAST-Calib] Found 0 markers
[ERROR] Failed to detect markers
```

**检查**:
```bash
# 测试marker检测
rosrun aruco_ros single \
  camera:=/hikrobot_camera/rgb \
  image:=/hikrobot_camera/rgb \
  marker_size:=0.20 marker_id:=1
```

**原因与解决**:
- 光照问题 → 调整照明，避免反光
- 图像模糊 → 调整相机焦距 (通过MVS GUI)
- Marker ID不对 → 确认使用ID 1-4，字典6×6
- 内参错误 → 检查配置文件中的内参值

---

### Q2: 检测不到LiDAR圆孔

**症状**:
```
[FAST-Calib] Detecting LiDAR circles...
[FAST-Calib] Found 0 circles
[ERROR] Failed to detect circles
```

**检查**:
```bash
# 在RViz中查看原始点云
rviz
# Add -> PointCloud2 -> Topic: /livox/lidar
# 查看是否能看到标定板上的圆孔
```

**原因与解决**:
- 距离不对 → 调整标定板到3-5米
- 点云太稀疏 → 检查LiDAR工作状态，确认FAST-LIO正常运行
- 标定板材质 → 使用高反射率材料 (白色/反光贴纸)
- 圆孔太小 → 确认圆孔半径≥100mm
- 配置参数 → 调整distance filter范围

---

### Q3: 标定精度不够

**症状**: 平均误差>10mm或result_img.jpg中明显偏差

**诊断步骤**:
1. 检查相机内参是否准确 (重投影误差应<0.5像素)
2. 检查标定板尺寸测量是否精确 (误差应<5mm)
3. 检查数据采集质量 (传感器是否静止，标定板是否平整)

**解决方案**:
- 重新进行相机内参标定，采集更多数据
- 精确测量标定板尺寸，使用高精度工具
- 采用**多场景标定** (3-5个不同位置/角度):
```bash
# 在不同位置录制多个场景
rosbag record -O scene1.bag /livox/lidar /hikrobot_camera/rgb --duration=15
# 移动标定板到不同位置
rosbag record -O scene2.bag /livox/lidar /hikrobot_camera/rgb --duration=15
rosbag record -O scene3.bag /livox/lidar /hikrobot_camera/rgb --duration=15

# 为每个场景创建配置文件或运行多场景标定
rosrun fast_calib multi_fast_calib config_scene1.yaml config_scene2.yaml config_scene3.yaml
```

---

### Q4: ROS话题没有数据

**症状**: `rostopic hz` 显示无数据

**检查清单**:
```bash
# 1. ROS Master运行?
ps aux | grep roscore

# 2. PTP同步正常? (Livox需要)
systemctl status ptp4l
cat /tmp/ptp4l.log | tail -20

# 3. Livox驱动运行?
ps aux | grep livox
rostopic list | grep livox

# 4. 相机驱动运行?
ps aux | grep hikrobot
rostopic list | grep hikrobot

# 5. USB相机连接?
lsusb | grep 2bdf
```

**解决**: 使用系统启动脚本按正确顺序启动:
```bash
/home/jgc/project_slam/start_fast_lio_sam.sh indoor
```

---

## 后续工作规划

完成Camera #1标定后，需要继续:

### 1. 集成标定结果 (1小时)
- 更新 `camera_1.yaml` 添加外参和内参
- 创建TF发布器脚本: `publish_camera1_tf.sh`
- 验证TF树正确性: `rosrun tf view_frames`

### 2. 开发点云上色节点 (2-3天)
- 创建ROS节点订阅点云和图像
- 使用标定结果投影RGB到点云
- 发布彩色点云: `/colored_pointcloud`
- 参考: `CAMERA_DAY2_GUIDE.md`

### 3. 批量部署14台相机 (3-5天)
- 硬件安装: USB 3.0连接，考虑PCIe扩展卡
- 批量标定: 使用 `scripts/batch_calibrate.sh`
- 配置管理: `camera_1.yaml` ~ `camera_14.yaml`

### 4. 彩色地图生成系统 (2-3天)
- 集成14路彩色点云到FAST-LIO-SAM
- 生成彩色全局地图
- 导出为potree格式

### 5. Web可视化部署 (1天)
- 部署Potree Web查看器
- 实时3D彩色地图浏览
- 多相机视图切换

---

## 关键文件速查

### 配置文件
- **FAST-Calib配置**: `/home/jgc/project_slam/config/fast_calib_camera1.yaml`
- **相机驱动配置**: `/home/jgc/catkin_ws/src/hikrobot_camera/config/camera_1.yaml`
- **Livox配置**: `~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json`
- **FAST-LIO配置**: `~/catkin_ws/src/FAST_LIO/config/avia.yaml`

### 文档
- **详细工作流程**: `/home/jgc/project_slam/FAST_CALIB_WORKFLOW.md`
- **快速检查清单**: `/home/jgc/project_slam/FAST_CALIB_CHECKLIST.md`
- **USB相机指南**: `/home/jgc/project_slam/CAMERA_USB_GUIDE.md`
- **本报告**: `/home/jgc/project_slam/FAST_CALIB_SETUP_SUMMARY.md`

### 数据目录
- **标定数据**: `/home/jgc/calib_data/`
- **标定结果**: `/home/jgc/project_slam/calib_results/camera1/`

### 可执行文件
- **FAST-Calib**: `rosrun fast_calib fast_calib <config_file>`
- **多场景标定**: `rosrun fast_calib multi_fast_calib <config1> <config2> ...`
- **相机驱动**: `rosrun hikrobot_camera hikrobot_camera`
- **相机内参标定**: `rosrun camera_calibration cameracalibrator.py --size 8x6 --square 0.030 image:=/hikrobot_camera/rgb`

---

## 快速启动命令

```bash
# === 相机内参标定 ===
roscore &
rosrun hikrobot_camera hikrobot_camera &
rosrun camera_calibration cameracalibrator.py \
  --size 8x6 --square 0.030 \
  image:=/hikrobot_camera/rgb camera:=/hikrobot_camera

# === 录制标定数据 ===
/home/jgc/project_slam/start_fast_lio_sam.sh indoor
rosrun hikrobot_camera hikrobot_camera &
cd /home/jgc/calib_data
rosbag record -O camera1_calib.bag \
  /livox/lidar /hikrobot_camera/rgb /livox/imu --duration=15

# === 运行FAST-Calib ===
rosrun fast_calib fast_calib \
  /home/jgc/project_slam/config/fast_calib_camera1.yaml

# === 验证结果 ===
cd /home/jgc/project_slam/calib_results/camera1/
cat extrinsic.txt
eog result_img.jpg
cat *.log | grep -i error
```

---

## 支持与参考

- **FAST-Calib GitHub**: https://github.com/hku-mars/FAST-Calib
- **FAST-Calib论文**: ICRA 2021 - "FAST-Calib: Fast and accurate LiDAR-Camera calibration"
- **ROS camera_calibration**: http://wiki.ros.org/camera_calibration
- **ArUco标定板生成器**: http://chev.me/arucogen/

---

**状态**: ✓ 系统已准备就绪，可开始相机内参标定

**下一步**: 阅读 `FAST_CALIB_CHECKLIST.md` 并执行步骤1（相机内参标定）
