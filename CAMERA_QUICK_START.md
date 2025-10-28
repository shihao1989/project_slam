# 海康摄像头接入快速开始指南

**生成时间**: 2025-10-27
**当前阶段**: Day 1 - 基础配置完成，等待硬件与SDK

---

## ✅ 已完成的工作

### 1. 项目结构
已创建完整的目录结构：

```
/home/jgc/project_slam/
├── scripts/                          # 脚本目录
│   ├── install_camera_dependencies.sh    # SDK依赖安装
│   └── setup_camera_network.sh           # 网络配置
├── config/
│   └── 99-camera-vlan.yaml               # Netplan配置
├── calibration_data/
│   ├── bags/                             # rosbag数据
│   ├── results/                          # 标定结果
│   └── logs/                             # 日志
└── maps/                                  # 地图保存

/home/jgc/catkin_ws/src/
├── FAST_LIO/                             # 已有
├── livox_ros_driver/                     # 已有
└── hikrobot_camera/                      # ✅ 新增
    ├── config/camera_1.yaml              # 单相机配置
    └── launch/camera_1.launch            # 单相机启动
```

### 2. ROS驱动代码
- ✅ hikrobot_camera 驱动已克隆
- ✅ 单相机配置文件已创建
- ✅ 单相机launch文件已创建
- ⚠️  等待MVS SDK安装后编译

---

## 🔄 用户需要执行的步骤

### 步骤1: 安装系统依赖 (5分钟)

```bash
cd ~/project_slam/scripts
sudo bash install_camera_dependencies.sh
```

**预期输出**:
```
===== 安装海康MVS SDK依赖包 =====
✅ libusb-1.0-0-dev 安装成功
✅ libgstreamer1.0-dev 安装成功
...
```

---

### 步骤2: 下载并安装海康MVS SDK (10分钟)

#### 2.1 下载SDK

访问海康官网：https://www.hikrobotics.com/cn/machinevision/service/download

选择下载：
- **产品**: 工业相机 (MV-CA050-10GM)
- **软件**: Machine Vision Software (MVS)
- **平台**: Linux x86_64
- **版本**: 最新稳定版 (推荐 MVS 3.2.0)

文件大小约 **300MB**，下载到 `~/Downloads/`

#### 2.2 安装SDK

```bash
cd ~/Downloads

# 安装SDK
sudo dpkg -i MVS-*.deb

# 修复可能的依赖问题
sudo apt-get install -f

# 设置环境变量
echo 'export LD_LIBRARY_PATH=/opt/MVS/lib:$LD_LIBRARY_PATH' >> ~/.bashrc
source ~/.bashrc

# 验证安装
ls /opt/MVS/
# 应显示: bin  doc  include  lib  Samples
```

#### 2.3 验证SDK库

```bash
ldd /opt/MVS/bin/MVS | grep "not found"
# 应无输出（表示所有依赖库都已找到）
```

---

### 步骤3: 编译ROS驱动 (2分钟)

```bash
cd ~/catkin_ws
source /opt/ros/noetic/setup.bash
catkin_make

# 预期输出最后几行:
# [100%] Built target hikrobot_camera
# ✅ 编译成功
```

**如果编译成功**，执行：

```bash
source ~/catkin_ws/devel/setup.bash
echo "source ~/catkin_ws/devel/setup.bash" >> ~/.bashrc
```

---

### 步骤4: 配置相机网络 (5分钟)

**前提**: 已将1台海康相机通过网线连接到服务器

#### 4.1 配置服务器网络

```bash
cd ~/project_slam/scripts
sudo bash setup_camera_network.sh
```

**预期输出**:
```
===== 配置相机网络 (VLAN 301) =====
✅ 使用物理接口: enp89s0
✅ VLAN 301接口创建成功
✅ IP配置完成: 192.168.3.1/24

Camera 1 (192.168.3.101): ⚠️ Offline (相机可能未配置)
```

#### 4.2 配置相机IP（通过MVS GUI）

```bash
# 启动MVS图形界面
/opt/MVS/bin/MVS
```

**在MVS GUI中操作**:
1. 点击 "枚举设备" (Enum Device)
2. 应检测到相机（显示序列号）
3. 右键相机 → "打开设备"
4. 左侧导航 → "GigEVision" → "网络配置"
5. 设置参数:
   - IP模式: 静态IP
   - IP地址: `192.168.3.101`
   - 子网掩码: `255.255.255.0`
   - 网关: `192.168.3.1`
6. 点击 "写入" → 重启相机

#### 4.3 验证连接

```bash
ping 192.168.3.101 -c 5
# 应显示: 64 bytes from 192.168.3.101: ...
```

---

### 步骤5: 测试单相机ROS节点 (5分钟)

#### 5.1 启动roscore

```bash
# 新终端1
roscore
```

#### 5.2 启动相机节点

```bash
# 新终端2
source ~/catkin_ws/devel/setup.bash
roslaunch hikrobot_camera camera_1.launch
```

**预期输出**:
```
[INFO] [xxx]: Hikrobot Camera Node Starting...
[INFO] [xxx]: Camera opened successfully!
[INFO] [xxx]: Image size: 1224x1024
[INFO] [xxx]: Frame rate: 5.0 FPS
[INFO] [xxx]: Publishing to /camera_1/image_raw
```

#### 5.3 验证话题

```bash
# 新终端3
rostopic list | grep camera_1
# 应输出:
# /camera_1/camera_info
# /camera_1/image_raw
# /camera_1/image_raw/compressed

rostopic hz /camera_1/image_raw
# 应显示: average rate: 5.015
```

#### 5.4 查看图像

```bash
# 安装image_view（如未安装）
sudo apt-get install ros-noetic-image-view

# 查看图像
rosrun image_view image_view image:=/camera_1/image_raw
```

**预期**: 弹出窗口显示实时相机图像

---

## 🎯 下一步任务

### 如果上述步骤全部成功：

✅ **Day 1 完成！** 可以进入 Day 2：

1. **LiDAR-Camera 标定** (Day 2上午)
   - 准备标定板（7×10棋盘格，50mm格子）
   - 安装标定工具
   - 采集标定数据
   - 运行标定程序

2. **14台相机批量部署** (Day 2-3)
   - 硬件安装
   - 批量网络配置
   - 批量标定

3. **点云上色系统开发** (Day 3-4)
   - 点云上色ROS节点
   - 彩色地图合并
   - Web查看器

---

## ⚠️ 故障排查

### 问题1: MVS SDK安装失败

**症状**: `dpkg -i` 报错

**解决**:
```bash
sudo apt-get install -f
sudo dpkg -i MVS-*.deb
```

### 问题2: 相机无法ping通

**可能原因**:
1. 网线未连接
2. 相机未通电
3. 网络接口配置错误
4. 相机IP未配置

**诊断**:
```bash
# 检查网络接口
ip addr show enp89s0.301

# 检查物理连接
sudo ethtool enp89s0
# 应显示: Link detected: yes

# 检查交换机端口灯（绿灯常亮）
```

### 问题3: ROS节点启动失败

**症状**: `Camera open failed`

**解决**:
1. 检查相机IP配置是否正确
2. 使用MVS GUI测试相机是否正常
3. 检查防火墙设置:
```bash
sudo ufw status
# 如果enabled，添加规则：
sudo ufw allow from 192.168.3.0/24
```

### 问题4: 图像全黑/过曝

**解决**: 调整曝光参数

编辑 `~/catkin_ws/src/hikrobot_camera/config/camera_1.yaml`:
```yaml
ExposureTime: 15000  # 增加到15ms（如果太暗）
ExposureTime: 5000   # 减少到5ms（如果过曝）
```

重启ROS节点生效。

---

## 📋 验证清单

完成步骤5后，请确认：

- [ ] MVS SDK已安装 (`ls /opt/MVS/`)
- [ ] hikrobot_camera已编译成功
- [ ] VLAN 301网络已配置
- [ ] 相机网络连通 (`ping 192.168.3.101`)
- [ ] ROS话题正常发布 (`rostopic hz /camera_1/image_raw`)
- [ ] 图像质量良好（清晰、曝光适中）

**全部勾选后，即可进入Day 2!**

---

## 📞 技术支持

**日志位置**:
- MVS GUI日志: `/opt/MVS/log/`
- ROS节点日志: `~/.ros/log/latest/`

**系统信息**:
- 服务器OS: Ubuntu 20.04
- ROS版本: Noetic
- Python: 3.8
- 网络: VLAN 301 (192.168.3.0/24)

**联系方式**:
- 项目文档: `~/project_slam/CAMERA_INTEGRATION_STATUS.md`
- 详细计划: `~/project_slam/堆场智能监控系统项目计划_更新版.md`
