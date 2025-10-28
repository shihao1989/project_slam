#!/bin/bash

# 快速演示脚本 - 展示后处理工具的基本用法

echo "=========================================="
echo "  FAST-LIO-SAM 地图后处理工具演示"
echo "=========================================="
echo ""

# 查找最新地图
LATEST_MAP=$(ls -td /home/jgc/maps/fast_lio_sam_* 2>/dev/null | head -1)/sequence/sequence_map.pcd

if [ ! -f "$LATEST_MAP" ]; then
    echo "❌ 未找到地图文件"
    echo "   请先运行 FAST-LIO-SAM 生成地图"
    exit 1
fi

echo "📂 使用地图: $LATEST_MAP"
echo ""

# 检查依赖
if ! python3 -c "import open3d" 2>/dev/null; then
    echo "❌ 缺少依赖: Open3D"
    echo "   安装命令: pip3 install open3d"
    echo ""
    echo "安装后再运行此脚本"
    exit 1
fi

echo "✅ 依赖检查通过"
echo ""
echo "=========================================="
echo "  演示1: 显示地图统计信息"
echo "=========================================="
./process_map.sh stats "$LATEST_MAP"

echo ""
echo "=========================================="
echo "  演示2: 标准清理（去噪+降采样）"
echo "=========================================="
echo "这将创建: ${LATEST_MAP%.*}_clean.pcd"
read -p "是否继续? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    ./process_map.sh clean "$LATEST_MAP"
    echo ""
    echo "✅ 清理完成，可以使用以下命令可视化:"
    echo "   ./process_map.sh preview ${LATEST_MAP%.*}_clean.pcd"
else
    echo "已跳过"
fi

echo ""
echo "=========================================="
echo "  演示3: 生成2D导航地图"
echo "=========================================="
echo "这将创建: ${LATEST_MAP%.*}_2d.pgm 和 .yaml"
read -p "是否继续? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    ./process_map.sh to-2d "$LATEST_MAP"
    echo ""
    echo "✅ 2D地图生成完成"
    echo ""
    echo "ROS使用命令:"
    echo "   rosrun map_server map_server ${LATEST_MAP%.*}_2d.yaml"
else
    echo "已跳过"
fi

echo ""
echo "=========================================="
echo "  更多操作示例"
echo "=========================================="
echo ""
echo "# 仅去噪（保留原始密度）"
echo "   ./process_map.sh denoise $LATEST_MAP"
echo ""
echo "# 降采样（减小文件）"
echo "   ./process_map.sh downsample $LATEST_MAP 0.1"
echo ""
echo "# 移除地面"
echo "   ./process_map.sh remove-ground $LATEST_MAP"
echo ""
echo "# 区域裁剪"
echo "   ./process_map.sh crop $LATEST_MAP"
echo ""
echo "# 格式转换（PCD→PLY）"
echo "   ./process_map.sh convert $LATEST_MAP ply"
echo ""
echo "# 可视化"
echo "   ./process_map.sh preview $LATEST_MAP"
echo ""
echo "=========================================="
echo "  完整文档"
echo "=========================================="
echo "查看: /home/jgc/project_slam/MAP_POSTPROCESSING_GUIDE.md"
echo ""
echo "✅ 演示完成"
