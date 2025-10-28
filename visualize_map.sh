#!/bin/bash
# 可视化hdl_graph_slam建图效果
# 使用v4-激进配置

echo "=========================================="
echo "  hdl_graph_slam 建图可视化启动"
echo "=========================================="
echo ""

# 检查ROS是否运行
if ! rosnode list &>/dev/null; then
    echo "⚠️  ROS未运行，正在启动完整SLAM系统..."
    echo ""
    echo "启动步骤："
    echo "  1. PTP时间同步"
    echo "  2. ROS Master"
    echo "  3. Livox驱动"
    echo "  4. FAST-LIO"
    echo "  5. hdl_graph_slam (v4-激进配置)"
    echo ""
    echo "请稍候30秒..."

    # 启动完整系统
    cd /home/jgc/project_slam
    ./start_full_slam.sh indoor

    # 等待系统稳定
    sleep 30

    echo ""
    echo "✅ SLAM系统已启动"
else
    echo "✅ ROS系统已运行"
fi

echo ""
echo "=========================================="
echo "  启动RViz可视化"
echo "=========================================="
echo ""

# 检查RViz配置文件
RVIZ_CONFIG="/tmp/hdl_slam_indoor.rviz"
if [ ! -f "$RVIZ_CONFIG" ]; then
    echo "❌ 未找到RViz配置文件: $RVIZ_CONFIG"
    echo "使用默认配置..."
    RVIZ_CONFIG=""
fi

# 显示可视化内容
echo "📊 RViz将显示以下内容："
echo ""
echo "  🗺️  Map Points (白色)"
echo "     - 主题: /hdl_graph_slam/map_points"
echo "     - 说明: hdl_graph_slam多帧融合的全局点云地图"
echo "     - 颜色: 按高度彩虹色显示"
echo ""
echo "  ☁️  FAST-LIO Cloud (彩色)"
echo "     - 主题: /cloud_registered"
echo "     - 说明: FAST-LIO实时配准点云"
echo "     - 颜色: 按强度显示"
echo ""
echo "  🛤️  Odom Path (绿色)"
echo "     - 主题: /odom_hdl"
echo "     - 说明: 机器人运动轨迹"
echo "     - 颜色: 绿色轨迹线"
echo ""
echo "  📍 Graph Markers"
echo "     - 主题: /hdl_graph_slam/markers"
echo "     - 说明: 关键帧节点和回环边可视化"
echo "     - 红色圆球: 关键帧节点"
echo "     - 蓝色线: 回环约束边"
echo ""
echo "=========================================="
echo ""

# 检查关键话题是否发布
echo "🔍 检查ROS话题状态..."
echo ""

TOPICS_OK=true

if rostopic list | grep -q "/hdl_graph_slam/map_points"; then
    echo "  ✅ /hdl_graph_slam/map_points - 地图点云话题正常"
else
    echo "  ⚠️  /hdl_graph_slam/map_points - 等待发布..."
    TOPICS_OK=false
fi

if rostopic list | grep -q "/cloud_registered"; then
    echo "  ✅ /cloud_registered - FAST-LIO点云话题正常"
else
    echo "  ⚠️  /cloud_registered - 等待发布..."
    TOPICS_OK=false
fi

if rostopic list | grep -q "/odom_hdl"; then
    echo "  ✅ /odom_hdl - 里程计话题正常"
else
    echo "  ⚠️  /odom_hdl - 等待发布..."
    TOPICS_OK=false
fi

echo ""

if [ "$TOPICS_OK" = false ]; then
    echo "⚠️  部分话题未就绪，可能需要等待系统完全启动"
    echo "   或开始移动机器人以生成数据"
    echo ""
fi

echo "=========================================="
echo "  操作提示"
echo "=========================================="
echo ""
echo "📌 RViz操作："
echo "  - 鼠标左键拖动: 旋转视角"
echo "  - 鼠标滚轮: 缩放"
echo "  - 鼠标中键拖动: 平移视角"
echo "  - 'r' 键: 重置视角"
echo ""
echo "📌 查看建图效果："
echo "  - 观察白色Map Points逐渐累积"
echo "  - 关注绿色轨迹路径"
echo "  - 当机器人回到已访问区域时，应看到蓝色回环边出现"
echo ""
echo "📌 实时监控："
echo "  - 打开新终端执行: tail -f /tmp/hdl_graph_slam.log | grep loop"
echo "  - 查看回环检测实时输出"
echo ""
echo "=========================================="
echo ""

# 启动RViz
echo "🚀 正在启动RViz..."
echo ""

if [ -n "$RVIZ_CONFIG" ]; then
    rosrun rviz rviz -d "$RVIZ_CONFIG"
else
    rosrun rviz rviz
fi

echo ""
echo "RViz已关闭"
