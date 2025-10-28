#!/bin/bash
# 保存hdl_graph_slam地图数据
# 可用于后续离线查看

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
MAP_DIR="/home/jgc/data_sda/project_slam/maps/v4_${TIMESTAMP}"

echo "=========================================="
echo "  hdl_graph_slam 地图保存工具"
echo "=========================================="
echo ""

# 检查ROS是否运行
if ! rosnode list &>/dev/null; then
    echo "❌ 错误: ROS未运行"
    echo "请先启动SLAM系统: ./start_full_slam.sh indoor"
    exit 1
fi

# 检查hdl_graph_slam节点
if ! rosnode list | grep -q "hdl_graph_slam"; then
    echo "❌ 错误: hdl_graph_slam节点未运行"
    exit 1
fi

echo "✅ hdl_graph_slam节点运行正常"
echo ""

# 创建保存目录
mkdir -p "$MAP_DIR"
echo "📁 创建保存目录: $MAP_DIR"
echo ""

# 检查当前关键帧数量
KEYFRAME_COUNT=$(grep "flush_keyframe_queue" /tmp/hdl_graph_slam.log | tail -1 | grep -oP 'len:\K[0-9]+' || echo "0")
echo "📊 当前关键帧数量: $KEYFRAME_COUNT"

if [ "$KEYFRAME_COUNT" -lt 10 ]; then
    echo "⚠️  警告: 关键帧数量较少，建议继续运行后再保存"
    read -p "是否继续保存? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "取消保存"
        exit 0
    fi
fi

echo ""
echo "🗺️  开始保存地图..."
echo ""

# 调用ROS服务保存地图
rosservice call /hdl_graph_slam/save_map "utm: false
resolution: 0.1
destination: '$MAP_DIR'" &

SAVE_PID=$!

# 显示进度
echo "等待保存完成..."
DOTS=0
while kill -0 $SAVE_PID 2>/dev/null; do
    printf "."
    sleep 1
    DOTS=$((DOTS+1))
    if [ $DOTS -ge 60 ]; then
        echo ""
        echo "⚠️  保存时间较长，关键帧数量: $KEYFRAME_COUNT"
        DOTS=0
    fi
done

wait $SAVE_PID
RESULT=$?

echo ""
echo ""

if [ $RESULT -eq 0 ]; then
    echo "✅ 地图保存成功！"
    echo ""
    echo "📁 保存位置: $MAP_DIR"
    echo ""

    # 检查保存的文件
    if [ -f "$MAP_DIR/graph.g2o" ]; then
        G2O_SIZE=$(du -h "$MAP_DIR/graph.g2o" | cut -f1)
        echo "  ✅ graph.g2o ($G2O_SIZE) - 位姿图"
    fi

    if [ -d "$MAP_DIR" ]; then
        KEYFRAME_DIRS=$(find "$MAP_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l)
        echo "  ✅ $KEYFRAME_DIRS 个关键帧目录"

        # 统计点云文件
        PCD_COUNT=$(find "$MAP_DIR" -name "cloud.pcd" | wc -l)
        if [ $PCD_COUNT -gt 0 ]; then
            TOTAL_PCD_SIZE=$(du -sh "$MAP_DIR" | cut -f1)
            echo "  ✅ $PCD_COUNT 个点云文件 (总计 $TOTAL_PCD_SIZE)"
        fi
    fi

    echo ""
    echo "=========================================="
    echo "  地图文件说明"
    echo "=========================================="
    echo ""
    echo "📄 graph.g2o"
    echo "   位姿图文件，包含："
    echo "   - 所有关键帧节点位姿"
    echo "   - 里程计边"
    echo "   - 回环约束边"
    echo ""
    echo "📁 NNNNNN/ (关键帧目录)"
    echo "   每个关键帧包含："
    echo "   - cloud.pcd: 点云数据"
    echo "   - data: 元数据(时间戳、位姿等)"
    echo ""
    echo "=========================================="
    echo "  后续使用"
    echo "=========================================="
    echo ""
    echo "🔍 可视化位姿图:"
    echo "   g2o_viewer $MAP_DIR/graph.g2o"
    echo ""
    echo "📊 查看地图统计:"
    echo "   ./check_map_quality.sh $MAP_DIR"
    echo ""
    echo "🔄 加载地图用于定位:"
    echo "   rosservice call /hdl_graph_slam/load \"path: '$MAP_DIR'\""
    echo ""

    # 保存测试配置信息
    cat > "$MAP_DIR/config_info.txt" <<EOF
测试时间: $(date)
配置版本: v4-激进
关键帧数: $KEYFRAME_COUNT

参数配置:
- fitness_score_thresh: 3.0
- distance_thresh: 15.0
- keyframe_delta_trans: 0.6
- floor_edge_robust_kernel: Huber
- floor_edge_robust_kernel_size: 2.0
- floor_edge_stddev: 15.0
- use_floor_plane: true

测试结果:
- 请查看对应的测试报告
EOF

    echo "📝 配置信息已保存到: $MAP_DIR/config_info.txt"
    echo ""

else
    echo "❌ 地图保存失败"
    echo "请检查ROS日志: /tmp/hdl_graph_slam.log"
    exit 1
fi

echo "=========================================="
echo "完成"
echo "=========================================="
