# FAST-Calib 标定工作流程

## 概览

本文档记录使用FAST-Calib工具完成Livox Avia LiDAR与海康USB相机外参标定的完整流程。

**硬件配置**:
- LiDAR: Livox Avia (VLAN 201: 192.168.2.108)
- Camera: Hikvision MV-CU013-A0UC (USB 3.0, 1280×1024)
- 标定板: ArUco markers + 圆孔标定板

**FAST-Calib优势**:
- 处理速度快 (<1秒)
- 标定精度高 (<6.5mm)
- 支持单场景和多场景标定
- 适用于各类LiDAR (Livox, Velodyne, Ouster等)

---

## 阶段1: 相机内参标定

### 1.1 准备棋盘格标定板

FAST-Calib使用ROS camera_calibration包进行相机内参标定。

**标定板要求**:
- 推荐尺寸: 8×6或9×7棋盘格
- 方格边长: 建议30-50mm (根据标定距离)
- 打印质量: 高精度打印，平整无变形

### 1.2 启动相机节点

```bash
# Terminal 1: ROS Master
roscore

# Terminal 2: 启动海康相机驱动
source /home/jgc/catkin_ws/devel/setup.bash
rosrun hikrobot_camera hikrobot_camera

# Terminal 3: 验证图像话题
rostopic list | grep image
rostopic hz /hikrobot_camera/rgb
```

### 1.3 运行相机标定

```bash
# 启动标定工具
rosrun camera_calibration cameracalibrator.py \
  --size 8x6 \
  --square 0.030 \
  image:=/hikrobot_camera/rgb \
  camera:=/hikrobot_camera

# 参数说明:
# --size: 棋盘格内角点数量 (列×行)
# --square: 方格边长 (单位:米)
```

### 1.4 采集标定数据

按照标定工具界面提示:
1. **X**: 左右移动标定板
2. **Y**: 上下移动标定板
3. **Size**: 前后移动标定板改变大小
4. **Skew**: 倾斜标定板

当所有进度条变绿后:
- 点击 **CALIBRATE** 开始计算
- 点击 **SAVE** 保存结果到 `/tmp/calibrationdata.tar.gz`
- 点击 **COMMIT** 保存到相机配置

### 1.5 提取内参参数

```bash
# 解压标定结果
cd /tmp
tar -xzf calibrationdata.tar.gz

# 查看内参
cat ost.yaml
```

**示例输出**:
```yaml
image_width: 1280
image_height: 1024
camera_matrix:
  data: [fx, 0.0, cx, 0.0, fy, cy, 0.0, 0.0, 1.0]
distortion_coefficients:
  data: [k1, k2, p1, p2, k3]
```

### 1.6 更新FAST-Calib配置

将提取的内参更新到 `/home/jgc/project_slam/config/fast_calib_camera1.yaml`:

```yaml
fx: <从camera_matrix提取>
fy: <从camera_matrix提取>
cx: <从camera_matrix提取>
cy: <从camera_matrix提取>
k1: <从distortion_coefficients提取>
k2: <从distortion_coefficients提取>
p1: <从distortion_coefficients提取>
p2: <从distortion_coefficients提取>
```

---

## 阶段2: 验证标定板参数

### 2.1 测量实际标定板尺寸

使用卷尺精确测量标定板:

1. **ArUco Marker尺寸**:
   - marker_size: 单个marker的边长 (米)

2. **Marker布局** (4个marker呈矩形排列):
   - delta_width_qr_center: 水平方向相邻两个marker中心距离的一半
   - delta_height_qr_center: 垂直方向相邻两个marker中心距离的一半

3. **圆孔参数**:
   - circle_radius: 圆孔半径 (米)
   - delta_width_circles: 水平方向圆孔中心距离
   - delta_height_circles: 垂直方向圆孔中心距离

### 2.2 更新配置文件

编辑 `/home/jgc/project_slam/config/fast_calib_camera1.yaml`:

```yaml
# 根据实际测量值更新
marker_size: 0.20           # 实测值
delta_width_qr_center: 0.55  # 实测值
delta_height_qr_center: 0.35 # 实测值
circle_radius: 0.12         # 实测值
delta_width_circles: 0.5    # 实测值
delta_height_circles: 0.4   # 实测值
```

### 2.3 验证ArUco Marker配置

确保标定板使用的ArUco字典与FAST-Calib一致:
- **字典**: 6×6 (DICT_6X6_250)
- **Marker ID**: 1, 2, 3, 4
- **打印质量**: 高对比度，无模糊

---

## 阶段3: FAST-Calib外参标定

### 3.1 准备硬件环境

1. **启动PTP时间同步** (如果尚未启动):
```bash
/home/jgc/project_slam/start_ptp.sh
```

2. **放置标定板**:
   - 距离传感器: 3-5米
   - 角度: 尽量正对传感器
   - 光照: 充足且均匀，避免强烈反光
   - 背景: 简洁，避免干扰

3. **验证传感器视野**:
   - LiDAR能扫描到圆孔 (使用RViz查看点云)
   - 相机能清晰拍摄到4个marker (使用rqt_image_view查看)

### 3.2 方法A: 实时标定 (推荐用于快速测试)

```bash
# Terminal 1: ROS Master
roscore

# Terminal 2: 启动Livox驱动
source /home/jgc/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_rviz.launch

# Terminal 3: 启动海康相机驱动
rosrun hikrobot_camera hikrobot_camera

# Terminal 4: 启动FAST-Calib
roslaunch fast_calib calib.launch \
  config_file:=/home/jgc/project_slam/config/fast_calib_camera1.yaml
```

**操作步骤**:
1. 在RViz中确认点云能看到标定板
2. 使用rqt_image_view确认相机能看到4个marker
3. FAST-Calib会自动检测并输出标定结果
4. 结果保存在 `/home/jgc/project_slam/calib_results/camera1/`

### 3.3 方法B: Rosbag录制标定 (推荐用于正式标定)

**优势**:
- 可重复标定和调试
- 数据可归档
- 支持多场景标定

**步骤1: 录制数据**
```bash
# Terminal 1-3: 启动传感器 (同方法A)

# Terminal 4: 录制rosbag
cd /home/jgc/calib_data
rosbag record -O camera1_calib.bag \
  /livox/lidar \
  /hikrobot_camera/rgb \
  /livox/imu

# 录制时长: 10-20秒足够
# 按Ctrl+C停止录制
```

**步骤2: 保存参考图像**
```bash
# 从rosbag提取一帧图像
rosrun image_view extract_images \
  _sec_per_frame:=0.1 \
  image:=/hikrobot_camera/rgb \
  _image_transport:=compressed

# 或使用rqt_image_view手动保存
rqt_image_view /hikrobot_camera/rgb
# 右键 -> Save As -> camera1_calib.jpg
```

**步骤3: 更新配置文件**
```yaml
# 编辑 fast_calib_camera1.yaml
bag_path: "/home/jgc/calib_data/camera1_calib.bag"
image_path: "/home/jgc/calib_data/camera1_calib.jpg"
```

**步骤4: 运行标定**
```bash
# 单场景标定
roslaunch fast_calib calib_rosbag.launch \
  config_file:=/home/jgc/project_slam/config/fast_calib_camera1.yaml

# 或使用节点形式
rosrun fast_calib fast_calib \
  /home/jgc/project_slam/config/fast_calib_camera1.yaml
```

### 3.4 多场景标定 (可选，提升精度)

**何时使用**: 标定结果精度不满足要求时 (<6.5mm)

**步骤**:
1. 在不同位置放置标定板 (3-5个场景)
2. 录制多个rosbag: `scene1.bag`, `scene2.bag`, `scene3.bag`
3. 提取对应的图像
4. 为每个场景创建配置文件或使用多场景配置
5. 运行多场景标定:

```bash
rosrun fast_calib multi_fast_calib \
  /home/jgc/project_slam/config/fast_calib_camera1_scene1.yaml \
  /home/jgc/project_slam/config/fast_calib_camera1_scene2.yaml \
  /home/jgc/project_slam/config/fast_calib_camera1_scene3.yaml
```

---

## 阶段4: 验证标定结果

### 4.1 检查输出文件

```bash
cd /home/jgc/project_slam/calib_results/camera1/

# 标定结果文件:
# - extrinsic.txt        # 外参矩阵 (4×4 变换矩阵)
# - result_img.jpg       # 可视化结果 (点云投影到图像)
# - lidar_corners.txt    # LiDAR检测到的圆孔3D坐标
# - image_corners.txt    # 相机检测到的marker 2D坐标
# - calib_result.yaml    # ROS格式的标定结果
```

### 4.2 查看外参矩阵

```bash
cat extrinsic.txt
```

**格式**: 4×4齐次变换矩阵 (LiDAR → Camera)
```
R11 R12 R13 tx
R21 R22 R23 ty
R31 R32 R33 tz
0   0   0   1
```

### 4.3 视觉验证

打开 `result_img.jpg`:
- 点云应该准确投影到标定板平面
- 圆孔区域的点云应该与图像对齐
- 如果偏差明显 (>10像素)，需要重新标定

### 4.4 定量评估

```bash
# 查看重投影误差 (如果有)
grep -i error /home/jgc/project_slam/calib_results/camera1/*.log

# FAST-Calib精度指标:
# - 平均误差 <6.5mm
# - 最大误差 <10mm
```

### 4.5 实时可视化测试 (推荐)

```bash
# 编写简单的点云投影节点测试外参
# 使用标定结果将实时点云投影到相机图像上
# 观察动态场景中的对齐情况
```

---

## 阶段5: 集成标定结果

### 5.1 转换为ROS格式

FAST-Calib输出的 `calib_result.yaml` 可直接用于ROS:

```yaml
# 外参: LiDAR -> Camera
transform:
  translation:
    x: tx
    y: ty
    z: tz
  rotation:
    x: qx
    y: qy
    z: qz
    w: qw
```

### 5.2 更新相机配置

编辑 `/home/jgc/catkin_ws/src/hikrobot_camera/config/camera_1.yaml`:

```yaml
# 添加标定后的外参
extrinsic:
  translation: [tx, ty, tz]
  rotation: [qx, qy, qz, qw]

# 添加标定后的内参
intrinsic:
  fx: <值>
  fy: <值>
  cx: <值>
  cy: <值>
  k1: <值>
  k2: <值>
  p1: <值>
  p2: <值>
```

### 5.3 发布TF变换

创建静态TF发布器 `/home/jgc/project_slam/scripts/publish_camera1_tf.sh`:

```bash
#!/bin/bash
# 发布 livox_frame -> camera1_frame 的TF变换

source /home/jgc/catkin_ws/devel/setup.bash

rosrun tf static_transform_publisher \
  tx ty tz qx qy qz qw \
  livox_frame camera1_optical_frame 100
```

---

## 常见问题排查

### 问题1: ArUco Marker检测失败

**症状**: FAST-Calib报告无法检测到marker

**原因**:
- 光照不足或过强
- Marker打印质量差或损坏
- 相机焦距不对，图像模糊
- Marker ID不匹配

**解决**:
```bash
# 测试marker检测
rosrun aruco_ros single camera:=/hikrobot_camera/rgb \
  image:=/hikrobot_camera/rgb \
  marker_size:=0.20 \
  marker_id:=1

# 在RViz中查看检测结果
```

### 问题2: LiDAR圆孔检测失败

**症状**: FAST-Calib报告无法检测到圆孔点云

**原因**:
- 距离太近或太远 (建议3-5米)
- 标定板材质反射率低
- 圆孔尺寸与配置不匹配
- 点云密度不足

**解决**:
```bash
# 在RViz中查看点云
rosrun rviz rviz

# 调整距离过滤器
# 编辑 fast_calib_camera1.yaml:
x_min: 2.5  # 根据实际距离调整
x_max: 6.0
```

### 问题3: 标定精度不够

**症状**: 重投影误差 >10mm 或视觉对齐差

**原因**:
- 相机内参不准确
- 标定板测量误差
- 数据采集质量差
- 单场景标定不够鲁棒

**解决**:
1. 重新进行相机内参标定 (采集更多数据)
2. 精确测量标定板尺寸
3. 采用多场景标定
4. 确保标定时传感器静止

### 问题4: ROS话题不匹配

**症状**: FAST-Calib启动后无数据输入

**解决**:
```bash
# 检查实际话题名称
rostopic list

# 更新配置文件中的话题名称
# fast_calib_camera1.yaml:
lidar_topic: "/livox/lidar"  # 确保与实际一致
image_topic: "/hikrobot_camera/rgb"
```

---

## 批量标定 (14台相机)

### 准备工作

1. **硬件连接**:
   - USB相机需要独立的USB 3.0控制器 (每个控制器建议2-3个相机)
   - 考虑使用PCIe USB扩展卡或多台服务器

2. **配置文件准备**:
```bash
# 为每台相机创建配置文件
for i in {1..14}; do
  cp /home/jgc/project_slam/config/fast_calib_camera1.yaml \
     /home/jgc/project_slam/config/fast_calib_camera${i}.yaml

  # 更新相应的话题名称和输出路径
  sed -i "s/camera1/camera${i}/g" \
    /home/jgc/project_slam/config/fast_calib_camera${i}.yaml
done
```

3. **标定策略**:
   - 逐台标定 (耗时长，精度高)
   - 并行标定 (需要多个标定板和操作人员)

### 自动化脚本

创建 `/home/jgc/project_slam/scripts/batch_calibrate.sh`:

```bash
#!/bin/bash
# 批量标定14台相机

for i in {1..14}; do
  echo "正在标定 Camera #$i ..."

  # 启动相机
  rosrun hikrobot_camera hikrobot_camera __name:=camera_${i} &
  CAMERA_PID=$!
  sleep 3

  # 录制数据
  rosbag record -O /home/jgc/calib_data/camera${i}_calib.bag \
    /livox/lidar \
    /hikrobot_camera_${i}/rgb \
    --duration=15

  # 运行标定
  rosrun fast_calib fast_calib \
    /home/jgc/project_slam/config/fast_calib_camera${i}.yaml

  # 停止相机
  kill $CAMERA_PID

  echo "Camera #$i 标定完成!"
  echo "按Enter继续下一台相机..."
  read
done

echo "所有相机标定完成!"
```

---

## 参考资料

- **FAST-Calib项目**: https://github.com/hku-mars/FAST-Calib
- **FAST-Calib论文**: ICRA 2021
- **ROS camera_calibration**: http://wiki.ros.org/camera_calibration
- **ArUco标定板生成**: http://chev.me/arucogen/

---

## 下一步工作

完成标定后，可以继续:

1. **开发点云上色节点**: 使用标定结果将RGB信息投影到点云
2. **集成到FAST-LIO系统**: 在SLAM过程中实时上色
3. **生成彩色地图**: 保存带RGB信息的点云地图
4. **部署Web可视化**: 使用Potree查看彩色地图

详见: `/home/jgc/project_slam/CAMERA_DAY2_GUIDE.md` (彩色点云生成部分)
