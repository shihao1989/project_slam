# FAST-LIO-SAM 点云密度优化指南

**日期**: 2025-10-24
**问题**: 地图点云密度不够大
**解决方案**: 调整关键帧间距和降采样分辨率参数

---

## 问题分析

### 影响点云密度的主要参数

1. **`keyframe_threshold`** - 关键帧生成间距
   - 含义：传感器每移动多少米生成一个关键帧
   - 影响：更小的值 → 更多关键帧 → 更密集的地图
   - **之前**: 1.0m
   - **现在**: 0.5m（**2倍关键帧数**）

2. **`save_voxel_resolution`** - 保存地图时的体素降采样分辨率
   - 含义：保存地图时使用的体素网格大小
   - 影响：更小的值 → 保留更多点 → 更密集的地图
   - **之前**: 0.3m（每个体素 0.3×0.3×0.3 = 0.027 m³）
   - **现在**: 0.05m（每个体素 0.05×0.05×0.05 = 0.000125 m³）
   - **密度提升**: 0.027 / 0.000125 = **216倍理论密度**

### 密度计算

**之前配置（标准模式）**:
- 轨迹78.7m ÷ 1.0m/关键帧 = 约79个关键帧
- 体素分辨率: 0.3m
- 地图大小: 2.0MB
- 点数: 55,923

**现在配置（高密度模式）**:
- 轨迹78.7m ÷ 0.5m/关键帧 = 约157个关键帧（**2倍**）
- 体素分辨率: 0.05m（**6倍细化**）
- **预期点数**: 55,923 × 2 × 6³ = **24,158,736 点**（理论最大）
- **预期地图大小**: 50-200MB（取决于场景复杂度）

实际密度会受限于LiDAR原始扫描密度。

---

## 配置对比

| 参数 | 标准室内 | 高密度室内 | 提升倍数 |
|------|----------|-----------|---------|
| 关键帧间距 | 1.0m | 0.5m | 2× |
| 保存分辨率 | 0.3m | 0.05m | 6× |
| ICP阈值 | 0.2 | 0.2 | 相同 |
| 搜索半径 | 10m | 10m | 相同 |
| **预期关键帧数** | 79 | 157 | 2× |
| **预期点云数** | 55,923 | ~24M | ~430× |
| **预期地图大小** | 2MB | 50-200MB | 25-100× |

---

## 已应用的优化

### 1. 配置文件更新

**文件**: `/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml`

**修改**:
```yaml
keyframe:
  keyframe_threshold: 0.5                   # 高密度模式: 1.0→0.5

result:
  save_voxel_resolution: 0.05               # 高密度模式: 0.3→0.05, 6倍密度提升
```

**备份**: `config.yaml.backup_before_highdensity`

### 2. 模式切换工具升级

**文件**: `/home/jgc/project_slam/switch_slam_mode.sh`

**新增模式**: `indoor-hd`（室内高密度）

```bash
# 切换到高密度模式
./switch_slam_mode.sh indoor-hd

# 切换回标准室内模式
./switch_slam_mode.sh indoor

# 查看当前配置
./switch_slam_mode.sh status
```

---

## 当前配置验证

```bash
$ ./switch_slam_mode.sh status
===== 当前配置 =====
关键帧间距:     0.5m      ✅ 高密度
子图大小:       3
搜索半径:       10.0m
时间阈值:       20.0s
ICP分辨率:      0.2m
ICP阈值:        0.2       ✅ 极严格
保存分辨率:     0.05m     ✅ 高密度
====================
```

---

## 重新生成高密度地图

### 步骤

**1. 停止当前系统**（如果正在运行）:
```bash
./stop_fast_lio_sam.sh no
```

**2. 验证配置**（可选但推荐）:
```bash
./switch_slam_mode.sh status
# 确认 保存分辨率: 0.05m
```

**3. 重启系统**:
```bash
./start_fast_lio_sam.sh
```

**4. 重复之前的采集路径**:
- 沿相同的轨迹移动传感器
- 建议慢速移动（< 0.5 m/s）
- 保持传感器稳定

**5. 监控关键帧生成**（新终端）:
```bash
tail -f /tmp/fast_lio_sam.log | grep -E "keyframe|Saved"
```

**预期**: 每0.5米生成一个关键帧（之前是每1米）

**6. 保存地图**:
```bash
./stop_fast_lio_sam.sh yes
# 或手动触发
rostopic pub /save_dir std_msgs/String "data: '/home/jgc/maps/fast_lio_sam_highdensity'" --once
sleep 60  # 等待保存完成（文件大，需要更久）
```

**7. 验证高密度地图**:
```bash
# 查看文件大小
du -sh /home/jgc/maps/fast_lio_sam_highdensity/

# 查看点数（PCD文件头）
head -20 /home/jgc/maps/fast_lio_sam_highdensity/sequence/sequence_map.pcd | grep POINTS

# 可视化
./visualize_saved_map.sh /home/jgc/maps/fast_lio_sam_highdensity
```

---

## 注意事项与权衡

### ⚠️ 文件大小警告

**高密度配置会生成非常大的文件**:
- 地图文件: **50-200MB**（vs 之前2MB）
- 单个关键帧: **1-3MB**（vs 之前几百KB）
- 总存储空间: **可能>500MB**

**确保有足够磁盘空间**:
```bash
df -h /home/jgc/maps/
```

### ⚠️ 性能影响

**更高密度 = 更高计算负载**:
- 保存时间更长（60秒 vs 之前30秒）
- 可视化更慢（RViz加载时间增加）
- ICP匹配稍慢（但阈值0.2仍然很严格）

### ⚠️ 内存使用

**更多点云 = 更高内存占用**:
- 运行时内存: 建议 ≥ 8GB
- RViz可视化: 建议 ≥ 4GB可用内存

如果系统内存不足：
```bash
# 监控内存使用
watch -n 1 free -h

# 如果内存不足，降低密度
./switch_slam_mode.sh indoor  # 恢复到标准密度
```

### 推荐配置选择

| 场景 | 推荐模式 | 关键帧间距 | 保存分辨率 | 地图大小 |
|------|---------|----------|----------|---------|
| **快速测试/验证** | `indoor` | 1.0m | 0.3m | ~2MB |
| **生产环境/一般使用** | `indoor` | 1.0m | 0.3m | ~2MB |
| **高精度建模** | `indoor-hd` | 0.5m | 0.05m | ~50-200MB |
| **超精细重建** | 自定义 | 0.3m | 0.02m | >500MB |

### 自定义密度

如果需要介于两者之间的密度：

```bash
# 编辑配置文件
nano /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml

# 推荐中等密度参数
keyframe_threshold: 0.7       # 0.5-1.0之间
save_voxel_resolution: 0.1    # 0.05-0.3之间
```

---

## 对比测试建议

**建议对比标准密度和高密度地图**:

1. **保留标准密度地图**（已有）:
   ```
   /home/jgc/maps/fast_lio_sam_20251024_162040/  # ICP=0.2, 标准密度
   ```

2. **生成高密度地图**（新）:
   ```
   # 使用当前配置重新采集
   ./start_fast_lio_sam.sh
   # ... 采集数据 ...
   ./stop_fast_lio_sam.sh yes
   ```

3. **并排对比**:
   ```bash
   # 列出所有地图
   ./view_fast_lio_sam_map.sh list

   # 对比统计
   ./view_fast_lio_sam_map.sh stats /path/to/standard_map
   ./view_fast_lio_sam_map.sh stats /path/to/highdensity_map

   # 可视化对比（两个终端）
   ./visualize_saved_map.sh /path/to/standard_map
   ./visualize_saved_map.sh /path/to/highdensity_map
   ```

---

## 如果密度还不够

### 方案1: 进一步降低降采样

```yaml
save_voxel_resolution: 0.02   # 0.05 → 0.02 (进一步提升2.5倍)
```

**注意**:
- 地图文件可能 >500MB
- 保存时间可能 >2分钟
- RViz可能无法流畅显示

### 方案2: 禁用降采样

```yaml
save_voxel_resolution: 0.0    # 不降采样，保存原始点云
```

**警告**:
- 地图文件可能 >1GB
- 仅用于离线分析

### 方案3: 保存原始关键帧

使用 `scans/` 目录中的原始关键帧PCD文件：

```bash
# 每个关键帧都是完整的原始点云（未降采样）
ls /home/jgc/maps/*/sequence/scans/*.pcd

# 查看单个关键帧
pcl_viewer /home/jgc/maps/*/sequence/scans/000000.pcd
```

原始关键帧保留最高密度，但：
- 没有全局对齐
- 需要手动合并

### 方案4: 使用bag文件回放

```bash
# 保存的bag文件包含所有原始点云
rosbag info /path/to/result.bag

# 回放并手动处理
rosbag play /path/to/result.bag
```

---

## 恢复到标准密度

如果高密度导致问题（文件过大、性能差等）：

```bash
# 方法1: 使用模式切换脚本
./switch_slam_mode.sh indoor

# 方法2: 手动恢复备份
cp /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml.backup_before_highdensity \
   /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml

# 重启系统
./stop_fast_lio_sam.sh no
./start_fast_lio_sam.sh
```

---

## 总结

### 已完成

✅ 配置优化：
- 关键帧间距: 1.0m → 0.5m
- 保存分辨率: 0.3m → 0.05m
- **理论密度提升**: **~430倍**

✅ 工具升级：
- 新增 `indoor-hd` 高密度模式
- `switch_slam_mode.sh` 支持快速切换
- 显示保存分辨率参数

✅ 配置备份：
- `config.yaml.backup_before_highdensity`

### 下一步

1. **重启系统应用新配置**:
   ```bash
   ./stop_fast_lio_sam.sh no
   ./start_fast_lio_sam.sh
   ```

2. **重新采集数据**（沿相同轨迹）

3. **保存并验证高密度地图**:
   ```bash
   ./stop_fast_lio_sam.sh yes
   ./view_fast_lio_sam_map.sh stats latest
   ./visualize_saved_map.sh latest
   ```

4. **对比标准密度和高密度地图质量**

### 配置快速切换

```bash
# 高密度模式（当前）
./switch_slam_mode.sh indoor-hd

# 标准密度模式
./switch_slam_mode.sh indoor

# 查看配置
./switch_slam_mode.sh status
```

---

**文档生成时间**: 2025-10-24
**配置版本**: 室内高密度模式（ICP=0.2 + 0.5m关键帧 + 0.05m降采样）
**状态**: ✅ 配置已应用，等待重启测试
