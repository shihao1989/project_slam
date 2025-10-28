# 海康摄像头接入实施进度

**更新时间**: 2025-10-27
**当前阶段**: Day 1 - 环境准备与基础配置

---

## ✅ 已完成

### 1. 项目结构创建
- ✅ 创建目录结构：
  - `~/project_slam/scripts/` - 脚本目录
  - `~/project_slam/config/` - 配置文件目录
  - `~/project_slam/calibration_data/{bags,results,logs}/` - 标定数据目录
  - `~/project_slam/maps/` - 地图保存目录

### 2. 系统配置脚本
- ✅ `scripts/install_camera_dependencies.sh` - SDK依赖安装脚本
- ✅ `scripts/setup_camera_network.sh` - 网络配置脚本
- ✅ `config/99-camera-vlan.yaml` - Netplan持久化配置

---

## 🔄 下一步操作

### 用户需要手动执行（需sudo权限）

#### 步骤1: 安装MVS SDK依赖
```bash
cd ~/project_slam/scripts
sudo bash install_camera_dependencies.sh
```

#### 步骤2: 下载并安装海康MVS SDK
1. 访问海康官网下载MVS SDK for Linux：
   https://www.hikrobotics.com/cn/machinevision/service/download

2. 选择：
   - 产品：工业相机 MV-CA050-10GM
   - 软件：MVS (Machine Vision Software)
   - 平台：Linux x86_64
   - 版本：最新稳定版 (如 MVS 3.2.0)

3. 安装SDK：
```bash
cd ~/Downloads
sudo dpkg -i MVS-*.deb
sudo apt-get install -f

# 设置环境变量
echo 'export LD_LIBRARY_PATH=/opt/MVS/lib:$LD_LIBRARY_PATH' >> ~/.bashrc
source ~/.bashrc
```

#### 步骤3: 配置相机网络
```bash
cd ~/project_slam/scripts
sudo bash setup_camera_network.sh
```

**注意**: 此步骤会：
- 创建VLAN 301接口（192.168.3.0/24网段）
- 配置服务器IP为 192.168.3.1
- 测试相机连通性（相机IP: 192.168.3.101-114）

#### 步骤4（可选）: 持久化网络配置
```bash
sudo cp ~/project_slam/config/99-camera-vlan.yaml /etc/netplan/
sudo netplan apply
```

---

## 📋 待办任务

### ROS驱动开发（自动化）
- [ ] 克隆hikrobot_camera驱动仓库
- [ ] 编译ROS驱动包
- [ ] 创建单相机launch文件
- [ ] 测试单相机ROS话题发布

### 标定系统（需用户参与）
- [ ] 安装livox_camera_lidar_calibration工具
- [ ] 准备标定板（7×10棋盘格，50mm格子）
- [ ] 采集标定数据
- [ ] 运行标定程序
- [ ] 验证标定结果

### 批量部署（Week 2）
- [ ] 14台相机硬件安装
- [ ] 批量网络配置
- [ ] 批量外参标定
- [ ] 多相机系统测试

### 点云上色系统（Week 2-3）
- [ ] 开发点云上色ROS节点
- [ ] 14路彩色点云生成
- [ ] 彩色地图合并
- [ ] Web查看器部署

---

## 📝 技术要点

### 网络配置
- **Livox VLAN**: 201 (192.168.2.0/24)
- **Camera VLAN**: 301 (192.168.3.0/24)
- **物理接口**: enp89s0
- **服务器IP**:
  - Livox网络: 192.168.2.1
  - Camera网络: 192.168.3.1

### 相机IP分配
| 塔编号 | LiDAR IP | Camera IP | 位置 |
|--------|----------|-----------|------|
| #01 | 192.168.2.101 | 192.168.3.101 | 西北角 |
| #02 | 192.168.2.102 | 192.168.3.102 | ... |
| ... | ... | ... | ... |
| #14 | 192.168.2.114 | 192.168.3.114 | 东南角 |

### 相机参数
- 型号: MV-CA050-10GM (500万像素)
- 分辨率: 2448×2048 (可降至1224×1024节省带宽)
- 帧率: 10 FPS (可降至5 FPS)
- 像素格式: RGB8 / BayerRG8
- 网络: GigE (千兆以太网)

---

## ⚠️ 注意事项

1. **硬件连接前**：确保相机未通电，避免热插拔损坏设备
2. **网络配置前**：备份当前网络配置 `sudo cp /etc/netplan/*.yaml ~/backup/`
3. **标定数据采集**：需要移动标定板到不同位置，确保人员安全
4. **带宽限制**：14路相机原始数据约5 Gbps，需使用压缩或降低分辨率

---

## 🔍 验证清单

- [ ] libusb-1.0-0-dev 已安装
- [ ] MVS SDK 已安装（/opt/MVS/存在）
- [ ] VLAN 301 接口已创建（`ip addr show enp89s0.301`）
- [ ] 相机网络连通（`ping 192.168.3.101`）
- [ ] ROS catkin_ws 编译成功
- [ ] 单相机ROS话题发布正常（`rostopic hz /camera_1/image_raw`）

---

## 📞 联系方式

**问题反馈**:
- 查看日志：`~/project_slam/scripts/*.log`
- 系统诊断：`bash ~/project_slam/scripts/diagnose_system.sh`（待创建）

**下次继续时从这里开始**: 步骤4 - 安装hikrobot_camera ROS驱动
