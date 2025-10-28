# H3C交换机配置文档
# H3C Switch Configuration Documentation

**创建日期**: 2025-09-22
**项目**: LiDAR P1 Port Monitoring System
**配置版本**: v1.0

## 📋 配置概览

### 系统信息
- **交换机型号**: H3C (通过SSH管理)
- **管理用户**: `sshuser`
- **管理密码**: `Password@021`
- **SSH端口**: 22

### 网络架构
```
服务器 (192.168.x.102) ←→ H3C交换机 ←→ 传感器设备
                ↓
            VLAN分离网络
```

## 🌐 VLAN配置详情

### VLAN 101 - RSlidar传感器网络
```yaml
网段: 192.168.1.0/24
网关: 192.168.1.1 (交换机)
服务器IP: 192.168.1.102
用途: RSlidar传感器数据传输
端口: GE1/0/7 (RSlidar-01), GE1/0/8 (RSlidar-02)
状态: ✅ 激活
```

### VLAN 201 - Livox Avia传感器网络
```yaml
网段: 192.168.2.0/24
网关: 192.168.2.1 (交换机 SVI，可选)
服务器IP: 192.168.2.102
用途: Livox Avia激光雷达数据传输
端口: GE1/0/10 (Livox Avia SN后缀08)
状态: ✅ 已激活并测试通过
```

### VLAN 400 - 管理网络
```yaml
网段: 192.168.100.0/24
网关: 192.168.100.1 (交换机)
服务器IP: 192.168.100.102
用途: 网络设备管理
状态: ⚠️ 网关暂无响应
```

### VLAN 301 - 相机网络
```yaml
网段: 192.168.50.0/24
网关: 192.168.50.1 (交换机)
服务器IP: 192.168.50.102
用途: Hikvision相机数据传输
端口: GE1/0/13 (Camera01)
状态: ⏸️ 待激活
```

### VLAN 500 - PTP时间同步
```yaml
网段: 192.168.50.0/24
网关: 192.168.50.1 (交换机)
服务器IP: 192.168.50.102
用途: PTP精确时间协议同步
状态: ✅ 已连接NTP服务器
```

## 🔧 服务器网络配置

### VLAN接口配置
```bash
# VLAN 101 - RSlidar网络
ens49f1.101: 192.168.1.102/24

# VLAN 201 - Livox Avia网络
ens49f1.201: 192.168.2.102/24  # 建议配置，可根据现场网关规划调整

# VLAN 400 - 管理网络
ens49f1.400: 192.168.100.102/24

# VLAN 500 - PTP时间同步
ens49f1.500: 192.168.50.102/24
```

### 路由配置
```bash
# RSlidar网段路由
192.168.1.0/24 via 192.168.1.1 dev ens49f1.101

# Livox Avia网段路由
192.168.2.0/24 via 192.168.2.1 dev ens49f1.201

# 管理网段路由
192.168.100.0/24 via 192.168.100.1 dev ens49f1.400

# PTP网段路由
192.168.50.0/24 via 192.168.50.1 dev ens49f1.500
```

## ⏰ PTP时间同步配置

### 时间同步架构
```
H3C NTP服务器(192.168.50.1) → 系统时钟(NTP) → RSlidar设备(PTP)
```

### PTP主服务配置 ✅
- **配置文件**: `/etc/linuxptp/ptp4l_master_lidar.conf`
- **工作模式**: Master mode (提供时间同步给RSlidar)
- **传输协议**: UDPv4
- **延迟机制**: End-to-End (E2E)
- **PTP接口**: ens49f1.101 (VLAN 101 - RSlidar网段)
- **时钟等级**: clockClass=6 (高精度时钟源)
- **优先级**: priority1=64 (高优先级主时钟)

### PTP备用配置
- **Slave配置**: `/etc/linuxptp/ptp4l_lidar.conf` (备用配置)
- **VLAN 500接口**: ens49f1.500 (连接H3C NTP服务器)

### PTP服务管理
```bash
# 启动PTP主服务 (当前运行中)
sudo ptp4l -f /etc/linuxptp/ptp4l_master_lidar.conf -i ens49f1.101 -m

# systemd自动启动服务
sudo systemctl start ptp4l-master-lidar.service
sudo systemctl enable ptp4l-master-lidar.service
sudo systemctl status ptp4l-master-lidar.service

# 监控PTP消息
sudo tcpdump -i ens49f1.101 udp port 319 or udp port 320
```

### 时间同步验证 ✅
```bash
# 系统时间同步状态
timedatectl status
# System clock synchronized: yes
# NTP service: active

# PTP端口监听状态
ss -tulpn | grep -E "(319|320)"
# udp UNCONN 0.0.0.0%ens49f1.101:319 (PTP event)
# udp UNCONN 0.0.0.0%ens49f1.101:320 (PTP general)

# PTP主时钟状态
# ptp4l: assuming the grand master role ✅
```

## 🔌 物理端口映射

### 交换机端口状态
| 端口 | VLAN | 设备 | 状态 | IP地址 |
|------|------|------|------|--------|
| GE1/0/7 | 101 | RSlidar-helios32-01 | ✅ UP | - |
| GE1/0/8 | 102 | RSlidar-helios32-02 | ❌ DOWN | 192.168.1.202 |
| GE1/0/10 | 201 | Livox Avia (SN后缀08) | ✅ UP | 192.168.2.108 |
| GE1/0/13 | 301 | Hikvision camera01 | ❌ DOWN | - |

## 🎯 已接入设备状态

### RSlidar传感器
- **RSlidar-01**: 192.168.1.200 ✅ 已接入并测试通过
- **RSlidar-02**: 192.168.1.201 ⏸️ 设备未接入
- **RSlidar-03**: 192.168.1.202 ⏸️ 设备未接入

### Livox激光雷达
- **Livox Avia**: 192.168.2.108 ✅ 已接入并测试通过 (延迟<2ms)

### 网络连通性测试结果
```bash
✅ 192.168.1.1     - VLAN 101网关连通
✅ 192.168.1.200   - RSlidar-01设备连通
✅ 192.168.2.108   - Livox Avia设备连通 (延迟1-3ms)
✅ 192.168.50.1    - VLAN 500 PTP网关连通
❌ 192.168.100.1   - VLAN 400管理网关无响应
❌ 192.168.1.201   - RSlidar-02设备未接入
❌ 192.168.1.202   - RSlidar-03设备未接入
```

## 🚀 快速连接指南

### SSH连接交换机
```bash
# 连接命令
ssh sshuser@192.168.1.1

# 密码: Password@021

# 常用查看命令
display version                    # 查看设备版本
display interface brief           # 查看接口状态
display vlan all                  # 查看VLAN配置
display current-configuration     # 查看当前配置
```

### 激活端口命令
```bash
# 激活RSlidar-02端口
interface GE1/0/8
undo shutdown
port access vlan 102

# 激活Livox Avia端口 (VLAN 201)
interface GE1/0/10
undo shutdown
port access vlan 201

# 激活相机端口
interface GE1/0/13
undo shutdown
port access vlan 301

# 保存配置
save
```

### 🛰️ Livox Avia接入步骤
1. **创建或确认VLAN 201** ✅
   ```bash
   system-view
   vlan 201
   quit
   ```
2. **配置GE1/0/10为接入端口** ✅
   ```bash
   interface GigabitEthernet 1/0/10
   undo shutdown
   port link-type access
   port access vlan 201
   quit
   save
   ```
3. **配置GE1/0/1 Trunk端口允许VLAN 201通过** ✅
   ```bash
   interface GigabitEthernet 1/0/1
   port trunk permit vlan 201
   quit
   save
   ```
4. **服务器侧子接口配置** ✅
   - 接口：ens49f1.201
   - IP地址：192.168.2.102/24
   - 状态：UP，已测试通过
5. **Livox设备网络确认** ✅
   - 设备IP：192.168.2.108
   - 连通性测试：成功
   - 平均延迟：1-2ms
   - 丢包率：0%

## 🔧 故障排除

### 常见问题及解决方案

#### 1. VLAN 400管理网关无响应
```bash
# 可能原因：交换机端口未激活
# 解决方案：SSH到交换机激活相应端口
```

#### 2. RSlidar设备连接失败
```bash
# 检查物理连接
ping 192.168.1.200

# 检查VLAN配置
ip addr show ens49f1.101

# 检查交换机端口状态
ssh sshuser@192.168.1.1 "display interface brief"
```

#### 3. PTP时间同步异常
```bash
# 检查PTP服务状态
sudo systemctl status ptp4l

# 查看PTP同步日志
sudo journalctl -u ptp4l -f

# 重启PTP服务
sudo systemctl restart ptp4l
```

## 📊 配置检查清单

### ✅ 已完成配置
- [x] H3C交换机SSH连接
- [x] VLAN 101 RSlidar网络配置
- [x] VLAN 500 PTP时间同步配置
- [x] RSlidar-01设备连接验证
- [x] PTP主服务安装和配置 ✅
- [x] 网络路由配置
- [x] systemd-timesyncd NTP配置
- [x] PTP主时钟服务运行中 ✅
- [x] PTP服务自动启动配置 ✅
- [x] Livox Avia VLAN 201网络配置 ✅
- [x] Livox Avia设备连通性验证 ✅
- [x] Livox SDK 安装 ✅
- [x] Livox ROS Driver 安装和配置 ✅
- [x] Livox Avia 数据采集测试 ✅

### ⏸️ 待完成配置
- [ ] VLAN 400管理网络端口激活
- [ ] VLAN 301相机网络端口激活
- [ ] RSlidar-02设备接入
- [ ] RSlidar-03设备接入
- [ ] 相机设备接入

## 📝 配置备份

### 网络配置备份脚本
位置: `/tmp/h3c_network_final_config.sh`

### PTP配置备份
位置: `/etc/linuxptp/ptp4l_lidar.conf`

## 🔄 下一步计划

1. **激活剩余端口**: SSH到交换机激活VLAN 400和301相关端口
2. **接入更多传感器**: 配置RSlidar-02和RSlidar-03设备
3. **相机系统集成**: 配置和测试Hikvision相机连接
4. **监控系统**: 建立网络状态监控和告警机制

## 📦 Livox Avia ROS Driver 配置详情

### 安装路径
- **Livox SDK**: `/home/fuxin/Livox-SDK`
- **Catkin 工作空间**: `/home/fuxin/catkin_ws`
- **配置文件**: `/home/fuxin/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json`

### Livox Avia 设备信息
- **广播码**: 3JEDN8M00186081
- **IP地址**: 192.168.2.108
- **固件版本**: 11.8.0.6
- **IMU频率**: 200Hz
- **设备类型**: Type 7 (Avia)

### ROS话题
```bash
/livox/lidar  # 点云数据 (CustomMsg格式, ~24000点/帧)
/livox/imu    # IMU数据 (200Hz)
```

### 启动命令
```bash
# 终端1: 启动 Livox ROS Driver
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch

# 终端2: 查看话题
rostopic list
rostopic hz /livox/lidar
rostopic echo /livox/lidar

# 使用RViz可视化
roslaunch livox_ros_driver livox_lidar_rviz.launch
```

### 验证结果 ✅
- **设备连接**: 成功发现并连接设备
- **点云数据**: 正常接收，约24000点/帧
- **IMU数据**: 正常接收，200Hz频率
- **坐标系**: livox_frame
- **数据端口**: 56001
- **命令端口**: 55501

## 🚀 FAST_LIO 集成配置

### 安装信息
- **FAST_LIO路径**: `/home/fuxin/catkin_ws/src/FAST_LIO`
- **版本**: Latest (从 GitHub 主分支)
- **依赖**: ikd-Tree (已初始化子模块)
- **编译状态**: ✅ 成功

### 配置文件
- **Avia配置**: `/home/fuxin/catkin_ws/src/FAST_LIO/config/avia.yaml`
- **LiDAR类型**: 1 (Livox系列)
- **盲区**: 4米
- **视场角**: 90度
- **检测范围**: 450米
- **外参估计**: 禁用

### ROS话题映射
FAST_LIO 配置已完美匹配 Livox Driver 话题：
```yaml
lid_topic: "/livox/lidar"  ✅
imu_topic: "/livox/imu"    ✅
```

### FAST_LIO 输出话题
```bash
/Odometry              # 里程计信息
/cloud_registered      # 配准点云
/cloud_registered_body # 机体坐标系点云
/cloud_effected        # 有效点云
```

### 启动命令
```bash
# 终端1: Livox ROS Driver (必须先启动)
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch

# 终端2: FAST_LIO 建图
source ~/catkin_ws/devel/setup.bash
roslaunch fast_lio mapping_avia.launch

# 或禁用 RViz
roslaunch fast_lio mapping_avia.launch rviz:=false
```

### 当前状态
- **编译**: ✅ 成功
- **配置**: ✅ 话题匹配
- **节点启动**: ✅ 正常运行
- **数据接收**: ⚠️ 警告点云数量少（需要环境中有足够特征）

### 注意事项
1. **环境要求**: Livox Avia 需要对准有特征的物体才能获取足够点云
2. **cmake路径**: 编译时使用 `export PATH=/usr/bin:$PATH` 避免 conda cmake 冲突
3. **启动顺序**: 必须先启动 Livox Driver，再启动 FAST_LIO
4. **PCD保存**: 默认设置为 -1 可能导致内存问题，建议根据需要调整
5. **时间同步**: 当前禁用，如需要可在 avia.yaml 中启用

### 性能指标
- **编译时间**: ~1分钟 (192核并行)
- **内存使用**: 正常
- **CPU使用**: 3核 (配置文件设置)

---

**维护联系人**: 系统管理员
**最后更新**: 2025-09-30
**文档版本**: v1.2
