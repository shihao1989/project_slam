#!/usr/bin/env python3
"""
转换PCD文件为CloudCompare兼容格式(只保留x,y,z,intensity)
"""
import struct

def convert_pcd_for_cloudcompare(input_file, output_file):
    """将8字段PCD转换为4字段PCD"""

    print(f"读取: {input_file}")

    with open(input_file, 'rb') as f:
        # 读取并保存头部
        header_lines = []
        while True:
            line = f.readline().decode('ascii', errors='ignore').strip()
            header_lines.append(line)
            if line.startswith('DATA'):
                break

        # 读取二进制数据
        binary_data = f.read()

    # 解析点数
    points_count = 0
    for line in header_lines:
        if line.startswith('POINTS'):
            points_count = int(line.split()[1])
            break

    print(f"原始点数: {points_count:,}")
    print(f"原始字段: x y z intensity normal_x normal_y normal_z curvature")

    # 转换数据: 每个点从32字节(8个float)提取前4个float
    new_data = bytearray()
    for i in range(0, len(binary_data), 32):  # 每32字节一个点
        # 只提取前16字节 (x,y,z,intensity)
        new_data.extend(binary_data[i:i+16])

    # 创建新头部
    new_header = [
        "# .PCD v0.7 - Point Cloud Data file format",
        "VERSION 0.7",
        "FIELDS x y z intensity",
        "SIZE 4 4 4 4",
        "TYPE F F F F",
        "COUNT 1 1 1 1",
        f"WIDTH {points_count}",
        "HEIGHT 1",
        "VIEWPOINT 0 0 0 1 0 0 0",
        f"POINTS {points_count}",
        "DATA binary"
    ]

    # 写入新文件
    print(f"写入: {output_file}")
    with open(output_file, 'wb') as f:
        for line in new_header:
            f.write((line + '\n').encode('ascii'))
        f.write(new_data)

    import os
    size_mb = os.path.getsize(output_file) / (1024**2)
    print(f"\n✅ 转换完成!")
    print(f"   新文件: {output_file}")
    print(f"   大小: {size_mb:.1f} MB")
    print(f"   点数: {points_count:,}")
    print(f"   字段: x y z intensity (4字段)")
    print(f"\n现在可以用CloudCompare打开!")

if __name__ == '__main__':
    input_file = "/home/jgc/project_slam/merged_downsampled_10x.pcd"
    output_file = "/home/jgc/project_slam/merged_cloudcompare.pcd"

    print("=" * 60)
    print("PCD格式转换器 - CloudCompare兼容版本")
    print("=" * 60)

    convert_pcd_for_cloudcompare(input_file, output_file)
