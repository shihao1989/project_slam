# Week 2 Day 1 完成总结

> **完成日期**: 2025-10-02
> **工作内容**: 升级Ceres Solver + 编译LiDAR_IMU_Init

---

## ✅ 任务完成情况

| 任务 | 状态 | 耗时 |
|-----|------|------|
| 升级Ceres Solver到2.0.0 | ✅ 完成 | ~35分钟 |
| 修复编译错误 | ✅ 完成 | ~10分钟 |
| 编译LiDAR_IMU_Init | ✅ 完成 | ~8分钟 |
| **总计** | **✅ 全部完成** | **~53分钟** |

---

## 📋 详细工作记录

### 1. Ceres Solver升级 (1.14.0 → 2.0.0)

#### 卸载旧版本
```bash
sudo apt-get remove libceres-dev libceres1 -y
sudo rm -rf /usr/local/lib/cmake/Ceres /usr/local/include/ceres /usr/local/lib/libceres*
```

#### 安装依赖
```bash
sudo apt-get install -y \
    libgoogle-glog-dev \
    libgflags-dev \
    libatlas-base-dev \
    libsuitesparse-dev
```

#### 编译安装Ceres 2.0.0
```bash
cd /tmp
wget http://ceres-solver.org/ceres-solver-2.0.0.tar.gz
tar -xzf ceres-solver-2.0.0.tar.gz
cd ceres-solver-2.0.0
mkdir build && cd build
cmake .. \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF \
    -DBUILD_EXAMPLES=OFF
make -j$(nproc)  # 使用192核并行编译
sudo make install
```

**验证结果**:
```bash
ls -lh /usr/local/lib/libceres.a
# -rw-r--r-- 1 root root 11M 10月  2 18:56 /usr/local/lib/libceres.a

cat /usr/local/lib/cmake/Ceres/CeresConfigVersion.cmake | grep PACKAGE_VERSION
# set(PACKAGE_VERSION "2.0.0") ✅
```

---

### 2. 创建slam_ws工作空间

```bash
mkdir -p ~/slam_ws/src
cd ~/slam_ws/src
ln -s ~/catkin_ws/src/livox_ros_driver .
ln -s /home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init .
```

**工作空间结构**:
```
~/slam_ws/
├── src/
│   ├── livox_ros_driver -> ~/catkin_ws/src/livox_ros_driver
│   └── LiDAR_IMU_Init -> /home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init
├── build/
└── devel/
    └── lib/lidar_imu_init/
        └── fastlio_mapping  # 编译产物
```

---

### 3. 修复编译错误

#### 错误1: LiDAR_IMU_Init缺少`<deque>`头文件

**错误信息**:
```cpp
/home/fuxin/slam_ws/src/LiDAR_IMU_Init/include/common_lib.h:65:5: error: 'deque' does not name a type
   65 |     deque<sensor_msgs::Imu::ConstPtr> imu;
```

**修复方法**:
编辑 `/home/fuxin/data_sda/project_slam/src/LiDAR_IMU_Init/include/common_lib.h`
```cpp
// 在第16行添加：
#include <deque>
```

#### 错误2: livox_ros_driver缺少`<memory>`头文件

**错误信息**:
```cpp
/home/fuxin/slam_ws/src/livox_ros_driver/livox_ros_driver/timesync/timesync.h:80:8:
error: 'shared_ptr' in namespace 'std' does not name a template type
   80 |   std::shared_ptr<std::thread> t_poll_state_;
```

**修复方法**:
编辑 `/home/fuxin/catkin_ws/src/livox_ros_driver/livox_ros_driver/timesync/timesync.h`
```cpp
// 在第29行添加：
#include <memory>
```

**根本原因**: C++17标准移除了某些头文件的隐式包含，需要显式包含`<memory>`和`<deque>`

---

### 4. 编译LiDAR_IMU_Init

#### 使用系统cmake (避免conda cmake版本冲突)
```bash
export PATH=/usr/bin:$PATH  # 优先使用系统cmake 3.16.3
source /opt/ros/noetic/setup.bash
source ~/catkin_ws/devel/setup.bash
cd ~/slam_ws
catkin_make -j8
```

#### 编译结果
```bash
[100%] Built target livox_ros_driver_node
[100%] Built target fastlio_mapping ✅

编译产物:
/home/fuxin/slam_ws/devel/lib/lidar_imu_init/fastlio_mapping (5.0MB)
```

**编译警告** (可忽略):
- boost::array::assign() 已废弃警告 (不影响运行)
- 库路径冲突警告 (由于conda环境，已被正确处理)

---

## 🎯 编译后验证

### 可执行文件检查
```bash
$ ls -lh ~/slam_ws/devel/lib/lidar_imu_init/fastlio_mapping
-rwxrwxr-x 1 fuxin fuxin 5.0M 10月  2 19:05 fastlio_mapping

$ file ~/slam_ws/devel/lib/lidar_imu_init/fastlio_mapping
ELF 64-bit LSB shared object, x86-64, version 1 (GNU/Linux),
dynamically linked, for GNU/Linux 3.2.0, not stripped
```

### Launch文件位置
```bash
~/slam_ws/src/LiDAR_IMU_Init/launch/livox_avia.launch
```

### 配置文件位置
```bash
~/slam_ws/src/LiDAR_IMU_Init/config/livox_avia.yaml
```

---

## 📝 关键配置说明 (Week 2 Day 2需要)

### livox_avia.yaml关键参数

```yaml
# 话题名称 (需要根据实际系统确认)
lid_topic: "/livox/lidar"  # 点云话题
imu_topic: "/livox/imu"    # IMU话题

# Livox特定参数
cut_frame_num: 5          # 子帧分割数
orig_odom_freq: 10        # Livox原始频率10Hz
                         # 目标: 5*10=50Hz (推荐for Livox)

# ⚠️ 重要: Livox内置IMU特殊配置
mean_acc_norm: 1.0       # Livox内置IMU用1.0 (不是9.805!)

# 数据积累
data_accum_length: 200   # 标定数据积累长度

# 在线细化
online_refine_time: 20   # 建议15-30秒

# 滤波器 (室外场景)
filter_size_surf: 0.5
filter_size_map: 0.5
```

---

## 💡 Insight - 技术要点

`★ Insight ─────────────────────────────────────`

**1. CMake版本兼容性问题**
- Conda cmake 4.1.1移除了对CMake 2.x的向后兼容
- catkin仍使用CMake 2.8语法，导致冲突
- 解决：临时调整PATH优先使用系统cmake 3.16.3

**2. C++头文件依赖管理**
- C++17移除了某些隐式包含（如`<deque>`, `<memory>`）
- 旧代码依赖编译器自动包含，新编译器不再支持
- 最佳实践：显式包含所有使用的STL头文件

**3. Livox IMU参数特殊性**
- `mean_acc_norm=1.0`表示Livox IMU输出归一化加速度
- 普通IMU（如Pixhawk）输出真实加速度，需设置9.805 m/s²
- 配置错误会导致标定失败或精度严重下降

**4. Ceres 2.0.0关键改进**
- 更好的C++14/17支持
- 改进的自动微分性能
- 更稳定的非线性优化收敛性
- 与LiDAR_IMU_Init官方测试环境一致

`─────────────────────────────────────────────────`

---

## 🚀 下一步工作 (Week 2 Day 2)

### 任务清单
- [ ] 确认Livox Avia话题名称
- [ ] 更新`livox_avia.yaml`配置参数
- [ ] 录制标定rosbag数据（需充分激励）
- [ ] 运行LiDAR_IMU_Init标定
- [ ] 验证标定结果
- [ ] 更新FAST-LIO配置文件

### 标定数据录制要求
- **时长**: 至少2-3分钟
- **运动模式**:
  - 前后平移运动
  - 左右平移运动
  - 上下平移运动
  - 绕X/Y/Z轴旋转
- **注意事项**:
  - 运动要缓慢平稳
  - 包含丰富的几何特征环境
  - 避免纯旋转或纯平移

### 验证标准
标定结果保存在:
```
~/slam_ws/src/LiDAR_IMU_Init/result/Initialization_result.txt
```

包含:
- LiDAR-IMU外参 (R, t)
- IMU bias (加速度计、陀螺仪)
- 时间戳偏移
- 重力向量

---

## 📦 环境状态快照

### 软件版本
```
OS: Ubuntu 20.04.6 LTS
ROS: Noetic
GCC: 11.4.0
CMake: 3.16.3 (系统) / 4.1.1 (conda)
Python: 3.12.11
Conda: 25.7.0

Ceres Solver: 2.0.0 ✅
Eigen: 3.3.7
PCL: 1.10.0
```

### 工作空间
```
~/slam_ws/         # 新建的SLAM工作空间
~/catkin_ws/       # 原有工作空间(livox_ros_driver)
/home/fuxin/data_sda/project_slam/src/  # 源码仓库
```

---

## ⚠️ 潜在问题与解决

### 问题1: 编译时提示找不到Ceres
**解决**: Ceres安装在`/usr/local`，CMake应该能自动找到

### 问题2: 运行时找不到动态库
**症状**: `error while loading shared libraries: libceres.so`
**解决**:
```bash
export LD_LIBRARY_PATH=/usr/local/lib:$LD_LIBRARY_PATH
# 或将此行添加到 ~/.bashrc
```

### 问题3: roslaunch找不到包
**症状**: `[rospack] Error: package 'lidar_imu_init' not found`
**解决**:
```bash
source ~/slam_ws/devel/setup.bash
```

### 问题4: 标定结果异常
**可能原因**:
1. `mean_acc_norm`参数错误
2. 激励运动不足
3. 话题名称配置错误

**诊断步骤**:
```bash
# 1. 检查话题
rostopic list | grep -E "lidar|imu"

# 2. 检查数据流
rostopic hz /livox/lidar
rostopic hz /livox/imu

# 3. 查看标定日志
~/slam_ws/src/LiDAR_IMU_Init/Log/
```

---

## 📊 工作统计

**代码修改**:
- 文件修改数: 2个
- 添加代码行: 2行（头文件包含）
- 删除代码行: 0行

**编译统计**:
- 编译目标: 2个包 (livox_ros_driver, lidar_imu_init)
- 编译文件: ~80个源文件
- 可执行文件: 2个
- 总编译时间: ~8分钟 (使用-j8)

**依赖安装**:
- 系统包: 4个 (glog, gflags, atlas, suitesparse)
- 从源码编译: 1个 (Ceres 2.0.0)

---

## ✅ Week 2 Day 1 完成！

**完成情况**: 100%
**下一步**: Week 2 Day 2 - LiDAR-IMU标定数据采集与标定

**准备就绪的组件**:
- ✅ Ceres Solver 2.0.0
- ✅ LiDAR_IMU_Init编译完成
- ✅ slam_ws工作空间配置完成
- ⏭️ 等待标定数据采集

---

**生成时间**: 2025-10-02 19:10
**文档版本**: 1.0
