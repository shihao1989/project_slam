#!/bin/bash

# FAST-LIO-SAM 地图后处理工具包装器
# 提供常用后处理操作的快捷方式

show_help() {
    echo "=========================================="
    echo "  FAST-LIO-SAM 地图后处理工具"
    echo "=========================================="
    echo ""
    echo "用法: $0 <操作> <输入地图> [选项]"
    echo ""
    echo "常用操作:"
    echo "  clean       清理地图（去噪+降采样）"
    echo "  denoise     仅去噪（统计+半径滤波）"
    echo "  downsample  降采样"
    echo "  remove-ground  移除地面"
    echo "  crop        裁剪区域"
    echo "  to-2d       生成2D导航地图"
    echo "  convert     格式转换"
    echo "  stats       显示统计信息"
    echo "  preview     可视化预览"
    echo ""
    echo "示例:"
    echo "  # 标准清理（推荐）"
    echo "  $0 clean /path/to/map.pcd"
    echo ""
    echo "  # 仅去噪"
    echo "  $0 denoise /path/to/map.pcd"
    echo ""
    echo "  # 生成2D导航地图"
    echo "  $0 to-2d /path/to/map.pcd"
    echo ""
    echo "  # 查看统计"
    echo "  $0 stats /path/to/map.pcd"
    echo ""
    echo "  # 可视化"
    echo "  $0 preview /path/to/map.pcd"
    echo "=========================================="
}

# 检查依赖
check_dependencies() {
    if ! python3 -c "import open3d" 2>/dev/null; then
        echo "❌ 缺少依赖: Open3D"
        echo "   安装命令: pip3 install open3d"
        exit 1
    fi
}

# 获取输出文件名
get_output_name() {
    local input="$1"
    local suffix="$2"
    local dir=$(dirname "$input")
    local base=$(basename "$input" .pcd)
    echo "${dir}/${base}_${suffix}.pcd"
}

# 主逻辑
OPERATION="$1"
INPUT_MAP="$2"

if [ -z "$OPERATION" ] || [ "$OPERATION" == "-h" ] || [ "$OPERATION" == "--help" ]; then
    show_help
    exit 0
fi

if [ -z "$INPUT_MAP" ]; then
    echo "❌ 请指定输入地图文件"
    show_help
    exit 1
fi

if [ ! -f "$INPUT_MAP" ]; then
    echo "❌ 文件不存在: $INPUT_MAP"
    exit 1
fi

check_dependencies

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
POSTPROCESS_SCRIPT="${SCRIPT_DIR}/map_postprocess.py"
TO2D_SCRIPT="${SCRIPT_DIR}/generate_2d_map.py"

case "$OPERATION" in
    clean)
        echo "🧹 执行标准清理（去噪+降采样）..."
        OUTPUT=$(get_output_name "$INPUT_MAP" "clean")
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" \
            --stat-filter 20 2.0 \
            --radius-filter 16 0.5 \
            --downsample 0.05 \
            --stats
        echo ""
        echo "✅ 清理完成: $OUTPUT"
        ;;

    denoise)
        echo "🔧 执行去噪（统计滤波+半径滤波）..."
        OUTPUT=$(get_output_name "$INPUT_MAP" "denoised")
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" \
            --stat-filter 20 2.0 \
            --radius-filter 16 0.5 \
            --stats
        echo ""
        echo "✅ 去噪完成: $OUTPUT"
        ;;

    downsample)
        VOXEL_SIZE=${3:-0.1}
        echo "📉 执行降采样（体素大小: ${VOXEL_SIZE}m）..."
        OUTPUT=$(get_output_name "$INPUT_MAP" "downsampled")
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" \
            --downsample "$VOXEL_SIZE" \
            --stats
        echo ""
        echo "✅ 降采样完成: $OUTPUT"
        ;;

    remove-ground)
        THRESHOLD=${3:-0.1}
        echo "🌍 移除地面（阈值: ${THRESHOLD}m）..."
        OUTPUT=$(get_output_name "$INPUT_MAP" "no_ground")
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" \
            --remove-ground "$THRESHOLD" \
            --stats
        echo ""
        echo "✅ 地面移除完成: $OUTPUT"
        ;;

    crop)
        echo "✂️  裁剪区域..."
        echo "当前边界："
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" --show-bounds
        echo ""
        echo "请输入裁剪范围："
        read -p "最小边界 (x_min,y_min,z_min): " MIN_BOUND
        read -p "最大边界 (x_max,y_max,z_max): " MAX_BOUND
        OUTPUT=$(get_output_name "$INPUT_MAP" "cropped")
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" \
            --crop "$MIN_BOUND" "$MAX_BOUND" \
            --stats
        echo ""
        echo "✅ 裁剪完成: $OUTPUT"
        ;;

    to-2d)
        echo "🗺️  生成2D导航地图..."
        DIR=$(dirname "$INPUT_MAP")
        BASE=$(basename "$INPUT_MAP" .pcd)
        OUTPUT_IMG="${DIR}/${BASE}_2d.pgm"

        RESOLUTION=${3:-0.05}
        echo "   分辨率: ${RESOLUTION}m/像素"

        if ! python3 -c "import scipy" 2>/dev/null; then
            echo "⚠️  建议安装scipy以启用障碍物膨胀"
            echo "   安装命令: pip3 install scipy"
            python3 "$TO2D_SCRIPT" "$INPUT_MAP" -o "$OUTPUT_IMG" \
                --resolution "$RESOLUTION" --yaml
        else
            python3 "$TO2D_SCRIPT" "$INPUT_MAP" -o "$OUTPUT_IMG" \
                --resolution "$RESOLUTION" --inflate 2 --yaml
        fi

        echo ""
        echo "✅ 2D地图生成完成:"
        echo "   图像: $OUTPUT_IMG"
        echo "   元数据: ${DIR}/${BASE}_2d.yaml"
        echo ""
        echo "📝 ROS使用方法:"
        echo "   rosrun map_server map_server ${DIR}/${BASE}_2d.yaml"
        ;;

    convert)
        FORMAT=${3:-ply}
        echo "🔄 格式转换 (PCD → ${FORMAT^^})..."
        DIR=$(dirname "$INPUT_MAP")
        BASE=$(basename "$INPUT_MAP" .pcd)
        OUTPUT="${DIR}/${BASE}.${FORMAT}"
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" -o "$OUTPUT" --format "$FORMAT"
        echo ""
        echo "✅ 转换完成: $OUTPUT"
        ;;

    stats)
        echo "📊 显示地图统计信息..."
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" --stats
        ;;

    preview)
        echo "🎨 启动可视化预览..."
        python3 "$POSTPROCESS_SCRIPT" "$INPUT_MAP" --visualize
        ;;

    *)
        echo "❌ 未知操作: $OPERATION"
        show_help
        exit 1
        ;;
esac
