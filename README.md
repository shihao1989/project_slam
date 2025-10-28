# 📘 Livox Avia PTP 时间同步完整运维手册

## 目录
1. [系统架构](#系统架构)
2. [启动命令](#启动命令)
3. [监控验证](#监控验证)
4. [故障排查](#故障排查)
5. [日常运维](#日常运维)
6. [系统关闭](#系统关闭)
7. [配置文件](#配置文件)

---

## 系统架构

```
┌─────────────────────────────────────────────────┐
│  服务器 (192.168.2.102)                          │
│  ┌──────────────────────────────────────────┐   │
│  │  PTP Master (ptp4l)                      │   │
│  │  接口: ens49f1.201 (VLAN 201)            │   │
│  │  时钟: /dev/ptp1                         │   │
│  │  端口: UDP 319/320                       │   │
│  └──────────────────────────────────────────┘   │
│                    ↓ PTP 消息                   │
│  ┌──────────────────────────────────────────┐   │
│  │  ROS 系统                                 │   │
│  │  - roscore (端口 11311)                  │   │
│  │  - livox_ros_driver (接收 PTP 时间)     │   │
│  │  - fast_lio (SLAM 建图)                 │   │
│  └──────────────────────────────────────────┘   │
└─────────────────────────────────────────────────┘
                    ↓ 网络
┌─────────────────────────────────────────────────┐
│  Livox Avia (192.168.2.108)                     │
│  - 时间戳类型: PTP (timestamp_type=1)           │
│  - 固件: 11.8.0.6                               │
│  - IMU: 200Hz                                   │
│  - 点云: ~24000点/帧                            │
└─────────────────────────────────────────────────┘
```

---

## 启动命令

### 1️⃣ 启动 PTP 主时钟服务

```bash
# 说明: 在 VLAN 201 网络上启动 PTP 主时钟，为 Livox Avia 提供时间基准
# -i: 指定网络接口 (ens49f1.201 是连接 Livox Avia 的 VLAN 接口)
# -l 6: 日志级别 6 (INFO 级别，显示详细信息)
# -m: 输出日志到 stderr，便于调试
echo "Password@021" | sudo -S ptp4l -i ens49f1.201 -l 6 -m &
```

**预期输出:**
```
ptp4l: selected /dev/ptp1 as PTP clock
ptp4l: port 1: INITIALIZING to LISTENING on INIT_COMPLETE
ptp4l: port 1: LISTENING to MASTER on ANNOUNCE_RECEIPT_TIMEOUT_EXPIRES
ptp4l: assuming the grand master role  # ✅ 成功进入主时钟角色
```

**参数说明:**
- `ptp4l`: Linux PTP 时钟守护进程
- `/dev/ptp1`: 系统选择的硬件 PTP 时钟设备
- `grand master role`: 表示此服务器是时间基准源

---

### 2️⃣ 验证 PTP 服务状态

```bash
# 说明: 检查 PTP 进程是否正在运行
ps aux | grep -E "ptp4l.*201" | grep -v grep
```

**预期输出:**
```
root     3963897  0.0  0.0  3960   896 ?  S  20:16  0:00 ptp4l -i ens49f1.201 -l 6 -m
```

```bash
# 说明: 检查 PTP 协议端口是否在监听
# 319: PTP Event 消息端口
# 320: PTP General 消息端口
echo "Password@021" | sudo -S ss -tulpn | grep -E "(319|320)"
```

**预期输出:**
```
udp  UNCONN  0  0  0.0.0.0%ens49f1.201:319  0.0.0.0:*  users:(("ptp4l",pid=3963897,fd=12))
udp  UNCONN  0  0  0.0.0.0%ens49f1.201:320  0.0.0.0:*  users:(("ptp4l",pid=3963897,fd=13))
```

---

### 3️⃣ 监控 PTP 网络流量

```bash
# 说明: 实时抓取 PTP 消息包，验证主时钟是否正常广播
# -i: 指定监听接口
# -c 10: 只抓取 10 个包后自动停止
# udp port 319 or 320: 过滤 PTP 协议端口
echo "Password@021" | sudo -S tcpdump -i ens49f1.201 -c 10 "udp port 319 or udp port 320"
```

**预期输出:**
```
20:19:22.966480 IP bogon.ptp-event > ptp-primary.mcast.net.ptp-event: UDP, length 44
20:19:22.966529 IP bogon.ptp-general > ptp-primary.mcast.net.ptp-general: UDP, length 44
20:19:23.066206 IP bogon.ptp-event > ptp-primary.mcast.net.ptp-event: UDP, length 44
...
5 packets captured  # ✅ 成功抓取到 PTP 消息
```

---

### 4️⃣ 启动 ROS Master

```bash
# 说明: 启动 ROS 核心服务，管理所有 ROS 节点通信
# 后台运行，日志输出到 /tmp/roscore.log
roscore > /tmp/roscore.log 2>&1 &
```

**验证:**
```bash
# 说明: 检查 ROS Master 是否运行在默认端口 11311
ps aux | grep rosmaster | grep -v grep
```

**预期输出:**
```
fuxin  3987828  1.1  0.0  586424  41680 ?  Ssl  20:20  0:00 /usr/bin/python3 /opt/ros/noetic/bin/rosmaster --core -p 11311
```

---

### 5️⃣ 启动 Livox ROS Driver

```bash
# 说明: 启动 Livox 驱动，接收雷达和 IMU 数据
# 自动加载配置文件: ~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json
source ~/catkin_ws/devel/setup.bash && \
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
```

**配置文件关键参数:**
```json
{
  "lidar_config": [{
    "broadcast_code": "3JEDN8M00186081",  // Livox Avia 设备码
    "enable_connect": true,
    "imu_rate": 200                        // IMU 频率 200Hz
  }],
  "timesync_config": {
    "enable_timesync": true                 // ✅ 必须启用时间同步
  }
}
```

**日志验证 (关键信息):**
```bash
tail -50 /tmp/livox_driver.log | grep -E "timestamp_type|PTP|Connect"
```

**预期关键输出:**
```
Livox SDK version 2.3.0
Device connect true
Lidar[0][3JEDN8M00186081] timestamp_type[1]  # ✅ timestamp_type=1 表示 PTP
```

---

### 6️⃣ 验证 ROS 话题

```bash
# 说明: 列出当前所有 ROS 话题
source ~/catkin_ws/devel/setup.bash && rostopic list
```

**预期输出:**
```
/livox/imu     # IMU 数据话题
/livox/lidar   # 点云数据话题
/rosout
/rosout_agg
```

```bash
# 说明: 查看点云话题的消息头，检查时间戳信息
# --noarr: 不显示数组内容
# -n 1: 只显示一条消息
source ~/catkin_ws/devel/setup.bash && \
timeout 5 rostopic echo /livox/lidar --noarr -n 1 | head -20
```

**预期输出:**
```
header:
  seq: 318
  stamp:
    secs: 1759234938       # 秒部分
    nsecs: 899664164       # 纳秒部分
  frame_id: "livox_frame"
timebase: 1759234938899664202
point_num: 24000             # ✅ 点云数量正常
lidar_id: 0
```

---

### 7️⃣ 启动 FAST-LIO 建图

```bash
# 说明: 启动 FAST-LIO SLAM 算法
# rviz:=false 不启动可视化界面，节省资源
source ~/catkin_ws/devel/setup.bash && \
roslaunch fast_lio mapping_avia.launch rviz:=false > /tmp/fast_lio.log 2>&1 &
```

**日志验证:**
```bash
# 说明: 实时监控 FAST-LIO 运行状态
tail -f /tmp/fast_lio.log
```

**预期输出 (成功):**
```
Multi thread started
p_pre->lidar_type 1
IMU Initial Done                              # ✅ IMU 初始化成功
current scan saved to .../scans_1.pcd
current scan saved to .../scans_2.pcd
current scan saved to .../scans_3.pcd
...                                           # ✅ 持续保存点云，无 "no point skip" 错误
```

**如果出现错误 (旧问题):**
```
[WARN] No point, skip this scan!  # ❌ 时间不同步导致
```

---

## 监控验证

### 🔍 全系统状态检查脚本

```bash
#!/bin/bash
# 说明: 一键检查所有服务状态

echo "========== 1. PTP 服务状态 =========="
ps aux | grep -E "ptp4l.*201" | grep -v grep && echo "✅ PTP 运行中" || echo "❌ PTP 未运行"

echo -e "\n========== 2. PTP 端口监听 =========="
sudo ss -tulpn | grep -E "(319|320)" | head -2

echo -e "\n========== 3. ROS Master 状态 =========="
ps aux | grep rosmaster | grep -v grep && echo "✅ ROS Master 运行中" || echo "❌ ROS Master 未运行"

echo -e "\n========== 4. Livox Driver 状态 =========="
ps aux | grep livox_lidar_publisher | grep -v grep && echo "✅ Livox Driver 运行中" || echo "❌ Livox Driver 未运行"

echo -e "\n========== 5. FAST-LIO 状态 =========="
ps aux | grep fastlio_mapping | grep -v grep && echo "✅ FAST-LIO 运行中" || echo "❌ FAST-LIO 未运行"

echo -e "\n========== 6. Livox Avia 连接 =========="
ping -c 3 192.168.2.108 > /dev/null 2>&1 && echo "✅ Livox Avia 网络连通" || echo "❌ Livox Avia 无法连接"

echo -e "\n========== 7. PTP 时间戳类型 =========="
grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null 2>&1 && echo "✅ PTP 同步已启用" || echo "⚠️  未检测到 PTP 同步"

echo -e "\n========== 8. 点云保存数量 =========="
ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | wc -l | xargs echo "已保存点云文件:"
```

**保存为脚本:**
```bash
# 保存到文件
cat > ~/check_slam_status.sh << 'EOF'
[脚本内容如上]
EOF

# 添加执行权限
chmod +x ~/check_slam_status.sh

# 运行检查
./check_slam_status.sh
```

---

### 📊 性能监控

```bash
# 说明: 监控各进程的 CPU 和内存占用
watch -n 2 'ps aux | grep -E "ptp4l|rosmaster|livox|fastlio" | grep -v grep | awk "{printf \"%-20s CPU:%5s%% MEM:%5s%%\n\", \$11, \$3, \$4}"'
```

**预期输出:**
```
ptp4l                CPU:  0.0% MEM:  0.0%
rosmaster            CPU:  1.1% MEM:  0.0%
livox_lidar_publisher CPU:  3.5% MEM:  0.0%
fastlio_mapping      CPU: 39.9% MEM:  0.0%
```

---

## 故障排查

### ❌ 问题 1: "no point skip this scan" 错误

**原因:** IMU 和 LiDAR 时间戳不同步

**检查命令:**
```bash
# 1. 检查 PTP 服务是否运行
ps aux | grep ptp4l | grep 201

# 2. 检查 timestamp_type 是否为 1
grep "timestamp_type" /tmp/livox_driver.log | tail -1
```

**如果 timestamp_type 不是 1:**
```bash
# 修改配置文件启用时间同步
sed -i 's/"enable_timesync": false/"enable_timesync": true/' \
  ~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json

# 重启 Livox Driver
killall -9 livox_lidar_publisher
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
```

---

### ❌ 问题 2: Livox Avia 无法连接

**检查步骤:**

1. **网络连通性:**
```bash
# 说明: 测试到 Livox Avia 的网络连接
ping -c 5 192.168.2.108
```

2. **VLAN 接口状态:**
```bash
# 说明: 检查 VLAN 201 接口是否启动
ip addr show ens49f1.201
```

**预期输出:**
```
ens49f1.201: ... state UP ...
    inet 192.168.2.102/24 ...
```

3. **交换机端口状态:**
```bash
# 说明: SSH 到交换机检查端口
ssh sshuser@192.168.2.1
# 密码: Password@021

# 在交换机上执行
display interface GigabitEthernet 1/0/10
```

---

### ❌ 问题 3: ROS 话题无数据

**检查命令:**
```bash
# 1. 检查话题是否存在
source ~/catkin_ws/devel/setup.bash
rostopic list | grep livox

# 2. 检查话题频率
rostopic hz /livox/lidar
```

**预期输出:**
```
average rate: 10.002
```

**如果无输出:**
```bash
# 检查 Livox Driver 日志
tail -50 /tmp/livox_driver.log
```

---

### ❌ 问题 4: PTP 主时钟无法启动

**检查步骤:**

1. **网卡是否支持硬件时间戳:**
```bash
# 说明: 检查网卡时间戳能力
sudo ethtool -T ens49f1
```

**预期包含:**
```
SOF_TIMESTAMPING_SOFTWARE
SOF_TIMESTAMPING_RAW_HARDWARE
```

2. **PTP 时钟设备是否存在:**
```bash
# 说明: 列出系统 PTP 时钟设备
ls -l /dev/ptp*
```

**预期输出:**
```
/dev/ptp0
/dev/ptp1
```

---

## 日常运维

### 🚀 系统启动顺序 (完整流程)

```bash
#!/bin/bash
# 说明: SLAM 系统完整启动脚本
# 保存为: ~/start_slam_system.sh

set -e  # 遇到错误立即退出

echo "===== 1. 启动 PTP 主时钟 ====="
echo "Password@021" | sudo -S ptp4l -i ens49f1.201 -l 6 -m > /tmp/ptp4l.log 2>&1 &
sleep 3

echo "===== 2. 验证 PTP 状态 ====="
if ps aux | grep -E "ptp4l.*201" | grep -v grep > /dev/null; then
    echo "✅ PTP 启动成功"
else
    echo "❌ PTP 启动失败"
    exit 1
fi

echo "===== 3. 启动 ROS Master ====="
if ! ps aux | grep rosmaster | grep -v grep > /dev/null; then
    roscore > /tmp/roscore.log 2>&1 &
    sleep 5
fi
echo "✅ ROS Master 运行中"

echo "===== 4. 启动 Livox Driver ====="
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
sleep 10

echo "===== 5. 验证 timestamp_type ====="
if grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null; then
    echo "✅ PTP 时间同步已启用"
else
    echo "⚠️  警告: 未检测到 PTP 同步"
fi

echo "===== 6. 启动 FAST-LIO ====="
roslaunch fast_lio mapping_avia.launch rviz:=false > /tmp/fast_lio.log 2>&1 &
sleep 5

echo "===== 7. 最终状态检查 ====="
ps aux | grep -E "ptp4l|rosmaster|livox|fastlio" | grep -v grep

echo "===== ✅ 系统启动完成 ====="
echo "日志文件:"
echo "  - PTP:    /tmp/ptp4l.log"
echo "  - ROS:    /tmp/roscore.log"
echo "  - Livox:  /tmp/livox_driver.log"
echo "  - SLAM:   /tmp/fast_lio.log"
```

**使用方法:**
```bash
chmod +x ~/start_slam_system.sh
./start_slam_system.sh
```

---

### 📈 实时日志监控

```bash
# 说明: 在多个终端中同时监控各服务日志

# 终端 1: PTP 日志
tail -f /tmp/ptp4l.log | grep -E "grand master|MASTER|sync"

# 终端 2: Livox Driver 日志
tail -f /tmp/livox_driver.log | grep -v "Open  fail"

# 终端 3: FAST-LIO 日志
tail -f /tmp/fast_lio.log | grep -E "IMU|saved|WARN|ERROR"

# 或使用 tmux 在一个窗口查看
tmux new-session \; \
  split-window -h \; \
  split-window -v \; \
  select-pane -t 0 \; send-keys "tail -f /tmp/ptp4l.log" C-m \; \
  select-pane -t 1 \; send-keys "tail -f /tmp/livox_driver.log" C-m \; \
  select-pane -t 2 \; send-keys "tail -f /tmp/fast_lio.log" C-m
```

---

### 🔄 服务重启

```bash
# 说明: 重启单个服务的命令

# 重启 PTP (如果时间漂移)
killall ptp4l
echo "Password@021" | sudo -S ptp4l -i ens49f1.201 -l 6 -m &

# 重启 Livox Driver (如果设备断连)
killall -9 livox_lidar_publisher
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &

# 重启 FAST-LIO (如果建图异常)
killall -9 fastlio_mapping
source ~/catkin_ws/devel/setup.bash
roslaunch fast_lio mapping_avia.launch rviz:=false > /tmp/fast_lio.log 2>&1 &
```

---

## 系统关闭

### 🛑 优雅关闭流程

```bash
#!/bin/bash
# 说明: 安全关闭 SLAM 系统所有服务
# 保存为: ~/stop_slam_system.sh

echo "===== 1. 停止 FAST-LIO ====="
killall fastlio_mapping
sleep 2

echo "===== 2. 停止 Livox Driver ====="
killall livox_lidar_publisher roslaunch
sleep 2

echo "===== 3. 停止 ROS Master ====="
killall rosmaster roscore
sleep 2

echo "===== 4. 停止 PTP 服务 ====="
echo "Password@021" | sudo -S killall ptp4l

echo "===== 5. 验证所有服务已停止 ====="
if ps aux | grep -E "ptp4l|rosmaster|livox|fastlio" | grep -v grep; then
    echo "⚠️  警告: 仍有服务运行"
else
    echo "✅ 所有服务已停止"
fi

echo "===== 6. 清理日志 (可选) ====="
# rm -f /tmp/ptp4l.log /tmp/roscore.log /tmp/livox_driver.log /tmp/fast_lio.log

echo "===== ✅ 系统已关闭 ====="
```

**使用方法:**
```bash
chmod +x ~/stop_slam_system.sh
./stop_slam_system.sh
```

---

## 配置文件

### 📄 系统配置文件位置

```bash
# PTP 配置 (如使用配置文件模式)
/etc/linuxptp/ptp4l_master_lidar.conf

# Livox Driver 配置
~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json

# FAST-LIO 配置
~/catkin_ws/src/FAST_LIO/config/avia.yaml

# 点云输出目录
~/catkin_ws/src/FAST_LIO/PCD/

# 日志文件位置
/tmp/ptp4l.log          # PTP 主时钟日志
/tmp/roscore.log        # ROS Master 日志
/tmp/livox_driver.log   # Livox 驱动日志
/tmp/fast_lio.log       # FAST-LIO 建图日志
```

---

### 🔧 关键配置参数

**Livox Driver 配置 (`livox_lidar_config.json`):**
```json
{
  "lidar_config": [{
    "broadcast_code": "3JEDN8M00186081",
    "enable_connect": true,
    "return_mode": 0,
    "coordinate": 0,
    "imu_rate": 200,
    "extrinsic_parameter_source": 0,
    "enable_high_sensitivity": false
  }],
  "timesync_config": {
    "enable_timesync": true,        // ⚠️ 必须为 true 启用 PTP
    "device_name": "",               // PTP 模式下留空
    "comm_device_type": 0,
    "baudrate_index": 2,
    "parity_index": 0
  }
}
```

**FAST-LIO 配置 (`avia.yaml`):**
```yaml
common:
  lid_topic: "/livox/lidar"
  imu_topic: "/livox/imu"
  time_sync_en: false              # PTP 已处理时间同步，此处可为 false
  time_offset_lidar_to_imu: 0.0

preprocess:
  lidar_type: 1                    # 1 = Livox 系列
  scan_line: 6
  blind: 1.0                       # 盲区 1 米

mapping:
  extrinsic_est_en: true           # 启用外参自动标定
  fov_degree: 90
  det_range: 200.0
  gyr_cov: 0.1
  acc_cov: 0.1
  b_gyr_cov: 0.0001
  b_acc_cov: 0.0001

pcd_save:
  pcd_save_en: true                # 启用点云保存
  interval: 100                    # 每 100 帧保存一次
```

---

## 🚀 项目迁移与部署指南

### 📦 系统环境要求

**操作系统：**
- Ubuntu 20.04 LTS (Focal Fossa)
- 内核版本：5.15+ （支持硬件时间戳的网卡驱动）

**硬件要求：**
- CPU：4 核心或以上（推荐 8 核心+）
- 内存：8GB 或以上（推荐 16GB+）
- 网卡：支持 IEEE 1588 PTP 硬件时间戳（Intel I350、X710 等）
- 存储：至少 50GB 可用空间（点云数据存储）

**网络配置：**
- VLAN 支持（用于 Livox Avia 通信）
- 静态 IP 配置能力
- PTP 端口开放：UDP 319/320

---

### 📚 依赖软件清单

#### 1️⃣ 系统级依赖

```bash
# 更新系统
sudo apt update && sudo apt upgrade -y

# 安装基础工具
sudo apt install -y \
    build-essential \
    cmake \
    git \
    wget \
    curl \
    vim \
    net-tools \
    iproute2 \
    vlan \
    ethtool

# 安装 PTP 时间同步工具
sudo apt install -y linuxptp

# 验证版本
dpkg -l | grep linuxptp
# 应显示: linuxptp 1.9.2-1ubuntu0.1 或更高版本
```

#### 2️⃣ ROS Noetic 完整安装

```bash
# 设置 ROS 软件源
sudo sh -c 'echo "deb http://packages.ros.org/ros/ubuntu $(lsb_release -sc) main" > /etc/apt/sources.list.d/ros-latest.list'

# 添加密钥
curl -s https://raw.githubusercontent.com/ros/rosdistro/master/ros.asc | sudo apt-key add -

# 安装 ROS Noetic 桌面完整版
sudo apt update
sudo apt install -y ros-noetic-desktop-full

# 初始化 rosdep
sudo apt install -y python3-rosdep
sudo rosdep init
rosdep update

# 配置环境变量
echo "source /opt/ros/noetic/setup.bash" >> ~/.bashrc
source ~/.bashrc

# 安装 ROS 构建工具
sudo apt install -y \
    python3-rosinstall \
    python3-rosinstall-generator \
    python3-wstool \
    build-essential

# 安装 PCL 点云库支持
sudo apt install -y \
    ros-noetic-pcl-ros \
    ros-noetic-pcl-conversions \
    libpcl-dev

# 验证安装
rosversion -d
# 应显示: noetic
```

#### 3️⃣ 额外依赖库

```bash
# Eigen3 矩阵库
sudo apt install -y libeigen3-dev

# OpenCV (如需可视化)
sudo apt install -y libopencv-dev

# Boost 库
sudo apt install -y libboost-all-dev

# 其他工具
sudo apt install -y \
    tmux \
    htop \
    iotop
```

---

### 🗂️ ROS 工作空间配置

#### 1️⃣ 创建 Catkin 工作空间

```bash
# 创建工作空间目录
mkdir -p ~/catkin_ws/src
cd ~/catkin_ws/src

# 初始化工作空间
catkin_init_workspace

# 编译（创建基础结构）
cd ~/catkin_ws
catkin_make

# 配置环境变量
echo "source ~/catkin_ws/devel/setup.bash" >> ~/.bashrc
source ~/.bashrc
```

#### 2️⃣ 克隆项目源码

```bash
cd ~/catkin_ws/src

# 克隆 Livox ROS Driver
git clone https://github.com/Livox-SDK/livox_ros_driver.git
cd livox_ros_driver
# 切换到稳定分支（可选）
# git checkout v2.6.0
cd ..

# 克隆 FAST-LIO
git clone https://github.com/hku-mars/FAST_LIO.git
cd FAST_LIO
# 注意：使用原始仓库，已包含所有必要依赖
cd ..

# 克隆 Livox SDK2（Livox Driver 依赖）
git clone https://github.com/Livox-SDK/Livox-SDK2.git
cd Livox-SDK2
mkdir build && cd build
cmake .. && make
sudo make install
cd ~/catkin_ws/src
```

#### 3️⃣ 编译 ROS 工作空间

```bash
cd ~/catkin_ws

# 安装依赖
rosdep install --from-paths src --ignore-src -r -y

# 编译整个工作空间
catkin_make

# 如果编译失败，尝试单独编译
# catkin_make -DCATKIN_WHITELIST_PACKAGES="livox_ros_driver"
# catkin_make -DCATKIN_WHITELIST_PACKAGES="fast_lio"
# catkin_make -DCATKIN_WHITELIST_PACKAGES=""

# 重新加载环境
source devel/setup.bash

# 验证编译结果
rospack list | grep -E "livox|fast_lio"
# 应显示:
#   fast_lio /home/fuxin/catkin_ws/src/FAST_LIO
#   livox_ros_driver /home/fuxin/catkin_ws/src/livox_ros_driver
```

---

### ⚙️ 关键配置文件迁移

#### 1️⃣ Livox Driver 配置

**文件位置：** `~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json`

```json
{
  "lidar_config": [
    {
      "broadcast_code": "3JEDN8M00186081",  // ⚠️ 替换为你的设备 SN
      "enable_connect": true,
      "return_mode": 0,
      "coordinate": 0,
      "imu_rate": 200,
      "extrinsic_parameter_source": 0,
      "enable_high_sensitivity": false
    }
  ],
  "timesync_config": {
    "enable_timesync": true,  // ⚠️ 必须启用 PTP
    "device_name": "",
    "comm_device_type": 0,
    "baudrate_index": 2,
    "parity_index": 0
  }
}
```

#### 2️⃣ FAST-LIO 启动文件

**文件位置：** `~/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch`

```xml
<launch>
  <arg name="rviz" default="true" />

  <rosparam command="load" file="$(find fast_lio)/config/avia.yaml" />

  <param name="feature_extract_enable" type="bool" value="0"/>
  <param name="point_filter_num" type="int" value="3"/>
  <param name="max_iteration" type="int" value="3" />
  <param name="filter_size_surf" type="double" value="0.5" />
  <param name="filter_size_map" type="double" value="0.5" />
  <param name="cube_side_length" type="double" value="1000" />
  <param name="runtime_pos_log_enable" type="bool" value="0" />

  <node pkg="fast_lio" type="fastlio_mapping" name="laserMapping" output="screen" />

  <group if="$(arg rviz)">
    <node launch-prefix="nice" pkg="rviz" type="rviz" name="rviz"
          args="-d $(find fast_lio)/rviz_cfg/loam_livox.rviz" />
  </group>
</launch>
```

#### 3️⃣ 网络配置

**VLAN 201 配置文件：** `/etc/netplan/01-network-manager-all.yaml`（示例）

```yaml
network:
  version: 2
  renderer: NetworkManager
  ethernets:
    ens49f1:
      dhcp4: no

  vlans:
    ens49f1.201:
      id: 201
      link: ens49f1
      addresses:
        - 192.168.2.102/24
```

应用配置：
```bash
sudo netplan apply
ip addr show ens49f1.201
```

---

### 📋 完整迁移检查清单

#### 阶段 1: 系统准备
- [ ] Ubuntu 20.04 LTS 安装完成
- [ ] 系统更新到最新
- [ ] 网卡支持 PTP 硬件时间戳（`ethtool -T <网卡名>`）
- [ ] VLAN 网络配置完成（192.168.2.0/24）
- [ ] Livox Avia 网络连通（`ping 192.168.2.108`）

#### 阶段 2: 软件安装
- [ ] linuxptp 安装（v1.9.2+）
- [ ] ROS Noetic Desktop Full 安装
- [ ] PCL、Eigen3、OpenCV 等依赖库安装
- [ ] Catkin 工作空间创建

#### 阶段 3: 代码部署
- [ ] Livox-SDK2 编译安装
- [ ] livox_ros_driver 克隆并编译
- [ ] FAST_LIO 克隆并编译
- [ ] 配置文件修改（broadcast_code、enable_timesync）

#### 阶段 4: 功能验证
- [ ] PTP 主时钟启动（`ptp4l -i ens49f1.201 -l 6 -m`）
- [ ] PTP 达到 MASTER 状态
- [ ] roscore 正常启动
- [ ] Livox Driver 连接成功（`timestamp_type[1]`）
- [ ] FAST-LIO 建图正常（无 "no point skip" 错误）
- [ ] 点云文件正常保存

#### 阶段 5: 脚本部署
- [ ] 复制 `start_slam_system.sh` 到目标服务器
- [ ] 复制 `stop_slam_system.sh` 到目标服务器
- [ ] 复制 `check_slam_status.sh` 到目标服务器
- [ ] 设置脚本可执行权限（`chmod +x *.sh`）
- [ ] 测试启动/停止流程

---

### 🔧 一键部署脚本

创建文件 `deploy_slam_system.sh`：

```bash
#!/bin/bash
# SLAM 系统一键部署脚本
set -e

echo "=========================================="
echo "  Livox Avia SLAM 系统自动部署"
echo "=========================================="

# 检查操作系统
if [ "$(lsb_release -cs)" != "focal" ]; then
    echo "❌ 错误: 需要 Ubuntu 20.04 (Focal)"
    exit 1
fi

# 安装系统依赖
echo "===== 1. 安装系统依赖 ====="
sudo apt update
sudo apt install -y build-essential cmake git linuxptp \
    libeigen3-dev libopencv-dev libboost-all-dev

# 安装 ROS Noetic
echo "===== 2. 安装 ROS Noetic ====="
if ! command -v rosversion &> /dev/null; then
    sudo sh -c 'echo "deb http://packages.ros.org/ros/ubuntu focal main" > /etc/apt/sources.list.d/ros-latest.list'
    curl -s https://raw.githubusercontent.com/ros/rosdistro/master/ros.asc | sudo apt-key add -
    sudo apt update
    sudo apt install -y ros-noetic-desktop-full
    sudo apt install -y python3-rosdep python3-rosinstall python3-rosinstall-generator python3-wstool
    sudo rosdep init
    rosdep update
    echo "source /opt/ros/noetic/setup.bash" >> ~/.bashrc
fi

# 创建工作空间
echo "===== 3. 创建 Catkin 工作空间 ====="
mkdir -p ~/catkin_ws/src
cd ~/catkin_ws/src
catkin_init_workspace

# 克隆项目
echo "===== 4. 克隆项目源码 ====="
[ ! -d "Livox-SDK2" ] && git clone https://github.com/Livox-SDK/Livox-SDK2.git
[ ! -d "livox_ros_driver" ] && git clone https://github.com/Livox-SDK/livox_ros_driver.git
[ ! -d "FAST_LIO" ] && git clone https://github.com/hku-mars/FAST_LIO.git

# 编译 Livox SDK2
echo "===== 5. 编译 Livox SDK2 ====="
cd Livox-SDK2
mkdir -p build && cd build
cmake .. && make
sudo make install

# 编译 ROS 工作空间
echo "===== 6. 编译 ROS 工作空间 ====="
cd ~/catkin_ws
source /opt/ros/noetic/setup.bash
catkin_make
echo "source ~/catkin_ws/devel/setup.bash" >> ~/.bashrc

echo ""
echo "===== ✅ 部署完成 ====="
echo ""
echo "后续步骤："
echo "1. 修改配置文件中的 broadcast_code"
echo "2. 配置 VLAN 网络 (192.168.2.102/24)"
echo "3. 启动系统: ./start_slam_system.sh"
```

使用方法：
```bash
wget <脚本URL> -O deploy_slam_system.sh
chmod +x deploy_slam_system.sh
./deploy_slam_system.sh
```

---

### 📤 项目打包导出

```bash
# 导出整个 ROS 工作空间（不含编译产物）
cd ~
tar -czf slam_workspace_src.tar.gz \
    --exclude='build' \
    --exclude='devel' \
    --exclude='.git' \
    catkin_ws/src/

# 导出配置文件
tar -czf slam_configs.tar.gz \
    catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json \
    catkin_ws/src/FAST_LIO/config/avia.yaml \
    catkin_ws/src/FAST_LIO/launch/mapping_avia.launch

# 导出运维脚本
tar -czf slam_scripts.tar.gz \
    data_sda/project_slam/*.sh \
    data_sda/project_slam/README.md

# 传输到新服务器
scp slam_*.tar.gz user@new-server:/home/user/
```

### 📥 项目导入恢复

```bash
# 在新服务器上
cd ~

# 解压源码
tar -xzf slam_workspace_src.tar.gz

# 解压配置
tar -xzf slam_configs.tar.gz -C catkin_ws/src/

# 解压脚本
mkdir -p ~/slam_scripts
tar -xzf slam_scripts.tar.gz -C ~/slam_scripts/

# 重新编译
cd ~/catkin_ws
source /opt/ros/noetic/setup.bash
catkin_make
source devel/setup.bash

# 验证
rospack list | grep -E "livox|fast_lio"
```

---

### 🔍 故障排查：依赖问题

#### 问题 1: catkin_make 编译失败

```bash
# 清理编译缓存
cd ~/catkin_ws
rm -rf build devel
catkin_make

# 检查依赖
rosdep check --from-paths src --ignore-src
rosdep install --from-paths src --ignore-src -r -y
```

#### 问题 2: Livox SDK2 链接错误

```bash
# 重新安装 SDK
cd ~/catkin_ws/src/Livox-SDK2
rm -rf build
mkdir build && cd build
cmake .. && make
sudo make install
sudo ldconfig  # 刷新动态链接库缓存
```

#### 问题 3: PCL 版本不兼容

```bash
# 检查 PCL 版本
pkg-config --modversion pcl

# ROS Noetic 需要 PCL 1.10+
sudo apt install -y ros-noetic-pcl-ros libpcl-dev
```

---

## 快速参考命令卡片

```bash
# ========== 启动服务 ==========
# PTP
sudo ptp4l -i ens49f1.201 -l 6 -m &

# ROS
roscore &

# Livox
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch &

# FAST-LIO
roslaunch fast_lio mapping_avia.launch rviz:=false &

# ========== 检查状态 ==========
# 所有进程
ps aux | grep -E "ptp4l|rosmaster|livox|fastlio" | grep -v grep

# PTP 时间戳
grep "timestamp_type" /tmp/livox_driver.log | tail -1

# 网络连接
ping 192.168.2.108

# ROS 话题
rostopic list
rostopic hz /livox/lidar

# 点云文件数量
ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd | wc -l

# ========== 停止服务 ==========
killall fastlio_mapping
killall livox_lidar_publisher
killall rosmaster
sudo killall ptp4l

# ========== 日志查看 ==========
tail -f /tmp/ptp4l.log
tail -f /tmp/livox_driver.log
tail -f /tmp/fast_lio.log
```

---

## 验证成功的标志

### ✅ 系统正常运行的指标

1. **PTP 同步成功:**
   - 日志显示: `ptp4l: assuming the grand master role`
   - 端口监听: UDP 319/320 在 `ens49f1.201` 上
   - 网络抓包: 能捕获到 PTP 消息

2. **Livox Avia 同步成功:**
   - 日志显示: `timestamp_type[1]`
   - 设备连接: `Device connect true`
   - 点云数据: `point_num: 24000`

3. **FAST-LIO 运行正常:**
   - 日志显示: `IMU Initial Done`
   - 无错误: 没有 "no point skip this scan" 警告
   - 点云保存: 持续输出 `current scan saved to .../scans_X.pcd`

4. **系统整体健康:**
   - CPU 使用率: FAST-LIO ~40%, 其他进程 <5%
   - 内存使用: 所有进程总计 < 2GB
   - 网络延迟: ping 192.168.2.108 < 3ms
   - 点云频率: ~10 Hz

---

## 技术支持

### 📞 联系信息

- **技术负责人:** 系统管理员
- **网络配置:** 参考 `H3C_config.md`
- **问题报告:** 记录详细日志和错误信息

### 📚 参考资料

- [Livox SDK 官方文档](https://github.com/Livox-SDK/Livox-SDK)
- [FAST-LIO 项目](https://github.com/hku-mars/FAST_LIO)
- [Linux PTP 项目](https://linuxptp.sourceforge.net/)
- [ROS Noetic 文档](http://wiki.ros.org/noetic)

---

**文档版本:** v1.0
**最后更新:** 2025-09-30
**问题根源:** IMU 与 LiDAR 时间戳不同步导致 "no point skip this scan"
**解决方案:** 通过 PTP 网络协议提供统一时间基准 (timestamp_type=1)
**验证状态:** ✅ 系统成功运行，FAST-LIO 正常建图