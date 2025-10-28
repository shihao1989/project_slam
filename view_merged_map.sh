#!/bin/bash
# 查看合并后的PCD地图

echo "启动RViz查看合并后的点云地图..."
echo "地图文件: merged_recent_50.pcd"
echo "点云数量: 37,527,474"
echo "文件大小: 1.2 GB"
echo ""

cd ~/project_slam
source ~/catkin_ws/devel/setup.bash

# 启动RViz
rviz -d ~/project_slam/rviz_merged_map.rviz
