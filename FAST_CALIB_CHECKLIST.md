# FAST-Calib标定快速检查清单

## 当前状态 ✓

- [x] FAST-Calib工具已安装 (`/home/jgc/catkin_ws/src/FAST-Calib`)
- [x] 配置文件已创建 (`/home/jgc/project_slam/config/fast_calib_camera1.yaml`)
- [x] 详细工作流程文档已完成 (`FAST_CALIB_WORKFLOW.md`)
- [x] 海康USB相机 (MV-CU013-A0UC) 已连接
- [x] MVS GUI已配置
- [x] 标定板已准备好

---

## 立即执行 (按顺序)

### ☐ 步骤1: 相机内参标定

**耗时**: 约15-20分钟

**操作**:
```bash
# 1. 准备8×6棋盘格标定板 (方格边长30-50mm)

# 2. 启动相机
roscore &
sleep 2
rosrun hikrobot_camera hikrobot_camera &

# 3. 启动标定工具
rosrun camera_calibration cameracalibrator.py \
  --size 8x6 \
  --square 0.030 \
  image:=/hikrobot_camera/rgb \
  camera:=/hikrobot_camera

# 4. 移动标定板直到所有进度条变绿
#    - X: 左右移动
#    - Y: 上下移动
#    - Size: 前后移动
#    - Skew: 倾斜

# 5. 点击CALIBRATE -> SAVE -> COMMIT

# 6. 提取结果
cd /tmp
tar -xzf calibrationdata.tar.gz
cat ost.yaml  # 查看内参
```

**更新配置**: 将内参填入 `/home/jgc/project_slam/config/fast_calib_camera1.yaml`

---

### ☐ 步骤2: 测量标定板尺寸

**耗时**: 5分钟

**测量项目**:
- [ ] ArUco marker边长 (米) → marker_size
- [ ] 水平marker中心距离的一半 (米) → delta_width_qr_center
- [ ] 垂直marker中心距离的一半 (米) → delta_height_qr_center
- [ ] 圆孔半径 (米) → circle_radius
- [ ] 水平圆孔中心距离 (米) → delta_width_circles
- [ ] 垂直圆孔中心距离 (米) → delta_height_circles

**验证要求**:
- [ ] 4个ArUco markers (字典: 6×6, ID: 1-4)
- [ ] 4个圆孔 (清晰可见，供LiDAR检测)
- [ ] 标定板平整无变形

**更新配置**: 将测量值填入 `fast_calib_camera1.yaml`

---

### ☐ 步骤3: 录制标定数据

**耗时**: 5分钟

**操作**:
```bash
# 1. 放置标定板 (距离传感器3-5米)

# 2. 启动系统
/home/jgc/project_slam/start_fast_lio_sam.sh indoor

# 3. 启动相机
rosrun hikrobot_camera hikrobot_camera &

# 4. 验证数据流
rostopic hz /livox/lidar        # 应有10Hz
rostopic hz /hikrobot_camera/rgb  # 应有10Hz

# 5. 在RViz中确认:
#    - 点云能看到标定板
#    - 使用rqt_image_view确认相机能看到4个marker

# 6. 录制数据 (15秒)
cd /home/jgc/calib_data
rosbag record -O camera1_calib.bag \
  /livox/lidar \
  /hikrobot_camera/rgb \
  /livox/imu \
  --duration=15

# 7. 保存参考图像
rosrun image_view image_saver image:=/hikrobot_camera/rgb
# 或 rqt_image_view -> 右键 -> Save As
```

---

### ☐ 步骤4: 运行FAST-Calib标定

**耗时**: 1分钟

**操作**:
```bash
# 方法A: 使用rosbag
rosrun fast_calib fast_calib \
  /home/jgc/project_slam/config/fast_calib_camera1.yaml

# 方法B: 实时标定 (如果数据流仍在运行)
roslaunch fast_calib calib.launch \
  config_file:=/home/jgc/project_slam/config/fast_calib_camera1.yaml
```

**预期输出**:
```
[FAST-Calib] Detecting ArUco markers...
[FAST-Calib] Found 4 markers
[FAST-Calib] Detecting LiDAR circles...
[FAST-Calib] Found 4 circles
[FAST-Calib] Optimizing extrinsic parameters...
[FAST-Calib] Calibration completed!
[FAST-Calib] Average error: X.XX mm
[FAST-Calib] Results saved to: /home/jgc/project_slam/calib_results/camera1/
```

---

### ☐ 步骤5: 验证标定结果

**耗时**: 5分钟

**检查项目**:
```bash
cd /home/jgc/project_slam/calib_results/camera1/

# 1. 查看外参矩阵
cat extrinsic.txt

# 2. 查看可视化结果
eog result_img.jpg
# 检查: 点云是否准确投影到标定板？

# 3. 检查误差
cat *.log | grep -i error
# 目标: 平均误差 <6.5mm

# 4. 查看ROS格式结果
cat calib_result.yaml
```

**质量标准**:
- [ ] 平均误差 <6.5mm
- [ ] result_img.jpg中点云与标定板对齐良好
- [ ] 无明显偏差 (>10像素)

**如果精度不够**: 考虑多场景标定 (在不同位置重复步骤3-5)

---

## 故障排查

### 问题: 检测不到ArUco markers

**检查**:
```bash
# 测试marker检测
rosrun aruco_ros single \
  camera:=/hikrobot_camera/rgb \
  image:=/hikrobot_camera/rgb \
  marker_size:=0.20 \
  marker_id:=1

# 在RViz中查看是否检测到
```

**原因与解决**:
- 光照不足 → 增加照明
- Marker模糊 → 调整相机焦距
- Marker ID不对 → 确认使用ID 1-4

---

### 问题: 检测不到LiDAR圆孔

**检查**:
```bash
# 在RViz中查看原始点云
# 确认能看到标定板上的圆孔点云
```

**原因与解决**:
- 距离不对 → 调整到3-5米
- 点云密度低 → 使用更高反射率材料
- 配置不对 → 检查distance filter参数

---

### 问题: ROS话题没有数据

**检查**:
```bash
rostopic list
rostopic hz /livox/lidar
rostopic hz /hikrobot_camera/rgb
```

**解决**:
- 确认PTP同步正常: `systemctl status ptp4l`
- 确认Livox驱动运行: `ps aux | grep livox`
- 确认相机驱动运行: `ps aux | grep hikrobot`

---

## 完成后

标定完成后，继续:

1. **集成标定结果到ROS**
   - 更新 `camera_1.yaml` 添加外参
   - 创建TF发布器

2. **开发点云上色节点**
   - 使用标定结果投影RGB到点云
   - 参考: `CAMERA_DAY2_GUIDE.md`

3. **为剩余13台相机重复流程**
   - 使用批量标定脚本: `scripts/batch_calibrate.sh`

---

## 参考文档

- **详细工作流程**: `/home/jgc/project_slam/FAST_CALIB_WORKFLOW.md`
- **配置文件**: `/home/jgc/project_slam/config/fast_calib_camera1.yaml`
- **FAST-Calib官方**: https://github.com/hku-mars/FAST-Calib

---

## 关键命令速查

```bash
# 启动ROS Master
roscore

# 启动SLAM系统
/home/jgc/project_slam/start_fast_lio_sam.sh indoor

# 启动相机
rosrun hikrobot_camera hikrobot_camera

# 相机内参标定
rosrun camera_calibration cameracalibrator.py \
  --size 8x6 --square 0.030 \
  image:=/hikrobot_camera/rgb camera:=/hikrobot_camera

# 录制标定数据
rosbag record -O camera1_calib.bag /livox/lidar /hikrobot_camera/rgb /livox/imu --duration=15

# 运行FAST-Calib
rosrun fast_calib fast_calib /home/jgc/project_slam/config/fast_calib_camera1.yaml

# 查看标定结果
cd /home/jgc/project_slam/calib_results/camera1/
cat extrinsic.txt
eog result_img.jpg

# 启动MVS GUI
DISPLAY=:2 LD_LIBRARY_PATH=/opt/MVS/lib/64:/opt/MVS/lib/32:/opt/MVS/bin:$LD_LIBRARY_PATH /opt/MVS/bin/MVS &
```
