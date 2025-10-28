#!/usr/bin/env python3
"""
3D点云地图 → 2D栅格地图转换工具
用于导航和路径规划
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

try:
    from PIL import Image
    HAS_PIL = True
except ImportError:
    HAS_PIL = False


class GridMapGenerator:
    """2D栅格地图生成器"""

    def __init__(self, pcd_file, resolution=0.05):
        """
        Args:
            pcd_file: 输入PCD文件路径
            resolution: 栅格分辨率(米/像素)
        """
        self.pcd_file = pcd_file
        self.resolution = resolution
        self.pcd = None
        self.grid = None
        self.origin = None
        self.grid_size = None

    def load_pointcloud(self):
        """加载点云"""
        print(f"📂 加载点云: {self.pcd_file}")
        try:
            self.pcd = o3d.io.read_point_cloud(self.pcd_file)
            print(f"✅ 加载成功: {len(self.pcd.points)} 个点")
            return True
        except Exception as e:
            print(f"❌ 加载失败: {e}")
            return False

    def generate_2d_grid(self, min_height=-0.5, max_height=2.0):
        """生成2D栅格地图

        Args:
            min_height: 考虑的最小高度(米)
            max_height: 考虑的最大高度(米)
        """
        print(f"\n🔧 生成2D栅格地图...")
        print(f"   分辨率: {self.resolution}m/像素")
        print(f"   高度范围: [{min_height}, {max_height}]m")

        points = np.asarray(self.pcd.points)

        # 过滤高度
        mask = (points[:, 2] >= min_height) & (points[:, 2] <= max_height)
        filtered_points = points[mask]
        print(f"   高度过滤后: {len(filtered_points)} 个点")

        if len(filtered_points) == 0:
            print("❌ 过滤后无点云")
            return False

        # 计算边界
        x_min, y_min = filtered_points[:, :2].min(axis=0)
        x_max, y_max = filtered_points[:, :2].max(axis=0)

        self.origin = np.array([x_min, y_min])

        # 计算栅格大小
        width = int(np.ceil((x_max - x_min) / self.resolution))
        height = int(np.ceil((y_max - y_min) / self.resolution))
        self.grid_size = (width, height)

        print(f"   X范围: [{x_min:.2f}, {x_max:.2f}] ({x_max-x_min:.2f}m)")
        print(f"   Y范围: [{y_min:.2f}, {y_max:.2f}] ({y_max-y_min:.2f}m)")
        print(f"   栅格大小: {width} × {height} 像素")

        # 初始化栅格（255=未知，127=空闲，0=占用）
        self.grid = np.full((height, width), 255, dtype=np.uint8)

        # 投影点到栅格
        grid_x = ((filtered_points[:, 0] - x_min) / self.resolution).astype(int)
        grid_y = ((filtered_points[:, 1] - y_min) / self.resolution).astype(int)

        # 确保在范围内
        grid_x = np.clip(grid_x, 0, width - 1)
        grid_y = np.clip(grid_y, 0, height - 1)

        # 标记占用单元
        self.grid[grid_y, grid_x] = 0  # 黑色=占用

        occupied_cells = np.sum(self.grid == 0)
        print(f"✅ 占用单元: {occupied_cells} ({occupied_cells/(width*height)*100:.1f}%)")

        return True

    def apply_inflation(self, radius_cells=2):
        """障碍物膨胀（用于安全导航）

        Args:
            radius_cells: 膨胀半径(栅格单元数)
        """
        print(f"\n🔧 障碍物膨胀...")
        print(f"   膨胀半径: {radius_cells} 单元 ({radius_cells*self.resolution:.3f}m)")

        from scipy import ndimage

        # 创建圆形结构元素
        y, x = np.ogrid[-radius_cells:radius_cells+1, -radius_cells:radius_cells+1]
        kernel = (x**2 + y**2 <= radius_cells**2).astype(int)

        # 膨胀占用单元
        occupied = (self.grid == 0).astype(np.uint8)
        inflated = ndimage.binary_dilation(occupied, structure=kernel).astype(np.uint8)

        # 更新栅格（保持原始占用单元为0，膨胀区域为64）
        self.grid[inflated == 1] = 64  # 膨胀区域
        self.grid[occupied == 1] = 0   # 原始障碍物

        print(f"✅ 膨胀完成")

    def mark_free_space(self, radius_cells=5):
        """标记空闲空间（离障碍物足够远的区域）

        Args:
            radius_cells: 空闲判断半径
        """
        print(f"\n🔧 标记空闲空间...")

        from scipy import ndimage

        # 距离变换（到最近障碍物的距离）
        occupied = (self.grid <= 64).astype(np.uint8)
        distance = ndimage.distance_transform_edt(1 - occupied)

        # 标记空闲区域
        free_mask = distance > radius_cells
        self.grid[free_mask & (self.grid == 255)] = 127  # 灰色=空闲

        free_cells = np.sum(self.grid == 127)
        print(f"✅ 空闲单元: {free_cells} ({free_cells/self.grid.size*100:.1f}%)")

    def save_image(self, output_file):
        """保存为图像文件（PNG/PGM）"""
        if not HAS_PIL:
            print("❌ 需要安装 Pillow")
            print("   安装命令: pip install Pillow")
            return False

        print(f"\n💾 保存栅格地图图像...")
        print(f"   文件: {output_file}")

        try:
            # Open3D格式：0=占用(黑)，127=空闲(灰)，255=未知(白)
            # 导航格式：转换为ROS标准（0-100为占用概率，-1=未知）
            img = Image.fromarray(self.grid, mode='L')
            img.save(output_file)

            file_size = os.path.getsize(output_file) / 1024
            print(f"✅ 保存成功")
            print(f"   文件大小: {file_size:.2f} KB")
            return True
        except Exception as e:
            print(f"❌ 保存失败: {e}")
            return False

    def save_yaml(self, yaml_file, image_file):
        """保存ROS地图元数据（YAML格式）"""
        print(f"\n💾 保存地图元数据...")
        print(f"   文件: {yaml_file}")

        yaml_content = f"""image: {os.path.basename(image_file)}
resolution: {self.resolution}
origin: [{self.origin[0]:.3f}, {self.origin[1]:.3f}, 0.0]
negate: 0
occupied_thresh: 0.65
free_thresh: 0.196

# 地图信息
# 尺寸: {self.grid_size[0]} × {self.grid_size[1]} 像素
# 实际范围: {self.grid_size[0]*self.resolution:.2f}m × {self.grid_size[1]*self.resolution:.2f}m
# 生成自: {os.path.basename(self.pcd_file)}
"""

        try:
            with open(yaml_file, 'w') as f:
                f.write(yaml_content)
            print(f"✅ 保存成功")
            return True
        except Exception as e:
            print(f"❌ 保存失败: {e}")
            return False


def main():
    parser = argparse.ArgumentParser(
        description='3D点云地图 → 2D栅格地图转换',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
示例:
  # 基础转换
  %(prog)s map.pcd -o grid_map.png

  # 自定义分辨率和高度范围
  %(prog)s map.pcd -o map.png --resolution 0.05 --height 0.0 2.0

  # 包含障碍物膨胀
  %(prog)s map.pcd -o map.png --inflate 3

  # 生成ROS兼容地图
  %(prog)s map.pcd -o map.pgm --yaml --inflate 2
        """
    )

    parser.add_argument('input', help='输入PCD文件')
    parser.add_argument('-o', '--output', required=True, help='输出图像文件')
    parser.add_argument('--resolution', type=float, default=0.05,
                       help='栅格分辨率 (米/像素，默认: 0.05)')
    parser.add_argument('--height', nargs=2, type=float, metavar=('MIN', 'MAX'),
                       default=[-0.5, 2.0],
                       help='考虑的高度范围 (米，默认: -0.5 2.0)')
    parser.add_argument('--inflate', type=int, metavar='RADIUS',
                       help='障碍物膨胀半径 (栅格单元数)')
    parser.add_argument('--free-space', type=int, metavar='RADIUS', default=5,
                       help='空闲空间判断半径 (默认: 5)')
    parser.add_argument('--yaml', action='store_true',
                       help='生成ROS地图YAML文件')

    args = parser.parse_args()

    if not HAS_OPEN3D:
        print("❌ 需要安装 Open3D")
        print("   安装命令: pip install open3d")
        return 1

    # 创建生成器
    generator = GridMapGenerator(args.input, args.resolution)

    # 加载点云
    if not generator.load_pointcloud():
        return 1

    # 生成2D栅格
    if not generator.generate_2d_grid(args.height[0], args.height[1]):
        return 1

    # 障碍物膨胀
    if args.inflate:
        try:
            import scipy
        except ImportError:
            print("❌ 障碍物膨胀需要安装 scipy")
            print("   安装命令: pip install scipy")
            return 1
        generator.apply_inflation(args.inflate)

    # 标记空闲空间
    try:
        import scipy
        generator.mark_free_space(args.free_space)
    except ImportError:
        print("⚠️  未安装scipy，跳过空闲空间标记")

    # 保存图像
    if not generator.save_image(args.output):
        return 1

    # 保存YAML
    if args.yaml:
        yaml_file = os.path.splitext(args.output)[0] + '.yaml'
        generator.save_yaml(yaml_file, args.output)

    print("\n✅ 2D栅格地图生成完成")
    print(f"\n📝 使用方法 (ROS):")
    if args.yaml:
        yaml_file = os.path.splitext(args.output)[0] + '.yaml'
        print(f"   rosrun map_server map_server {yaml_file}")
    else:
        print(f"   先生成YAML文件: {sys.argv[0]} {args.input} -o {args.output} --yaml")

    return 0


if __name__ == '__main__':
    sys.exit(main())
