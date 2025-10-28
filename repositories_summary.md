# 项目仓库克隆汇总

> **克隆日期**: 2025-10-02
> **存储位置**: `/home/fuxin/data_sda/project_slam/src`

---

## ✅ 克隆成功统计

**总计**: 5个仓库全部克隆成功

| # | 仓库名称 | 用途分类 | 状态 |
|---|---------|---------|------|
| 1 | hdl_graph_slam | SLAM后端 | ✅ |
| 2 | hdl_localization | SLAM定位 | ✅ |
| 3 | LiDAR_IMU_Init | 传感器标定 | ✅ |
| 4 | OpenPCDet | 3D目标检测 | ✅ |
| 5 | AB3DMOT | 3D目标跟踪 | ✅ |

---

## 📦 仓库详细信息

### 1. hdl_graph_slam
**功能**: 基于g2o的3D SLAM位姿图优化后端

```
仓库地址: https://github.com/koide3/hdl_graph_slam.git
最新提交: 95b8dce - Update README.md (1年3个月前)
语言: C++ (ROS package)
依赖: PCL, g2o, OpenMP
```

**核心功能**:
- 关键帧管理与子地图构建
- 位姿图优化 (g2o backend)
- 回环检测 (scan context / NDT)
- GPS融合支持
- 实时与离线建图

**预期用途**: 作为FAST-LIO的后端优化器，提升全局一致性

---

### 2. hdl_localization
**功能**: 基于NDT/GICP的实时定位

```
仓库地址: https://github.com/koide3/hdl_localization.git
最新提交: de2dc77 - Update README.md (1年2个月前)
语言: C++ (ROS package)
依赖: PCL, ndt_omp
```

**核心功能**:
- NDT点云配准定位
- GICP点云配准定位
- 实时位姿估计
- 与全局地图配准

**预期用途**: 在已建地图中进行重定位和全局一致性校正

---

### 3. LiDAR_IMU_Init (中文注释版)
**功能**: LiDAR与IMU外参和时间戳标定

```
仓库地址: https://github.com/qpc001/LiDAR_IMU_Init_Comments.git
最新提交: c578898 - <docs>: 添加注释. (3年3个月前)
语言: C++ (ROS package)
依赖: Eigen, Ceres
特点: 包含详细的中文注释
```

**核心功能**:
- 自动标定LiDAR-IMU外参 (R, t)
- IMU内参标定 (bias, scale)
- 时间戳偏移标定
- 重力向量对齐

**预期用途**:
- 标定Livox Avia与BMI088 IMU的外参
- 优化FAST-LIO的传感器参数
- 提升里程计精度

**备注**: 原始hku-mars仓库已不可用，此为社区维护的中文注释版本

---

### 4. OpenPCDet
**功能**: 基于PyTorch的3D目标检测框架

```
仓库地址: https://github.com/open-mmlab/OpenPCDet.git
最新提交: 8caccce - fixbug: dist test in torch 2.0 (#1602) (1年6个月前)
语言: Python + CUDA
依赖: PyTorch, spconv, numba
```

**核心功能**:
- 多种3D检测模型 (PointPillar, SECOND, CenterPoint, VoxelNeXt等)
- 数据集支持 (KITTI, nuScenes, Waymo, etc.)
- TensorRT加速支持
- 分布式训练

**预期集成模型**:
- **CenterPoint** (推荐): Anchor-free, 性能最佳
- **PointPillar**: 实时性最好, 适合初期测试
- **VoxelNeXt**: 最新架构, 可选

**预期用途**:
- 实时3D目标检测 (车辆、行人、骑行者)
- TensorRT优化推理 (目标 <15ms/frame)
- 与SLAM系统融合

---

### 5. AB3DMOT
**功能**: 基于Kalman滤波和匈牙利算法的3D多目标跟踪

```
仓库地址: https://github.com/xinshuoweng/AB3DMOT.git
最新提交: 61f3bd7 - Update README.md (2年4个月前)
语言: Python
依赖: NumPy, SciPy, scikit-learn
```

**核心功能**:
- 3D Kalman滤波器 (恒速模型)
- 匈牙利算法数据关联
- 轨迹管理 (创建、更新、删除)
- 3D IoU距离计算

**预期用途**:
- 跟踪OpenPCDet检测到的目标
- 生成稳定的目标ID和轨迹
- 预测目标未来位置

---

## 🎯 集成架构预览

```
┌──────────────────┐
│  Livox Avia      │
│  Point Cloud     │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐      ┌──────────────────┐
│   FAST-LIO       │──────│ LiDAR_IMU_Init   │
│   (前端里程计)    │      │   (标定工具)      │
└────────┬─────────┘      └──────────────────┘
         │
         ├──────────────────┬──────────────────┐
         ▼                  ▼                  ▼
┌──────────────────┐ ┌──────────────┐ ┌──────────────┐
│ hdl_graph_slam   │ │ OpenPCDet    │ │hdl_localization│
│  (后端优化)       │ │ (3D检测)     │ │  (重定位)      │
└────────┬─────────┘ └──────┬───────┘ └────────────────┘
         │                  │
         │                  ▼
         │           ┌──────────────┐
         │           │   AB3DMOT    │
         │           │  (3D跟踪)    │
         │           └──────┬───────┘
         │                  │
         ▼                  ▼
    ┌────────────────────────────┐
    │   ROS TF Tree & Rviz       │
    │  (可视化与坐标变换)          │
    └────────────────────────────┘
```

---

## 📋 下一步任务 (Week 2-3)

根据 `Project-slam-detection.md` 12周实施计划：

### Week 2: LiDAR-IMU标定与hdl_graph_slam集成
**Day 1-2**: LI-Init标定
- [ ] 检查`LiDAR_IMU_Init`依赖安装
- [ ] 准备标定数据 (录制rosbag)
- [ ] 运行标定程序
- [ ] 验证标定结果并更新FAST-LIO配置

**Day 3-4**: hdl_graph_slam编译与集成
- [ ] 检查`hdl_graph_slam`依赖 (g2o, PCL)
- [ ] 编译ROS包
- [ ] 配置参数文件
- [ ] 连接FAST-LIO输出

**Day 5**: 回环检测测试
- [ ] 启用scan context回环检测
- [ ] 测试闭环场景
- [ ] 验证位姿图优化效果

### Week 3: OpenPCDet环境搭建
**Day 1-2**: PyTorch和CUDA环境 (暂时跳过)
- [ ] 安装PyTorch 2.1+ (CUDA 12.1)
- [ ] 安装TensorRT 8.6.1
- [ ] 安装spconv、numba等依赖

**Day 3-4**: OpenPCDet编译与测试
- [ ] 编译CUDA算子
- [ ] 下载预训练模型 (CenterPoint)
- [ ] 测试KITTI数据集推理

**Day 5**: AB3DMOT集成
- [ ] 安装Python依赖
- [ ] 测试跟踪算法
- [ ] 准备ROS接口

---

## 💾 存储空间占用

```bash
du -sh /home/fuxin/data_sda/project_slam/src/*

# 预估:
hdl_graph_slam:     ~50MB
hdl_localization:   ~30MB
LiDAR_IMU_Init:     ~20MB
OpenPCDet:          ~200MB (含模型更大)
AB3DMOT:            ~150MB (含数据)
```

**总计**: ~450MB (不含模型和数据集)

---

## ⚠️ 重要提醒

### 1. LiDAR_IMU_Init版本说明
- 当前克隆的是**社区维护的中文注释版本**
- 原始`hku-mars/LI-Init`仓库已不可访问
- 功能与原版一致，但包含详细的中文代码注释
- 如需官方最新版本，可联系HKU-MARS团队

### 2. OpenPCDet依赖
需要安装的主要Python包 (Week 3执行):
```bash
pip install torch torchvision  # PyTorch
pip install spconv-cu124       # Sparse convolution
pip install numba              # JIT编译
pip install tensorrt           # 推理加速
```

### 3. ROS依赖检查
部分ROS包需要额外依赖:
```bash
# hdl_graph_slam & hdl_localization
sudo apt-get install ros-noetic-geodesy
sudo apt-get install ros-noetic-pcl-ros
sudo apt-get install ros-noetic-nmea-msgs
sudo apt-get install libg2o-dev
```

---

## ✅ Week 1 Day 5 完成

**克隆状态**: ✅ 所有5个仓库克隆成功
**存储位置**: `/home/fuxin/data_sda/project_slam/src`
**下一步**: 等待CUDA/PyTorch环境准备完成后，开始Week 2 LiDAR-IMU标定任务

---

**生成时间**: 2025-10-02
**文档版本**: 1.0
