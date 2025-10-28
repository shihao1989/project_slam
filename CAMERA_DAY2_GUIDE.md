# Day 2 工作指南 - LiDAR-Camera 外参标定

**日期**: 2025-10-27
**前置条件**: Day 1 完成 (相机ROS话题正常发布)
**预计用时**: 2-3小时
**状态**: 准备就绪 (等待用户完成Day 1硬件配置)

---

## 📋 Day 2 任务概述

### 目标
完成单台相机 (Camera #1) 与 Livox Avia LiDAR 的外参标定

### 关键成果
- ✅ 获得准确的LiDAR-Camera外参 (4×4变换矩阵)
- ✅ 验证标定精度 (重投影误差 < 2像素)
- ✅ 为批量标定建立流程模板

---

## ✅ 已完成的准备工作

### 1. 标定工具安装
- ✅ livox_camera_calib (HKU-MARS) 已编译
- ✅ 位置: `/home/jgc/catkin_ws/devel/lib/livox_camera_calib/`
- ✅ 工具:
  - `lidar_camera_calib` - 单场景标定
  - `lidar_camera_multi_calib` - 多场景标定 (推荐)
  - `bag_to_pcd` - Rosbag转PCD工具

### 2. 配置文件
- ✅ `/home/jgc/project_slam/config/camera_1_calib.yaml`
  - 包含相机内参 (临时估计值)
  - 包含数据路径配置
  - 包含标定参数

### 3. 数据采集脚本
- ✅ `/home/jgc/project_slam/scripts/collect_calibration_data.sh`
  - 自动化rosbag录制
  - 自动提取图像帧
  - 自动转换PCD文件

### 4. 标定执行脚本
- ✅ `/home/jgc/project_slam/scripts/run_calibration.sh`
  - 数据完整性检查
  - 一键运行标定
  - 结果格式化输出

---

## 🔧 标定流程详解

### 步骤1: 获取相机内参 (5分钟)

**前提**: 相机ROS节点已启动

```bash
# 终端1: 启动相机 (如果未启动)
source ~/catkin_ws/devel/setup.bash
roslaunch hikrobot_camera camera_1.launch

# 终端2: 获取camera_info
rostopic echo /camera_1/camera_info -n 1
```

**预期输出**:
```yaml
header:
  ...
height: 1024
width: 1224
K: [fx, 0.0, cx, 0.0, fy, cy, 0.0, 0.0, 1.0]
D: [k1, k2, p1, p2, k3]
```

**记录以下参数**:
- `K[0]` = fx (焦距X)
- `K[4]` = fy (焦距Y)
- `K[2]` = cx (主点X)
- `K[5]` = cy (主点Y)
- `D[0-4]` = [k1, k2, p1, p2, k3] (畸变系数)

---

### 步骤2: 更新配置文件 (3分钟)

编辑配置文件, 将相机内参替换为实际值:

```bash
vi /home/jgc/project_slam/config/camera_1_calib.yaml
```

修改 `camera_matrix` 和 `dist_coeffs` 部分:

```yaml
camera:
    camera_matrix: [fx,   0.0,  cx,
                    0.0,  fy,   cy,
                    0.0,  0.0,  1.0     ]
    dist_coeffs: [k1, k2, p1, p2, k3]
```

**保存并退出**: `:wq`

---

### 步骤3: 采集标定数据 (30-45分钟)

#### 3.1 启动传感器

```bash
# 终端1: 启动ROS Master
roscore

# 终端2: 启动Livox LiDAR
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch

# 终端3: 启动相机
source ~/catkin_ws/devel/setup.bash
roslaunch hikrobot_camera camera_1.launch
```

#### 3.2 验证话题同步

```bash
# 终端4: 检查话题频率
rostopic hz /livox/lidar
# 应显示: ~10 Hz

rostopic hz /camera_1/image_raw
# 应显示: ~5 Hz
```

#### 3.3 采集5个场景

**重要**: 选择合适的标定场景非常关键!

**场景选择原则**:
1. ✅ 包含明显的直线边缘 (建筑物棱角、地面线、集装箱边缘)
2. ✅ 边缘在LiDAR和相机视野中都可见
3. ✅ 不同场景有不同的距离和角度
4. ❌ 避免动态物体 (车辆、人员、树叶)
5. ❌ 避免纯平面场景 (无边缘)

**推荐的5个场景**:

| 场景ID | 距离 | 边缘类型 | 示例 |
|--------|------|----------|------|
| 0 | 5-10m | 竖直边缘 | 近处建筑物墙角 |
| 1 | 10-20m | 水平边缘 | 中距离地面与墙面交线 |
| 2 | 20-30m | 倾斜边缘 | 远处屋顶斜线 |
| 3 | 5-10m | 复杂边缘 | 近处集装箱多条边缘 |
| 4 | 10-20m | 混合边缘 | 中距离多个物体边缘 |

**采集命令** (每个场景):

```bash
# 场景0
cd ~/project_slam/scripts
bash collect_calibration_data.sh 1 0

# 按提示操作:
# 1. 将传感器对准目标场景
# 2. 保持静止
# 3. 按Enter开始录制 (录制10秒)
# 4. 等待处理完成

# 场景1
bash collect_calibration_data.sh 1 1

# 场景2
bash collect_calibration_data.sh 1 2

# 场景3
bash collect_calibration_data.sh 1 3

# 场景4
bash collect_calibration_data.sh 1 4
```

**采集后验证**:

```bash
# 检查数据完整性
ls -lh ~/project_slam/calibration_data/camera_1/images/
# 应有: 0.png, 1.png, 2.png, 3.png, 4.png

ls -lh ~/project_slam/calibration_data/camera_1/pcds/
# 应有: 0.pcd, 1.pcd, 2.pcd, 3.pcd, 4.pcd

ls -lh ~/project_slam/calibration_data/camera_1/bags/
# 应有: scene_0.bag ~ scene_4.bag (每个约100-500MB)
```

---

### 步骤4: 运行标定 (10-20分钟)

#### 4.1 执行标定

```bash
cd ~/project_slam/scripts
bash run_calibration.sh 1
```

**标定过程**:
1. 数据完整性检查 ✓
2. 相机内参验证 ✓
3. 生成标定配置 ✓
4. 运行多场景边缘匹配 (主要耗时)
5. 优化外参矩阵
6. 保存结果

**预期输出** (最后几行):
```
===== 标定完成! =====

外参结果:
[R11  R12  R13  Tx]
[R21  R22  R23  Ty]
[R31  R32  R33  Tz]
[0    0    0    1 ]

✅ 外参已保存:
  - TXT格式: /home/jgc/project_slam/calibration_data/camera_1/extrinsic.txt
  - YAML格式: /home/jgc/project_slam/calibration_data/camera_1/camera_1_extrinsic.yaml
```

#### 4.2 查看标定结果

```bash
# 查看外参矩阵
cat ~/project_slam/calibration_data/camera_1/extrinsic.txt

# 查看标定日志
tail -100 ~/project_slam/calibration_data/camera_1/logs/calibration_*.log | grep -E "error|Error|Reprojection"
```

**质量指标**:
- ✅ 重投影误差 (Reprojection Error) < 2.0 像素 → 优秀
- ⚠️  2.0 ~ 5.0 像素 → 可接受
- ❌ > 5.0 像素 → 需要重新标定

---

### 步骤5: 验证标定质量 (10分钟)

#### 方法1: RViz可视化 (推荐)

```bash
# 启动可视化
source ~/catkin_ws/devel/setup.bash
roslaunch livox_camera_calib calib.launch \
    config_file:=/tmp/camera_1_livox_calib.yaml
```

在RViz中检查:
- ✅ 点云颜色与图像颜色一致
- ✅ 建筑物边缘对齐
- ✅ 远近距离都准确

#### 方法2: 查看投影图像

标定完成后会生成投影图像:
```bash
# 查看结果图像 (如果生成)
eog ~/project_slam/calibration_data/camera_1/result/*.png
```

检查要点:
- 点云投影到图像上应该与实际边缘对齐
- 不同距离的物体都应对齐良好

#### 方法3: 数值检查

```bash
# 检查外参合理性
cat ~/project_slam/calibration_data/camera_1/extrinsic.txt
```

合理性检查:
- 平移向量 (Tx, Ty, Tz) 应与实际安装距离相符 (通常 < 0.5米)
- 旋转矩阵应接近单位矩阵 (如果相机与LiDAR朝向一致)

---

## ⚠️ 故障排查

### 问题1: 数据采集失败

**症状**: rosbag文件很小 (< 10MB) 或话题缺失

**原因**:
- LiDAR或Camera节点未启动
- 话题名称不匹配
- 时间同步问题

**解决**:
```bash
# 检查话题是否存在
rostopic list | grep -E "livox|camera"

# 检查话题频率
rostopic hz /livox/lidar
rostopic hz /camera_1/image_raw

# 检查PTP时间同步 (重要!)
timedatectl status
# 应显示: System clock synchronized: yes
```

### 问题2: PCD转换失败

**症状**: PCD文件缺失或很小

**解决**:
```bash
# 手动转换
rosrun pcl_ros bag_to_pcd \
    ~/project_slam/calibration_data/camera_1/bags/scene_0.bag \
    /livox/lidar \
    ~/project_slam/calibration_data/camera_1/pcds/
```

### 问题3: 标定精度差

**症状**: 重投影误差 > 5像素

**可能原因**:
1. 相机内参不准确
2. 场景选择不当 (缺少明显边缘)
3. 数据采集时有运动模糊
4. LiDAR和Camera时间不同步

**解决方案**:
```bash
# 方案1: 重新获取准确的相机内参
rostopic echo /camera_1/camera_info -n 1 > /tmp/camera_info.txt
vi /home/jgc/project_slam/config/camera_1_calib.yaml
# 仔细核对每个参数

# 方案2: 重新采集数据 (选择更好的场景)
bash ~/project_slam/scripts/collect_calibration_data.sh 1 0

# 方案3: 调整标定参数
vi ~/catkin_ws/src/livox_camera_calib/config/config_outdoor.yaml
# 调整 Voxel.size, Edge.max_dis_threshold 等参数
```

### 问题4: 图像提取失败

**症状**: images目录为空

**解决**:
```bash
# 手动提取图像
rosrun image_view extract_images \
    _sec_per_frame:=1 \
    image:=/camera_1/image_raw \
    _filename_format:=/home/jgc/project_slam/calibration_data/camera_1/images/%04i.png &

# 播放rosbag
rosbag play ~/project_slam/calibration_data/camera_1/bags/scene_0.bag

# 停止提取
killall extract_images
```

---

## 📊 Day 2 验收标准

完成以下检查点即可进入Day 3:

- [ ] 5个场景的数据已采集 (bags, images, pcds)
- [ ] 相机内参已从实际相机获取并更新
- [ ] 标定成功运行并生成外参文件
- [ ] 重投影误差 < 5 像素
- [ ] RViz可视化验证通过 (点云与图像对齐)
- [ ] 外参结果已保存并备份

---

## 🎯 Day 3 预览

### 批量标定准备 (14台相机)

1. **复制配置模板**:
   ```bash
   # 为camera_2 ~ camera_14生成配置
   for i in {2..14}; do
       cp config/camera_1_calib.yaml config/camera_${i}_calib.yaml
       # 批量修改相机ID
   done
   ```

2. **批量数据采集脚本**:
   - 14台相机同时采集 (并行录制)
   - 统一场景选择 (所有相机看同一场景)

3. **批量标定自动化**:
   - 循环运行14次标定
   - 结果自动验证与汇总
   - 生成14组外参YAML文件

---

## 📝 重要文件清单

### 配置文件
- `/home/jgc/project_slam/config/camera_1_calib.yaml` - 标定配置

### 脚本文件
- `/home/jgc/project_slam/scripts/collect_calibration_data.sh` - 数据采集
- `/home/jgc/project_slam/scripts/run_calibration.sh` - 标定执行

### 数据文件
- `/home/jgc/project_slam/calibration_data/camera_1/bags/` - Rosbag原始数据
- `/home/jgc/project_slam/calibration_data/camera_1/images/` - 图像帧
- `/home/jgc/project_slam/calibration_data/camera_1/pcds/` - 点云文件
- `/home/jgc/project_slam/calibration_data/camera_1/extrinsic.txt` - 外参结果

### 日志文件
- `/home/jgc/project_slam/calibration_data/camera_1/logs/` - 采集与标定日志

---

## 💡 专家建议

### 标定精度优化

1. **相机内参校准**:
   - 使用棋盘格进行相机内参标定 (可选, 提高精度)
   - ROS工具: `camera_calibration` 包

2. **多场景策略**:
   - 场景数量: 5个是推荐值, 可增加到7-10个 (提高鲁棒性)
   - 距离分布: 均匀覆盖5-40米
   - 边缘类型: 水平、竖直、倾斜都要包含

3. **时间同步**:
   - 确保PTP时间同步正常 (`ptp4l` 运行)
   - LiDAR timestamp_type=1 (PTP模式)

4. **标定验证**:
   - 使用不同于标定数据的场景进行验证
   - 检查不同距离的投影精度

---

## 📞 技术支持

**参考文档**:
- HKU-MARS论文: [Pixel-level Extrinsic Self Calibration](http://arxiv.org/abs/2103.01627)
- livox_camera_calib GitHub: https://github.com/hku-mars/livox_camera_calib

**调试日志**:
- 标定日志: `~/project_slam/calibration_data/camera_1/logs/`
- ROS日志: `~/.ros/log/latest/`

---

**文档生成时间**: 2025-10-27
**版本**: v1.0
**作者**: Claude Code AI Assistant
