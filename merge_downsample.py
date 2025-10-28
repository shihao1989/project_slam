#!/usr/bin/env python3
"""
合并PCD文件并降采样以便在RViz中查看
"""
import os
import glob
import numpy as np
import struct

def read_pcd_header(filename):
    """读取PCD文件头信息"""
    with open(filename, 'rb') as f:
        lines = []
        for line in f:
            line_str = line.decode('ascii', errors='ignore').strip()
            lines.append(line_str)
            if line_str.startswith('DATA'):
                break
        return lines

def read_pcd_points(filename, downsample=1):
    """读取PCD文件的点,带降采样"""
    with open(filename, 'rb') as f:
        # 跳过头部
        for line in f:
            if line.startswith(b'DATA'):
                break

        # 读取二进制数据
        data = f.read()

    # 每个点32字节 (8个float)
    point_size = 32
    num_points = len(data) // point_size

    # 降采样
    if downsample > 1:
        # 只保留每downsample个点中的一个
        downsampled_data = bytearray()
        for i in range(0, len(data), point_size * downsample):
            downsampled_data.extend(data[i:i+point_size])
        return downsampled_data
    else:
        return data

def merge_and_downsample(pcd_dir, output_file, num_files=50, downsample=10):
    """
    合并PCD文件并降采样

    参数:
        downsample: 降采样率,10表示每10个点取1个
    """
    # 获取最近的文件
    pattern = os.path.join(pcd_dir, "scans_*.pcd")
    all_files = glob.glob(pattern)
    all_files.sort(key=lambda x: os.path.getmtime(x), reverse=True)

    pcd_files = all_files[:num_files]
    pcd_files.reverse()

    print(f"找到 {len(pcd_files)} 个PCD文件")
    print(f"降采样率: 1/{downsample}")
    print(f"第一个: {os.path.basename(pcd_files[0])}")
    print(f"最后一个: {os.path.basename(pcd_files[-1])}")

    # 读取第一个文件的头部
    header = read_pcd_header(pcd_files[0])

    # 合并数据
    print(f"\\n开始合并并降采样...")
    all_data = bytearray()

    for i, pcd_file in enumerate(pcd_files):
        if (i + 1) % 10 == 0 or i == 0:
            print(f"  进度: {i+1}/{len(pcd_files)} ({100*(i+1)/len(pcd_files):.1f}%)")

        try:
            data = read_pcd_points(pcd_file, downsample=downsample)
            all_data.extend(data)
        except Exception as e:
            print(f"  警告: {os.path.basename(pcd_file)} 读取失败: {e}")

    # 计算实际点数
    actual_points = len(all_data) // 32

    # 更新头部
    new_header = []
    for line in header:
        if line.startswith('POINTS'):
            new_header.append(f'POINTS {actual_points}')
        elif line.startswith('WIDTH'):
            new_header.append(f'WIDTH {actual_points}')
        elif line.startswith('HEIGHT'):
            new_header.append('HEIGHT 1')
        else:
            new_header.append(line)

    # 写入文件
    print(f"\\n写入文件: {output_file}")
    with open(output_file, 'wb') as f:
        for line in new_header:
            f.write((line + '\\n').encode('ascii'))
        f.write(all_data)

    # 统计
    size_mb = os.path.getsize(output_file) / (1024**2)
    print(f"\\n✅ 合并完成！")
    print(f"   文件: {output_file}")
    print(f"   大小: {size_mb:.1f} MB")
    print(f"   点数: {actual_points:,}")
    print(f"   降采样率: 1/{downsample}")

    return output_file

if __name__ == '__main__':
    import sys

    pcd_dir = "/home/jgc/catkin_ws/src/FAST_LIO/PCD"

    # 降采样率从命令行参数读取,默认10
    downsample = int(sys.argv[1]) if len(sys.argv) > 1 else 10
    output = f"/home/jgc/project_slam/merged_downsampled_{downsample}x.pcd"

    print("=" * 60)
    print(f"合并最近50个PCD文件 (降采样1/{downsample})")
    print("=" * 60)

    merge_and_downsample(pcd_dir, output, num_files=50, downsample=downsample)
