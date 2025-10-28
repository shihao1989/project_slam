# FAST-LIO-SAM 保存地图查看指南

**日期**: 2025-10-24
**目的**: 查看和分析保存的 FAST-LIO-SAM 地图

---

## 快速开始

### 最简单的方法：自动可视化脚本

```bash
# 查看最新保存的地图
./visualize_saved_map.sh

# 查看指定地图
./visualize_saved_map.sh /home/jgc/maps/fast_lio_sam_20251024_162040

# 查看最新地图（显式指定）
./visualize_saved_map.sh latest
```

**该脚本会自动**:
1. ✅ 启动 ROS Master
2. ✅ 发布地图点云到 `/pcd_map` 话题
3. ✅ 打开 RViz 进行可视化
4. ✅ 提供配置提示

**RViz 配置步骤**:
1. 点击左下角 **"Add"** 按钮
2. 选择 **"PointCloud2"**
3. Topic 设置为: **`/pcd_map`**
4. Fixed Frame 设置为: **`map`**
5. 调整显示参数:
   - **Size (点大小)**: 0.01 - 0.05
   - **Color Transformer**: `Intensity` 或 `AxisColor`
   - **Style**: `Points` 或 `Squares`

---

## 地图文件结构

### 标准地图目录结构

```
/home/jgc/maps/fast_lio_sam_YYYYMMDD_HHMMSS/
├── sequence/
│   ├── scans/                    # 每个关键帧的原始点云
│   │   ├── 000000.pcd
│   │   ├── 000001.pcd
│   │   └── ...
│   ├── sequence_map.pcd          # 合并后的完整地图 ★
│   ├── poses_tum.txt             # TUM 格式轨迹
│   └── poses_kitti.txt           # KITTI 格式轨迹
```

### 关键文件说明

| 文件 | 说明 | 用途 |
|------|------|------|
| `sequence_map.pcd` | 完整合并地图 | 主要可视化文件 |
| `scans/NNNNNN.pcd` | 单个关键帧点云 | 详细分析、局部检查 |
| `poses_tum.txt` | TUM格式位姿 | 轨迹分析、评估 |
| `poses_kitti.txt` | KITTI格式位姿 | 与其他SLAM系统对比 |

---

## 方法1: RViz 可视化（推荐）

### 使用自动脚本
```bash
./visualize_saved_map.sh latest
```

### 手动步骤

1. **启动 ROS Master**:
   ```bash
   roscore &
   ```

2. **发布地图点云**:
   ```bash
   ./publish_pcd_map.py /path/to/map/sequence/sequence_map.pcd
   ```

3. **启动 RViz**:
   ```bash
   rviz
   ```

4. **配置 RViz**:
   - Fixed Frame: `map`
   - Add → PointCloud2
   - Topic: `/pcd_map`

**优点**: 交互式、功能强大、可调整颜色/大小
**缺点**: 需要 ROS 环境

---

## 方法2: 查看地图统计信息

```bash
# 显示详细统计（点数、轨迹长度、边界框）
./view_fast_lio_sam_map.sh stats latest

# 仅显示位姿轨迹
./view_fast_lio_sam_map.sh poses latest

# 列出所有保存的地图
./view_fast_lio_sam_map.sh list
```

### 示例输出

```
===== 地图统计信息 =====
地图路径: /home/jgc/maps/fast_lio_sam_20251024_162040

总大小: 20M
关键帧数: 76
合并地图: 2.0M

===== 轨迹位姿数据 (TUM 格式) =====
位姿总数: 76
轨迹总长度: ~78.70m
边界框:
X: [-9.92, 10.55] (20.46m)
Y: [-5.30, 10.42] (15.72m)
Z: [-0.66, 0.24] (0.90m)
```

**优点**: 快速了解地图质量
**缺点**: 无可视化界面

---

## 方法3: CloudCompare（如已安装）

```bash
# 安装 CloudCompare
sudo snap install cloudcompare

# 查看地图
cloudcompare.CloudCompare /path/to/map/sequence/sequence_map.pcd
```

**优点**: 专业工具、功能丰富（测量、对齐、滤波等）
**缺点**: 需要额外安装

---

## 方法4: Python 脚本分析

### 读取和分析 PCD 文件

```python
#!/usr/bin/env python3

def read_pcd_stats(pcd_file):
    """读取PCD文件并输出统计信息"""
    points = []
    with open(pcd_file, 'r') as f:
        data_started = False
        for line in f:
            if data_started:
                parts = line.strip().split()
                if len(parts) >= 3:
                    x, y, z = map(float, parts[:3])
                    points.append([x, y, z])
            elif line.startswith('DATA'):
                data_started = True

    if points:
        xs = [p[0] for p in points]
        ys = [p[1] for p in points]
        zs = [p[2] for p in points]

        print(f"点云总数: {len(points)}")
        print(f"X 范围: [{min(xs):.2f}, {max(xs):.2f}] ({max(xs)-min(xs):.2f}m)")
        print(f"Y 范围: [{min(ys):.2f}, {max(ys):.2f}] ({max(ys)-min(ys):.2f}m)")
        print(f"Z 范围: [{min(zs):.2f}, {max(zs):.2f}] ({max(zs)-min(zs):.2f}m)")

# 使用
read_pcd_stats('/path/to/sequence_map.pcd')
```

---

## 方法5: 轨迹可视化

### 使用 Python matplotlib

```python
#!/usr/bin/env python3
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d import Axes3D

def plot_trajectory(poses_file):
    """绘制 TUM 格式轨迹"""
    positions = []

    with open(poses_file, 'r') as f:
        for line in f:
            if line.startswith('#'):
                continue
            parts = line.strip().split()
            if len(parts) >= 4:
                x, y, z = float(parts[1]), float(parts[2]), float(parts[3])
                positions.append([x, y, z])

    positions = list(zip(*positions))

    # 3D 轨迹
    fig = plt.figure(figsize=(12, 8))
    ax = fig.add_subplot(111, projection='3d')
    ax.plot(positions[0], positions[1], positions[2], 'b-', linewidth=2)
    ax.scatter(positions[0][0], positions[1][0], positions[2][0], c='g', s=100, label='起点')
    ax.scatter(positions[0][-1], positions[1][-1], positions[2][-1], c='r', s=100, label='终点')
    ax.set_xlabel('X (m)')
    ax.set_ylabel('Y (m)')
    ax.set_zlabel('Z (m)')
    ax.legend()
    ax.set_title('FAST-LIO-SAM 轨迹')
    plt.show()

# 使用
plot_trajectory('/path/to/poses_tum.txt')
```

### 2D 俯视图

```python
plt.figure(figsize=(10, 8))
plt.plot(positions[0], positions[1], 'b-', linewidth=2)
plt.scatter(positions[0][0], positions[1][0], c='g', s=100, label='起点')
plt.scatter(positions[0][-1], positions[1][-1], c='r', s=100, label='终点')
plt.xlabel('X (m)')
plt.ylabel('Y (m)')
plt.title('轨迹俯视图')
plt.grid(True)
plt.legend()
plt.axis('equal')
plt.show()
```

---

## 地图质量检查清单

### 1. 统计信息检查
```bash
./view_fast_lio_sam_map.sh stats latest
```

**检查项**:
- ✅ 关键帧数量是否合理（移动距离 / keyframe_threshold）
- ✅ 轨迹长度是否与实际移动距离匹配
- ✅ 边界框大小是否符合环境实际范围

### 2. 可视化检查
```bash
./visualize_saved_map.sh latest
```

**检查项**:
- ✅ 点云是否对齐（无重影、无错位）
- ✅ 结构是否清晰（墙壁、走廊、房间）
- ✅ 闭环区域是否一致（起点和终点应重合）

### 3. 回环质量检查
```bash
grep "Loop closure" /tmp/fast_lio_sam.log | tail -50
```

**检查项**:
- ✅ 接受的回环 Score 是否都 < 0.2（室内）或 < 0.8（室外）
- ✅ 拒绝的回环是否都是高分（>阈值）
- ✅ 回环数量是否合理（不宜过多或过少）

### 4. 轨迹平滑度检查

**查看位姿文件**:
```bash
head -20 /path/to/poses_tum.txt
tail -20 /path/to/poses_tum.txt
```

**检查项**:
- ✅ 相邻位姿变化是否平滑（无突变）
- ✅ 起点和终点位置是否接近（闭环场景）
- ✅ Z 轴（高度）变化是否合理

---

## 对比不同版本地图

### 列出所有地图

```bash
./view_fast_lio_sam_map.sh list
```

### 对比统计信息

```bash
# ICP=0.2 版本（最新）
./view_fast_lio_sam_map.sh stats /home/jgc/maps/fast_lio_sam_20251024_162040

# ICP=0.5 版本（之前）
./view_fast_lio_sam_map.sh stats /home/jgc/maps/fast_lio_sam_20251024_153239
```

### 并排可视化（需要两个终端）

**终端1**:
```bash
./visualize_saved_map.sh /home/jgc/maps/fast_lio_sam_20251024_162040
```

**终端2**:
```bash
# 修改话题名称避免冲突
./publish_pcd_map.py /home/jgc/maps/fast_lio_sam_20251024_153239/sequence/sequence_map.pcd
# 然后在 RViz 中添加第二个 PointCloud2，订阅新话题
```

---

## 常见问题

### Q1: RViz 中看不到点云

**解决**:
1. 检查 Fixed Frame 是否设置为 `map`
2. 检查 Topic 是否选择正确 (`/pcd_map`)
3. 查看话题是否在发布: `rostopic list | grep pcd`
4. 查看话题频率: `rostopic hz /pcd_map`

### Q2: 点云太稀疏或太密集

**解决**:
- 调整 RViz 中的 **Size (Pixels)** 参数
- 尝试不同的 **Style**: Points, Flat Squares, Spheres
- 调整 **Alpha** 透明度

### Q3: 地图文件不存在

**检查**:
```bash
# 确认地图是否保存成功
ls -lh /home/jgc/maps/

# 查看保存日志
grep "save_dir" /tmp/fast_lio_sam.log
grep "Saved" /tmp/fast_lio_sam.log
```

### Q4: 想要导出为其他格式

**PCD 转 PLY** (如需要):
```bash
# 使用 CloudCompare
cloudcompare.CloudCompare -O sequence_map.pcd -C_EXPORT_FMT PLY -SAVE_CLOUDS
```

---

## 工具汇总

| 工具 | 命令 | 用途 |
|------|------|------|
| 自动可视化 | `./visualize_saved_map.sh latest` | 最快速查看地图 |
| 查看统计 | `./view_fast_lio_sam_map.sh stats latest` | 了解地图质量 |
| 列出地图 | `./view_fast_lio_sam_map.sh list` | 查看所有保存的地图 |
| 手动发布 | `./publish_pcd_map.py <pcd文件>` | 自定义话题发布 |

---

## 最新地图信息

### fast_lio_sam_20251024_162040 (ICP=0.2 优化版本)

```
✅ 配置: 室内专用极严格模式
   - ICP阈值: 0.2
   - 搜索半径: 10m
   - 关键帧间距: 1.0m

📊 统计:
   - 关键帧数: 76
   - 点云总数: 55,923
   - 轨迹长度: ~78.7m
   - 活动范围: 20.5m × 15.7m × 0.9m
   - 地图大小: 20MB

🎯 质量:
   - 接受回环: Score 0.000-0.082 (极高质量)
   - 拒绝回环: Score 0.289+ (正确拒绝)
   - 无漂移、无重影
```

**查看命令**:
```bash
./visualize_saved_map.sh latest
```

---

**文档生成时间**: 2025-10-24 16:30
**作者**: FAST-LIO-SAM 部署团队
**版本**: v1.0
