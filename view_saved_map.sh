#!/bin/bash
# 离线查看已保存的hdl_graph_slam地图
# 无需运行SLAM系统

if [ -z "$1" ]; then
    echo "=========================================="
    echo "  离线地图查看工具"
    echo "=========================================="
    echo ""
    echo "用法: $0 <地图目录路径>"
    echo ""
    echo "示例:"
    echo "  $0 /home/jgc/data_sda/project_slam/maps/v4_20251023_143000"
    echo ""
    echo "可用地图："
    echo ""

    MAP_BASE="/home/jgc/data_sda/project_slam/maps"
    if [ -d "$MAP_BASE" ]; then
        ls -lhd "$MAP_BASE"/*/ 2>/dev/null | while read -r line; do
            DIR=$(echo "$line" | awk '{print $NF}')
            if [ -f "$DIR/graph.g2o" ]; then
                SIZE=$(du -sh "$DIR" | cut -f1)
                KEYFRAMES=$(find "$DIR" -mindepth 1 -maxdepth 1 -type d | wc -l)
                echo "  📁 $DIR"
                echo "     大小: $SIZE, 关键帧: $KEYFRAMES"

                if [ -f "$DIR/config_info.txt" ]; then
                    TIMESTAMP=$(grep "测试时间:" "$DIR/config_info.txt" | cut -d: -f2-)
                    echo "     时间:$TIMESTAMP"
                fi
                echo ""
            fi
        done
    else
        echo "  未找到保存的地图"
        echo "  请先运行 ./save_map.sh 保存地图"
    fi

    exit 1
fi

MAP_DIR="$1"

echo "=========================================="
echo "  离线地图查看工具"
echo "=========================================="
echo ""

# 检查地图目录
if [ ! -d "$MAP_DIR" ]; then
    echo "❌ 错误: 地图目录不存在: $MAP_DIR"
    exit 1
fi

if [ ! -f "$MAP_DIR/graph.g2o" ]; then
    echo "❌ 错误: 未找到graph.g2o文件"
    exit 1
fi

echo "📁 地图位置: $MAP_DIR"
echo ""

# 显示地图信息
if [ -f "$MAP_DIR/config_info.txt" ]; then
    echo "=========================================="
    echo "  地图配置信息"
    echo "=========================================="
    cat "$MAP_DIR/config_info.txt"
    echo ""
fi

# 统计信息
echo "=========================================="
echo "  地图统计"
echo "=========================================="
echo ""

G2O_FILE="$MAP_DIR/graph.g2o"
VERTICES=$(grep "^VERTEX_SE3" "$G2O_FILE" | wc -l)
EDGES=$(grep "^EDGE_SE3" "$G2O_FILE" | wc -l)
KEYFRAME_DIRS=$(find "$MAP_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l)
MAP_SIZE=$(du -sh "$MAP_DIR" | cut -f1)

echo "  📊 位姿图统计:"
echo "     节点数: $VERTICES"
echo "     边数: $EDGES"
echo "     关键帧: $KEYFRAME_DIRS"
echo "     总大小: $MAP_SIZE"
echo ""

# 计算回环约束
if [ $VERTICES -gt 0 ]; then
    ODOMETRY_EDGES=$((VERTICES - 1))
    LOOP_EDGES=$((EDGES - ODOMETRY_EDGES))

    if [ $LOOP_EDGES -gt 0 ]; then
        LOOP_RATIO=$(echo "scale=2; $LOOP_EDGES * 100 / $VERTICES" | bc)
        echo "  🔁 回环约束:"
        echo "     里程计边: $ODOMETRY_EDGES"
        echo "     回环边: $LOOP_EDGES"
        echo "     回环密度: ${LOOP_RATIO}% (回环边/节点数)"
        echo ""
    fi
fi

echo "=========================================="
echo "  查看选项"
echo "=========================================="
echo ""
echo "请选择查看方式："
echo ""
echo "  [1] 使用g2o_viewer查看位姿图 (推荐)"
echo "      - 查看关键帧节点分布"
echo "      - 查看回环约束边"
echo "      - 2D/3D视图切换"
echo ""
echo "  [2] 使用PCL工具查看融合点云"
echo "      - 加载所有关键帧点云"
echo "      - 生成完整地图点云"
echo "      - 需要较长时间加载"
echo ""
echo "  [3] 查看单个关键帧点云"
echo "      - 快速浏览单帧点云"
echo "      - 验证点云质量"
echo ""
echo "  [4] 导出为PCD格式的完整地图"
echo "      - 融合所有关键帧"
echo "      - 保存为单个PCD文件"
echo "      - 可用于其他工具查看"
echo ""
echo "  [0] 退出"
echo ""

read -p "请选择 [0-4]: " -n 1 -r CHOICE
echo ""
echo ""

case $CHOICE in
    1)
        echo "🚀 启动g2o_viewer..."
        echo ""
        echo "操作提示："
        echo "  - 鼠标左键: 旋转视图"
        echo "  - 鼠标右键: 缩放"
        echo "  - 'o': 优化位姿图"
        echo "  - '2'/'3': 切换2D/3D视图"
        echo ""

        if command -v g2o_viewer &>/dev/null; then
            g2o_viewer "$G2O_FILE"
        else
            echo "❌ 错误: g2o_viewer未安装"
            echo "安装命令: sudo apt install libg2o"
        fi
        ;;

    2)
        echo "📦 正在加载所有关键帧点云..."
        echo "关键帧数: $KEYFRAME_DIRS"
        echo ""
        echo "⚠️  这可能需要几分钟时间，请稍候..."

        # 生成临时合并点云
        MERGED_PCD="/tmp/merged_map_${RANDOM}.pcd"

        # 使用pcl_concatenate_points_pcd合并所有点云
        PCD_FILES=$(find "$MAP_DIR" -name "cloud.pcd" | sort)

        if [ -z "$PCD_FILES" ]; then
            echo "❌ 未找到点云文件"
            exit 1
        fi

        echo "正在合并 $(echo "$PCD_FILES" | wc -l) 个点云文件..."

        # 这里需要PCL工具，实际实现可能需要C++程序
        echo "⚠️  此功能需要自定义PCL工具，暂未实现"
        echo "建议使用选项1查看位姿图，或选项3查看单帧点云"
        ;;

    3)
        echo "📁 可用关键帧:"
        echo ""

        KEYFRAME_LIST=$(find "$MAP_DIR" -mindepth 1 -maxdepth 1 -type d -name "[0-9]*" | sort -n | head -20)

        if [ -z "$KEYFRAME_LIST" ]; then
            echo "❌ 未找到关键帧目录"
            exit 1
        fi

        IDX=1
        declare -a KEYFRAMES
        echo "$KEYFRAME_LIST" | while read -r kf; do
            KF_NAME=$(basename "$kf")
            if [ -f "$kf/cloud.pcd" ]; then
                PCD_SIZE=$(du -h "$kf/cloud.pcd" | cut -f1)
                echo "  [$IDX] 关键帧 $KF_NAME (点云: $PCD_SIZE)"
                KEYFRAMES[$IDX]="$kf/cloud.pcd"
                IDX=$((IDX+1))
            fi
        done

        echo ""
        read -p "请输入关键帧编号 (1-$((IDX-1))): " KF_IDX

        SELECTED_PCD=$(echo "$KEYFRAME_LIST" | sed -n "${KF_IDX}p")/cloud.pcd

        if [ -f "$SELECTED_PCD" ]; then
            echo ""
            echo "🚀 启动PCL查看器..."

            if command -v pcl_viewer &>/dev/null; then
                pcl_viewer "$SELECTED_PCD"
            else
                echo "❌ 错误: pcl_viewer未安装"
                echo "安装命令: sudo apt install pcl-tools"
            fi
        else
            echo "❌ 错误: 未找到点云文件"
        fi
        ;;

    4)
        OUTPUT_PCD="/home/jgc/data_sda/project_slam/maps/merged_$(basename $MAP_DIR).pcd"

        echo "📦 导出完整地图为PCD文件..."
        echo "输出位置: $OUTPUT_PCD"
        echo ""
        echo "⚠️  此功能需要自定义PCL工具，暂未实现"
        echo "建议使用选项1查看位姿图"
        ;;

    0|*)
        echo "退出"
        exit 0
        ;;
esac

echo ""
echo "完成"
