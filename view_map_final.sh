#!/bin/bash
# 查看合并后的降采样点云地图

echo "=========================================="
echo "       查看合并点云地图"
echo "=========================================="
echo "地图: merged_downsampled_10x.pcd"
echo "点数: 3,752,768 (降采样10倍)"
echo "大小: 114 MB"
echo "=========================================="

cd ~/project_slam
source ~/catkin_ws/devel/setup.bash

# 1. 确保静态TF在运行
pkill -f "static_transform_publisher 0 0 0 0 0 0 map camera_init"
rosrun tf static_transform_publisher 0 0 0 0 0 0 map camera_init 100 &
sleep 1

# 2. 启动点云发布器 (后台)
echo "启动点云发布器..."
killall -9 python3 2>/dev/null
python3 ~/project_slam/publish_merged_map.py ~/project_slam/merged_downsampled_10x.pcd > /tmp/map_publisher.log 2>&1 &
sleep 5

# 3. 检查发布状态
echo "检查发布状态..."
rostopic list | grep merged_map
sleep 2

# 4. 启动RViz (前台)
echo ""
echo "启动RViz..."
echo "=========================================="
rviz -d ~/project_slam/rviz_merged_map.rviz
