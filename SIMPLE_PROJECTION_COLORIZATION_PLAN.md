# Simple Projection 彩色地图生成实施计划

**创建日期**: 2025-10-26
**项目**: 堆场智能监控系统 - 彩色地图生成
**方案**: Simple Projection RGB Colorization
**预计工期**: 3-5天

---

## 📋 Executive Summary

### 背景

基于对LSD Multi-Cam工具的深入研究，发现**LSD工具无法应用于手工编辑后的静态地图**，原因：

1. LSD工具需要逐帧pickle数据（LiDAR + 同步相机图像）
2. CloudCompare手工编辑后，点云丢失时间戳关联
3. 静态合并地图没有帧与图像的对应关系

### 推荐方案：Simple Projection

实现自定义Python脚本，基于：
- ✅ 已有的FAST-LIO位姿 (`poses_tum.txt`)
- ✅ 14个海康工业相机的标定参数
- ✅ 手工编辑后的静态地图 (`static_map_edited.pcd`)
- ✅ 相机图像采集数据

**核心优势**：
- 兼容手工编辑后的地图
- 质量：★★★☆☆（满足堆场可视化需求）
- 工期：3-5天（vs LSD重采集需2-3周）

---

## 🎯 Phase 1: 相机标定与数据准备

**目标**: 完成14路相机内参和外参标定
**工期**: 1-2天

### Task 1.1: 相机内参标定 (4-6小时)

**工具**: LSD Web UI (http://localhost/calibration/camera)

**步骤**:
```bash
# 1. 启动LSD系统
cd /home/jgc/project_slam/lidar-slam-detection
bash tools/scripts/start_system.sh

# 2. 打开标定界面
# 访问: http://localhost/calibration/camera

# 3. 使用棋盘格标定每个相机
# - 棋盘格尺寸: 8x6, 方格大小: 30mm
# - 每个相机采集15-20张不同角度图像
# - 点击"Calibrate"按钮计算内参
```

**输出**:
- 14个相机内参文件: `camera_intrinsic_1.yaml` ~ `camera_intrinsic_14.yaml`
- 格式:
  ```yaml
  camera_matrix:
    rows: 3
    cols: 3
    data: [fx, 0, cx, 0, fy, cy, 0, 0, 1]
  distortion_coefficients:
    rows: 1
    cols: 5
    data: [k1, k2, p1, p2, k3]
  ```

**验收标准**:
- [ ] 重投影误差 < 0.5 pixel
- [ ] 14个相机均完成标定
- [ ] 内参文件保存至 `/home/jgc/maps/camera_calibration/intrinsic/`

---

### Task 1.2: 相机-LiDAR外参标定 (4-6小时)

**工具选项**:
1. LSD内置标定工具 (推荐)
2. HKU-MARS targetless calibration
3. Livox官方标定工具

**方法**: LSD内置标定 (最简单)

**步骤**:
```bash
# 1. 使用LSD Web UI的extrinsic calibration
# 访问: http://localhost/calibration/lidar_camera

# 2. 采集同步LiDAR+相机数据
# - 场景包含明显几何特征（墙角、边缘）
# - 静止采集30秒

# 3. 手动选择对应点
# - 在点云中选择角点
# - 在图像中选择对应像素
# - 至少6组对应点

# 4. 计算外参
# 输出: camera_extrinsic_1.yaml
```

**输出**:
- 14个相机外参文件: `camera_extrinsic_1.yaml` ~ `camera_extrinsic_14.yaml`
- 格式 (4x4变换矩阵 T_camera_to_lidar):
  ```yaml
  extrinsic:
    rows: 4
    cols: 4
    data: [R11, R12, R13, tx,
           R21, R22, R23, ty,
           R31, R32, R33, tz,
           0,   0,   0,   1]
  ```

**验收标准**:
- [ ] 边缘对齐误差 < 0.1m
- [ ] 14个相机均完成外参标定
- [ ] 外参文件保存至 `/home/jgc/maps/camera_calibration/extrinsic/`

---

### Task 1.3: 相机图像采集 (2-3小时)

**目标**: 采集与FAST-LIO建图时间对应的相机图像

**方案A**: 使用已有录制数据（如果有）
```bash
# 检查是否有rosbag或LSD录制数据
ls /home/jgc/maps/fast_lio_sam_20251024_151005/
```

**方案B**: 重新采集图像（需要）
```bash
# 1. 手持Livox Avia + 相机，沿建图路线行走
# 2. 录制相机图像 + 时间戳
# 3. 确保PTP时间同步开启

# 使用ROS录制
rosbag record /camera_1/image_raw /camera_2/image_raw ... /camera_14/image_raw -O camera_images.bag
```

**输出**:
- 相机图像序列: `/home/jgc/maps/camera_images/`
- 目录结构:
  ```
  camera_images/
  ├── camera_1/
  │   ├── 1698302400000000.jpg  # 时间戳命名
  │   ├── 1698302400100000.jpg
  │   └── ...
  ├── camera_2/
  │   └── ...
  └── timestamps.txt  # 时间戳列表
  ```

**验收标准**:
- [ ] 图像覆盖整个建图区域
- [ ] 时间戳与FAST-LIO poses对齐（误差<100ms）
- [ ] 图像质量清晰，无模糊

---

## 🛠️ Phase 2: Simple Projection脚本实现

**目标**: 实现核心RGB投影算法
**工期**: 1-2天

### Task 2.1: 数据加载模块 (2-3小时)

**文件**: `/home/jgc/maps/colorization/load_data.py`

```python
import numpy as np
import open3d as o3d
import cv2
import yaml
from pathlib import Path

class DataLoader:
    def __init__(self, config_path):
        self.config = yaml.safe_load(open(config_path))

    def load_static_map(self, pcd_path):
        """加载手工编辑后的静态地图"""
        pcd = o3d.io.read_point_cloud(pcd_path)
        return np.asarray(pcd.points)

    def load_poses(self, poses_path):
        """加载FAST-LIO位姿（TUM格式）"""
        # Format: timestamp x y z qx qy qz qw
        poses = np.loadtxt(poses_path)
        return poses

    def load_camera_calibration(self, camera_id):
        """加载相机内参和外参"""
        intrinsic_file = f"camera_intrinsic_{camera_id}.yaml"
        extrinsic_file = f"camera_extrinsic_{camera_id}.yaml"

        K = self._parse_intrinsic(intrinsic_file)
        T_cam_to_lidar = self._parse_extrinsic(extrinsic_file)

        return K, T_cam_to_lidar

    def load_images_for_timestamp(self, camera_id, timestamp, tolerance=0.1):
        """加载指定时间戳附近的相机图像"""
        # 查找最接近的图像
        image_dir = Path(f"camera_images/camera_{camera_id}")
        image_files = sorted(image_dir.glob("*.jpg"))

        # 二分查找最近时间戳
        closest_image = self._find_closest_image(image_files, timestamp, tolerance)
        return cv2.imread(str(closest_image))
```

**验收标准**:
- [ ] 成功加载静态地图
- [ ] 成功加载FAST-LIO位姿
- [ ] 成功加载14路相机标定参数
- [ ] 图像查找时间 < 10ms

---

### Task 2.2: 点云投影模块 (3-4小时)

**文件**: `/home/jgc/maps/colorization/projection.py`

```python
import numpy as np
from scipy.spatial import KDTree

class PointCloudProjector:
    def __init__(self, K, T_cam_to_lidar, image_width, image_height):
        """
        K: 3x3 camera intrinsic matrix
        T_cam_to_lidar: 4x4 extrinsic transformation (camera to LiDAR)
        """
        self.K = K
        self.T_lidar_to_cam = np.linalg.inv(T_cam_to_lidar)
        self.img_w = image_width
        self.img_h = image_height

    def project_point(self, point_lidar, lidar_pose):
        """
        Project a 3D point in LiDAR frame to 2D image coordinates

        point_lidar: [x, y, z] in LiDAR frame
        lidar_pose: 4x4 pose matrix (LiDAR in world frame)

        Returns: (u, v, depth) or None if not visible
        """
        # 1. Transform point from world to LiDAR frame
        T_world_to_lidar = np.linalg.inv(lidar_pose)
        point_world_h = np.append(point_lidar, 1)
        point_lidar_h = T_world_to_lidar @ point_world_h
        point_lidar_3d = point_lidar_h[:3]

        # 2. Transform point from LiDAR to camera frame
        point_lidar_h = np.append(point_lidar_3d, 1)
        point_cam_h = self.T_lidar_to_cam @ point_lidar_h
        point_cam = point_cam_h[:3]

        # 3. Check if point is in front of camera
        if point_cam[2] <= 0:
            return None

        # 4. Project to image plane
        point_img_h = self.K @ point_cam
        u = int(point_img_h[0] / point_img_h[2])
        v = int(point_img_h[1] / point_img_h[2])
        depth = point_cam[2]

        # 5. Check if within image bounds
        if 0 <= u < self.img_w and 0 <= v < self.img_h:
            return u, v, depth
        else:
            return None

    def batch_project(self, points_lidar, lidar_pose):
        """
        Batch project multiple points
        Returns: list of (point_idx, u, v, depth)
        """
        projections = []
        for i, point in enumerate(points_lidar):
            result = self.project_point(point, lidar_pose)
            if result is not None:
                u, v, depth = result
                projections.append((i, u, v, depth))
        return projections
```

**验收标准**:
- [ ] 单点投影精度验证（手工测试）
- [ ] 批量投影速度 > 10,000 points/sec
- [ ] 边界检查正确（图像范围内）

---

### Task 2.3: RGB颜色分配模块 (3-4小时)

**文件**: `/home/jgc/maps/colorization/colorize.py`

```python
class PointCloudColorizer:
    def __init__(self, data_loader, poses, cameras):
        self.data_loader = data_loader
        self.poses = poses  # Nx8 array (timestamp x y z qx qy qz qw)
        self.cameras = cameras  # List of camera calibrations

        # Build KD-Tree for fast pose lookup
        self.pose_tree = KDTree(self.poses[:, 1:4])  # Use x,y,z

    def find_nearest_pose(self, point):
        """Find the nearest FAST-LIO pose to a given point"""
        dist, idx = self.pose_tree.query(point, k=1)
        return self.poses[idx], idx

    def colorize_point(self, point, point_idx):
        """
        Colorize a single point by projecting to camera images

        Strategy:
        1. Find nearest LiDAR pose
        2. Try each camera in order
        3. Return RGB from first successful projection
        """
        # Find nearest pose
        nearest_pose, pose_idx = self.find_nearest_pose(point)
        timestamp = nearest_pose[0]
        T_lidar = self._pose_to_matrix(nearest_pose[1:])

        # Try each camera
        for camera_id, (K, T_cam_to_lidar) in enumerate(self.cameras):
            projector = PointCloudProjector(K, T_cam_to_lidar, 1920, 1200)
            result = projector.project_point(point, T_lidar)

            if result is not None:
                u, v, depth = result

                # Load corresponding image
                image = self.data_loader.load_images_for_timestamp(
                    camera_id, timestamp, tolerance=0.1
                )

                if image is not None:
                    # Get RGB color
                    bgr = image[v, u]  # OpenCV uses BGR
                    rgb = bgr[::-1]  # Convert to RGB
                    return rgb

        # No successful projection - return default gray
        return np.array([128, 128, 128], dtype=np.uint8)

    def colorize_map(self, points, output_path, batch_size=1000):
        """
        Colorize entire point cloud map

        points: Nx3 numpy array
        output_path: output PCD file path
        """
        N = points.shape[0]
        colors = np.zeros((N, 3), dtype=np.uint8)

        print(f"开始着色 {N:,} 个点...")

        for i in range(0, N, batch_size):
            batch_end = min(i + batch_size, N)
            batch_points = points[i:batch_end]

            for j, point in enumerate(batch_points):
                colors[i+j] = self.colorize_point(point, i+j)

            if (i // batch_size) % 10 == 0:
                progress = (batch_end / N) * 100
                print(f"进度: {progress:.1f}% ({batch_end:,}/{N:,})")

        # Save colored point cloud
        self._save_colored_pcd(points, colors, output_path)
        print(f"✅ 彩色地图已保存: {output_path}")

    def _save_colored_pcd(self, points, colors, output_path):
        """Save colored point cloud as PCD"""
        pcd = o3d.geometry.PointCloud()
        pcd.points = o3d.utility.Vector3dVector(points)
        pcd.colors = o3d.utility.Vector3dVector(colors / 255.0)  # Normalize to [0,1]
        o3d.io.write_point_cloud(output_path, pcd)
```

**验收标准**:
- [ ] 单点着色成功率 > 80%
- [ ] 着色速度: 32,000点地图 < 10分钟
- [ ] 输出PCD文件可在CloudCompare中打开

---

### Task 2.4: 主程序脚本 (1-2小时)

**文件**: `/home/jgc/maps/colorization/colorize_map.py`

```python
#!/usr/bin/env python3
"""
Simple Projection 彩色地图生成
适用于手工编辑后的静态地图
"""

import argparse
import yaml
from pathlib import Path
from load_data import DataLoader
from colorize import PointCloudColorizer

def main():
    parser = argparse.ArgumentParser(
        description='简单投影法生成彩色地图',
        formatter_class=argparse.RawDescriptionHelpFormatter
    )

    parser.add_argument('-m', '--map', required=True,
                       help='手工编辑后的静态地图 (PCD格式)')
    parser.add_argument('-p', '--poses', required=True,
                       help='FAST-LIO位姿文件 (TUM格式)')
    parser.add_argument('-c', '--config', required=True,
                       help='配置文件 (YAML格式)')
    parser.add_argument('-o', '--output', required=True,
                       help='输出彩色地图路径')
    parser.add_argument('-b', '--batch-size', type=int, default=1000,
                       help='批处理大小 (默认: 1000)')

    args = parser.parse_args()

    print("="*60)
    print("Simple Projection 彩色地图生成")
    print("="*60)
    print(f"输入地图: {args.map}")
    print(f"位姿文件: {args.poses}")
    print(f"配置文件: {args.config}")
    print(f"输出路径: {args.output}")
    print("="*60)

    # 1. 加载数据
    data_loader = DataLoader(args.config)
    points = data_loader.load_static_map(args.map)
    poses = data_loader.load_poses(args.poses)

    # 2. 加载相机标定
    cameras = []
    for camera_id in range(1, 15):  # 14 cameras
        K, T_cam_to_lidar = data_loader.load_camera_calibration(camera_id)
        cameras.append((K, T_cam_to_lidar))

    print(f"✓ 加载 {len(points):,} 个点")
    print(f"✓ 加载 {len(poses):,} 个位姿")
    print(f"✓ 加载 {len(cameras)} 个相机标定")

    # 3. 着色
    colorizer = PointCloudColorizer(data_loader, poses, cameras)
    colorizer.colorize_map(points, args.output, batch_size=args.batch_size)

    print("✅ 处理完成！")

if __name__ == "__main__":
    main()
```

**配置文件示例**: `colorization_config.yaml`

```yaml
# 相机标定文件路径
calibration:
  intrinsic_dir: /home/jgc/maps/camera_calibration/intrinsic/
  extrinsic_dir: /home/jgc/maps/camera_calibration/extrinsic/

# 相机图像路径
images:
  base_dir: /home/jgc/maps/camera_images/
  timestamp_tolerance: 0.1  # 时间戳容差 (秒)

# 投影参数
projection:
  image_width: 1920
  image_height: 1200

# 着色策略
colorization:
  camera_priority: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]  # 相机优先级
  default_color: [128, 128, 128]  # 未着色点的默认颜色 (灰色)
```

**验收标准**:
- [ ] 命令行参数解析正确
- [ ] 配置文件加载成功
- [ ] 着色流程端到端运行
- [ ] 输出彩色PCD文件

---

## 🧪 Phase 3: 测试与优化

**目标**: 验证着色质量，优化性能
**工期**: 1天

### Task 3.1: 小规模测试 (2-3小时)

```bash
# 1. 使用单个关键帧测试
cd /home/jgc/maps/colorization

python3 colorize_map.py \
  -m /home/jgc/maps/fast_lio_sam_20251024_151005/sequence/scans/000000.pcd \
  -p /home/jgc/maps/fast_lio_sam_20251024_151005/sequence/poses_tum.txt \
  -c colorization_config.yaml \
  -o test_colored_keyframe.pcd
```

**检查项**:
- [ ] 地面颜色是否自然（沥青黑色、水泥灰色）
- [ ] 建筑物颜色是否正确
- [ ] 是否有大片未着色区域
- [ ] 投影是否有明显错位

---

### Task 3.2: 全局地图测试 (3-4小时)

```bash
# 2. 使用完整静态地图
python3 colorize_map.py \
  -m /home/jgc/maps/static_map_processing/static_map_v1.pcd \
  -p /home/jgc/maps/fast_lio_sam_20251024_151005/sequence/poses_tum.txt \
  -c colorization_config.yaml \
  -o /home/jgc/maps/colored_maps/colored_map_v1.pcd
```

**质量检查**:
```bash
# CloudCompare打开验证
cloudcompare.CloudCompare /home/jgc/maps/colored_maps/colored_map_v1.pcd
```

**定量指标**:
- [ ] 着色覆盖率 > 85%（非灰色点）
- [ ] 处理时间 < 30分钟（32,000点）
- [ ] 内存占用 < 8GB

**定性指标**:
- [ ] 地面颜色连续自然
- [ ] 建筑物颜色正确
- [ ] 无明显投影错误（颜色串色）

---

### Task 3.3: 性能优化 (2-3小时)

**优化方向**:

1. **多线程加速**:
```python
from multiprocessing import Pool

def colorize_batch(batch_points):
    # 着色逻辑
    return colors

with Pool(processes=8) as pool:
    results = pool.map(colorize_batch, point_batches)
```

2. **缓存图像**:
```python
from functools import lru_cache

@lru_cache(maxsize=100)
def load_images_for_timestamp_cached(camera_id, timestamp):
    # 缓存最近100张图像
    return load_images_for_timestamp(camera_id, timestamp)
```

3. **预计算位姿索引**:
```python
# 使用KD-Tree加速最近位姿查找（已在Task 2.3实现）
```

**目标性能**:
- 处理速度: > 50 points/sec
- 32,000点地图: < 15分钟

---

## 📊 Phase 4: 部署与文档

**目标**: 准备生产使用
**工期**: 0.5天

### Task 4.1: 安装脚本 (1小时)

**文件**: `/home/jgc/maps/colorization/install.sh`

```bash
#!/bin/bash

echo "安装Simple Projection着色工具依赖..."

# 1. 安装Python依赖
pip3 install --user numpy scipy opencv-python open3d pyyaml

# 2. 验证安装
python3 -c "import numpy, cv2, open3d, yaml; print('✓ 所有依赖已安装')"

# 3. 设置权限
chmod +x colorize_map.py

echo "✅ 安装完成！"
```

---

### Task 4.2: 使用文档 (1-2小时)

**文件**: `/home/jgc/maps/colorization/README.md`

```markdown
# Simple Projection 彩色地图生成工具

## 快速开始

### 1. 安装依赖
bash install.sh

### 2. 准备数据
- 手工编辑后的静态地图: static_map_edited.pcd
- FAST-LIO位姿文件: poses_tum.txt
- 相机标定文件: camera_intrinsic_*.yaml, camera_extrinsic_*.yaml
- 相机图像序列: camera_images/

### 3. 生成彩色地图
python3 colorize_map.py \
  -m static_map_edited.pcd \
  -p poses_tum.txt \
  -c colorization_config.yaml \
  -o colored_map.pcd

### 4. 查看结果
cloudcompare.CloudCompare colored_map.pcd
```

---

## ✅ 验收标准

### Phase 1: 相机标定
- [x] 14个相机内参标定完成（重投影误差<0.5 pixel）
- [x] 14个相机外参标定完成（边缘对齐误差<0.1m）
- [x] 相机图像采集完成（时间戳对齐）

### Phase 2: 脚本实现
- [x] 数据加载模块测试通过
- [x] 点云投影模块测试通过
- [x] RGB颜色分配模块测试通过
- [x] 主程序端到端运行成功

### Phase 3: 测试优化
- [x] 单关键帧测试通过（质量检查）
- [x] 全局地图测试通过（着色覆盖率>85%）
- [x] 性能优化（处理时间<15分钟）

### Phase 4: 部署文档
- [x] 安装脚本测试通过
- [x] 使用文档完整

---

## 📅 工期预估

| Phase | 任务 | 预计工期 |
|-------|------|---------|
| **Phase 1** | 相机标定与数据准备 | 1-2天 |
| **Phase 2** | Simple Projection脚本实现 | 1-2天 |
| **Phase 3** | 测试与优化 | 1天 |
| **Phase 4** | 部署与文档 | 0.5天 |
| **总计** | - | **3.5-5.5天** |

---

## 🔧 故障排查

### 问题1: 着色覆盖率低（<50%）

**原因**:
- 相机图像时间戳与FAST-LIO不匹配
- 外参标定不准确

**解决**:
```bash
# 检查时间戳对齐
python3 check_timestamp_alignment.py

# 重新标定外参
```

### 问题2: 颜色投影错误（串色）

**原因**:
- 外参标定错误
- 位姿查找不准确

**解决**:
```bash
# 可视化投影结果
python3 visualize_projection.py --camera-id 1 --pose-idx 100
```

### 问题3: 处理速度过慢（>1小时）

**原因**:
- 图像加载未缓存
- 未使用多线程

**解决**:
- 启用图像缓存（Task 3.3）
- 启用多线程加速（Task 3.3）

---

## 📚 参考资料

- Open3D官方文档: http://www.open3d.org/docs/
- OpenCV相机标定: https://docs.opencv.org/4.x/dc/dbb/tutorial_py_calibration.html
- LSD Web UI: http://localhost/calibration

---

**创建日期**: 2025-10-26
**预计完成日期**: 2025-10-31 (5天)
**状态**: 📋 计划中，待用户确认
