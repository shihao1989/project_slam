# hdl_graph_slam 回环闭合与地图合并技术分析

## 目录
1. [回环闭合机制](#1-回环闭合机制)
2. [地图保存与加载机制](#2-地图保存与加载机制)
3. [手动合并多个地图的方法](#3-手动合并多个地图的方法)
4. [手动修正回环的方法](#4-手动修正回环的方法)
5. [实用工具和脚本](#5-实用工具和脚本)
6. [实际操作步骤](#6-实际操作步骤)

---

## 1. 回环闭合机制

### 1.1 核心原理

hdl_graph_slam使用基于**扫描匹配的回环检测**机制，主要由`LoopDetector`类实现：

**关键代码位置**：
- 回环检测器：`/home/fuxin/slam_ws/src/hdl_graph_slam/include/hdl_graph_slam/loop_detector.hpp`
- 主节点调用：`/home/fuxin/slam_ws/src/hdl_graph_slam/apps/hdl_graph_slam_nodelet.cpp:566`

**回环检测流程**：
```cpp
// 1. 检测回环候选
std::vector<Loop::Ptr> loops = loop_detector->detect(keyframes, new_keyframes, *graph_slam);

// 2. 为每个检测到的回环添加约束边
for(const auto& loop : loops) {
    Eigen::Isometry3d relpose(loop->relative_pose.cast<double>());
    Eigen::MatrixXd information_matrix = inf_calclator->calc_information_matrix(
        loop->key1->cloud, loop->key2->cloud, relpose);
    auto edge = graph_slam->add_se3_edge(loop->key1->node, loop->key2->node,
                                         relpose, information_matrix);
    graph_slam->add_robust_kernel(edge, "NONE", 1.0);
}
```

### 1.2 关键参数配置

**室内配置** (`hdl_fastlio_indoor.launch`):
```xml
<param name="distance_thresh" value="10.0"/>          <!-- 候选回环最大空间距离 -->
<param name="accum_distance_thresh" value="15.0"/>    <!-- 最小累计移动距离 -->
<param name="min_edge_interval" value="3.0"/>         <!-- 回环边最小间隔 -->
<param name="fitness_score_thresh" value="0.5"/>      <!-- 匹配质量阈值 -->
<param name="fitness_score_max_range" value="5.0"/>   <!-- 最大对应点距离 -->
```

**室外配置** (`hdl_fastlio_outdoor.launch`):
```xml
<param name="distance_thresh" value="20.0"/>          <!-- 更大的搜索半径 -->
<param name="accum_distance_thresh" value="30.0"/>    <!-- 更大的累计距离要求 -->
<param name="fitness_score_thresh" value="1.0"/>      <!-- 更宽松的匹配阈值 -->
```

### 1.3 回环检测触发条件

1. **空间距离条件**：当前关键帧与候选关键帧的估计距离 < `distance_thresh`
2. **累计距离条件**：两帧间的累计移动距离 > `accum_distance_thresh`
3. **时间间隔条件**：距离上一次回环边的累计距离 > `min_edge_interval`
4. **匹配质量条件**：扫描匹配fitness score < `fitness_score_thresh`

### 1.4 Loop数据结构

```cpp
struct Loop {
    KeyFrame::Ptr key1;              // 回环起点关键帧
    KeyFrame::Ptr key2;              // 回环终点关键帧
    Eigen::Matrix4f relative_pose;   // 两帧间的相对位姿（通过scan matching计算）
};
```

---

## 2. 地图保存与加载机制

### 2.1 数据组织结构

hdl_graph_slam使用**分层目录结构**保存完整的建图会话：

```
map_directory/
├── graph.g2o              # pose graph主文件（顶点+边）
├── graph.g2o.kernels      # robust kernel配置
├── 000000/                # 关键帧0
│   ├── data               # 元数据（时间戳、位姿、id等）
│   └── cloud.pcd          # 点云数据
├── 000001/                # 关键帧1
│   ├── data
│   └── cloud.pcd
├── 000002/
...
```

### 2.2 关键文件格式

#### 2.2.1 graph.g2o 格式

g2o是一种标准的图优化文件格式，文本可读：

```g2o
# 顶点（VERTEX_SE3 id x y z qx qy qz qw）
VERTEX_SE3:QUAT 0 0.0 0.0 0.0 0.0 0.0 0.0 1.0
VERTEX_SE3:QUAT 1 1.234 0.567 0.0 0.0 0.0 0.1 0.995
VERTEX_SE3:QUAT 2 2.456 1.234 0.0 0.0 0.0 0.2 0.980
...

# 边（EDGE_SE3 id1 id2 dx dy dz dqx dqy dqz dqw 信息矩阵[上三角21个值]）
EDGE_SE3:QUAT 0 1 1.234 0.567 0.0 0.0 0.0 0.1 0.995 100 0 0 0 0 0 100 0 0 0 0 100 0 0 0 100 0 0 100 0 100
EDGE_SE3:QUAT 1 2 1.222 0.667 0.0 0.0 0.0 0.1 0.985 100 0 0 0 0 0 100 0 0 0 0 100 0 0 0 100 0 0 100 0 100
EDGE_SE3:QUAT 0 10 0.123 0.234 0.0 0.0 0.0 0.01 0.999 50 0 0 0 0 0 50 0 0 0 0 50 0 0 0 50 0 0 50 0 50  # 回环约束
```

**关键字段解释**：
- `VERTEX_SE3:QUAT id x y z qx qy qz qw` - 位姿顶点（位置+四元数）
- `EDGE_SE3:QUAT id1 id2 ...` - 连接两个顶点的约束边
- 信息矩阵（6×6上三角，21个值）- 表示约束的置信度

#### 2.2.2 keyframe/data 格式

纯文本格式，包含关键帧元数据：

```
stamp 1633024800 123456789
estimate
1.0 0.0 0.0 1.234
0.0 1.0 0.0 0.567
0.0 0.0 1.0 0.0
0.0 0.0 0.0 1.0
odom
1.0 0.0 0.0 1.200
0.0 1.0 0.0 0.550
0.0 0.0 1.0 0.0
0.0 0.0 0.0 1.0
accum_distance 12.345
floor_coeffs 0.0 0.0 1.0 0.0
id 123
```

### 2.3 ROS服务接口

#### DumpGraph - 导出完整地图

**服务定义**：
```
string destination   # 目标目录路径
---
bool success        # 是否成功
```

**调用示例**：
```bash
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/session1'"
```

**实现位置**：`hdl_graph_slam_nodelet.cpp:932`

**导出内容**：
- `graph.g2o` - 完整的pose graph
- `000000/`, `000001/`, ... - 所有关键帧数据

#### LoadGraph - 加载保存的地图

**服务定义**：
```
string path         # 地图目录路径
---
bool success       # 是否成功
```

**调用示例**：
```bash
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/session1'"
```

**实现位置**：`hdl_graph_slam_nodelet.cpp:818`

**加载过程**：
1. 读取`graph.g2o`恢复pose graph结构
2. 遍历子目录加载所有keyframe
3. 重建keyframe与graph顶点的关联
4. 更新可视化快照

#### SaveMap - 导出点云地图

**服务定义**：
```
bool utm            # 是否使用UTM坐标
float32 resolution  # 下采样分辨率
string destination  # 保存目录
---
bool success       # 是否成功
```

**调用示例**：
```bash
rosservice call /hdl_graph_slam/save_map "utm: false
resolution: 0.1
destination: '/home/fuxin/data_sda/project_slam/maps/map1'"
```

**导出内容**：
- 合并后的全局点云地图（PCD格式）
- 不包含graph结构（仅点云）

---

## 3. 手动合并多个地图的方法

### 3.1 方法一：使用g2o工具合并（推荐）

#### 安装g2o_viewer（可选，用于可视化）

```bash
# 如果未安装g2o可视化工具
sudo apt-get install libqglviewer-dev-qt5
cd ~/slam_ws/src
git clone https://github.com/RainerKuemmerle/g2o.git
cd g2o
mkdir build && cd build
cmake .. -DBUILD_WITH_MARCH_NATIVE=OFF
make -j4
sudo make install
```

#### 方法步骤

**步骤1：导出两个建图会话**

```bash
# 启动SLAM系统，完成第一个区域的建图
./start_full_slam.sh indoor

# ... 机器人在区域A移动 ...

# 保存第一个地图
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/map_A'"

# 重启系统，建图区域B
./stop_full_slam.sh no
./start_full_slam.sh indoor

# ... 机器人在区域B移动（需要与区域A有重叠） ...

# 保存第二个地图
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/map_B'"
./stop_full_slam.sh no
```

**步骤2：创建合并脚本**

创建 `/home/fuxin/data_sda/project_slam/merge_maps.py`：

```python
#!/usr/bin/env python3
"""
手动合并两个hdl_graph_slam地图
需要用户指定两个地图的重叠关键帧ID及其相对位姿
"""

import numpy as np
import os
import shutil
from scipy.spatial.transform import Rotation as R

def merge_g2o_graphs(map_A_dir, map_B_dir, output_dir,
                     keyframe_A_id, keyframe_B_id,
                     relative_transform):
    """
    合并两个g2o图

    参数:
        map_A_dir: 地图A的目录
        map_B_dir: 地图B的目录
        output_dir: 输出目录
        keyframe_A_id: 地图A中的重叠关键帧ID
        keyframe_B_id: 地图B中的重叠关键帧ID
        relative_transform: 从A到B的相对变换 [x, y, z, qx, qy, qz, qw]
    """

    # 创建输出目录
    os.makedirs(output_dir, exist_ok=True)

    # 读取graph A
    with open(os.path.join(map_A_dir, 'graph.g2o'), 'r') as f:
        graph_A_lines = f.readlines()

    # 读取graph B
    with open(os.path.join(map_B_dir, 'graph.g2o'), 'r') as f:
        graph_B_lines = f.readlines()

    # 解析graph A获取最大顶点ID
    max_vertex_id_A = 0
    for line in graph_A_lines:
        if line.startswith('VERTEX_SE3'):
            parts = line.split()
            vertex_id = int(parts[1])
            max_vertex_id_A = max(max_vertex_id_A, vertex_id)

    print(f"地图A最大顶点ID: {max_vertex_id_A}")

    # 合并图：将graph B的顶点ID偏移
    offset = max_vertex_id_A + 1
    graph_B_shifted = []

    for line in graph_B_lines:
        if line.startswith('VERTEX_SE3'):
            parts = line.split()
            old_id = int(parts[1])
            new_id = old_id + offset
            parts[1] = str(new_id)
            graph_B_shifted.append(' '.join(parts) + '\n')
        elif line.startswith('EDGE_SE3'):
            parts = line.split()
            old_id1 = int(parts[1])
            old_id2 = int(parts[2])
            new_id1 = old_id1 + offset
            new_id2 = old_id2 + offset
            parts[1] = str(new_id1)
            parts[2] = str(new_id2)
            graph_B_shifted.append(' '.join(parts) + '\n')
        else:
            graph_B_shifted.append(line)

    # 创建回环约束边
    x, y, z, qx, qy, qz, qw = relative_transform

    # 信息矩阵（6x6上三角，这里使用简单的单位矩阵 * 权重）
    # 实际应用中应根据匹配置信度调整
    weight = 100.0  # 可调整权重
    info_matrix = [weight, 0, 0, 0, 0, 0,  # xx
                       weight, 0, 0, 0, 0,  # yy
                           weight, 0, 0, 0,  # zz
                               weight, 0, 0,  # roll-roll
                                   weight, 0,  # pitch-pitch
                                       weight]  # yaw-yaw

    loop_edge = f"EDGE_SE3:QUAT {keyframe_A_id} {keyframe_B_id + offset} " \
                f"{x} {y} {z} {qx} {qy} {qz} {qw} " \
                f"{' '.join(map(str, info_matrix))}\n"

    # 写入合并后的图
    with open(os.path.join(output_dir, 'graph.g2o'), 'w') as f:
        f.writelines(graph_A_lines)
        f.writelines(graph_B_shifted)
        f.write(loop_edge)

    print(f"已添加回环约束: {keyframe_A_id} -> {keyframe_B_id + offset}")
    print(f"相对位姿: [{x}, {y}, {z}], quat: [{qx}, {qy}, {qz}, {qw}]")

    # 复制关键帧数据
    print("正在复制关键帧数据...")

    # 复制地图A的关键帧
    keyframe_dirs_A = sorted([d for d in os.listdir(map_A_dir)
                             if os.path.isdir(os.path.join(map_A_dir, d))
                             and d.isdigit()])
    for kf_dir in keyframe_dirs_A:
        src = os.path.join(map_A_dir, kf_dir)
        dst = os.path.join(output_dir, kf_dir)
        shutil.copytree(src, dst)

        # 修改data文件中的id（保持不变）
        # 实际无需修改，因为g2o加载时会自动匹配

    # 复制地图B的关键帧（需要重命名）
    keyframe_dirs_B = sorted([d for d in os.listdir(map_B_dir)
                             if os.path.isdir(os.path.join(map_B_dir, d))
                             and d.isdigit()])
    for kf_dir in keyframe_dirs_B:
        old_num = int(kf_dir)
        new_num = old_num + offset
        new_kf_dir = f"{new_num:06d}"

        src = os.path.join(map_B_dir, kf_dir)
        dst = os.path.join(output_dir, new_kf_dir)
        shutil.copytree(src, dst)

        # 修改data文件中的id
        data_file = os.path.join(dst, 'data')
        with open(data_file, 'r') as f:
            lines = f.readlines()

        with open(data_file, 'w') as f:
            for line in lines:
                if line.startswith('id '):
                    old_id = int(line.split()[1])
                    new_id = old_id + offset
                    f.write(f'id {new_id}\n')
                else:
                    f.write(line)

    print(f"合并完成！输出目录: {output_dir}")
    print(f"总顶点数: {max_vertex_id_A + 1 + len(keyframe_dirs_B)}")
    print(f"总关键帧: {len(keyframe_dirs_A) + len(keyframe_dirs_B)}")

def calculate_relative_transform_from_keyframes(map_A_dir, map_B_dir,
                                                keyframe_A_id, keyframe_B_id):
    """
    从两个关键帧的估计位姿计算相对变换
    假设两个关键帧对应同一物理位置
    """
    # 读取关键帧A的位姿
    kf_A_data = os.path.join(map_A_dir, f"{keyframe_A_id:06d}", 'data')
    with open(kf_A_data, 'r') as f:
        lines = f.readlines()

    pose_A = None
    reading_estimate = False
    estimate_lines = []

    for line in lines:
        if line.strip() == 'estimate':
            reading_estimate = True
            continue
        if reading_estimate:
            estimate_lines.append(line.strip())
            if len(estimate_lines) == 4:
                break

    # 构建4x4变换矩阵
    T_A = np.array([list(map(float, line.split())) for line in estimate_lines])

    # 同样处理关键帧B
    kf_B_data = os.path.join(map_B_dir, f"{keyframe_B_id:06d}", 'data')
    with open(kf_B_data, 'r') as f:
        lines = f.readlines()

    reading_estimate = False
    estimate_lines = []

    for line in lines:
        if line.strip() == 'estimate':
            reading_estimate = True
            continue
        if reading_estimate:
            estimate_lines.append(line.strip())
            if len(estimate_lines) == 4:
                break

    T_B = np.array([list(map(float, line.split())) for line in estimate_lines])

    # 计算相对变换: T_rel = T_A^-1 * T_B
    T_rel = np.linalg.inv(T_A) @ T_B

    # 提取位置和旋转
    x, y, z = T_rel[:3, 3]
    rot_matrix = T_rel[:3, :3]
    rot = R.from_matrix(rot_matrix)
    qx, qy, qz, qw = rot.as_quat()

    return [x, y, z, qx, qy, qz, qw]

# 使用示例
if __name__ == '__main__':
    # 配置参数
    map_A_dir = '/home/fuxin/data_sda/project_slam/maps/map_A'
    map_B_dir = '/home/fuxin/data_sda/project_slam/maps/map_B'
    output_dir = '/home/fuxin/data_sda/project_slam/maps/merged_map'

    # 需要手动确定的重叠关键帧ID
    # 可以通过可视化工具或检查关键帧位置来确定
    keyframe_A_id = 150  # 地图A中的某个关键帧
    keyframe_B_id = 10   # 地图B中对应相同位置的关键帧

    # 方法1: 自动计算相对变换（假设两个关键帧在同一位置）
    print("自动计算相对变换...")
    relative_transform = calculate_relative_transform_from_keyframes(
        map_A_dir, map_B_dir, keyframe_A_id, keyframe_B_id)

    # 方法2: 手动指定相对变换（更准确）
    # relative_transform = [0.5, 0.3, 0.0, 0.0, 0.0, 0.1, 0.995]  # [x, y, z, qx, qy, qz, qw]

    print(f"使用相对变换: {relative_transform}")

    # 执行合并
    merge_g2o_graphs(map_A_dir, map_B_dir, output_dir,
                    keyframe_A_id, keyframe_B_id,
                    relative_transform)

    print("\n合并完成！")
    print("下一步：")
    print("1. 可选：使用g2o_viewer查看合并后的图")
    print(f"   g2o_viewer {output_dir}/graph.g2o")
    print("2. 使用ROS加载合并后的地图")
    print(f"   rosservice call /hdl_graph_slam/load \"path: '{output_dir}'\"")
    print("3. 触发优化以消除累积误差")
```

**步骤3：执行合并并重新优化**

```bash
# 1. 执行合并脚本
chmod +x /home/fuxin/data_sda/project_slam/merge_maps.py
python3 /home/fuxin/data_sda/project_slam/merge_maps.py

# 2. 可视化检查（可选）
g2o_viewer /home/fuxin/data_sda/project_slam/maps/merged_map/graph.g2o

# 3. 在ROS中加载合并后的地图
./start_full_slam.sh indoor  # 启动系统
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/merged_map'"

# 4. 图优化会自动运行，等待几秒后保存优化后的地图
sleep 10
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/merged_optimized'"
```

### 3.2 方法二：使用PCL点云配准工具

适用于没有准确回环信息的情况，通过ICP配准两个地图：

创建 `/home/fuxin/data_sda/project_slam/merge_maps_icp.py`：

```python
#!/usr/bin/env python3
"""
使用PCL ICP配准合并两个点云地图
适用于没有准确回环约束的情况
"""

import pcl
import numpy as np
import glob
import os

def load_map_pointcloud(map_dir):
    """加载地图目录中的所有点云并合并"""
    pcd_files = sorted(glob.glob(os.path.join(map_dir, '*/cloud.pcd')))

    print(f"找到 {len(pcd_files)} 个点云文件")

    all_points = []
    for pcd_file in pcd_files:
        cloud = pcl.load(pcd_file)
        points = np.asarray(cloud)
        all_points.append(points)

    merged = np.vstack(all_points)
    return pcl.PointCloud(merged.astype(np.float32))

def icp_align_maps(source_cloud, target_cloud, max_iterations=50):
    """使用ICP配准两个点云"""

    # 下采样加速
    voxel_size = 0.5  # 0.5m体素
    sor = source_cloud.make_voxel_grid_filter()
    sor.set_leaf_size(voxel_size, voxel_size, voxel_size)
    source_downsampled = sor.filter()

    sor = target_cloud.make_voxel_grid_filter()
    sor.set_leaf_size(voxel_size, voxel_size, voxel_size)
    target_downsampled = sor.filter()

    print(f"下采样后点数: source={source_downsampled.size}, target={target_downsampled.size}")

    # ICP配准
    icp = source_downsampled.make_IterativeClosestPoint()
    converged, transformation, estimate, fitness = icp.icp(
        source_downsampled, target_downsampled, max_iterations)

    print(f"ICP收敛: {converged}, Fitness: {fitness}")
    print(f"变换矩阵:\n{transformation}")

    return transformation, fitness

def merge_with_icp(map_A_dir, map_B_dir, output_pcd):
    """使用ICP合并两个地图"""

    print("加载地图A...")
    cloud_A = load_map_pointcloud(map_A_dir)

    print("加载地图B...")
    cloud_B = load_map_pointcloud(map_B_dir)

    print("执行ICP配准...")
    transformation, fitness = icp_align_maps(cloud_B, cloud_A)

    if fitness > 1.0:
        print(f"警告: ICP匹配质量较差 (fitness={fitness})")
        print("建议：")
        print("1. 确保两个地图有足够的重叠区域")
        print("2. 手动提供初始位姿估计")
        return False

    # 应用变换到cloud_B
    cloud_B_transformed = pcl.PointCloud()
    # 这里需要手动实现变换应用，因为python-pcl API限制
    points_B = np.asarray(cloud_B)
    points_B_homo = np.hstack([points_B[:, :3], np.ones((points_B.shape[0], 1))])
    points_B_transformed = (transformation @ points_B_homo.T).T[:, :3]

    # 合并
    points_A = np.asarray(cloud_A)[:, :3]
    merged_points = np.vstack([points_A, points_B_transformed])
    merged_cloud = pcl.PointCloud(merged_points.astype(np.float32))

    # 保存
    pcl.save(merged_cloud, output_pcd)
    print(f"合并后的点云已保存: {output_pcd}")
    print(f"总点数: {merged_cloud.size}")

    return True

if __name__ == '__main__':
    map_A_dir = '/home/fuxin/data_sda/project_slam/maps/map_A'
    map_B_dir = '/home/fuxin/data_sda/project_slam/maps/map_B'
    output_pcd = '/home/fuxin/data_sda/project_slam/maps/merged_icp.pcd'

    merge_with_icp(map_A_dir, map_B_dir, output_pcd)
```

**注意**：此方法仅合并点云，不保留pose graph结构。

---

## 4. 手动修正回环的方法

### 4.1 方法一：手动编辑g2o文件（精确控制）

#### 步骤1：导出当前地图

```bash
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/to_fix'"
```

#### 步骤2：分析并识别错误回环

使用g2o_viewer可视化：

```bash
g2o_viewer /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o
```

**识别错误回环的特征**：
- 显著的轨迹跳变
- 点云重叠区域错位
- Chi-squared误差突然增大

#### 步骤3：创建回环修正脚本

创建 `/home/fuxin/data_sda/project_slam/fix_loop_closure.py`：

```python
#!/usr/bin/env python3
"""
手动修正g2o文件中的回环约束
可以删除错误回环或添加新回环
"""

import sys
import numpy as np
from scipy.spatial.transform import Rotation as R

def parse_g2o_line(line):
    """解析g2o文件的一行"""
    parts = line.strip().split()
    if not parts:
        return None, None

    line_type = parts[0]
    return line_type, parts

def is_loop_edge(parts, accum_distance_thresh=15.0):
    """
    判断一条边是否为回环边
    启发式方法：如果边连接的两个顶点ID差值较大，可能是回环
    """
    if len(parts) < 3:
        return False

    try:
        id1 = int(parts[1])
        id2 = int(parts[2])
        # 顶点ID差值大于阈值，认为可能是回环边而非序列边
        return abs(id2 - id1) > 10  # 可调整阈值
    except:
        return False

def remove_loop_edges(input_g2o, output_g2o, vertex_id_pairs_to_remove=None):
    """
    删除指定的回环边

    参数:
        input_g2o: 输入g2o文件路径
        output_g2o: 输出g2o文件路径
        vertex_id_pairs_to_remove: 要删除的边的顶点ID对列表，例如 [(10, 100), (20, 150)]
                                   如果为None，则删除所有检测到的回环边
    """

    removed_count = 0
    kept_count = 0

    with open(input_g2o, 'r') as f_in, open(output_g2o, 'w') as f_out:
        for line in f_in:
            line_type, parts = parse_g2o_line(line)

            if line_type and line_type.startswith('EDGE_SE3'):
                if vertex_id_pairs_to_remove is None:
                    # 自动检测并删除回环边
                    if is_loop_edge(parts):
                        removed_count += 1
                        print(f"删除回环边: {parts[1]} -> {parts[2]}")
                        continue
                else:
                    # 只删除指定的边
                    id1, id2 = int(parts[1]), int(parts[2])
                    if (id1, id2) in vertex_id_pairs_to_remove or \
                       (id2, id1) in vertex_id_pairs_to_remove:
                        removed_count += 1
                        print(f"删除指定边: {id1} -> {id2}")
                        continue

                kept_count += 1

            f_out.write(line)

    print(f"\n处理完成:")
    print(f"  删除边数: {removed_count}")
    print(f"  保留边数: {kept_count}")

def add_loop_edge(input_g2o, output_g2o,
                  vertex_id1, vertex_id2,
                  relative_transform,
                  information_weight=100.0):
    """
    添加新的回环约束边

    参数:
        input_g2o: 输入g2o文件路径
        output_g2o: 输出g2o文件路径
        vertex_id1, vertex_id2: 要连接的两个顶点ID
        relative_transform: 相对变换 [x, y, z, qx, qy, qz, qw]
        information_weight: 信息矩阵权重
    """

    # 读取原文件
    with open(input_g2o, 'r') as f:
        lines = f.readlines()

    # 构建新的回环边
    x, y, z, qx, qy, qz, qw = relative_transform

    # 6x6信息矩阵上三角（21个值）
    info_matrix = [information_weight, 0, 0, 0, 0, 0,  # xx
                   information_weight, 0, 0, 0, 0,      # yy
                   information_weight, 0, 0, 0,         # zz
                   information_weight, 0, 0,            # roll
                   information_weight, 0,               # pitch
                   information_weight]                  # yaw

    loop_edge = f"EDGE_SE3:QUAT {vertex_id1} {vertex_id2} " \
                f"{x} {y} {z} {qx} {qy} {qz} {qw} " \
                f"{' '.join(map(str, info_matrix))}\n"

    # 写入新文件
    with open(output_g2o, 'w') as f:
        f.writelines(lines)
        f.write(loop_edge)

    print(f"已添加回环边: {vertex_id1} -> {vertex_id2}")
    print(f"相对位姿: t=[{x:.3f}, {y:.3f}, {z:.3f}], q=[{qx:.3f}, {qy:.3f}, {qz:.3f}, {qw:.3f}]")

def modify_edge_weight(input_g2o, output_g2o,
                      vertex_id_pairs, new_weight):
    """
    修改指定边的信息矩阵权重
    用于调整回环约束的置信度
    """

    modified_count = 0

    with open(input_g2o, 'r') as f_in, open(output_g2o, 'w') as f_out:
        for line in f_in:
            line_type, parts = parse_g2o_line(line)

            if line_type and line_type.startswith('EDGE_SE3'):
                id1, id2 = int(parts[1]), int(parts[2])

                if (id1, id2) in vertex_id_pairs or (id2, id1) in vertex_id_pairs:
                    # 修改信息矩阵
                    # parts[3:10] 是位姿, parts[10:31] 是信息矩阵
                    new_info = [new_weight, 0, 0, 0, 0, 0,
                               new_weight, 0, 0, 0, 0,
                               new_weight, 0, 0, 0,
                               new_weight, 0, 0,
                               new_weight, 0,
                               new_weight]

                    modified_line = ' '.join(parts[:10]) + ' ' + \
                                  ' '.join(map(str, new_info)) + '\n'
                    f_out.write(modified_line)
                    modified_count += 1
                    print(f"修改边权重: {id1} -> {id2}, 新权重={new_weight}")
                else:
                    f_out.write(line)
            else:
                f_out.write(line)

    print(f"修改了 {modified_count} 条边的权重")

def list_all_edges(g2o_file, only_loops=False):
    """列出文件中的所有边（或仅回环边）"""

    edges = []

    with open(g2o_file, 'r') as f:
        for line in f:
            line_type, parts = parse_g2o_line(line)

            if line_type and line_type.startswith('EDGE_SE3'):
                id1, id2 = int(parts[1]), int(parts[2])

                if only_loops and not is_loop_edge(parts):
                    continue

                # 提取位姿
                x, y, z = float(parts[3]), float(parts[4]), float(parts[5])
                qx, qy, qz, qw = [float(parts[i]) for i in range(6, 10)]

                edges.append({
                    'id1': id1,
                    'id2': id2,
                    'translation': [x, y, z],
                    'quaternion': [qx, qy, qz, qw],
                    'is_loop': is_loop_edge(parts)
                })

    return edges

# CLI接口
def main():
    import argparse

    parser = argparse.ArgumentParser(description='手动修正g2o文件中的回环约束')
    subparsers = parser.add_subparsers(dest='command', help='命令')

    # list命令
    list_parser = subparsers.add_parser('list', help='列出所有边')
    list_parser.add_argument('input', help='输入g2o文件')
    list_parser.add_argument('--loops-only', action='store_true', help='仅显示回环边')

    # remove命令
    remove_parser = subparsers.add_parser('remove', help='删除回环边')
    remove_parser.add_argument('input', help='输入g2o文件')
    remove_parser.add_argument('output', help='输出g2o文件')
    remove_parser.add_argument('--pairs', nargs='+', help='要删除的边对，格式: id1-id2')
    remove_parser.add_argument('--all-loops', action='store_true', help='删除所有检测到的回环边')

    # add命令
    add_parser = subparsers.add_parser('add', help='添加回环边')
    add_parser.add_argument('input', help='输入g2o文件')
    add_parser.add_argument('output', help='输出g2o文件')
    add_parser.add_argument('id1', type=int, help='顶点1 ID')
    add_parser.add_argument('id2', type=int, help='顶点2 ID')
    add_parser.add_argument('--transform', nargs=7, type=float, required=True,
                          help='相对变换: x y z qx qy qz qw')
    add_parser.add_argument('--weight', type=float, default=100.0, help='信息矩阵权重')

    # modify命令
    modify_parser = subparsers.add_parser('modify', help='修改边权重')
    modify_parser.add_argument('input', help='输入g2o文件')
    modify_parser.add_argument('output', help='输出g2o文件')
    modify_parser.add_argument('--pairs', nargs='+', required=True, help='边对，格式: id1-id2')
    modify_parser.add_argument('--weight', type=float, required=True, help='新权重')

    args = parser.parse_args()

    if args.command == 'list':
        edges = list_all_edges(args.input, only_loops=args.loops_only)
        print(f"\n找到 {len(edges)} 条边:\n")
        for e in edges:
            loop_str = " [LOOP]" if e['is_loop'] else ""
            print(f"{e['id1']:4d} -> {e['id2']:4d}  "
                  f"t=[{e['translation'][0]:7.3f}, {e['translation'][1]:7.3f}, {e['translation'][2]:7.3f}]"
                  f"{loop_str}")

    elif args.command == 'remove':
        if args.all_loops:
            remove_loop_edges(args.input, args.output, vertex_id_pairs_to_remove=None)
        else:
            pairs = [tuple(map(int, p.split('-'))) for p in args.pairs]
            remove_loop_edges(args.input, args.output, vertex_id_pairs_to_remove=pairs)

    elif args.command == 'add':
        add_loop_edge(args.input, args.output, args.id1, args.id2,
                     args.transform, args.weight)

    elif args.command == 'modify':
        pairs = [tuple(map(int, p.split('-'))) for p in args.pairs]
        modify_edge_weight(args.input, args.output, pairs, args.weight)

    else:
        parser.print_help()

if __name__ == '__main__':
    main()
```

#### 步骤4：使用修正脚本

```bash
# 设置脚本可执行
chmod +x /home/fuxin/data_sda/project_slam/fix_loop_closure.py

# 1. 列出所有回环边
python3 /home/fuxin/data_sda/project_slam/fix_loop_closure.py list \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o --loops-only

# 2. 删除错误的回环边（例如10->150和20->180）
python3 /home/fuxin/data_sda/project_slam/fix_loop_closure.py remove \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph_fixed.g2o \
    --pairs 10-150 20-180

# 3. 添加新的正确回环边
python3 /home/fuxin/data_sda/project_slam/fix_loop_closure.py add \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph_fixed.g2o \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph_fixed2.g2o \
    15 160 --transform 0.5 0.3 0.0 0.0 0.0 0.1 0.995 --weight 150.0

# 4. 修改某条边的权重（降低不确定回环的影响）
python3 /home/fuxin/data_sda/project_slam/fix_loop_closure.py modify \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph_fixed2.g2o \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph_final.g2o \
    --pairs 25-200 --weight 50.0

# 5. 替换原graph.g2o
cp /home/fuxin/data_sda/project_slam/maps/to_fix/graph_final.g2o \
   /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o

# 6. 在ROS中重新加载并优化
./start_full_slam.sh indoor
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/to_fix'"
sleep 10  # 等待优化完成
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/fixed_optimized'"
```

### 4.2 方法二：调整回环检测参数（预防性）

修改launch文件中的参数以减少错误回环：

```xml
<!-- 更严格的回环检测 -->
<param name="distance_thresh" value="5.0"/>           <!-- 减小搜索半径 -->
<param name="fitness_score_thresh" value="0.3"/>      <!-- 更严格的匹配阈值 -->
<param name="fitness_score_max_range" value="3.0"/>   <!-- 更小的对应点距离 -->
<param name="min_edge_interval" value="5.0"/>         <!-- 增大回环间隔 -->

<!-- 使用Robust Kernel降低异常回环影响 -->
<param name="loop_closure_edge_robust_kernel" value="Huber"/>
<param name="loop_closure_edge_robust_kernel_size" value="1.0"/>
```

### 4.3 方法三：使用g2o命令行工具优化

```bash
# 使用g2o自带的优化工具
g2o -i 100 -o /home/fuxin/data_sda/project_slam/maps/to_fix/graph_optimized.g2o \
    /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o

# 查看优化前后的chi2误差
g2o_viewer /home/fuxin/data_sda/project_slam/maps/to_fix/graph.g2o
g2o_viewer /home/fuxin/data_sda/project_slam/maps/to_fix/graph_optimized.g2o
```

---

## 5. 实用工具和脚本

### 5.1 地图质量检查脚本

创建 `/home/fuxin/data_sda/project_slam/check_map_quality.sh`：

```bash
#!/bin/bash
# 检查地图质量和回环闭合状态

MAP_DIR=$1

if [ -z "$MAP_DIR" ]; then
    echo "用法: $0 <地图目录>"
    exit 1
fi

echo "=== 地图质量检查 ==="
echo "地图目录: $MAP_DIR"
echo ""

# 检查文件完整性
if [ ! -f "$MAP_DIR/graph.g2o" ]; then
    echo "❌ 缺少 graph.g2o 文件"
    exit 1
fi

# 统计顶点和边
VERTEX_COUNT=$(grep -c "^VERTEX_SE3" "$MAP_DIR/graph.g2o")
EDGE_COUNT=$(grep -c "^EDGE_SE3" "$MAP_DIR/graph.g2o")

echo "📊 Graph统计:"
echo "  顶点数: $VERTEX_COUNT"
echo "  边数: $EDGE_COUNT"

# 估计回环边数量（启发式：顶点ID差>10的边）
LOOP_COUNT=0
while read line; do
    if [[ $line == EDGE_SE3* ]]; then
        IFS=' ' read -ra PARTS <<< "$line"
        ID1=${PARTS[1]}
        ID2=${PARTS[2]}
        DIFF=$((ID2 - ID1))
        if [ ${DIFF#-} -gt 10 ]; then
            ((LOOP_COUNT++))
        fi
    fi
done < "$MAP_DIR/graph.g2o"

echo "  回环边数（估计）: $LOOP_COUNT"

# 统计关键帧
KEYFRAME_COUNT=$(find "$MAP_DIR" -mindepth 1 -maxdepth 1 -type d -name "[0-9]*" | wc -l)
echo "  关键帧数: $KEYFRAME_COUNT"

# 检查数据一致性
if [ $VERTEX_COUNT -ne $KEYFRAME_COUNT ]; then
    echo "⚠️  警告: 顶点数与关键帧数不一致"
fi

# 计算平均边长（作为轨迹密度指标）
AVG_EDGE_RATIO=$(echo "scale=2; $EDGE_COUNT / $VERTEX_COUNT" | bc)
echo "  平均边/顶点比: $AVG_EDGE_RATIO"

if (( $(echo "$AVG_EDGE_RATIO < 1.5" | bc -l) )); then
    echo "⚠️  警告: 边密度较低，可能缺少回环"
fi

# 检查关键帧数据完整性
MISSING_DATA=0
for kf_dir in "$MAP_DIR"/[0-9]*; do
    if [ -d "$kf_dir" ]; then
        if [ ! -f "$kf_dir/data" ] || [ ! -f "$kf_dir/cloud.pcd" ]; then
            echo "⚠️  关键帧 $(basename $kf_dir) 数据不完整"
            ((MISSING_DATA++))
        fi
    fi
done

if [ $MISSING_DATA -gt 0 ]; then
    echo "❌ $MISSING_DATA 个关键帧数据不完整"
else
    echo "✅ 所有关键帧数据完整"
fi

# 计算地图大小
MAP_SIZE=$(du -sh "$MAP_DIR" | cut -f1)
echo "  地图大小: $MAP_SIZE"

echo ""
echo "=== 建议 ==="

if [ $LOOP_COUNT -lt 5 ] && [ $VERTEX_COUNT -gt 100 ]; then
    echo "⚠️  回环数量较少，建议："
    echo "   1. 机器人重访已建图区域以触发更多回环"
    echo "   2. 调整distance_thresh参数增大回环搜索范围"
fi

if (( $(echo "$AVG_EDGE_RATIO > 3.0" | bc -l) )); then
    echo "⚠️  边密度较高，可能存在过多回环，建议："
    echo "   1. 检查是否有错误回环"
    echo "   2. 增大min_edge_interval参数"
fi

echo ""
echo "✅ 检查完成"
```

### 5.2 快速可视化脚本

创建 `/home/fuxin/data_sda/project_slam/visualize_map.sh`：

```bash
#!/bin/bash
# 快速可视化地图

MAP_DIR=$1

if [ -z "$MAP_DIR" ]; then
    echo "用法: $0 <地图目录>"
    exit 1
fi

echo "可视化选项:"
echo "1. 使用g2o_viewer查看pose graph"
echo "2. 使用pcl_viewer查看点云地图"
echo "3. 在RViz中查看（需要运行ROS）"

read -p "选择 (1/2/3): " CHOICE

case $CHOICE in
    1)
        if command -v g2o_viewer &> /dev/null; then
            g2o_viewer "$MAP_DIR/graph.g2o"
        else
            echo "错误: 未安装g2o_viewer"
            echo "安装命令: sudo apt-get install libg2o"
        fi
        ;;
    2)
        # 合并所有PCD文件
        echo "正在合并点云..."
        TMP_FILE="/tmp/merged_map.pcd"
        pcl_concatenate_points_pcd "$MAP_DIR"/*/cloud.pcd "$TMP_FILE"

        if command -v pcl_viewer &> /dev/null; then
            pcl_viewer "$TMP_FILE"
        else
            echo "错误: 未安装pcl_viewer"
            echo "安装命令: sudo apt-get install pcl-tools"
        fi
        ;;
    3)
        echo "启动ROS加载地图..."
        ./start_full_slam.sh indoor &
        sleep 5
        rosservice call /hdl_graph_slam/load "path: '$MAP_DIR'"
        echo "请在RViz中查看 /hdl_graph_slam/map_points 话题"
        echo "按Enter键停止..."
        read
        ./stop_full_slam.sh no
        ;;
    *)
        echo "无效选择"
        ;;
esac
```

---

## 6. 实际操作步骤

### 6.1 场景1：合并两个独立地图

**情景**：机器人分别建立了办公室A和办公室B的地图，现在要合并为统一地图。

**步骤**：

1. **导出两个地图**
```bash
# 假设已完成两次独立建图
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/office_A'"
# 重启系统后
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/office_B'"
```

2. **识别重叠区域**
```bash
# 可视化两个地图，识别共同位置
./visualize_map.sh /home/fuxin/data_sda/project_slam/maps/office_A
./visualize_map.sh /home/fuxin/data_sda/project_slam/maps/office_B

# 记录对应的关键帧ID，例如：
# office_A的关键帧120在走廊位置
# office_B的关键帧15也在同一走廊位置
```

3. **执行合并**
```bash
cd /home/fuxin/data_sda/project_slam
python3 merge_maps.py
# 修改脚本中的参数：
#   keyframe_A_id = 120
#   keyframe_B_id = 15
```

4. **验证和优化**
```bash
# 检查合并质量
./check_map_quality.sh /home/fuxin/data_sda/project_slam/maps/merged_map

# 可视化
./visualize_map.sh /home/fuxin/data_sda/project_slam/maps/merged_map

# 在ROS中重新优化
./start_full_slam.sh indoor
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/merged_map'"
sleep 15
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/merged_optimized'"
```

### 6.2 场景2：修正单个错误回环

**情景**：在建图过程中发现轨迹出现跳变，怀疑某个回环约束错误。

**步骤**：

1. **导出当前地图**
```bash
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/with_error'"
```

2. **定位错误回环**
```bash
# 可视化graph
g2o_viewer /home/fuxin/data_sda/project_slam/maps/with_error/graph.g2o

# 列出所有回环
python3 fix_loop_closure.py list \
    /home/fuxin/data_sda/project_slam/maps/with_error/graph.g2o --loops-only

# 输出示例:
#   10 ->  150  t=[  0.234,   0.456,   0.012] [LOOP]
#   25 ->  180  t=[ 15.678,  20.345,   0.034] [LOOP] <-- 这个位移异常大！
#   40 ->  200  t=[  0.345,   0.678,   0.023] [LOOP]
```

3. **删除错误回环**
```bash
python3 fix_loop_closure.py remove \
    /home/fuxin/data_sda/project_slam/maps/with_error/graph.g2o \
    /home/fuxin/data_sda/project_slam/maps/with_error/graph_fixed.g2o \
    --pairs 25-180
```

4. **重新加载和优化**
```bash
cp /home/fuxin/data_sda/project_slam/maps/with_error/graph_fixed.g2o \
   /home/fuxin/data_sda/project_slam/maps/with_error/graph.g2o

./start_full_slam.sh indoor
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/with_error'"
sleep 10
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/corrected'"
```

### 6.3 场景3：添加缺失的回环

**情景**：机器人多次经过同一走廊，但系统未自动检测到回环，导致地图漂移。

**步骤**：

1. **识别应该有回环的位置**
```bash
# 查看轨迹和点云，找到应该重合但实际分离的位置
./visualize_map.sh /home/fuxin/data_sda/project_slam/maps/drifted

# 假设发现关键帧50和关键帧200应该在同一位置
```

2. **计算相对变换**

可以使用两种方法：

**方法A：基于点云ICP匹配**
```bash
# 提取两个关键帧的点云
pcl_viewer /home/fuxin/data_sda/project_slam/maps/drifted/000050/cloud.pcd &
pcl_viewer /home/fuxin/data_sda/project_slam/maps/drifted/000200/cloud.pcd &

# 使用pcl_registration手动对齐或编写ICP脚本
# 获得相对变换
```

**方法B：基于现有估计**
```python
# 使用merge_maps.py中的函数
python3 -c "
from merge_maps import calculate_relative_transform_from_keyframes
transform = calculate_relative_transform_from_keyframes(
    '/home/fuxin/data_sda/project_slam/maps/drifted',
    '/home/fuxin/data_sda/project_slam/maps/drifted',
    50, 200)
print(f'相对变换: {transform}')
"
```

3. **添加回环约束**
```bash
python3 fix_loop_closure.py add \
    /home/fuxin/data_sda/project_slam/maps/drifted/graph.g2o \
    /home/fuxin/data_sda/project_slam/maps/drifted/graph_with_loop.g2o \
    50 200 --transform 0.123 0.234 0.0 0.0 0.0 0.05 0.998 --weight 100.0
```

4. **重新优化**
```bash
cp /home/fuxin/data_sda/project_slam/maps/drifted/graph_with_loop.g2o \
   /home/fuxin/data_sda/project_slam/maps/drifted/graph.g2o

./start_full_slam.sh indoor
rosservice call /hdl_graph_slam/load "path: '/home/fuxin/data_sda/project_slam/maps/drifted'"
sleep 10
rosservice call /hdl_graph_slam/dump "destination: '/home/fuxin/data_sda/project_slam/maps/fixed_drift'"
```

---

## 7. 常见问题和解决方案

### Q1: 合并后的地图优化失败

**症状**：加载合并地图后，系统报告优化失败或chi2误差极大

**原因**：
- 回环约束的相对位姿不准确
- 信息矩阵权重设置不当
- 两个地图的坐标系不一致

**解决**：
1. 降低回环约束的权重
```bash
python3 fix_loop_closure.py modify graph.g2o graph_fixed.g2o \
    --pairs 150-10 --weight 50.0  # 降低权重
```

2. 使用ICP重新计算精确的相对位姿

3. 检查两个地图的第一帧位姿是否接近原点

### Q2: 删除回环后地图变形

**症状**：删除某个回环约束后，地图出现大范围变形

**原因**：该回环约束虽然不完美，但对整体结构有重要作用

**解决**：
1. 不要完全删除，而是降低权重
```bash
python3 fix_loop_closure.py modify ... --weight 20.0
```

2. 添加其他更准确的回环约束来替代

### Q3: 如何确定两个地图的对应关键帧

**方法**：
1. 使用时间戳（如果已记录）
2. 人工识别特征（门、走廊等）
3. 使用点云可视化工具手动对齐
4. 使用全局描述子匹配（需要额外开发）

---

## 8. 参考资源

- **g2o文档**: https://github.com/RainerKuemmerle/g2o
- **hdl_graph_slam源码**: https://github.com/koide3/hdl_graph_slam
- **PCL点云库文档**: https://pointclouds.org/
- **ROS服务调用**: http://wiki.ros.org/rosservice

---

## 附录A：g2o文件格式详解

### 完整的EDGE_SE3:QUAT格式

```
EDGE_SE3:QUAT id1 id2 dx dy dz qx qy qz qw info(0,0) info(0,1) info(0,2) info(0,3) info(0,4) info(0,5) info(1,1) info(1,2) info(1,3) info(1,4) info(1,5) info(2,2) info(2,3) info(2,4) info(2,5) info(3,3) info(3,4) info(3,5) info(4,4) info(4,5) info(5,5)
```

信息矩阵上三角21个值对应6x6矩阵：
```
     0   1   2   3   4   5
0  [00  01  02  03  04  05]
1      [11  12  13  14  15]
2          [22  23  24  25]
3              [33  34  35]
4                  [44  45]
5                      [55]
```

维度顺序：[x, y, z, roll, pitch, yaw]

---

**文档版本**: 1.0
**创建日期**: 2025-10-02
**适用系统**: hdl_graph_slam + FAST-LIO
