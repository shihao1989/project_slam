# Livox Avia 数据端口分析报告

## 📡 网络端口使用情况

### 1. Livox Avia → 服务器（数据接收）

| 端口类型 | 端口号 | 协议 | 用途 | 数据内容 |
|---------|--------|------|------|----------|
| **Command Port** | 55501 | UDP | 设备命令通道 | 设备控制、配置、状态查询 |
| **Data Port** | 56001 | UDP | 点云+IMU数据 | LiDAR点云 + IMU数据流 |

### 2. Livox ROS Driver 监听端口

| 端口号 | 协议 | 用途 | 说明 |
|--------|------|------|------|
| 46320 | UDP | 设备发现 | 接收 Livox 设备广播 |
| 55000 | UDP | 数据接收备用 | SDK 内部使用 |
| 55501 | UDP | 命令通道 | 双向命令通信 |
| 56001 | UDP | 数据通道 | **主要数据接收端口**（点云+IMU） |
| 37119 | TCP | ROS 通信 | ROS Master 通信 |
| 46575 | TCP | ROS 节点服务 | ROS 节点服务端口 |

### 3. 数据流向图

```
Livox Avia (192.168.2.108)
│
├─ UDP:55501 (Command) ──────────┐
│                                ↓
│                         服务器 (192.168.2.102)
│                         Livox ROS Driver
│                                ↓
├─ UDP:56001 (Data) ─────► Point Cloud + IMU ──┐
│                                               │
│                                               ↓
└────────────────────────────────────► ROS Topics:
                                        - /livox/lidar (点云)
                                        - /livox/imu (IMU)
```

## 📊 数据传输特性

### LiDAR 数据流
- **端口**: UDP 56001
- **数据类型**: livox_ros_driver/CustomMsg
- **时间戳类型**: PTP (timestamp_type=1)
- **数据包间隔**: 400032 μs (约 2.5 Hz 数据包)
- **发布频率**: 每包 250 个点云帧
- **缓存队列**: 500/512

### IMU 数据流
- **端口**: UDP 56001（与点云共用）
- **数据类型**: sensor_msgs/Imu
- **IMU 频率**: 200 Hz
- **时间戳类型**: PTP 同步
- **缓存队列**: 256/256

## 🔍 关键发现

1. **统一数据端口**: LiDAR 和 IMU 数据都通过 **UDP 56001** 传输
   - Livox SDK 在这个端口接收混合数据流
   - SDK 内部解包分离点云和 IMU 数据

2. **命令与数据分离**: 
   - 命令通道: UDP 55501（设备控制）
   - 数据通道: UDP 56001（传感器数据）

3. **PTP 时间同步**: 
   - 两种数据都使用 PTP 时间戳 (timestamp_type=1)
   - 确保 LiDAR 和 IMU 时间严格同步

4. **ROS 发布节点**: 
   - 单个节点 `/livox_lidar_publisher` 发布两个话题
   - TCP:46575 作为 ROS 节点服务端口

## 📝 端口配置建议

### 防火墙规则（如需配置）

```bash
# 允许 Livox 设备发现（广播）
sudo ufw allow from 192.168.2.0/24 to any port 46320 proto udp

# 允许 Livox 命令通道
sudo ufw allow from 192.168.2.108 to any port 55501 proto udp

# 允许 Livox 数据通道（关键！）
sudo ufw allow from 192.168.2.108 to any port 56001 proto udp

# 允许 ROS Master 通信
sudo ufw allow from 192.168.2.0/24 to any port 11311 proto tcp
```

### 端口冲突检查

```bash
# 检查端口占用
echo "Password@021" | sudo -S ss -tulpn | grep -E "55501|56001|46320"

# 验证 Livox 连接
echo "Password@021" | sudo -S tcpdump -i ens49f1.201 -n port 56001 -c 10
```

## ⚠️ 重要注意事项

1. **不要更改默认端口**: 
   - Command Port (55501) 和 Data Port (56001) 由 Livox 固件硬编码
   - 只能在 SDK 代码层面适配

2. **网络性能要求**:
   - 数据端口 56001 需要高带宽（~10 Mbps）
   - 建议使用千兆网卡和交换机
   - 避免网络拥塞影响数据丢包

3. **UDP 数据包大小**:
   - 单个数据包可能超过标准 MTU (1500)
   - 建议检查 Jumbo Frame 支持

4. **多设备支持**:
   - 如果连接多个 Livox 设备，每个设备使用相同端口
   - 通过 IP 地址区分不同设备
   - 需要配置不同的 broadcast_code

