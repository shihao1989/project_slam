#!/bin/bash
# FAST-LIO-SAM系统状态诊断脚本

echo "========================================"
echo "  FAST-LIO-SAM 系统状态诊断"
echo "========================================"
echo

# Source ROS环境
source /opt/ros/noetic/setup.bash 2>/dev/null
source /home/jgc/fast_lio_sam_ws/devel/setup.bash 2>/dev/null

# 1. 节点状态
echo "1. ROS节点状态:"
echo "----------------------------------------"
NODES=$(rosnode list 2>/dev/null)
if [ $? -eq 0 ]; then
    echo "$NODES"

    if echo "$NODES" | grep -q "fast_lio_sam_node"; then
        echo "  ✅ FAST-LIO-SAM后端节点运行中"
    else
        echo "  ❌ FAST-LIO-SAM后端节点未运行"
    fi

    if echo "$NODES" | grep -q "laserMapping"; then
        echo "  ✅ FAST-LIO前端节点运行中"
    else
        echo "  ❌ FAST-LIO前端节点未运行"
    fi

    if echo "$NODES" | grep -q "rviz"; then
        echo "  ✅ RViz节点运行中"
    else
        echo "  ⚠️  RViz节点未运行"
    fi
else
    echo "  ❌ ROS Master未运行或无法连接"
fi

echo

# 2. 话题列表
echo "2. 关键话题状态:"
echo "----------------------------------------"
TOPICS=$(rostopic list 2>/dev/null)
if [ $? -eq 0 ]; then
    echo "输入话题:"
    echo "$TOPICS" | grep -E "/livox/lidar|/livox/imu" && echo "  ✅ Livox传感器话题存在" || echo "  ❌ Livox传感器话题不存在"

    echo
    echo "FAST-LIO输出话题:"
    echo "$TOPICS" | grep -E "/Odometry|/cloud_registered" && echo "  ✅ FAST-LIO输出话题存在" || echo "  ❌ FAST-LIO输出话题不存在"

    echo
    echo "FAST-LIO-SAM输出话题:"
    echo "$TOPICS" | grep -E "/corrected_path|/corrected_map|/loop_detection" && echo "  ✅ FAST-LIO-SAM输出话题存在" || echo "  ❌ FAST-LIO-SAM输出话题不存在"
else
    echo "  ❌ 无法获取话题列表"
fi

echo

# 3. 数据流检查
echo "3. 数据流检查:"
echo "----------------------------------------"

echo -n "  /livox/lidar:  "
LIDAR_HZ=$(timeout 2 rostopic hz /livox/lidar 2>&1 | grep "average rate" | awk '{print $3}')
if [ -n "$LIDAR_HZ" ]; then
    echo "✅ ${LIDAR_HZ} Hz"
else
    echo "❌ 无数据"
fi

echo -n "  /livox/imu:    "
IMU_HZ=$(timeout 2 rostopic hz /livox/imu 2>&1 | grep "average rate" | awk '{print $3}')
if [ -n "$IMU_HZ" ]; then
    echo "✅ ${IMU_HZ} Hz"
else
    echo "❌ 无数据"
fi

echo -n "  /Odometry:     "
ODOM_HZ=$(timeout 2 rostopic hz /Odometry 2>&1 | grep "average rate" | awk '{print $3}')
if [ -n "$ODOM_HZ" ]; then
    echo "✅ ${ODOM_HZ} Hz"
else
    echo "❌ 无数据"
fi

echo

# 4. TF树状态
echo "4. TF变换树状态:"
echo "----------------------------------------"
TF_CHECK=$(timeout 2 rosrun tf tf_echo camera_init body 2>&1 | head -1)
if echo "$TF_CHECK" | grep -q "At time"; then
    echo "  ✅ TF树正常 (camera_init → body)"
else
    echo "  ❌ TF树不完整: $TF_CHECK"
fi

echo

# 5. RViz进程
echo "5. RViz可视化状态:"
echo "----------------------------------------"
RVIZ_PROC=$(ps aux | grep "[r]viz" | grep -v grep)
if [ -n "$RVIZ_PROC" ]; then
    echo "  ✅ RViz进程运行中"
    echo "$RVIZ_PROC" | awk '{print "     PID:", $2, "  内存:", $6"KB"}'

    # 检查OpenGL渲染器
    RVIZ_LOG=$(ls -t ~/.ros/log/*/rviz*.log 2>/dev/null | head -1)
    if [ -f "$RVIZ_LOG" ]; then
        GL_DEVICE=$(grep "OpenGL device:" "$RVIZ_LOG" | tail -1 | cut -d':' -f2-)
        if echo "$GL_DEVICE" | grep -q "llvmpipe"; then
            echo "  ⚠️  使用软件渲染器 (llvmpipe) - 性能较低"
        else
            echo "  ✅ OpenGL设备:$GL_DEVICE"
        fi
    fi
else
    echo "  ❌ RViz未运行"
fi

echo

# 6. 系统资源
echo "6. 系统资源占用:"
echo "----------------------------------------"
echo "CPU使用率:"
top -b -n1 | grep "Cpu(s)" | awk '{print "  总体: "$2" us, "$4" sy, "$8" id"}'

echo
echo "内存使用:"
free -h | grep "Mem:" | awk '{print "  已用: "$3" / 总共: "$2" ("$3/$2*100"%)"}'

echo

# 7. Livox传感器连接
echo "7. Livox Avia传感器连接:"
echo "----------------------------------------"
LIVOX_IP="192.168.2.108"
if ping -c 1 -W 1 $LIVOX_IP >/dev/null 2>&1; then
    echo "  ✅ Livox Avia可达 ($LIVOX_IP)"
else
    echo "  ❌ 无法ping通Livox Avia ($LIVOX_IP)"
    echo "     请检查:"
    echo "       - VLAN 201网络配置"
    echo "       - 雷达电源是否打开"
    echo "       - 网线连接是否正常"
fi

echo

# 8. 最近的错误日志
echo "8. 最近的错误日志:"
echo "----------------------------------------"
LATEST_LOG=$(ls -t ~/.ros/log/*/fast_lio_sam_node*.log 2>/dev/null | head -1)
if [ -f "$LATEST_LOG" ]; then
    ERRORS=$(grep -i "error\|warn\|fail" "$LATEST_LOG" | tail -5)
    if [ -n "$ERRORS" ]; then
        echo "$ERRORS"
    else
        echo "  ✅ 无错误日志"
    fi
else
    echo "  ⚠️  未找到日志文件"
fi

echo
echo "========================================"
echo "  诊断完成"
echo "========================================"
echo

# 9. 建议
echo "💡 根据诊断结果的建议:"
echo "----------------------------------------"

# 检查是否有数据
if [ -z "$LIDAR_HZ" ]; then
    echo "⚠️  没有LiDAR数据流"
    echo "   原因: Livox Avia传感器未连接"
    echo "   解决:"
    echo "   1. 连接Livox Avia传感器"
    echo "   2. 或使用rosbag回放历史数据"
    echo "   3. 或查看文档: RVIZ_BLACK_SCREEN_DIAGNOSIS.md"
    echo
fi

# 检查RViz
if [ -z "$RVIZ_PROC" ]; then
    echo "⚠️  RViz未运行"
    echo "   启动方法:"
    echo "   ./start_fast_lio_sam.sh"
    echo
fi

# 检查软件渲染
if [ -f "$RVIZ_LOG" ] && grep -q "llvmpipe" "$RVIZ_LOG"; then
    echo "⚠️  RViz使用软件渲染 (llvmpipe)"
    echo "   这在VNC环境中正常，但性能较低"
    echo "   优化方法:"
    echo "   1. 使用简化的RViz配置 (sam_rviz_simple.rviz)"
    echo "   2. 或在本地机器运行RViz连接远程ROS Master"
    echo
fi

# 检查系统是否正常
if [ -n "$NODES" ] && echo "$NODES" | grep -q "fast_lio_sam_node"; then
    if [ -n "$LIDAR_HZ" ]; then
        echo "✅ 系统运行正常，已接收传感器数据"
        echo "   可以在RViz中查看实时建图效果"
    else
        echo "✅ 系统启动正常，等待传感器数据"
        echo "   连接Livox Avia后即可开始建图"
    fi
fi

echo
echo "详细诊断报告: RVIZ_BLACK_SCREEN_DIAGNOSIS.md"
echo "系统文档: FAST_LIO_SAM_FIX_COMPLETION.md"
