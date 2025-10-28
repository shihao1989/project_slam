#!/usr/bin/env python3
"""
合并FAST-LIO生成的所有PCD文件为一个稠密地图
"""
import os
import glob
import numpy as np
from tqdm import tqdm

def read_pcd_header(filename):
    """读取PCD文件头信息"""
    with open(filename, 'r') as f:
        lines = []
        for line in f:
            lines.append(line.strip())
            if line.startswith('DATA'):
                break
        return lines

def read_pcd_binary(filename):
    """读取二进制PCD文件的点云数据"""
    with open(filename, 'rb') as f:
        # 跳过头部
        for line in f:
            if line.startswith(b'DATA'):
                break

        # 读取二进制数据
        data = f.read()

    return data

def merge_pcd_files(input_pattern, output_file, downsample=1):
    """
    合并多个PCD文件

    参数:
        input_pattern: 输入文件匹配模式，如 "*.pcd"
        output_file: 输出文件路径
        downsample: 降采样率（每N个文件采样1个），默认1（不降采样）
    """
    # 获取所有PCD文件并排序
    pcd_files = sorted(glob.glob(input_pattern),
                      key=lambda x: int(os.path.basename(x).split('_')[1].split('.')[0]))

    if not pcd_files:
        print(f"错误：没有找到匹配的文件: {input_pattern}")
        return False

    # 如果降采样，选择文件
    if downsample > 1:
        pcd_files = pcd_files[::downsample]
        print(f"降采样率: 1/{downsample}, 使用 {len(pcd_files)} 个文件")

    print(f"找到 {len(pcd_files)} 个PCD文件")
    print(f"第一个文件: {os.path.basename(pcd_files[0])}")
    print(f"最后一个文件: {os.path.basename(pcd_files[-1])}")

    # 读取第一个文件的头部作为模板
    header = read_pcd_header(pcd_files[0])

    # 提取点的数量和格式信息
    points_per_file = 0
    for line in header:
        if line.startswith('POINTS'):
            points_per_file = int(line.split()[1])
            break

    print(f"每个文件约有 {points_per_file:,} 个点")
    total_points = points_per_file * len(pcd_files)
    print(f"合并后预计总点数: {total_points:,}")

    # 合并所有点云数据
    print("\n开始合并PCD文件...")
    all_data = bytearray()

    for i, pcd_file in enumerate(tqdm(pcd_files, desc="合并进度")):
        try:
            data = read_pcd_binary(pcd_file)
            all_data.extend(data)
        except Exception as e:
            print(f"警告: 读取 {pcd_file} 失败: {e}")
            continue

    # 更新头部信息
    new_header = []
    actual_points = len(all_data) // (4 * 4)  # 假设每个点是4个float (x,y,z,intensity)

    for line in header:
        if line.startswith('POINTS'):
            new_header.append(f'POINTS {actual_points}')
        elif line.startswith('WIDTH'):
            new_header.append(f'WIDTH {actual_points}')
        elif line.startswith('HEIGHT'):
            new_header.append('HEIGHT 1')
        else:
            new_header.append(line)

    # 写入合并后的PCD文件
    print(f"\n写入合并文件: {output_file}")
    with open(output_file, 'wb') as f:
        # 写入头部
        for line in new_header:
            f.write((line + '\n').encode('ascii'))

        # 写入数据
        f.write(all_data)

    # 获取输出文件大小
    output_size = os.path.getsize(output_file) / (1024**3)  # GB
    print(f"\n✅ 合并完成！")
    print(f"   输出文件: {output_file}")
    print(f"   文件大小: {output_size:.2f} GB")
    print(f"   总点数: {actual_points:,}")

    return True

def main():
    import argparse

    parser = argparse.ArgumentParser(description='合并FAST-LIO的PCD文件')
    parser.add_argument('--input', '-i',
                       default='/home/jgc/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd',
                       help='输入PCD文件匹配模式')
    parser.add_argument('--output', '-o',
                       default='/home/jgc/project_slam/merged_dense_map.pcd',
                       help='输出PCD文件路径')
    parser.add_argument('--downsample', '-d', type=int, default=1,
                       help='降采样率（每N个文件采样1个），默认1（不降采样）')

    args = parser.parse_args()

    print("=" * 60)
    print("FAST-LIO PCD文件合并工具")
    print("=" * 60)

    merge_pcd_files(args.input, args.output, args.downsample)

if __name__ == '__main__':
    main()
