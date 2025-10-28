# FAST-LIO Dense Mapping Complete Guide

**Date**: 2025-10-24
**Research Source**: https://github.com/hku-mars/FAST_LIO

---

## Executive Summary

FAST-LIO can perform **dense mapping** through PCD file accumulation, but has **critical limitations** for long-term mapping:

✅ **Strengths**:
- Real-time dense point cloud output via `/cloud_registered` topic
- Automatic PCD file saving every N frames
- Low memory footprint (local map only)
- Excellent for short-term mapping (<5 min, <200m)

❌ **Limitations**:
- **NO loop closure detection** - cannot recognize revisited areas
- **NO global optimization** - drift accumulates unbounded
- **Local map only** - uses moving window (ikd-Tree), deletes old points
- **Drift**: 0.1-0.5% of travel distance (500m → 0.5-2.5m error)

**Recommendation**: **Continue using FAST-LIO + hdl_graph_slam** for globally consistent dense maps.

---

## 1. FAST-LIO Dense Mapping Architecture

### 1.1 Map Storage Strategy

```
FAST-LIO Internal:
  ├─ ikd-Tree (local map)
  │   ├─ cube_side_length: 1000m (configurable)
  │   ├─ filter_size_map: 0.5m voxel grid
  │   └─ Dynamic pruning: deletes old points outside FOV
  │
  └─ PCD Saving (dense map preservation)
      ├─ Saves every 'interval' frames to disk
      ├─ Files: scans_1.pcd, scans_2.pcd, ..., scans_N.pcd
      └─ Your system: 1287 files, 25GB (100 frames/file)
```

**Key insight**: FAST-LIO **does NOT keep full global map in memory**. For dense mapping, you must:
1. Enable PCD saving (`pcd_save_en: true`)
2. Merge PCD files offline into global map
3. OR use backend (hdl_graph_slam) to maintain global consistency

### 1.2 Data Flow

```
LiDAR Scan
    ↓
FAST-LIO Processing
    ├─ /cloud_registered → Real-time global frame point cloud
    ├─ /cloud_registered_body → Sensor frame point cloud
    ├─ /Odometry → 6-DOF pose (camera_init → body)
    └─ PCD files → Disk storage every 'interval' frames
```

---

## 2. Configuration for Dense Mapping

### 2.1 Current System Analysis

**Your FAST-LIO config** (`/home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml`):

```yaml
pcd_save:
    pcd_save_en: true      ✅ Enabled
    interval: 100          ✅ Saves every 100 frames (optimal)

publish:
    dense_publish_en: true ✅ Publishes dense clouds
```

**Launch file** (`mapping_avia.launch`):

```xml
<param name="filter_size_surf" type="double" value="0.5" />   ⚠️ Moderate density
<param name="filter_size_map" type="double" value="0.5" />    ⚠️ Moderate density
<param name="cube_side_length" type="double" value="1000" />  ✅ Large map support
```

**Result**: 1287 PCD files × ~20MB/file = 25GB total

### 2.2 Recommended Settings for Indoor Dense Mapping

**For DENSER maps** (higher resolution walls/furniture):

```xml
<!-- In /home/jgc/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch -->

<!-- DENSE configuration (0.1-0.2m resolution) -->
<param name="filter_size_surf" type="double" value="0.15" />   <!-- Current: 0.5 -->
<param name="filter_size_map" type="double" value="0.2" />     <!-- Current: 0.5 -->

<!-- Keep other parameters -->
<param name="cube_side_length" type="double" value="200" />    <!-- Indoor: 200m cube -->
```

```yaml
# In /home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml

pcd_save:
    pcd_save_en: true
    interval: 100          # Keep unchanged (prevents memory crash)
```

**Trade-offs**:

| Setting | `filter_size` | Disk Usage (10 min) | Map Detail | Performance |
|---------|--------------|---------------------|------------|-------------|
| **Ultra-dense** | 0.05-0.1 | ~50GB | Maximum | Slower |
| **Dense** (recommended) | 0.15-0.2 | ~25-30GB | High | Good |
| **Balanced** (current) | 0.5 | ~15-25GB | Moderate | Fast |
| **Sparse** | 1.0 | ~5-10GB | Low | Very fast |

**WARNING**: Setting `interval: -1` (save all at end) **will crash** for long sessions!

### 2.3 Backend Configuration Alignment

**If using FAST-LIO + hdl_graph_slam** (recommended):

Keep FAST-LIO settings moderate (current 0.5) and let backend handle map refinement:

```xml
<!-- FAST-LIO: Moderate resolution for real-time performance -->
<param name="filter_size_surf" type="double" value="0.5" />
<param name="filter_size_map" type="double" value="0.5" />
```

```xml
<!-- hdl_graph_slam: Dense keyframe-based map -->
<!-- In /home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor_standard.launch -->

<param name="keyframe_delta_trans" value="0.5" />   <!-- Keyframe every 0.5m -->
<param name="map_cloud_resolution" value="0.1" />   <!-- Final map voxel size -->
```

**Result**: Best of both worlds - real-time FAST-LIO + globally consistent dense map from backend

---

## 3. Dense Map Generation Workflow

### 3.1 Method 1: FAST-LIO Only (Short Sessions)

**Use case**: Single room, <5 minutes, <200m travel

**Steps**:

1. **Configure for dense output**:
   ```bash
   # Edit /home/jgc/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch
   # Set filter_size_surf: 0.15, filter_size_map: 0.2
   ```

2. **Start FAST-LIO**:
   ```bash
   cd /home/jgc/catkin_ws
   source devel/setup.bash
   roslaunch fast_lio mapping_avia.launch
   ```

3. **During mapping**: PCD files auto-save to `/home/jgc/catkin_ws/src/FAST_LIO/PCD/`

4. **After mapping**: Merge PCD files:
   ```bash
   cd /home/jgc/catkin_ws/src/FAST_LIO/PCD

   # Option A: Simple merge (PCL tools)
   pcl_concatenate_points_pcd scans_*.pcd merged_map.pcd

   # Option B: Merge with downsampling (Python/Open3D)
   python3 /home/jgc/project_slam/tools/merge_fast_lio_pcds.py \
       --input . \
       --output final_dense_map.pcd \
       --voxel-size 0.1
   ```

5. **Visualize**:
   ```bash
   pcl_viewer final_dense_map.pcd
   # Or in RViz: rostopic pub /load_pcd ...
   ```

**Expected output**: Dense point cloud with 0.1-0.5m drift (acceptable for short sessions)

### 3.2 Method 2: FAST-LIO + hdl_graph_slam (Recommended)

**Use case**: Long sessions, loop closures, multi-room, high accuracy

**Steps**:

1. **Start full SLAM system**:
   ```bash
   cd /home/jgc/project_slam
   ./start_full_slam.sh indoor
   ```

2. **Monitor in RViz**:
   - `/cloud_registered` - FAST-LIO real-time output
   - `/hdl_graph_slam/map_points` - Backend optimized map
   - Both should be visible (if RViz configured correctly)

3. **After mapping**:
   ```bash
   # Stop and save backend-optimized map
   ./stop_full_slam.sh yes
   ```

4. **Map saved to**: `/tmp/hdl_map/` or location specified in stop script

**Expected output**: Globally consistent dense map with <0.5m drift even for long trajectories

### 3.3 Method 3: Hybrid (FAST-LIO PCD + Backend Poses)

**Use case**: Maximum density + global consistency

**Workflow**:

1. Run FAST-LIO + backend (Method 2)
2. FAST-LIO saves raw dense PCD files
3. hdl_graph_slam optimizes trajectory
4. Post-process: Re-project FAST-LIO PCD scans using optimized poses

**Script** (advanced, requires custom development):

```python
# Pseudo-code for hybrid dense map
import numpy as np
import open3d as o3d

# 1. Load hdl_graph_slam optimized poses from /tmp/hdl_map/graph.g2o
optimized_poses = load_g2o_poses('/tmp/hdl_map/graph.g2o')

# 2. Load FAST-LIO PCD scans
pcd_files = glob.glob('/home/jgc/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd')

# 3. For each scan, apply optimized pose instead of FAST-LIO raw pose
dense_map = o3d.geometry.PointCloud()
for i, pcd_file in enumerate(pcd_files):
    scan = o3d.io.read_point_cloud(pcd_file)

    # Get optimized pose for this scan
    pose = optimized_poses[i * 100]  # Assuming interval=100

    # Transform scan to global frame with corrected pose
    scan.transform(pose)
    dense_map += scan

# 4. Voxel downsample and save
dense_map = dense_map.voxel_down_sample(voxel_size=0.1)
o3d.io.write_point_cloud('hybrid_dense_map.pcd', dense_map)
```

**Benefit**: Combines FAST-LIO's dense data with hdl_graph_slam's global accuracy

---

## 4. Real-Time Visualization

### 4.1 RViz Configuration for Dense Map

**Add to RViz** (`/tmp/hdl_slam_indoor.rviz`):

```yaml
Displays:
  # FAST-LIO dense output
  - Class: rviz/PointCloud2
    Name: FAST-LIO Dense Cloud
    Topic: /cloud_registered
    Size (m): 0.05
    Color Transformer: Intensity
    Decay Time: 10.0              # Accumulate last 10 seconds

  # Backend optimized map
  - Class: rviz/PointCloud2
    Name: HDL Map Points
    Topic: /hdl_graph_slam/map_points
    Size (m): 0.03
    Color Transformer: RGB8

  # Trajectory
  - Class: rviz/Odometry
    Name: FAST-LIO Path
    Topic: /Odometry
    Keep: 1000
    Color: 0; 255; 0

Global Options:
  Fixed Frame: map
```

**Launch RViz**:
```bash
rosrun rviz rviz -d /tmp/hdl_slam_indoor.rviz
```

### 4.2 Monitor PCD Saving Progress

```bash
# Create monitoring script
cat > /tmp/monitor_pcd_saving.sh << 'EOF'
#!/bin/bash
PCD_DIR="/home/jgc/catkin_ws/src/FAST_LIO/PCD"

watch -n 5 '
echo "=== FAST-LIO PCD Saving Status ==="
echo "Total files: $(ls -1 $PCD_DIR/scans_*.pcd 2>/dev/null | wc -l)"
echo "Total size: $(du -sh $PCD_DIR 2>/dev/null | cut -f1)"
echo "Latest file: $(ls -t $PCD_DIR/scans_*.pcd 2>/dev/null | head -1 | xargs basename)"
echo "Last updated: $(ls -t $PCD_DIR/scans_*.pcd 2>/dev/null | head -1 | xargs stat -c %y)"
'
EOF

chmod +x /tmp/monitor_pcd_saving.sh
/tmp/monitor_pcd_saving.sh
```

---

## 5. Comparison: FAST-LIO vs Backend

### 5.1 Capabilities Matrix

| Feature | FAST-LIO Only | FAST-LIO + hdl_graph_slam |
|---------|---------------|---------------------------|
| **Real-time odometry** | ✅ <10ms | ✅ <10ms (FAST-LIO) |
| **Dense map output** | ✅ Via PCD files | ✅ Via both sources |
| **Loop closure** | ❌ No | ✅ Yes (scan context) |
| **Global optimization** | ❌ No | ✅ Yes (g2o/GTSAM) |
| **Drift (500m)** | ❌ 0.5-2.5m | ✅ <0.5m |
| **Map consistency** | ❌ Local only | ✅ Global |
| **Memory usage** | ✅ Low (~500MB) | ⚠️ High (~2-4GB) |
| **Computational cost** | ✅ Low (1 core) | ⚠️ Medium (2-4 cores) |
| **Multi-session mapping** | ❌ No | ✅ Yes |
| **Setup complexity** | ✅ Simple | ⚠️ Moderate |

### 5.2 When to Use Each

**Use FAST-LIO only**:
- ✅ Short sessions (<5 min, <200m)
- ✅ Real-time obstacle avoidance (latency critical)
- ✅ Resource-constrained platforms (ARM, low memory)
- ✅ Single-room scanning
- ✅ Quick data collection (post-process later)

**Use FAST-LIO + Backend**:
- ✅ Long sessions (>10 min, >500m)
- ✅ Loop closure scenarios (return to start)
- ✅ Multi-room/multi-floor buildings
- ✅ High-accuracy reconstruction
- ✅ Map archiving for localization

**Your use case** (indoor SLAM with Livox Avia):
- **Recommendation**: ✅ **FAST-LIO + hdl_graph_slam** (already configured)
- **Reason**: Loop closures common in indoor environments, global consistency essential

### 5.3 Drift Analysis

**FAST-LIO drift characteristics**:

```
Drift rate: 0.1-0.5% of travel distance

Examples:
- 100m trajectory → 0.1-0.5m error ✅ Acceptable
- 500m trajectory → 0.5-2.5m error ⚠️ Noticeable
- 1000m trajectory → 1.0-5.0m error ❌ Severe

With loop closure (backend):
- Any trajectory → <0.5m error ✅ Globally consistent
```

**Your data**: 1287 PCD files suggests ~2-3 hours of mapping
- Without backend: **Drift would be severe** (>5m cumulative)
- With backend: ✅ **Drift corrected** via loop closures

---

## 6. Practical Tips and Known Issues

### 6.1 PCD Saving Configuration

**Critical parameters**:

```yaml
pcd_save:
    pcd_save_en: true
    interval: 100              # ✅ MUST be >0 (not -1)
```

**Common mistakes**:

| Mistake | Result | Fix |
|---------|--------|-----|
| `interval: -1` | Memory crash | Use `interval: 50-200` |
| `pcd_save_en: false` | No dense map saved | Enable it |
| `interval: 10` | Too many files | Increase to 100+ |
| Wrong permissions | PCD not saved | `chmod 755 PCD/` |

### 6.2 Disk Space Management

**Your current usage**: 25GB for 1287 files

**Optimization strategies**:

1. **Increase interval**:
   ```yaml
   interval: 200    # Halves file count (1287 → ~640)
   ```

2. **Coarser filtering**:
   ```xml
   filter_size_surf: 1.0    # Reduces points per file
   ```

3. **Periodic cleanup**:
   ```bash
   # Keep only latest 500 files
   cd /home/jgc/catkin_ws/src/FAST_LIO/PCD
   ls -t scans_*.pcd | tail -n +501 | xargs rm
   ```

4. **Compress old maps**:
   ```bash
   tar -czf archived_map_$(date +%Y%m%d).tar.gz scans_*.pcd
   rm scans_*.pcd
   ```

### 6.3 Troubleshooting

**Problem: PCD files not being created**

```bash
# Check 1: Verify pcd_save_en is true
rosparam get /laserMapping/pcd_save_en

# Check 2: Verify directory exists and is writable
ls -ld /home/jgc/catkin_ws/src/FAST_LIO/PCD
chmod 755 /home/jgc/catkin_ws/src/FAST_LIO/PCD

# Check 3: Check FAST-LIO logs for errors
tail -f /tmp/fast_lio.log | grep -i "pcd\|save"
```

**Problem: Duplicate/ghosting in map**

**Cause**: FAST-LIO drift causes revisited areas to appear twice

**Solution**:
- ✅ Use backend (hdl_graph_slam) for loop closure
- OR manually align with ICP post-processing

**Problem: Map looks sparse**

**Solution**:
```xml
<!-- Reduce filter_size for denser map -->
<param name="filter_size_surf" type="double" value="0.1" />   <!-- Was: 0.5 -->
<param name="filter_size_map" type="double" value="0.15" />   <!-- Was: 0.5 -->
```

---

## 7. Advanced: Merge PCD Files Script

**Create**: `/home/jgc/project_slam/tools/merge_fast_lio_pcds.py`

```python
#!/usr/bin/env python3
"""Merge FAST-LIO PCD files into single dense map"""

import open3d as o3d
import glob
import argparse
import sys

def merge_pcds(input_dir, output_file, voxel_size=0.1, max_files=None):
    pcd_files = sorted(glob.glob(f"{input_dir}/scans_*.pcd"))

    if not pcd_files:
        print(f"No PCD files found in {input_dir}")
        sys.exit(1)

    if max_files:
        pcd_files = pcd_files[:max_files]

    print(f"Merging {len(pcd_files)} PCD files...")

    pcd_combined = o3d.geometry.PointCloud()

    for i, file in enumerate(pcd_files):
        try:
            pcd = o3d.io.read_point_cloud(file)
            pcd_combined += pcd

            if (i + 1) % 100 == 0:
                print(f"  Processed {i+1}/{len(pcd_files)}, "
                      f"total points: {len(pcd_combined.points):,}")

                # Intermediate downsample to save memory
                if len(pcd_combined.points) > 50_000_000:
                    pcd_combined = pcd_combined.voxel_down_sample(voxel_size)
                    print(f"  Intermediate downsample: {len(pcd_combined.points):,} points")

        except Exception as e:
            print(f"  ⚠️  Error loading {file}: {e}")

    print(f"\nTotal points before final downsample: {len(pcd_combined.points):,}")

    # Final voxel downsampling
    pcd_final = pcd_combined.voxel_down_sample(voxel_size)
    print(f"Points after voxel downsample ({voxel_size}m): {len(pcd_final.points):,}")

    # Save
    o3d.io.write_point_cloud(output_file, pcd_final, write_ascii=False)
    print(f"✅ Saved to {output_file}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Merge FAST-LIO PCD files")
    parser.add_argument("--input", default="/home/jgc/catkin_ws/src/FAST_LIO/PCD",
                       help="Input directory")
    parser.add_argument("--output", default="merged_dense_map.pcd",
                       help="Output PCD file")
    parser.add_argument("--voxel-size", type=float, default=0.1,
                       help="Voxel size (meters)")
    parser.add_argument("--max-files", type=int, default=None,
                       help="Limit files to merge")

    args = parser.parse_args()
    merge_pcds(args.input, args.output, args.voxel_size, args.max_files)
```

**Usage**:

```bash
# Install Open3D if needed
pip3 install open3d

# Make executable
chmod +x /home/jgc/project_slam/tools/merge_fast_lio_pcds.py

# Merge all PCD files
python3 /home/jgc/project_slam/tools/merge_fast_lio_pcds.py \
    --input /home/jgc/catkin_ws/src/FAST_LIO/PCD \
    --output final_dense_map.pcd \
    --voxel-size 0.1

# Merge only first 100 files (for testing)
python3 /home/jgc/project_slam/tools/merge_fast_lio_pcds.py \
    --max-files 100 \
    --output test_map.pcd
```

---

## 8. Recommendations for Your System

### 8.1 Current Configuration Assessment

**Your setup**:
- ✅ FAST-LIO PCD saving: **Enabled** (`interval: 100`)
- ✅ Backend integration: **Active** (hdl_graph_slam running)
- ⚠️ Filter settings: **Moderate** (`filter_size: 0.5`)
- ✅ System workflow: **Correct** (`start_full_slam.sh`)

**Result**: Good foundation, but can be optimized for denser maps

### 8.2 Recommended Actions

**Priority 1: Fix RViz visualization** (already addressed):
- ✅ Modified to display `/Odometry` directly (workaround)
- ⚠️ Root cause (`/odom_scan_matching` error) needs deeper investigation

**Priority 2: Optimize for denser indoor maps** (optional):

```bash
# Edit FAST-LIO launch file
nano /home/jgc/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch

# Change:
<param name="filter_size_surf" type="double" value="0.2" />   # Was: 0.5
<param name="filter_size_map" type="double" value="0.3" />    # Was: 0.5

# Restart system
./stop_full_slam.sh no
./start_full_slam.sh indoor
```

**Priority 3: Create PCD merge utility**:

```bash
# Create tools directory if not exists
mkdir -p /home/jgc/project_slam/tools

# Copy merge script from this guide (section 7)
# Then test with subset:
python3 tools/merge_fast_lio_pcds.py --max-files 100
```

### 8.3 Final Workflow Summary

**Current best practice** (your system):

```bash
# 1. Start full SLAM with backend optimization
./start_full_slam.sh indoor

# 2. Perform mapping (sensor movement)
# ... collect data ...

# 3. Stop and save optimized map
./stop_full_slam.sh yes

# 4. Maps saved to:
# - Backend-optimized: /tmp/hdl_map/
# - FAST-LIO PCD archive: /home/jgc/catkin_ws/src/FAST_LIO/PCD/

# 5. Optional: Merge FAST-LIO PCD for ultra-dense reconstruction
python3 tools/merge_fast_lio_pcds.py --voxel-size 0.1
```

**Expected results**:
- Backend map: Globally consistent, <0.5m drift
- FAST-LIO PCD archive: Dense raw data for post-processing
- Combined: Best accuracy + maximum detail

---

## 9. References

### 9.1 Academic Papers

- **FAST-LIO2**: "FAST-LIO2: Fast Direct LiDAR-Inertial Odometry" (arXiv:2107.06829)
- **ikd-Tree**: "ikd-Tree: An Incremental K-D Tree for Robotic Applications" (arXiv:2102.10808)

### 9.2 Code Repositories

- FAST-LIO: https://github.com/hku-mars/FAST_LIO
- hdl_graph_slam: https://github.com/koide3/hdl_graph_slam
- ikd-Tree: https://github.com/hku-mars/ikd-Tree

### 9.3 Your System Files

- FAST-LIO config: `/home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml`
- FAST-LIO launch: `/home/jgc/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch`
- PCD output: `/home/jgc/catkin_ws/src/FAST_LIO/PCD/` (1287 files, 25GB)
- Backend launch: `/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor_standard.launch`
- System scripts: `./start_full_slam.sh`, `./stop_full_slam.sh`

---

**Last Updated**: 2025-10-24
**Status**: ✅ Complete - Continue using FAST-LIO + hdl_graph_slam for best results
