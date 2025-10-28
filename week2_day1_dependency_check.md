# Week 2 Day 1: LiDAR_IMU_Init 依赖检查

> **检查日期**: 2025-10-02
> **目标**: 验证LiDAR_IMU_Init编译依赖

---

## 依赖要求 (来自README.md)

| 依赖项 | 要求版本 | 系统版本 | 状态 |
|--------|---------|---------|------|
| **Ubuntu** | >= 18.04 | 20.04.6 LTS | ✅ |
| **ROS** | >= Melodic | Noetic | ✅ |
| **PCL** | >= 1.8 | 1.10.0 | ✅ |
| **Eigen** | >= 3.3.4 | 3.3.7 | ✅ |
| **Ceres Solver** | 2.0.0 (推荐) | 1.14.0 | ⚠️ 版本较旧 |
| **livox_ros_driver** | Required | 已安装 | ✅ |
| **matplotlib (Python)** | Required | 3.10.6 | ✅ |

---

## 详细检查结果

### ✅ ROS环境
```bash
ROS Distro: Noetic
ROS包:
  - ros-noetic-pcl-ros: 1.7.4 ✅
  - pcl_ros路径: /opt/ros/noetic/share/pcl_ros ✅
```

### ✅ Eigen
```bash
版本: 3.3.7
安装方式: apt (libeigen3-dev)
状态: 满足 >= 3.3.4 要求 ✅
```

### ✅ PCL (Point Cloud Library)
```bash
版本: 1.10.0 (通过ROS安装)
状态: 满足 >= 1.8 要求 ✅
```

### ✅ livox_ros_driver
```bash
位置: /home/fuxin/catkin_ws/src/livox_ros_driver
状态: 已安装在现有catkin工作空间 ✅
```

**注意**: LiDAR_IMU_Init README要求：
- livox_ros_driver必须被**sourced**才能编译
- 需要在`~/.bashrc`中添加：`source ~/catkin_ws/devel/setup.bash`

### ⚠️ Ceres Solver
```bash
APT安装版本: 1.14.0 (libceres-dev, libceres1)
/usr/local版本: 1.14.0
推荐版本: 2.0.0

状态: 版本较旧，可能影响编译或运行稳定性
```

**影响评估**:
- LiDAR_IMU_Init代码在Ceres 2.0.0上测试通过
- Ceres 1.14.0 可能可以编译通过，但未经官方测试
- 建议: 先尝试用1.14.0编译，如果失败则升级到2.0.0

### ✅ Python matplotlib
```bash
版本: 3.10.6
状态: 已安装 ✅
```

---

## CMakeLists.txt 分析

### 核心依赖要求

```cmake
# C++标准: C++14
ADD_COMPILE_OPTIONS(-std=c++14)

# 必需的ROS包
find_package(catkin REQUIRED COMPONENTS
  geometry_msgs
  nav_msgs
  sensor_msgs
  roscpp
  rospy
  pcl_ros
  tf
  livox_ros_driver    # ⚠️ 关键依赖
  message_generation
  eigen_conversions
)

# 外部库
find_package(Eigen3 REQUIRED)
find_package(PCL 1.8 REQUIRED)
find_package(Ceres REQUIRED)        # ⚠️ 版本敏感
find_package(PythonLibs REQUIRED)
find_package(OpenMP QUIET)
```

### 编译目标
```cmake
add_executable(fastlio_mapping
    src/laserMapping.cpp
    include/ikd-Tree/ikd_Tree.cpp
    include/LI_init/LI_init.cpp
    src/preprocess.cpp)

target_link_libraries(fastlio_mapping
    ${catkin_LIBRARIES}
    ${PCL_LIBRARIES}
    ${PYTHON_LIBRARIES}
    ${CERES_LIBRARIES})
```

---

## 编译策略

### 方案1: 直接使用现有依赖编译 (推荐优先尝试)

**优势**:
- 快速验证，无需额外安装
- Ceres 1.14.0 可能足够使用

**步骤**:
```bash
# 1. 确保livox_ros_driver被source
source ~/catkin_ws/devel/setup.bash

# 2. 创建新的工作空间（或使用现有catkin_ws）
mkdir -p ~/slam_ws/src
cd ~/slam_ws/src
ln -s /home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init .

# 3. 编译
cd ~/slam_ws
catkin_make

# 4. 测试编译结果
source devel/setup.bash
roslaunch lidar_imu_init livox_avia.launch
```

**预期结果**:
- 如果成功: 继续Day 2标定任务
- 如果失败且报Ceres版本错误: 执行方案2

---

### 方案2: 升级Ceres Solver到2.0.0 (备用方案)

**步骤**:
```bash
# 1. 卸载旧版本
sudo apt-get remove libceres-dev libceres1 -y
sudo rm -rf /usr/local/lib/cmake/Ceres /usr/local/include/ceres

# 2. 下载Ceres 2.0.0源码
cd /tmp
wget http://ceres-solver.org/ceres-solver-2.0.0.tar.gz
tar -xvf ceres-solver-2.0.0.tar.gz
cd ceres-solver-2.0.0

# 3. 安装依赖
sudo apt-get install -y \
    libgoogle-glog-dev \
    libgflags-dev \
    libatlas-base-dev \
    libsuitesparse-dev

# 4. 编译安装
mkdir build && cd build
cmake .. \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF \
    -DBUILD_EXAMPLES=OFF
make -j$(nproc)
sudo make install

# 5. 验证
pkg-config --modversion ceres  # 应显示2.0.0
```

**预计耗时**: 20-30分钟

---

## ROS工作空间策略

### 选项A: 复用现有catkin_ws
```bash
位置: ~/catkin_ws
优势: livox_ros_driver已在此工作空间
步骤:
  ln -s /home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init ~/catkin_ws/src/
  cd ~/catkin_ws && catkin_make
```

### 选项B: 创建独立的slam_ws (推荐)
```bash
位置: ~/slam_ws
优势:
  - 隔离项目代码
  - 避免干扰现有工作空间
  - 便于管理

步骤:
  mkdir -p ~/slam_ws/src
  cd ~/slam_ws/src
  ln -s ~/catkin_ws/src/livox_ros_driver .  # 链接livox_ros_driver
  ln -s /home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init .
  cd ~/slam_ws && catkin_make

环境配置:
  echo "source ~/slam_ws/devel/setup.bash" >> ~/.bashrc
```

---

## 关键配置参数 (Week 2 Day 2需要)

### Livox Avia配置 (config/livox_avia.yaml)

根据您的Livox Avia + BMI088 IMU系统，需要设置：

```yaml
# 话题名称
lid_topic: "/livox/lidar"  # 请确认实际话题
imu_topic: "/livox/imu"    # 请确认实际话题

# Livox特定参数
cut_frame_num: 5           # 子帧分割
orig_odom_freq: 10         # Livox原始频率10Hz
                          # 目标: 5*10=50Hz (推荐50Hz for Livox)

# IMU参数 (⚠️ Livox内置IMU特殊值)
mean_acc_norm: 1.0        # Livox内置IMU用1.0，普通IMU用9.805

# 数据积累阈值
data_accum_length: 200    # 数据积累长度，影响标定质量

# 在线细化时间
online_refine_time: 20    # 建议15-30秒

# 滤波器参数 (室外场景)
filter_size_surf: 0.5     # 表面滤波器
filter_size_map: 0.5      # 地图滤波器
```

---

## 下一步行动

### 立即执行 (Day 1)
1. ✅ 依赖检查 - 已完成
2. ⏭️ 选择编译方案并执行
3. ⏭️ 验证编译结果

### Week 2 Day 2 任务
1. 检查并配置launch文件参数
2. 录制标定rosbag数据（充分激励传感器）
3. 运行LiDAR_IMU_Init标定程序
4. 验证标定结果并更新FAST-LIO配置

---

## 注意事项

### ⚠️ Livox特殊要求
1. **mean_acc_norm = 1.0**: Livox内置IMU特殊值（不是9.805）
2. **高频率**: Livox推荐50Hz里程计频率
3. **充分激励**: 录制数据时需旋转和平移运动

### ⚠️ 编译前检查
```bash
# 确保livox_ros_driver已source
echo $ROS_PACKAGE_PATH | grep livox_ros_driver

# 如果未找到，执行:
source ~/catkin_ws/devel/setup.bash
```

### ⚠️ 结果文件
标定完成后，结果保存在：
```
~/slam_ws/src/LiDAR_IMU_Init/result/Initialization_result.txt
```

包含：
- LiDAR-IMU外参 (R, t)
- IMU内参 (bias, scale)
- 时间戳偏移

这些参数需要写入FAST-LIO的配置文件。

---

## 总结

### ✅ 可以直接开始编译
- 所有核心依赖已安装
- Ceres 1.14.0 可先尝试使用
- livox_ros_driver已就绪

### 推荐下一步
**选择方案1 (优先)**:
1. 创建slam_ws工作空间
2. 使用现有Ceres 1.14.0编译
3. 如遇问题再升级Ceres

**时间预估**:
- 编译时间: 5-10分钟
- 如需升级Ceres: +30分钟

---

**检查完成！准备开始编译。** 🚀
