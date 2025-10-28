#!/bin/bash
# 快速修复hdl_graph_slam - 绕过scan_matching直接使用FAST-LIO
# 解决21米位置误差问题

set -e

echo "=========================================="
echo "hdl_graph_slam快速修复脚本"
echo "目标: 绕过scan_matching_odometry，直接使用FAST-LIO"
echo "=========================================="
echo

LAUNCH_FILE="/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor_standard.launch"
BACKUP_FILE="/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor_standard.launch.backup_$(date +%Y%m%d_%H%M%S)"

# 检查launch文件存在
if [ ! -f "$LAUNCH_FILE" ]; then
    echo "❌ 错误: Launch文件不存在: $LAUNCH_FILE"
    exit 1
fi

# 备份原文件
echo "📁 备份原文件到:"
echo "   $BACKUP_FILE"
cp "$LAUNCH_FILE" "$BACKUP_FILE"
echo "✅ 备份完成"
echo

# 检查是否已经修改过
if grep -q "<!-- FAST_LIO_DIRECT_FIX -->" "$LAUNCH_FILE"; then
    echo "⚠️  检测到已应用过此修复"
    echo "   如需重新应用，请先恢复备份文件"
    echo
    read -p "是否继续? (y/N): " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        echo "取消操作"
        exit 0
    fi
fi

echo "🔧 应用修复..."
echo

# 创建修改后的launch文件
cat > "$LAUNCH_FILE" << 'LAUNCH_EOF'
<launch>
  <!-- FAST_LIO_DIRECT_FIX: 此文件已修改，直接使用FAST-LIO输出 -->
  <!-- 修改日期: $(date +%Y-%m-%d) -->
  <!-- 备份位置: 见上述备份文件 -->

  <arg name="nodelet_manager" default="velodyne_nodelet_manager" />

  <!-- IMU约束 -->
  <arg name="enable_imu_acc" default="true" />
  <arg name="enable_imu_ori" default="false" />

  <!-- FAST-LIO集成 -->
  <arg name="points_topic" default="/cloud_registered" />
  <arg name="odom_topic" default="/Odometry" />  <!-- 直接使用FAST-LIO里程计 -->

  <!-- 坐标系配置 -->
  <arg name="map_frame_id" default="map" />
  <arg name="base_link_frame_id" default="body" />
  <arg name="lidar_odom_frame_id" default="camera_init" />

  <!-- nodelet manager -->
  <node pkg="nodelet" type="nodelet" name="$(arg nodelet_manager)" args="manager" output="screen"/>

  <!-- ========================================== -->
  <!-- prefiltering_nodelet - 室内场景预处理 -->
  <!-- ========================================== -->
  <node pkg="nodelet" type="nodelet" name="prefiltering_nodelet"
        args="load hdl_graph_slam/PrefilteringNodelet $(arg nodelet_manager)">
    <remap from="/velodyne_points" to="$(arg points_topic)" />
    <param name="base_link_frame" value="$(arg base_link_frame_id)" />

    <!-- 室内距离滤波 -->
    <param name="use_distance_filter" value="true" />
    <param name="distance_near_thresh" value="0.5" />
    <param name="distance_far_thresh" value="30.0" />

    <!-- 降采样 -->
    <param name="downsample_method" value="VOXELGRID" />
    <param name="downsample_resolution" value="0.1" />

    <!-- 半径离群点移除（室内效果好） -->
    <param name="outlier_removal_method" value="RADIUS" />
    <param name="radius_radius" value="0.5" />
    <param name="radius_min_neighbors" value="5" />
  </node>

  <!-- ========================================== -->
  <!-- scan_matching_odometry_nodelet - 已禁用 -->
  <!-- 原因: 不适合Livox Avia，导致21米误差 -->
  <!-- 解决: 直接使用FAST-LIO输出 -->
  <!-- ========================================== -->
  <!--
  <node pkg="nodelet" type="nodelet" name="scan_matching_odometry_nodelet"
        args="load hdl_graph_slam/ScanMatchingOdometryNodelet $(arg nodelet_manager)">
    ... 已注释整个节点 ...
  </node>
  -->

  <!-- ========================================== -->
  <!-- floor_detection_nodelet - 室内地面检测 -->
  <!-- ========================================== -->
  <node pkg="nodelet" type="nodelet" name="floor_detection_nodelet"
        args="load hdl_graph_slam/FloorDetectionNodelet $(arg nodelet_manager)">
    <param name="points_topic" value="$(arg points_topic)" />
    <param name="tilt_deg" value="0.0" />
    <param name="sensor_height" value="0.3" />
    <param name="height_clip_range" value="0.5" />
    <param name="floor_pts_thresh" value="1024" />
    <param name="use_normal_filtering" value="true" />
    <param name="normal_filter_thresh" value="20.0" />
  </node>

  <!-- ========================================== -->
  <!-- hdl_graph_slam_nodelet - 直接使用FAST-LIO -->
  <!-- ========================================== -->
  <node pkg="nodelet" type="nodelet" name="hdl_graph_slam_nodelet"
        args="load hdl_graph_slam/HdlGraphSlamNodelet $(arg nodelet_manager)">

    <!-- 关键修改: 直接订阅FAST-LIO话题 -->
    <param name="points_topic" value="$(arg points_topic)" />
    <param name="odom_topic" value="$(arg odom_topic)" />  <!-- /Odometry -->

    <!-- 坐标系 -->
    <param name="map_frame_id" value="$(arg map_frame_id)" />
    <param name="odom_frame_id" value="$(arg lidar_odom_frame_id)" />  <!-- camera_init -->

    <!-- 室内密集关键帧 -->
    <param name="keyframe_delta_trans" value="0.5" />
    <param name="keyframe_delta_angle" value="0.2" />

    <!-- 回环检测参数（室内优化） -->
    <param name="enable_loop_closure" value="true" />
    <param name="distance_thresh" value="10.0" />          <!-- 室内10m搜索半径 -->
    <param name="accum_distance_thresh" value="15.0" />
    <param name="min_edge_interval" value="3.0" />         <!-- 3m最小边间隔 -->
    <param name="fitness_score_max_range" value="20.0" />
    <param name="fitness_score_thresh" value="0.5" />      <!-- 放宽阈值for Livox -->

    <!-- IMU约束 -->
    <param name="enable_imu_acceleration" value="$(arg enable_imu_acc)" />
    <param name="enable_imu_orientation" value="$(arg enable_imu_ori)" />
    <param name="imu_time_offset" value="0.0" />
    <param name="imu_orientation_edge_stddev_deg" value="5.0" />
    <param name="imu_acceleration_edge_stddev" value="1.0" />

    <!-- 地面约束 -->
    <param name="enable_floor_detection" value="true" />
    <param name="floor_edge_stddev" value="5.0" />

    <!-- 图优化参数 -->
    <param name="graph_update_interval" value="3.0" />
    <param name="max_keyframes_per_update" value="10" />

    <!-- 配准方法 -->
    <param name="registration_method" value="FAST_GICP" />
    <param name="reg_num_threads" value="0" />
    <param name="reg_transformation_epsilon" value="0.01" />
    <param name="reg_maximum_iterations" value="64" />
    <param name="reg_max_correspondence_distance" value="2.0" />
    <param name="reg_correspondence_randomness" value="20" />

    <!-- g2o优化器 -->
    <param name="g2o_solver_type" value="lm_var_cholmod" />
    <param name="g2o_solver_num_iterations" value="512" />
  </node>

</launch>
LAUNCH_EOF

echo "✅ Launch文件已更新"
echo

echo "🔨 重新编译workspace..."
cd /home/jgc/slam_ws
source /opt/ros/noetic/setup.bash
catkin_make

if [ $? -eq 0 ]; then
    echo "✅ 编译成功"
else
    echo "❌ 编译失败"
    echo "   恢复备份: cp $BACKUP_FILE $LAUNCH_FILE"
    exit 1
fi

echo
echo "=========================================="
echo "✅ 修复完成！"
echo "=========================================="
echo
echo "下一步:"
echo "1. 启动系统:"
echo "   cd /home/jgc/project_slam"
echo "   ./start_full_slam.sh indoor"
echo
echo "2. 验证修复效果:"
echo "   # 检查FAST-LIO位置"
echo "   rostopic echo /Odometry -n 1 | grep -A 3 'position:'"
echo
echo "   # 检查hdl是否接收正确数据"
echo "   rostopic info /Odometry"
echo "   rostopic hz /hdl_graph_slam/odom2pub"
echo
echo "3. 移动传感器，观察地图是否正常"
echo
echo "如需恢复原配置:"
echo "   cp $BACKUP_FILE $LAUNCH_FILE"
echo "   cd /home/jgc/slam_ws && catkin_make"
echo
