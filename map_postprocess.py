#!/usr/bin/env python3
"""
FAST-LIO-SAM 地图后处理工具
支持滤波、降噪、裁剪、格式转换等功能
"""

import argparse
import numpy as np
import sys
import os

try:
    import open3d as o3d
    HAS_OPEN3D = True
except ImportError:
    HAS_OPEN3D = False
    print("⚠️  Open3D未安装，部分功能不可用")
    print("   安装: pip install open3d")


class MapPostProcessor:
    """地图后处理类"""

    def __init__(self, input_file):
        self.input_file = input_file
        self.pcd = None

    def load(self):
        """加载PCD文件"""
        if not HAS_OPEN3D:
            print("❌ 需要Open3D库")
            return False

        print(f"📂 加载地图: {self.input_file}")
        try:
            self.pcd = o3d.io.read_point_cloud(self.input_file)
            print(f"✅ 加载成功: {len(self.pcd.points)} 个点")
            return True
        except Exception as e:
            print(f"❌ 加载失败: {e}")
            return False

    def statistical_outlier_removal(self, nb_neighbors=20, std_ratio=2.0):
        """统计滤波去除离群点

        Args:
            nb_neighbors: 邻域点数
            std_ratio: 标准差倍数（越小越严格）
        """
        print(f"\n🔧 统计滤波去噪...")
        print(f"   参数: 邻域={nb_neighbors}, 标准差={std_ratio}")

        original_count = len(self.pcd.points)
        self.pcd, ind = self.pcd.remove_statistical_outlier(
            nb_neighbors=nb_neighbors,
            std_ratio=std_ratio
        )
        removed = original_count - len(self.pcd.points)
        print(f"✅ 移除 {removed} 个离群点 ({removed/original_count*100:.1f}%)")
        print(f"   保留 {len(self.pcd.points)} 个点")

    def radius_outlier_removal(self, nb_points=16, radius=0.5):
        """半径滤波去除稀疏点

        Args:
            nb_points: 半径内最少邻居数
            radius: 搜索半径(米)
        """
        print(f"\n🔧 半径滤波去噪...")
        print(f"   参数: 半径={radius}m, 最少邻居={nb_points}")

        original_count = len(self.pcd.points)
        self.pcd, ind = self.pcd.remove_radius_outlier(
            nb_points=nb_points,
            radius=radius
        )
        removed = original_count - len(self.pcd.points)
        print(f"✅ 移除 {removed} 个稀疏点 ({removed/original_count*100:.1f}%)")
        print(f"   保留 {len(self.pcd.points)} 个点")

    def voxel_downsample(self, voxel_size=0.05):
        """体素降采样

        Args:
            voxel_size: 体素大小(米)
        """
        print(f"\n🔧 体素降采样...")
        print(f"   体素大小: {voxel_size}m")

        original_count = len(self.pcd.points)
        self.pcd = self.pcd.voxel_down_sample(voxel_size=voxel_size)
        print(f"✅ 降采样完成")
        print(f"   原始: {original_count} 个点")
        print(f"   降采样后: {len(self.pcd.points)} 个点 ({len(self.pcd.points)/original_count*100:.1f}%)")

    def remove_ground(self, distance_threshold=0.1, ransac_n=3, num_iterations=1000):
        """基于RANSAC的地面移除

        Args:
            distance_threshold: 点到平面距离阈值(米)
            ransac_n: RANSAC采样点数
            num_iterations: RANSAC迭代次数
        """
        print(f"\n🔧 地面移除（RANSAC平面分割）...")
        print(f"   参数: 距离阈值={distance_threshold}m, 迭代={num_iterations}")

        original_count = len(self.pcd.points)
        plane_model, inliers = self.pcd.segment_plane(
            distance_threshold=distance_threshold,
            ransac_n=ransac_n,
            num_iterations=num_iterations
        )

        [a, b, c, d] = plane_model
        print(f"   平面方程: {a:.3f}x + {b:.3f}y + {c:.3f}z + {d:.3f} = 0")

        # 保留非地面点
        self.pcd = self.pcd.select_by_index(inliers, invert=True)
        removed = len(inliers)
        print(f"✅ 移除地面点 {removed} 个 ({removed/original_count*100:.1f}%)")
        print(f"   保留 {len(self.pcd.points)} 个点")

    def crop_box(self, min_bound=None, max_bound=None):
        """边界框裁剪

        Args:
            min_bound: 最小边界 [x_min, y_min, z_min]
            max_bound: 最大边界 [x_max, y_max, z_max]
        """
        if min_bound is None or max_bound is None:
            bbox = self.pcd.get_axis_aligned_bounding_box()
            current_min = bbox.min_bound
            current_max = bbox.max_bound
            print(f"\n📦 当前边界框:")
            print(f"   X: [{current_min[0]:.2f}, {current_max[0]:.2f}] ({current_max[0]-current_min[0]:.2f}m)")
            print(f"   Y: [{current_min[1]:.2f}, {current_max[1]:.2f}] ({current_max[1]-current_min[1]:.2f}m)")
            print(f"   Z: [{current_min[2]:.2f}, {current_max[2]:.2f}] ({current_max[2]-current_min[2]:.2f}m)")
            return

        print(f"\n✂️  边界框裁剪...")
        print(f"   最小边界: {min_bound}")
        print(f"   最大边界: {max_bound}")

        original_count = len(self.pcd.points)
        bbox = o3d.geometry.AxisAlignedBoundingBox(
            min_bound=np.array(min_bound),
            max_bound=np.array(max_bound)
        )
        self.pcd = self.pcd.crop(bbox)
        removed = original_count - len(self.pcd.points)
        print(f"✅ 移除 {removed} 个点 ({removed/original_count*100:.1f}%)")
        print(f"   保留 {len(self.pcd.points)} 个点")

    def estimate_normals(self, radius=0.1, max_nn=30):
        """估计法向量（用于可视化和后续处理）

        Args:
            radius: 搜索半径(米)
            max_nn: 最大邻居数
        """
        print(f"\n🔧 估计法向量...")
        print(f"   搜索半径: {radius}m, 最大邻居: {max_nn}")

        self.pcd.estimate_normals(
            search_param=o3d.geometry.KDTreeSearchParamHybrid(
                radius=radius, max_nn=max_nn
            )
        )
        print(f"✅ 法向量估计完成")

    def compute_statistics(self):
        """计算并显示统计信息"""
        if self.pcd is None or len(self.pcd.points) == 0:
            print("❌ 点云为空")
            return

        points = np.asarray(self.pcd.points)

        print(f"\n📊 点云统计信息:")
        print(f"   点数: {len(points)}")
        print(f"   X 范围: [{points[:, 0].min():.2f}, {points[:, 0].max():.2f}] ({points[:, 0].max()-points[:, 0].min():.2f}m)")
        print(f"   Y 范围: [{points[:, 1].min():.2f}, {points[:, 1].max():.2f}] ({points[:, 1].max()-points[:, 1].min():.2f}m)")
        print(f"   Z 范围: [{points[:, 2].min():.2f}, {points[:, 2].max():.2f}] ({points[:, 2].max()-points[:, 2].min():.2f}m)")

        # 计算点云密度
        bbox = self.pcd.get_axis_aligned_bounding_box()
        volume = bbox.volume()
        if volume > 0:
            density = len(points) / volume
            print(f"   体积: {volume:.2f} m³")
            print(f"   密度: {density:.2f} 点/m³")

    def save(self, output_file, format='pcd'):
        """保存处理后的点云

        Args:
            output_file: 输出文件路径
            format: 格式 (pcd, ply, xyz, pts)
        """
        print(f"\n💾 保存地图...")
        print(f"   格式: {format.upper()}")
        print(f"   文件: {output_file}")

        try:
            if format.lower() == 'pcd':
                o3d.io.write_point_cloud(output_file, self.pcd, write_ascii=False)
            elif format.lower() == 'ply':
                o3d.io.write_point_cloud(output_file, self.pcd)
            elif format.lower() in ['xyz', 'pts']:
                o3d.io.write_point_cloud(output_file, self.pcd)
            else:
                print(f"❌ 不支持的格式: {format}")
                return False

            file_size = os.path.getsize(output_file) / (1024*1024)
            print(f"✅ 保存成功")
            print(f"   文件大小: {file_size:.2f} MB")
            return True
        except Exception as e:
            print(f"❌ 保存失败: {e}")
            return False

    def visualize(self):
        """可视化点云"""
        print(f"\n🎨 启动可视化...")
        print(f"   操作提示:")
        print(f"   - 鼠标左键拖动: 旋转")
        print(f"   - 鼠标滚轮: 缩放")
        print(f"   - 鼠标右键拖动: 平移")
        print(f"   - R: 重置视角")
        print(f"   - Q/ESC: 退出")

        o3d.visualization.draw_geometries([self.pcd],
                                         window_name="地图后处理预览",
                                         width=1280, height=720)


def main():
    parser = argparse.ArgumentParser(
        description='FAST-LIO-SAM 地图后处理工具',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
示例:
  # 统计滤波去噪
  %(prog)s input.pcd -o clean.pcd --stat-filter 20 2.0

  # 半径滤波 + 降采样
  %(prog)s input.pcd -o output.pcd --radius-filter 16 0.5 --downsample 0.1

  # 移除地面
  %(prog)s input.pcd -o no_ground.pcd --remove-ground 0.1

  # 裁剪区域
  %(prog)s input.pcd -o crop.pcd --crop -5,-5,-1 10,10,3

  # 转换格式
  %(prog)s input.pcd -o output.ply --format ply

  # 组合处理
  %(prog)s input.pcd -o final.pcd --stat-filter 20 2.0 --downsample 0.05 --remove-ground 0.1
        """
    )

    parser.add_argument('input', help='输入PCD文件')
    parser.add_argument('-o', '--output', help='输出文件')
    parser.add_argument('--format', default='pcd',
                       choices=['pcd', 'ply', 'xyz', 'pts'],
                       help='输出格式 (默认: pcd)')

    # 滤波选项
    parser.add_argument('--stat-filter', nargs=2, type=float, metavar=('NB', 'STD'),
                       help='统计滤波 [邻域点数] [标准差倍数]')
    parser.add_argument('--radius-filter', nargs=2, type=float, metavar=('NB', 'RADIUS'),
                       help='半径滤波 [最少邻居] [半径(米)]')

    # 降采样
    parser.add_argument('--downsample', type=float, metavar='VOXEL',
                       help='体素降采样 (体素大小，米)')

    # 地面移除
    parser.add_argument('--remove-ground', type=float, metavar='THRESH',
                       help='移除地面 (距离阈值，米)')

    # 裁剪
    parser.add_argument('--crop', nargs=2, metavar=('MIN', 'MAX'),
                       help='边界框裁剪 [x_min,y_min,z_min] [x_max,y_max,z_max]')
    parser.add_argument('--show-bounds', action='store_true',
                       help='仅显示当前边界框')

    # 其他
    parser.add_argument('--normals', action='store_true',
                       help='估计法向量')
    parser.add_argument('--stats', action='store_true',
                       help='显示统计信息')
    parser.add_argument('--visualize', action='store_true',
                       help='可视化结果')

    args = parser.parse_args()

    if not HAS_OPEN3D:
        print("❌ 需要安装 Open3D")
        print("   安装命令: pip install open3d")
        return 1

    # 创建处理器
    processor = MapPostProcessor(args.input)

    # 加载地图
    if not processor.load():
        return 1

    # 显示初始统计
    processor.compute_statistics()

    # 仅显示边界
    if args.show_bounds:
        processor.crop_box()
        return 0

    # 应用滤波
    if args.stat_filter:
        nb, std = args.stat_filter
        processor.statistical_outlier_removal(int(nb), std)

    if args.radius_filter:
        nb, radius = args.radius_filter
        processor.radius_outlier_removal(int(nb), radius)

    # 降采样
    if args.downsample:
        processor.voxel_downsample(args.downsample)

    # 移除地面
    if args.remove_ground:
        processor.remove_ground(args.remove_ground)

    # 裁剪
    if args.crop:
        min_str, max_str = args.crop
        min_bound = [float(x) for x in min_str.split(',')]
        max_bound = [float(x) for x in max_str.split(',')]
        processor.crop_box(min_bound, max_bound)

    # 估计法向量
    if args.normals:
        processor.estimate_normals()

    # 显示最终统计
    if args.stats or args.output:
        processor.compute_statistics()

    # 保存
    if args.output:
        processor.save(args.output, args.format)

    # 可视化
    if args.visualize:
        processor.visualize()

    print("\n✅ 处理完成")
    return 0


if __name__ == '__main__':
    sys.exit(main())
