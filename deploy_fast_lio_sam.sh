#!/bin/bash
# FAST-LIO-SAM部署脚本 - Livox Avia配置

set -e

echo "=========================================="
echo "FAST-LIO-SAM 部署脚本 for Livox Avia"
echo "=========================================="
echo

# 检查workspace
if [ ! -d "/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM" ]; then
    echo "❌ 错误: FAST-LIO-SAM源码不存在"
    echo "   运行以下命令克隆:"
    echo "   cd /home/jgc/fast_lio_sam_ws/src"
    echo "   git clone --recursive https://github.com/engcang/FAST-LIO-SAM.git"
    exit 1
fi

echo "✅ FAST-LIO-SAM源码已存在"
echo

# Step 1: 安装GTSAM依赖
echo "Step 1: 安装GTSAM依赖..."
echo

if dpkg -l | grep -q "ros-noetic-gtsam"; then
    echo "✅ GTSAM已安装"
else
    echo "📦 安装GTSAM..."
    sudo apt update
    sudo apt install -y ros-noetic-gtsam libgtsam-dev
    echo "✅ GTSAM安装完成"
fi

echo

# Step 2: 配置Livox Avia参数
echo "Step 2: 配置Livox Avia参数..."
echo

FASTLIO_CONFIG_DIR="/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/third_party/FAST_LIO/config"
AVIA_CONFIG="$FASTLIO_CONFIG_DIR/avia.yaml"

# 复制现有Avia配置
if [ -f "/home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml" ]; then
    echo "📋 复制现有Avia配置..."
    cp /home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml "$AVIA_CONFIG"
    echo "✅ 配置文件已复制到: $AVIA_CONFIG"
else
    echo "⚠️  未找到现有Avia配置，将创建新配置..."

    # 创建基础Avia配置
    cat > "$AVIA_CONFIG" << 'EOF'
common:
    lid_topic:  "/livox/lidar"
    imu_topic:  "/livox/imu"
    time_sync_en: false  # Livox已通过PTP硬件同步

preprocess:
    lidar_type: 1  # 1: Livox
    scan_line: 6
    blind: 0.1

mapping:
    acc_cov: 0.1
    gyr_cov: 0.1
    b_acc_cov: 0.0001
    b_gyr_cov: 0.0001
    fov_degree: 180
    det_range: 100.0
    extrinsic_est_en: false  # 外参已标定，禁用在线估计
    extrinsic_T: [ 0.04165, 0.02326, -0.0284 ]
    extrinsic_R: [ 1, 0, 0,
                   0, 1, 0,
                   0, 0, 1 ]

    filter_size_surf: 0.5
    filter_size_map: 0.5
    cube_side_length: 200  # 室内200m
    runtime_pos_log_enable: 0

pcd_save:
    pcd_save_en: true
    interval: 100

publish:
    path_en: true
    scan_publish_en: true
    dense_publish_en: true
    scan_bodyframe_pub_en: true
    effect_point_pub_enable: false
    scan_effect_pub_en: false
EOF

    echo "✅ 创建了新的Avia配置文件"
fi

echo

# Step 3: 创建Livox Avia launch文件
echo "Step 3: 创建Livox Avia launch文件..."
echo

LAUNCH_DIR="/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/launch"
AVIA_LAUNCH="$LAUNCH_DIR/run_avia.launch"

cat > "$AVIA_LAUNCH" << 'EOF'
<launch>
  <!-- FAST-LIO-SAM for Livox Avia -->
  <!-- 室内SLAM配置 -->

  <!-- Livox driver -->
  <include file="$(find livox_ros_driver)/launch/livox_lidar_msg.launch">
    <arg name="bd_list" value="broadcast_code_list" />
    <arg name="xfer_format" value="1" />  <!-- CustomMsg格式 -->
    <arg name="multi_topic" value="0" />
    <arg name="data_src" value="0" />
    <arg name="publish_freq" value="10.0" />
    <arg name="output_type" value="0" />
    <arg name="frame_id" value="livox_frame" />
    <arg name="lvx_file_path" value="" />
    <arg name="user_config_path" value="$(find livox_ros_driver)/config/livox_lidar_config.json" />
    <arg name="cmdline_input_bd_code" value="" />
    <arg name="enable_lidar_bag" value="true" />
    <arg name="enable_imu_bag" value="true" />
  </include>

  <!-- FAST-LIO-SAM主节点 -->
  <node pkg="fast_lio_sam" type="fast_lio_sam_node" name="fast_lio_sam" output="screen">
    <!-- FAST-LIO配置文件 -->
    <param name="config_file" value="$(find fast_lio_sam)/third_party/FAST_LIO/config/avia.yaml" />

    <!-- 话题重映射 -->
    <remap from="/livox/lidar" to="/livox/lidar"/>
    <remap from="/livox/imu" to="/livox/imu"/>

    <!-- 回环检测参数（室内优化） -->
    <param name="loop_closure_enable" value="true" />
    <param name="loop_detection_radius" value="15.0" />      <!-- 室内15m搜索半径 -->
    <param name="loop_detection_time_diff" value="30.0" />  <!-- 30秒时间差 -->
    <param name="loop_fitness_score_thresh" value="0.5" />  <!-- ICP fitness阈值 -->
    <param name="loop_detection_freq" value="1.0" />         <!-- 1Hz回环检测频率 -->

    <!-- 关键帧参数（室内密集） -->
    <param name="keyframe_add_dist_threshold" value="0.5" />   <!-- 0.5m触发新关键帧 -->
    <param name="keyframe_add_angle_threshold" value="0.2" />  <!-- 0.2rad旋转触发 -->

    <!-- 后端优化参数 -->
    <param name="pgo_update_freq" value="5.0" />              <!-- 5秒更新一次位姿图 -->
    <param name="optimize_every_n_nodes" value="5" />          <!-- 每5个节点优化一次 -->

    <!-- 地图保存 -->
    <param name="save_pcd_directory" value="/home/jgc/fast_lio_sam_ws/maps/" />
    <param name="map_save_resolution" value="0.1" />
  </node>

  <!-- RViz可视化 -->
  <node pkg="rviz" type="rviz" name="rviz" args="-d $(find fast_lio_sam)/rviz/avia.rviz" required="false"/>

</launch>
EOF

echo "✅ 创建了Avia launch文件: $AVIA_LAUNCH"
echo

# Step 4: 创建RViz配置
echo "Step 4: 创建RViz配置..."

RVIZ_DIR="/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/rviz"
mkdir -p "$RVIZ_DIR"
RVIZ_CONFIG="$RVIZ_DIR/avia.rviz"

cat > "$RVIZ_CONFIG" << 'EOF'
Panels:
  - Class: rviz/Displays
  - Class: rviz/Selection
  - Class: rviz/Tool Properties
  - Class: rviz/Views
  - Class: rviz/Time

Visualization Manager:
  Displays:
    - Class: rviz/Axes
      Name: World Axes
      Reference Frame: map
      Value: true
      Length: 1.0

    - Class: rviz/PointCloud2
      Name: Current Scan
      Topic: /cloud_registered
      Size (m): 0.05
      Color Transformer: Intensity

    - Class: rviz/PointCloud2
      Name: Global Map
      Topic: /global_map
      Size (m): 0.03
      Color Transformer: RGB8

    - Class: rviz/Path
      Name: Odometry Path
      Topic: /path
      Color: 0; 255; 0
      Line Width: 0.03

    - Class: rviz/Path
      Name: Optimized Path
      Topic: /optimized_path
      Color: 255; 0; 0
      Line Width: 0.03

    - Class: rviz/MarkerArray
      Name: Loop Closures
      Topic: /loop_closure_markers

  Global Options:
    Background Color: 0; 0; 0
    Fixed Frame: map

  Tools:
    - Class: rviz/Interact
    - Class: rviz/MoveCamera
    - Class: rviz/Select

  Views:
    Current:
      Class: rviz/Orbit
      Distance: 50.0
      Focal Point: [0.0, 0.0, 0.0]
      Pitch: 0.785398
      Yaw: 0.785398
EOF

echo "✅ 创建了RViz配置: $RVIZ_CONFIG"
echo

# Step 5: 创建地图保存目录
MAP_DIR="/home/jgc/fast_lio_sam_ws/maps"
mkdir -p "$MAP_DIR"
echo "✅ 创建地图保存目录: $MAP_DIR"
echo

# Step 6: 编译
echo "Step 5: 编译FAST-LIO-SAM..."
echo

cd /home/jgc/fast_lio_sam_ws

# Source ROS
source /opt/ros/noetic/setup.bash

# 编译
if command -v catkin &> /dev/null; then
    echo "使用catkin_make编译..."
    catkin_make -DCMAKE_BUILD_TYPE=Release
elif command -v catkin_make &> /dev/null; then
    echo "使用catkin_make编译..."
    catkin_make -DCMAKE_BUILD_TYPE=Release
else
    echo "❌ 未找到catkin编译工具"
    exit 1
fi

if [ $? -eq 0 ]; then
    echo "✅ 编译成功！"
else
    echo "❌ 编译失败"
    echo "   请检查错误信息并修复依赖问题"
    exit 1
fi

echo
echo "=========================================="
echo "✅ FAST-LIO-SAM部署完成！"
echo "=========================================="
echo
echo "下一步:"
echo
echo "1. 启动系统:"
echo "   source /home/jgc/fast_lio_sam_ws/devel/setup.bash"
echo "   roslaunch fast_lio_sam run_avia.launch"
echo
echo "2. 监控状态:"
echo "   rostopic hz /cloud_registered"
echo "   rostopic echo /loop_closure_detection"
echo
echo "3. 保存地图:"
echo "   rosservice call /save_map"
echo "   # 地图保存在: $MAP_DIR"
echo
echo "配置文件位置:"
echo "  - Avia配置: $AVIA_CONFIG"
echo "  - Launch文件: $AVIA_LAUNCH"
echo "  - RViz配置: $RVIZ_CONFIG"
echo
