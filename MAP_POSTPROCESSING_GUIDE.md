# FAST-LIO-SAM 地图后处理完整指南

**日期**: 2025-10-24
**版本**: v1.0
**目的**: 对生成的3D点云地图进行质量优化和应用转换

---

## 目录

1. [工具概览](#工具概览)
2. [快速开始](#快速开始)
3. [常用操作](#常用操作)
4. [高级功能](#高级功能)
5. [实际应用场景](#实际应用场景)
6. [工具详解](#工具详解)
7. [故障排除](#故障排除)

---

## 工具概览

### 已创建的工具文件

| 文件 | 功能 | 类型 |
|------|------|------|
| `map_postprocess.py` | 点云滤波、降噪、裁剪、格式转换 | Python |
| `generate_2d_map.py` | 3D点云→2D栅格地图（导航用） | Python |
| `process_map.sh` | 便捷包装脚本（推荐使用） | Bash |

### 功能矩阵

| 功能类别 | 具体操作 | 用途 |
|---------|---------|------|
| **质量优化** | 统计滤波、半径滤波 | 去除离群点、动态物体 |
| **数据精简** | 体素降采样 | 减小文件大小 |
| **场景分割** | 地面移除、区域裁剪 | 提取感兴趣区域 |
| **格式转换** | PCD→PLY/XYZ/PTS | 兼容其他软件 |
| **应用转换** | 3D→2D栅格地图 | 导航、路径规划 |

---

## 快速开始

### 1. 安装依赖

```bash
# 安装Open3D（必需）
pip3 install open3d

# 安装Pillow（2D地图生成需要）
pip3 install Pillow

# 安装scipy（障碍物膨胀需要，可选）
pip3 install scipy
```

**验证安装**:
```bash
python3 -c "import open3d; print('Open3D:', open3d.__version__)"
```

### 2. 使脚本可执行

```bash
cd /home/jgc/project_slam
chmod +x map_postprocess.py generate_2d_map.py process_map.sh
```

### 3. 第一次使用

```bash
# 查看最新地图
./view_fast_lio_sam_map.sh list

# 显示地图统计
./process_map.sh stats /home/jgc/maps/fast_lio_sam_*/sequence/sequence_map.pcd

# 可视化原始地图
./process_map.sh preview /home/jgc/maps/fast_lio_sam_*/sequence/sequence_map.pcd
```

---

## 常用操作

### 操作1: 标准清理（推荐）

**用途**: 去除噪点、降低密度、优化地图质量

```bash
# 自动执行：统计滤波 + 半径滤波 + 降采样
./process_map.sh clean /path/to/sequence_map.pcd
```

**输出**: `sequence_map_clean.pcd`

**处理流程**:
1. 统计滤波（去除离群点）
2. 半径滤波（去除稀疏点）
3. 体素降采样（0.05m，保持高密度）
4. 显示统计信息

**适用场景**: 所有地图的标准后处理

---

### 操作2: 生成2D导航地图

**用途**: 生成用于ROS导航的2D栅格地图

```bash
# 生成2D地图（默认分辨率0.05m）
./process_map.sh to-2d /path/to/sequence_map.pcd

# 自定义分辨率
./process_map.sh to-2d /path/to/sequence_map.pcd 0.02
```

**输出**:
- `sequence_map_2d.pgm` - 栅格地图图像
- `sequence_map_2d.yaml` - ROS地图元数据

**在ROS中使用**:
```bash
# 启动地图服务器
rosrun map_server map_server /path/to/sequence_map_2d.yaml

# 查看地图
rosrun rviz rviz
# 在RViz中: Add → Map, Topic → /map
```

---

### 操作3: 仅去噪

**用途**: 保留原始密度，只去除噪点

```bash
./process_map.sh denoise /path/to/sequence_map.pcd
```

**输出**: `sequence_map_denoised.pcd`

**适用场景**: 高精度建模，需要保留所有细节

---

### 操作4: 降采样

**用途**: 减小文件大小，加快处理速度

```bash
# 默认0.1m体素
./process_map.sh downsample /path/to/sequence_map.pcd

# 自定义体素大小
./process_map.sh downsample /path/to/sequence_map.pcd 0.2
```

**输出**: `sequence_map_downsampled.pcd`

**体素大小建议**:
- 0.02m - 超高密度（文件大）
- 0.05m - 高密度（默认）
- 0.1m - 标准密度
- 0.2m - 低密度（用于快速预览）

---

### 操作5: 移除地面

**用途**: 去除地面平面，保留结构物

```bash
# 默认阈值0.1m
./process_map.sh remove-ground /path/to/sequence_map.pcd

# 自定义阈值
./process_map.sh remove-ground /path/to/sequence_map.pcd 0.15
```

**输出**: `sequence_map_no_ground.pcd`

**适用场景**:
- 物体检测（只关注非地面物体）
- 墙壁提取
- 障碍物分析

---

### 操作6: 区域裁剪

**用途**: 提取地图的特定区域

```bash
./process_map.sh crop /path/to/sequence_map.pcd
```

**交互式输入**:
```
当前边界：
   X: [-9.92, 10.55] (20.46m)
   Y: [-5.30, 10.42] (15.72m)
   Z: [-0.66, 0.24] (0.90m)

请输入裁剪范围：
最小边界 (x_min,y_min,z_min): -5,-5,-1
最大边界 (x_max,y_max,z_max): 5,5,2
```

**输出**: `sequence_map_cropped.pcd`

---

### 操作7: 格式转换

**用途**: 转换为其他软件支持的格式

```bash
# 转换为PLY（推荐，兼容CloudCompare/MeshLab）
./process_map.sh convert /path/to/sequence_map.pcd ply

# 转换为XYZ（纯文本坐标）
./process_map.sh convert /path/to/sequence_map.pcd xyz
```

**输出**: `sequence_map.ply` 或 `sequence_map.xyz`

**格式对比**:
| 格式 | 优点 | 缺点 | 推荐软件 |
|------|------|------|---------|
| PCD | 原生格式，速度快 | 兼容性一般 | PCL, ROS |
| PLY | 通用性好，支持颜色/法向量 | 文件较大 | CloudCompare, MeshLab |
| XYZ | 纯文本，简单 | 无元数据 | 任何文本编辑器 |

---

## 高级功能

### 自定义处理流程

使用 `map_postprocess.py` 直接调用：

```bash
# 组合多个操作
python3 map_postprocess.py input.pcd -o output.pcd \
    --stat-filter 20 2.0 \
    --radius-filter 16 0.5 \
    --downsample 0.05 \
    --remove-ground 0.1 \
    --normals \
    --stats \
    --visualize
```

### 参数详解

#### 统计滤波 (`--stat-filter`)

```bash
--stat-filter <邻域点数> <标准差倍数>
```

- **邻域点数**: 通常20-50，越大越保守
- **标准差倍数**: 通常1.0-3.0，越小越严格
- **示例**: `--stat-filter 20 2.0`（标准设置）

#### 半径滤波 (`--radius-filter`)

```bash
--radius-filter <最少邻居> <半径>
```

- **最少邻居**: 半径内必须有的最少点数
- **半径**: 搜索半径(米)
- **示例**: `--radius-filter 16 0.5`（0.5m内至少16个点）

#### 地面移除 (`--remove-ground`)

```bash
--remove-ground <距离阈值>
```

- **距离阈值**: 点到平面的最大距离(米)
- 越小越严格（只移除非常平的地面）
- **示例**: `--remove-ground 0.1`

---

## 实际应用场景

### 场景1: 准备定位地图

**目标**: 为FAST-LIO-Localization准备高质量地图

**流程**:
```bash
# 1. 清理地图
./process_map.sh clean original_map.pcd

# 2. 检查效果
./process_map.sh preview original_map_clean.pcd

# 3. 复制到定位系统
cp original_map_clean.pcd /path/to/localization/maps/
```

---

### 场景2: 生成导航地图

**目标**: 为ROS Navigation Stack生成2D地图

**流程**:
```bash
# 1. 生成2D地图（分辨率0.05m，包含障碍物膨胀）
./process_map.sh to-2d sequence_map.pcd 0.05

# 2. 启动ROS地图服务器
rosrun map_server map_server sequence_map_2d.yaml

# 3. 在RViz中验证
rosrun rviz rviz
# Add → Map, Topic: /map
```

---

### 场景3: 提取建筑物结构

**目标**: 去除地面和动态物体，只保留建筑物

**流程**:
```bash
# 1. 去噪
./process_map.sh denoise original_map.pcd

# 2. 移除地面
./process_map.sh remove-ground original_map_denoised.pcd

# 3. 裁剪到建筑物区域
./process_map.sh crop original_map_denoised_no_ground.pcd

# 4. 可视化检查
./process_map.sh preview original_map_denoised_no_ground_cropped.pcd
```

---

### 场景4: 不同分辨率地图

**目标**: 生成多个LOD（细节层次）版本

**流程**:
```bash
# 超高密度（离线分析）
python3 map_postprocess.py original.pcd -o hd.pcd --downsample 0.02

# 高密度（定位用）
python3 map_postprocess.py original.pcd -o medium.pcd --downsample 0.05

# 低密度（快速预览）
python3 map_postprocess.py original.pcd -o low.pcd --downsample 0.2
```

---

### 场景5: 外部软件处理

**目标**: 在CloudCompare中手动编辑

**流程**:
```bash
# 1. 转换为PLY格式
./process_map.sh convert sequence_map.pcd ply

# 2. 在CloudCompare中打开
cloudcompare.CloudCompare sequence_map.ply
# 或 sudo snap install cloudcompare

# 3. 手动操作（CloudCompare中）:
#    - 分割工具（Segment）
#    - 噪点移除（Tools → Clean → SOR Filter）
#    - 手动裁剪（Scissors Tool）
#    - 测量工具（Point Picking）

# 4. 保存并转回PCD
# File → Save → 选择PCD格式
```

---

## 工具详解

### map_postprocess.py

**完整用法**:
```bash
python3 map_postprocess.py <输入> [选项]

选项:
  -o, --output <文件>         输出文件
  --format <格式>             输出格式 (pcd/ply/xyz/pts)

  # 滤波
  --stat-filter <邻域> <标准差>    统计滤波
  --radius-filter <邻居> <半径>   半径滤波

  # 处理
  --downsample <体素>          体素降采样
  --remove-ground <阈值>       移除地面
  --crop <最小> <最大>         边界框裁剪
  --show-bounds               仅显示边界

  # 其他
  --normals                   估计法向量
  --stats                     显示统计
  --visualize                 可视化结果
```

**示例**:
```bash
# 完整处理流程
python3 map_postprocess.py input.pcd -o output.pcd \
    --stat-filter 20 2.0 \
    --downsample 0.05 \
    --stats \
    --visualize
```

---

### generate_2d_map.py

**完整用法**:
```bash
python3 generate_2d_map.py <输入PCD> -o <输出图像> [选项]

选项:
  --resolution <分辨率>       栅格分辨率 (m/px，默认0.05)
  --height <最小> <最大>      考虑的高度范围 (默认 -0.5 2.0)
  --inflate <半径>            障碍物膨胀半径 (栅格单元数)
  --free-space <半径>         空闲空间判断半径
  --yaml                      生成ROS地图YAML
```

**示例**:
```bash
# 生成ROS导航地图
python3 generate_2d_map.py map.pcd -o nav_map.pgm \
    --resolution 0.05 \
    --height 0.0 2.0 \
    --inflate 2 \
    --yaml

# 输出:
#   nav_map.pgm   - 栅格地图
#   nav_map.yaml  - ROS元数据
```

---

## 故障排除

### 问题1: 找不到Open3D

**错误**:
```
ModuleNotFoundError: No module named 'open3d'
```

**解决**:
```bash
pip3 install open3d

# 或指定版本
pip3 install open3d==0.17.0
```

---

### 问题2: 滤波后点云为空

**原因**: 滤波参数过于严格

**解决**:
```bash
# 放宽统计滤波
--stat-filter 50 3.0  # 更大的邻域，更宽松的标准差

# 放宽半径滤波
--radius-filter 10 1.0  # 更少的邻居要求，更大的搜索半径
```

---

### 问题3: 2D地图全是未知区域

**原因**: 高度范围设置不当

**解决**:
```bash
# 先查看点云Z轴范围
./process_map.sh stats map.pcd

# 根据实际Z范围调整
python3 generate_2d_map.py map.pcd -o map.pgm --height -0.5 1.5
```

---

### 问题4: 处理速度太慢

**原因**: 点云太大

**解决**:
```bash
# 先降采样
./process_map.sh downsample large_map.pcd 0.1

# 再处理降采样后的地图
./process_map.sh clean large_map_downsampled.pcd
```

---

### 问题5: 地图有大量动态物体

**解决**:
```bash
# 更严格的统计滤波
python3 map_postprocess.py map.pcd -o clean.pcd \
    --stat-filter 30 1.5 \
    --radius-filter 20 0.3
```

---

## 完整工作流程示例

### 从采集到应用的完整流程

```bash
# ========== 步骤1: 采集地图 ==========
./start_fast_lio_sam.sh
# ... 移动传感器采集数据 ...
./stop_fast_lio_sam.sh yes

# ========== 步骤2: 查看原始地图 ==========
MAP_DIR=$(ls -td /home/jgc/maps/fast_lio_sam_* | head -1)
MAP_FILE="$MAP_DIR/sequence/sequence_map.pcd"

./view_fast_lio_sam_map.sh stats latest
./process_map.sh preview "$MAP_FILE"

# ========== 步骤3: 后处理 ==========
# 3.1 标准清理
./process_map.sh clean "$MAP_FILE"
CLEAN_MAP="${MAP_FILE%.*}_clean.pcd"

# 3.2 检查清理效果
./process_map.sh stats "$CLEAN_MAP"
./process_map.sh preview "$CLEAN_MAP"

# ========== 步骤4: 生成应用地图 ==========
# 4.1 生成定位地图
cp "$CLEAN_MAP" /path/to/localization/maps/indoor_map.pcd

# 4.2 生成2D导航地图
./process_map.sh to-2d "$CLEAN_MAP" 0.05
NAV_MAP="${CLEAN_MAP%.*}_2d.pgm"

# 4.3 测试导航地图
rosrun map_server map_server "${CLEAN_MAP%.*}_2d.yaml"
rosrun rviz rviz

# ========== 步骤5: 额外处理（可选） ==========
# 5.1 移除地面（用于物体检测）
./process_map.sh remove-ground "$CLEAN_MAP"

# 5.2 转换格式（用于外部软件）
./process_map.sh convert "$CLEAN_MAP" ply

# 5.3 生成多分辨率版本
python3 map_postprocess.py "$CLEAN_MAP" -o "${CLEAN_MAP%.*}_low.pcd" --downsample 0.2
```

---

## 工具文件总结

### 已创建的文件

```
/home/jgc/project_slam/
├── map_postprocess.py          # Python后处理工具（核心）
├── generate_2d_map.py          # 2D地图生成工具
├── process_map.sh              # Bash包装脚本（推荐使用）
└── MAP_POSTPROCESSING_GUIDE.md # 本指南
```

### 权限设置

```bash
chmod +x map_postprocess.py
chmod +x generate_2d_map.py
chmod +x process_map.sh
```

---

## 下一步建议

1. **测试工具**:
   ```bash
   # 使用最新地图测试
   ./process_map.sh clean $(ls -t /home/jgc/maps/fast_lio_sam_*/sequence/sequence_map.pcd | head -1)
   ```

2. **创建标准工作流程**:
   - 为你的应用场景定制后处理脚本
   - 保存常用参数组合

3. **集成到自动化流程**:
   - 修改 `stop_fast_lio_sam.sh` 自动调用后处理
   - 建图完成后自动生成清理版本和2D地图

4. **探索高级功能**:
   - 在CloudCompare中手动精修
   - 使用GTSAM/G2O进一步优化位姿图
   - 结合多次建图数据进行地图合并

---

**文档生成时间**: 2025-10-24
**作者**: FAST-LIO-SAM 部署团队
**版本**: v1.0
**状态**: ✅ 工具已完成，可直接使用
