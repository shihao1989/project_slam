# 海康USB相机配置快速指南 (MV-CU013-A0UC)

**相机型号**: MV-CU013-A0UC (130万像素 USB 3.0)
**连接方式**: USB 3.0 直连
**检测状态**: ✅ 已识别 (Bus 004 Device 002, ID 2bdf:0001)

---

## 📋 MVS GUI 配置步骤（USB相机）

### 步骤1: 枚举设备
1. 在MVS GUI中，点击 **"枚举设备"** (Enum Device)
2. 选择 **"USB设备"** 标签页
3. 应该看到: **MV-CU013-A0UC** (序列号显示)

### 步骤2: 打开设备
1. 右键点击相机
2. 选择 **"打开设备"** (Open Device)
3. 左侧设备树会展开

### 步骤3: 配置图像格式 ⭐
导航到: **Image Format Control**

```
Width:            1280  (或更高，根据实际最大分辨率)
Height:           1024  (或更高)
Offset X:         0     (USB相机带宽充足，可用全分辨率)
Offset Y:         0
Pixel Format:     BayerRG8 或 RGB8 或 Mono8
```

**💡 提示**: USB 3.0带宽约5 Gbps，远高于GigE (1 Gbps)，可以使用更高分辨率

### 步骤4: 配置帧率
导航到: **Acquisition Control**

```
Acquisition Mode:     Continuous
Frame Rate Enable:    ✓ (勾选)
Frame Rate:           10.0  (USB相机可以更高帧率)
```

**建议帧率**:
- 1280×1024: 10-15 FPS
- 如果分辨率更小，可以到30 FPS

### 步骤5: 配置曝光
导航到: **Analog Control**

```
Exposure Mode:        Timed
Exposure Auto:        Continuous (推荐自动曝光)
Exposure Time:        10000 μs (10ms, 自动模式下会自动调整)
Gain Auto:            Continuous (推荐自动增益)
```

### 步骤6: 测试图像
1. 点击 **"开始采集"** (Start Grabbing)
2. 实时图像应该显示在右侧窗口
3. 检查图像清晰度和曝光

---

## ✅ USB相机的优势

相比GigE网络相机:
- ✅ **无需网络配置** - 即插即用
- ✅ **更高带宽** - USB 3.0 (5 Gbps) vs GigE (1 Gbps)
- ✅ **更高帧率** - 可达30 FPS (GigE通常5-10 FPS)
- ✅ **更简单部署** - 不需要VLAN、交换机配置
- ⚠️  **距离限制** - USB 3.0最长5米 (需用有源延长线)

---

## 🔧 ROS驱动配置（已自动适配USB）

hikrobot_camera驱动会自动识别USB或GigE相机。

**当前配置文件**: `~/catkin_ws/src/hikrobot_camera/config/camera_1.yaml`

### 推荐配置（USB相机）:

```yaml
# 图像尺寸 (USB带宽充足，可用更高分辨率)
width: 1280              # USB可用全分辨率
height: 1024
Offset_x: 0
Offset_y: 0

# 帧率控制
FrameRateEnable: true
FrameRate: 10            # USB可达10-15 FPS

# 曝光参数
ExposureTime: 10000      # 10ms
GammaEnable: true
Gamma: 0.7

# 增益控制
GainAuto: 2              # 自动增益
```

---

## 🚀 下一步操作

### 1. 在MVS中完成配置
- 设置分辨率和帧率
- 测试图像采集
- 确认图像质量

### 2. 获取实际相机参数
```bash
# 启动ROS节点
source ~/catkin_ws/devel/setup.bash
roslaunch hikrobot_camera camera_1.launch

# 查看实际分辨率和内参
rostopic echo /camera_1/camera_info -n 1
```

### 3. 更新标定配置
根据实际分辨率更新标定配置文件:
```bash
vi ~/project_slam/config/camera_1_calib.yaml
```

---

## ⚠️ USB相机注意事项

1. **USB端口**:
   - 必须使用 **USB 3.0** 端口（蓝色接口）
   - USB 2.0带宽不足，会导致帧率下降

2. **USB线缆**:
   - 标准USB 3.0线缆长度 ≤ 3米
   - 超过3米需使用 **有源USB延长线**
   - 推荐使用质量好的屏蔽线缆

3. **USB权限**:
   - MVS安装时已配置udev规则
   - 如果遇到权限问题:
     ```bash
     sudo usermod -aG plugdev $USER
     # 重新登录生效
     ```

4. **多相机部署**:
   - 每个USB 3.0控制器支持约1-2台1.3MP相机
   - 14台相机需要使用多个USB 3.0 Hub或PCIe USB扩展卡
   - 建议使用独立供电的USB 3.0 Hub

---

## 📊 带宽计算（USB相机）

**单相机带宽**:
```
分辨率: 1280×1024
帧率: 10 FPS
格式: Mono8 (8-bit灰度)

带宽 = 1280 × 1024 × 1 × 10 = 13.1 MB/s ≈ 105 Mbps
```

**USB 3.0理论带宽**: 5 Gbps = 625 MB/s
**单控制器可支持**: 约 40+ 台相机（实际约10-15台）

---

## 🎯 USB vs GigE 对比（本项目）

| 特性 | USB 3.0 (实际使用) | GigE (原计划) |
|-----|-------------------|--------------|
| 相机型号 | MV-CU013-A0UC (1.3MP) | MV-CA050-10GM (5MP) |
| 分辨率 | 1280×1024 | 2448×2048 |
| 带宽需求 | ~105 Mbps/台 | ~200 Mbps/台 (压缩后) |
| 帧率 | 10-15 FPS | 5 FPS |
| 网络配置 | 无需配置 | 需要VLAN、交换机 |
| 距离限制 | 5米 (可延长) | 100米 |
| 部署难度 | ⭐⭐ 简单 | ⭐⭐⭐⭐ 复杂 |
| 适合场景 | 短距离、固定安装 | 长距离、分布式 |

---

**配置完成后请告诉我，我会继续帮您测试ROS节点！** 📸
