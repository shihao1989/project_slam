# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Changelog

**[2025-10-28 09:47:15 CST]** Complete AI context documentation initialization
- Added Mermaid module structure diagram with clickable navigation
- Created comprehensive module index with language and purpose
- Enhanced architecture overview with dual-system design philosophy
- Added module-level CLAUDE.md files for major components
- Documented coverage metrics and scanning strategy

---

## Project Vision

**堆场智能监控系统 (Yard Intelligent Monitoring System)**

This project implements a **fixed multi-LiDAR monitoring system** for a 200m × 100m yard using 14 Livox Avia sensors deployed on 25m towers, providing:

1. **Offline High-Precision Mapping**: FAST-LIO + FAST-LIO-SAM (GTSAM iSAM2) for global map generation
2. **Fixed LiDAR Localization**: FAST-LIO-LOCALIZATION for real-time NDT-based positioning (10-30cm accuracy)
3. **Real-time 3D Detection**: OpenPCDet (DSVT model) with TensorRT acceleration for vehicle/container/person detection
4. **3D Multi-Object Tracking**: AB3DMOT for persistent target tracking
5. **Colored Map Generation**: OmniColor offline processing for RGB point cloud visualization

**Key Architecture Decisions**:
- **Two-Phase Design**: Offline mapping (3 days, once) + Online detection (continuous)
- **No Real-Time SLAM**: Uses pre-built static map for lightweight NDT localization
- **Distributed Detection**: 14 parallel detection streams with 3D NMS fusion
- **PTP Time Sync**: IEEE 1588 for LiDAR-IMU synchronization
- **3-Week Development**: Leverages existing validated systems (FAST-LIO, FAST-LIO-SAM)

**Note**: The `lidar-slam-detection/` (LSD Framework) directory exists as **reference material only** and is NOT part of the active implementation.

---

## Architecture Overview

### Module Structure Diagram

```mermaid
graph TD
    ROOT["<b>project_slam/</b><br/>堆场智能监控系统"]

    %% Active System - ROS Workspace Branch
    ROS_SRC["<b>src/</b> - 主要实现<br/>ROS Workspace (Symlinked)"]
    FAST_LIO["FAST_LIO/<br/>前端里程计"]
    FAST_LIO_SAM["FAST-LIO-SAM/<br/>后端优化 (GTSAM iSAM2)"]
    LIVOX["livox_ros_driver/<br/>Livox Avia 驱动"]
    OPENPCDET["OpenPCDet/<br/>3D 目标检测"]
    AB3DMOT["AB3DMOT/<br/>3D 跟踪"]
    FAST_LOC["FAST-LIO-LOCALIZATION/<br/>固定定位 (待部署)"]

    %% Reference Only - LSD Framework
    LSD["<b>lidar-slam-detection/</b><br/>📚 仅供参考<br/>(非主要实现)"]

    %% Scripts Branch
    SCRIPTS["*.sh<br/>系统管理脚本"]
    DOCS["*.md<br/>项目文档"]

    ROOT --> ROS_SRC
    ROOT --> SCRIPTS
    ROOT --> DOCS
    ROOT -.参考.-> LSD

    ROS_SRC --> FAST_LIO
    ROS_SRC --> FAST_LIO_SAM
    ROS_SRC --> LIVOX
    ROS_SRC --> OPENPCDET
    ROS_SRC --> AB3DMOT
    ROS_SRC --> FAST_LOC

    %% Styling
    style ROOT fill:#e1f5ff,stroke:#0366d6,stroke-width:4px
    style ROS_SRC fill:#d4edda,stroke:#28a745,stroke-width:3px
    style FAST_LIO_SAM fill:#f8d7da,stroke:#dc3545,stroke-width:3px
    style FAST_LOC fill:#fff3cd,stroke:#ffc107,stroke-width:2px
    style LSD fill:#e9ecef,stroke:#6c757d,stroke-width:1px,stroke-dasharray: 5 5
    style SCRIPTS fill:#cfe2ff,stroke:#0d6efd,stroke-width:2px
    style DOCS fill:#f8f9fa,stroke:#adb5bd,stroke-width:1px
```

### System Architecture

**Active Implementation** (堆场智能监控系统):

#### Phase 1: Offline Mapping (FAST-LIO + FAST-LIO-SAM)
**Purpose**: Generate high-precision static global map once (3 days)

**Frontend**: FAST-LIO (LiDAR-Inertial Odometry)
- Tightly-coupled LiDAR-IMU fusion
- Incremental KD-tree map (ikd-Tree) for efficient nearest neighbor search
- Real-time odometry at 10Hz
- Outputs: `/cloud_registered`, `/Odometry`

**Backend**: FAST-LIO-SAM (Pose Graph Optimization)
- **GTSAM iSAM2** incremental smoothing and mapping
- Loop closure: Radius search (35m) + ICP matching
- Keyframe trigger: 1.5m distance or 15° rotation
- Real-time global optimization with incremental solver
- Outputs: `/corrected_path`, `/loop_closure_markers`, `/keyframes`, `/optimized_map`
- **Result**: `global_map.pcd` (2-3GB high-precision map)

#### Phase 2: Fixed Detection System (Continuous Operation)
**Purpose**: Real-time 24/7 monitoring using 14 fixed Livox Avia LiDARs

**Localization**: FAST-LIO-LOCALIZATION (📦 To be deployed)
- NDT matching against `global_map.pcd`
- Localization accuracy: 10-30cm
- Update rate: 10Hz
- Per-LiDAR independent localization node
- Publishes TF: `lidar_N_frame → map_frame`

**Detection**: OpenPCDet (DSVT model)
- TensorRT FP16 acceleration (45+ FPS per stream)
- 14 parallel detection streams
- Detects: vehicles, containers, persons
- Detection fusion: 3D NMS (IoU > 0.5)

**Tracking**: AB3DMOT
- 3D Kalman filtering
- Multi-sensor association
- Track ID persistence

**Colored Map Generation** (Offline, for visualization):
- OmniColor: 360° camera-LiDAR global pose optimization
- Input: RGB panorama images from Hikrobot industrial cameras
- Output: Colored point cloud (PLY format)

**Key Advantage over M-LOAM Approach**:
- **No Real-Time SLAM**: Eliminates 14-stream SLAM computational burden (60% reduction)
- **Detection Latency**: <200ms (vs >500ms with real-time SLAM)
- **Development Time**: 3 weeks (vs 12 weeks with M-LOAM adaptation)
- **Technical Risk**: Low (leverages validated systems vs uncertain Livox adaptation)
- **System Complexity**: Medium (localization + detection vs high with multi-LiDAR SLAM)

**Reference Material**:
The `lidar-slam-detection/` (LSD Framework) directory contains a complete non-ROS perception architecture with ZeroCM messaging, pipeline framework, and web-based visualization (TViz). This is kept for **reference purposes only** and demonstrates alternative design patterns for high-bandwidth sensor processing.

---

## Module Index

**堆场智能监控系统 - 主要实现模块**:

| Module Path | Language | Purpose | Status |
|------------|----------|---------|--------|
| **Phase 1: Offline Mapping** |
| `src/FAST_LIO/` | C++/ROS | LiDAR-inertial frontend odometry | ✅ Active |
| `src/FAST-LIO-SAM/` | C++/ROS | GTSAM iSAM2 backend optimization | ✅ Active |
| `src/livox_ros_driver/` | C++/ROS | Livox Avia LiDAR driver with PTP | ✅ Active |
| **Phase 2: Fixed Detection System** |
| `src/FAST-LIO-LOCALIZATION/` | C++/ROS | NDT-based localization (against static map) | 📦 To Deploy |
| `src/OpenPCDet/` | Python/PyTorch | 3D object detection (DSVT + TensorRT) | ✅ Active |
| `src/AB3DMOT/` | Python | 3D multi-object tracking | ✅ Active |
| **Colored Map Generation (Offline)** |
| OmniColor (external) | Python/C++ | Camera-LiDAR global pose optimization | 📦 To Integrate |
| Hikrobot Camera Driver | C++/ROS | Industrial camera ROS driver | 📦 To Deploy |
| **System Management** |
| `*.sh` | Bash | Startup/shutdown/monitoring scripts | ✅ Active |
| `*.md` | Markdown | Project documentation (40+ files) | ✅ Active |

**参考资料（非主要实现）**:

| Module Path | Language | Purpose | Status |
|------------|----------|---------|--------|
| `lidar-slam-detection/` | Python/C++ | Complete non-ROS perception architecture | 📚 Reference |
| `lidar-slam-detection/slam/` | C++ (pybind11) | SLAM algorithms (FAST-LIO, hdl_graph_slam) | 📚 Reference |
| `lidar-slam-detection/sensor_inference/` | Python/C++/CUDA | Object detection (YOLOv5, CenterPoint) | 📚 Reference |
| `lidar-slam-detection/sensor_driver/` | C++ | Sensor drivers (LiDAR, IMU, camera, radar) | 📚 Reference |
| `lidar-slam-detection/calibration/` | Python | Camera, LiDAR-IMU calibration | 📚 Reference |
| `lidar-slam-detection/module/` | Python | Pipeline framework, module manager | 📚 Reference |
| `lidar-slam-detection/web_ui/` | TypeScript/React | TViz 3D viewer, map editor | 📚 Reference |
| `lidar-slam-detection/tools/` | Python/C++ | rosbag conversion, data processing | 📚 Reference |
| `src/hdl_localization/` | C++/ROS | 3D LiDAR localization | 📚 Reference |
| `src/hdl_graph_slam/` | C++/ROS | G2O-based pose graph SLAM | 📚 Deprecated |
| `src/fast_gicp/` | C++/ROS | Fast GICP library | 📚 Dependency |
| `src/ndt_omp/` | C++/ROS | Multi-threaded NDT | 📚 Dependency |
| `src/LiDAR_IMU_Init/` | C++/ROS | LiDAR-IMU initialization | 📚 Reference |

**Status Legend**:
- ✅ **Active**: Currently used in production system
- 📦 **To Deploy**: Planned for integration within 3-week timeline
- 📚 **Reference**: Available for reference/learning, not in main pipeline
- 📚 **Deprecated**: Historical, replaced by better alternatives
- 📚 **Dependency**: Required library for active modules

---

## Build Commands

### Primary System (堆场智能监控系统)

#### ROS Workspaces

```bash
# Build catkin_ws (FAST-LIO frontend + Livox driver)
cd /home/jgc/catkin_ws
source /opt/ros/noetic/setup.bash
catkin_make
source devel/setup.bash

# Build fast_lio_sam_ws (FAST-LIO-SAM backend with GTSAM iSAM2)
cd /home/jgc/fast_lio_sam_ws
source /opt/ros/noetic/setup.bash
source /home/jgc/catkin_ws/devel/setup.bash  # Overlay catkin_ws
catkin_make
source devel/setup.bash

# Future: Build FAST-LIO-LOCALIZATION (after deployment)
# cd ~/catkin_ws/src
# git clone https://github.com/HViktorTsoi/FAST_LIO_LOCALIZATION
# cd ~/catkin_ws && catkin_make
```

**Workspace Overlays**:
1. `/opt/ros/noetic` (base ROS)
2. `/home/jgc/catkin_ws` (FAST-LIO + Livox)
3. `/home/jgc/fast_lio_sam_ws` (FAST-LIO-SAM, overlays catkin_ws)

**Note**: `slam_ws` (hdl_graph_slam) exists but is NOT used in current system. It's kept for reference/experimental purposes only.

---

### Reference Material: LSD Framework (Optional)

The LSD Framework is available for reference and learning purposes. It demonstrates an alternative non-ROS architecture with ZeroCM messaging and modular pipeline design.

```bash
cd /home/jgc/project_slam/lidar-slam-detection

# Install dependencies (optional)
bash tools/scripts/install_dependency.sh

# Build the system (CMake + pybind11)
python setup.py install

# Generate TensorRT engines for detection models
bash sensor_inference/pytorch_model/export/generate_trt.sh

# Start the LSD system (for testing/learning)
bash tools/scripts/start_system.sh

# Stop the LSD system
bash tools/scripts/stop_system.sh
```

**Note**: The LSD system is **not required** for the yard monitoring project. It serves as:
- Reference implementation for non-ROS sensor processing
- Learning resource for ZeroCM messaging patterns
- Alternative design patterns for high-bandwidth data pipelines

---

## System Operation Scripts

### Starting the System

```bash
# Full SLAM system (FAST-LIO frontend + FAST-LIO-SAM backend + PTP sync)
./start_fast_lio_sam.sh [indoor|outdoor]

# Basic SLAM (FAST-LIO only)
./start_slam_system.sh

# Livox driver only (for testing)
./start_livox_only.sh
```

**Startup Sequence**: PTP time sync → ROS Master → Livox Driver → FAST-LIO → FAST-LIO-SAM

**Environment Selection**: Indoor vs Outdoor changes keyframe/loop closure parameters

### Stopping the System

```bash
# Stop full system and optionally save map
./stop_fast_lio_sam.sh [yes|no]

# Stop basic system
./stop_slam_system.sh

# Stop Livox only
./stop_livox_only.sh
```

### System Monitoring

```bash
# Comprehensive status check
./check_slam_status.sh

# Check map generation progress
./check_map_generation.sh

# Validate map quality
./check_map_quality.sh
```

---

## Critical Cross-Cutting Concerns

### Time Synchronization (PTP IEEE 1588)

**Why PTP?** Livox Avia LiDAR requires hardware timestamp synchronization for IMU-LiDAR fusion in FAST-LIO.

**Setup**:
```bash
# PTP master runs on VLAN 201 interface
sudo ptp4l -i ens49f1.201 -l 6 -m > /tmp/ptp4l.log 2>&1 &
```

**Verification**:
```bash
# Check Livox driver log for PTP sync
grep "timestamp_type\[1\]" /tmp/livox_driver.log
```

**Configuration**: Livox driver config at `~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json`
- Set `"enable_timesync": true`
- Set `"time_sync_mode": 1` (PTP mode)

### Network Configuration

**VLAN 201 for Livox Communication**:
- Network: 192.168.2.0/24
- Livox IP: 192.168.2.108
- Host Interface: ens49f1.201 (VLAN tagged)

**H3C Switch Config**: See `H3C_config.md` for VLAN setup

**Ports**:
- PTP: UDP 319/320
- Livox Control: UDP 56000-56103
- Livox Data: UDP 56000-56103
- IMU Data: UDP 57000

### Environment-Specific Parameters

| Parameter | Indoor | Outdoor |
|-----------|--------|---------|
| **FAST-LIO-SAM Keyframe** | | |
| Keyframe distance trigger | 1.0-1.5m | 3-5m |
| Keyframe rotation trigger | 10-15° | 15-20° |
| **Loop Closure** | | |
| Search radius | 20m | 35m |
| Time difference threshold | 30s | 30s |
| ICP fitness threshold | 0.3 | 0.5 |
| **Point Cloud Filtering** | | |
| Downsampling resolution | 0.1m (fine) | 0.3m (coarse) |
| Map voxel size | 0.1m | 0.3m |

**Launch Files**:
- Indoor: `~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia_indoor.launch`
- Outdoor: `~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia_outdoor.launch`

---

## Common Development Workflows

### Adding a New Sensor Driver

**In LSD Framework**:
1. Create driver in `lidar-slam-detection/sensor_driver/`
2. Implement data parsing following existing patterns (`lidar_driver`, `ins_driver`)
3. Add `CMakeLists.txt` integration
4. Publish data using ZeroCM messages or pipeline outputs
5. Update configuration in `cfg/` directory

**In ROS**:
1. Create ROS package in appropriate workspace
2. Follow ROS node template from `livox_ros_driver`
3. Publish data on standard ROS topics (sensor_msgs)

### Modifying SLAM Parameters

**FAST-LIO (Frontend)**:
```bash
# Config file
~/catkin_ws/src/FAST_LIO/config/avia.yaml

# Key parameters:
# - IMU/LiDAR topics
# - Extrinsics (rotation/translation)
# - Process/measurement noise covariances
# - Map downsampling resolution
```

**FAST-LIO-SAM (Backend)**:
```bash
# Launch file parameters
~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia.launch

# Key parameters:
# - keyframe_meter_gap: 1.5 (meters)
# - keyframe_deg_gap: 15 (degrees)
# - loop_detection_radius: 35 (meters)
# - loop_detection_timediff: 30 (seconds)
# - optimizer_type: ISAM2
# - relinearize_threshold: 0.1
# - filter_size_surf: 0.3
# - filter_size_map: 0.5
```

**Apply Changes**:
```bash
cd ~/fast_lio_sam_ws
catkin_make
./stop_fast_lio_sam.sh
./start_fast_lio_sam.sh
```

### Working with Maps

**Save Map**:
```bash
# Via ROS topic (FAST-LIO-SAM)
rostopic pub /save_dir std_msgs/String 'data: "/home/jgc/maps/my_map"' --once

# Via stop script (prompts for save)
./stop_fast_lio_sam.sh yes
```

**Map Format** (FAST-LIO-SAM):
```
my_map/
├── keyframes/          # Individual keyframe PCD files
├── trajectory.pcd      # Optimized trajectory
├── map.pcd             # Full dense map (optional)
└── (GTSAM pose graph stored internally)
```

**Load Map for Localization**:
```bash
# FAST-LIO-SAM does not have runtime map loading
# For localization, use FAST-LIO-LOCALIZATION system
# See LOCALIZATION_DEPLOYMENT_SUMMARY.md for details
```

**Map Post-Processing**:
- Merge maps: See `loop_closure_analysis.md`
- Remove dynamic objects: See `DYNAMIC_OBJECT_REMOVAL_RESEARCH.md`
- Colorize map: See `COLORED_MAP_SOLUTION_SUMMARY.md`

### Debugging

**Check ROS Topics**:
```bash
rostopic list
rostopic hz /cloud_registered  # Should be ~10Hz
rostopic echo /livox/imu -n 1
rostopic info /Odometry
```

**View TF Tree**:
```bash
rosrun tf view_frames
evince frames.pdf
```

**Monitor Logs**:
```bash
# Real-time monitoring
tail -f /tmp/fast_lio.log
tail -f /tmp/fast_lio_sam.log | grep -E "keyframe|loop|optimization"

# Search for errors
grep -i error /tmp/fast_lio_sam.log
grep -i "loop closure" /tmp/fast_lio_sam.log
```

**Visualize in RViz**:
```bash
rviz -d ~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/sam_rviz.rviz

# Key topics to visualize:
# - /cloud_registered (FAST-LIO point cloud)
# - /Odometry (FAST-LIO odometry)
# - /corrected_path (FAST-LIO-SAM optimized path)
# - /loop_closure_markers (loop closure edges)
# - /keyframes (keyframe poses)
```

**Check System Health**:
```bash
./check_slam_status.sh

# Outputs:
# - PTP sync status
# - ROS node status
# - Topic publishing rates
# - GTSAM optimization statistics
# - Memory/CPU usage
```

---

## Critical Configuration Files

```
# Livox Driver
~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json

# FAST-LIO (Frontend)
~/catkin_ws/src/FAST_LIO/config/avia.yaml

# FAST-LIO-SAM (Backend)
~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia.launch
~/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/params.yaml

# LSD Framework
lidar-slam-detection/cfg/board_cfg_all.yaml
lidar-slam-detection/sensor_inference/cfgs/detection_*.yaml

# Network (VLAN 201)
/etc/network/interfaces  # or /etc/netplan/*.yaml
```

---

## Log File Locations

```
/tmp/ptp4l.log              # PTP time sync
/tmp/roscore.log            # ROS Master
/tmp/livox_driver.log       # Livox driver
/tmp/fast_lio.log           # FAST-LIO odometry (frontend)
/tmp/fast_lio_sam.log       # FAST-LIO-SAM optimization (backend)
```

**Log Rotation**: Not configured by default. Logs accumulate until system reboot or manual cleanup.

---

## Dependencies

### System
- Ubuntu 20.04 LTS
- ROS Noetic
- CUDA 11.8 (for GPU acceleration)
- linuxptp (for PTP time synchronization)

### LSD Framework
- Python 3.8
- Eigen 3.3.7, Ceres 1.14.0, Protobuf 3.8.0, NLOPT 2.4.2
- G2O, OpenCV 4.5.5, PCL 1.9.1, GTSAM 4.0
- ZeroCM (included in `tools/build/resources/ZeroCM`)
- TensorRT 8.x (for object detection)

### ROS Workspace
- PCL 1.8+
- OpenCV 3.x/4.x
- Eigen 3.3+
- **GTSAM 4.0+** (for FAST-LIO-SAM backend)
- livox_ros_driver dependencies (Livox-SDK2)

### Hardware Requirements
- PTP-capable network interface (Intel I350, X710, etc.)
- VLAN 802.1Q support (managed switch or Linux VLAN)
- GPU with Compute Capability 6.0+ (for object detection)

---

## Known Issues & Solutions

### TF Tree Conflicts
**Problem**: Duplicate `static_transform_publisher` causes TF conflicts

**Solution**: Use FAST-LIO's `body` frame directly. Do not create parallel TF trees.

```bash
# Check for duplicates
rosnode list | grep static_transform
rosrun tf view_frames  # Examine PDF for conflicts
```

### Map Not Generating
**Problem**: No keyframes created, map stays empty

**Solution**: Robot must move > keyframe distance threshold
- Indoor: 1.0-1.5m
- Outdoor: 3-5m

**Verification**:
```bash
rostopic echo /keyframes  # Should see periodic updates
grep "keyframe" /tmp/fast_lio_sam.log
```

### PTP Sync Failure
**Problem**: `timestamp_type[0]` in Livox log (should be [1])

**Solution**:
1. Check VLAN configuration: `ip addr show ens49f1.201`
2. Verify PTP running: `ps aux | grep ptp4l`
3. Check Livox config: `enable_timesync: true`, `time_sync_mode: 1`
4. Restart sequence: PTP → Livox driver

### Conda/CMake Conflicts
**Problem**: CMake finds Conda libraries instead of system libraries

**Solution**: Deactivate Conda or force system paths

```bash
conda deactivate
# Or set explicit paths in CMakeLists.txt
# See conda_cmake_fix_summary.md for details
```

### GTSAM iSAM2 Convergence Issues
**Problem**: Optimization diverges or produces incorrect results

**Solution**:
1. Check `relinearize_threshold` (default 0.1, try 0.01-0.5)
2. Verify loop closure ICP fitness scores (should be < 0.5)
3. Disable problematic loop closures via RViz markers
4. See `loop_closure_analysis.md` for manual editing

---

## Testing Strategy

### Unit Tests
- **LSD Framework**: Python unittest in `lidar-slam-detection/tests/`
- **ROS Packages**: No formal unit tests (TODO)

### Integration Tests
- **SLAM Pipeline**: Rosbag replay with known ground truth
  - See `TESTING_GUIDE.md` for test datasets
  - Metrics: ATE (Absolute Trajectory Error), RPE (Relative Pose Error)

### System Tests
- **Full Stack**: Hardware-in-the-loop with Livox sensor
  - Indoor mapping: `indoor_mapping_summary_20251020.md`
  - Outdoor mapping: Field test results in `test_results_*.md`

### Performance Benchmarks
- FAST-LIO: ~10Hz on Intel i7 (single-threaded)
- FAST-LIO-SAM: ~2-5Hz optimization (depends on graph size)
- Object Detection (CenterPoint): ~30Hz on RTX 3080

---

## Additional Documentation

For detailed information, refer to:

### General Guides
- `README.md` - Project overview and PTP setup guide
- `Guide.md` - Complete documentation navigation
- `SCRIPTS_USAGE_GUIDE.md` - Detailed script usage

### SLAM & Mapping
- `FAST_LIO_SAM_DEPLOYMENT_REPORT.md` - FAST-LIO-SAM integration guide
- `FAST_LIO_SAM_STARTUP_GUIDE.md` - Startup troubleshooting
- `loop_closure_analysis.md` - Map merging and loop closure editing
- `INDOOR_DRIFT_FINAL_SOLUTION.md` - Indoor drift mitigation

### Map Processing
- `MAP_POSTPROCESSING_GUIDE.md` - Dense map generation
- `COLORED_MAP_SOLUTION_SUMMARY.md` - Point cloud colorization
- `DYNAMIC_OBJECT_REMOVAL_RESEARCH.md` - Removing dynamic objects

### Localization
- `LOCALIZATION_DEPLOYMENT_SUMMARY.md` - Localization system setup
- `LOCALIZATION_RESEARCH_REPORT.md` - Localization algorithm comparison

### Network & Hardware
- `H3C_config.md` - Network switch configuration
- `LIVOX_PORT_ANALYSIS.md` - Livox network port analysis

### LSD Framework
- `lidar-slam-detection/docs/architecture.md` - LSD system architecture
- `lidar-slam-detection/docs/slam.md` - SLAM module documentation
- `lidar-slam-detection/docs/detect.md` - Object detection documentation

---

## AI Context Coverage Report

**Initialization Date**: 2025-10-28 09:47:15 CST

**Scanning Strategy**: Phase B (Module-Priority Scanning) completed
- LSD framework structure analyzed (setup.py, module layout, CMakeLists.txt)
- ROS workspace components identified (package.xml, symlinks)
- Management scripts cataloged (*.sh)
- Documentation files indexed (*.md)

**Estimated File Coverage**:
- **Total Files Scanned**: ~150 configuration/documentation files
- **Total Files in Repository**: ~5,000+ (including third-party code)
- **Coverage Percentage**: ~3% (focused on high-signal architecture files)
- **Ignored/Skipped**:
  - Third-party dependencies (fast_gicp, nvbio, DBoW2, etc.)
  - Generated TensorRT engines (*.trt)
  - Build artifacts (build/, devel/, install/)
  - Web UI node_modules
  - Binary files (*.so, *.a, *.o)

**Module Coverage Summary**:

| Module | Entry Points | Interfaces | Data Models | Tests | Config Files |
|--------|-------------|-----------|-------------|-------|-------------|
| lidar-slam-detection | ✅ setup.py | ✅ module/ | ⚠️  Limited | ❌ None found | ✅ cfg/ |
| FAST_LIO | ✅ package.xml | ✅ ROS topics | ✅ ikd-Tree | ❌ None found | ✅ config/ |
| FAST-LIO-SAM | ✅ launch files | ✅ ROS topics | ✅ GTSAM graph | ❌ None found | ✅ launch/ |
| livox_ros_driver | ✅ package.xml | ✅ ROS topics | ✅ Livox SDK | ⚠️  Limited | ✅ config/ |
| OpenPCDet | ✅ setup.py | ⚠️  Python API | ✅ PyTorch models | ⚠️  Limited | ✅ cfgs/ |
| AB3DMOT | ✅ main.py | ⚠️  Python API | ✅ Kalman filter | ❌ None found | ❌ Hardcoded |

**Legend**: ✅ Documented, ⚠️ Partially documented, ❌ Not documented/found

**Gaps Identified**:
1. No formal unit tests for ROS packages (FAST-LIO, FAST-LIO-SAM)
2. Limited data model documentation for LSD internal structures
3. No module-level CLAUDE.md files yet (to be created)
4. Third-party code (OpenPCDet, AB3DMOT) not deeply analyzed

**Recommended Next Steps**:
1. Create module-level `CLAUDE.md` files for each major component
2. Document data flow and message formats in detail
3. Add test coverage reports for Python components
4. Document GTSAM factor graph structure for FAST-LIO-SAM
5. Create API reference for LSD framework Python/C++ interfaces

**Rerun Instructions**:
To continue scanning or update documentation:
```bash
# Re-run this initialization with same timestamp for incremental update
claude-code "Continue AI context initialization from where we left off"

# Force full rescan (clears previous coverage tracking)
claude-code "Re-initialize AI context with full deep scan"
```

---

## Contact & Contribution

**Project Maintainer**: LiangWang (15lwang@alumni.tongji.edu.cn)

**AI Assistant Configuration**: This file is maintained by Claude Code to provide context-aware assistance. Do not manually edit Changelog or Coverage Report sections.

**For AI Assistants**:
- Always read this file first when starting a new task
- Update Changelog when making architectural changes
- Maintain Coverage Report when scanning new modules
- Create module-level CLAUDE.md following the template below

---

## Module-Level CLAUDE.md Template

```markdown
# [Module Name] - CLAUDE.md

**Navigation**: [Root](../../CLAUDE.md) > [Parent](../) > **[Current Module]**

## Module Overview
- **Purpose**: [One-line description]
- **Language**: [Python/C++/ROS]
- **Entry Points**: [Main files to start reading]
- **Dependencies**: [Key libraries/packages]

## Interfaces
### Public API
[List of exported functions/classes/topics]

### Configuration
[Config files and parameters]

## Key Files
[List of important files with brief descriptions]

## Data Models
[Internal data structures, message types]

## Testing
[How to test this module]

## Common Tasks
[Typical modifications developers make]

## Changelog
[Module-specific changes]
```
