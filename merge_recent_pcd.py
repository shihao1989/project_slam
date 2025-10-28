#!/usr/bin/env python3
"""
简化版PCD合并脚本 - 合并最近的PCD文件
"""
import os
import glob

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

def merge_recent_pcd(pcd_dir, output_file, num_files=50):
    """合并最近的N个PCD文件"""

    # 获取所有PCD文件并按时间排序（最新的在前）
    pattern = os.path.join(pcd_dir, "scans_*.pcd")
    all_files = glob.glob(pattern)
    all_files.sort(key=lambda x: os.path.getmtime(x), reverse=True)

    # 取最近的N个文件
    pcd_files = all_files[:num_files]
    pcd_files.reverse()  # 反转顺序，从旧到新

    print(f"找到 {len(pcd_files)} 个最近的PCD文件")
    print(f"第一个: {os.path.basename(pcd_files[0])}")
    print(f"最后一个: {os.path.basename(pcd_files[-1])}")

    # 读取第一个文件的头部
    header = read_pcd_header(pcd_files[0])

    # 合并数据
    print("\n开始合并...")
    all_data = bytearray()

    for i, pcd_file in enumerate(pcd_files):
        if (i + 1) % 10 == 0 or i == 0:
            print(f"  进度: {i+1}/{len(pcd_files)} ({100*(i+1)/len(pcd_files):.1f}%)")

        try:
            data = read_pcd_binary(pcd_file)
            all_data.extend(data)
        except Exception as e:
            print(f"  警告: {os.path.basename(pcd_file)} 读取失败: {e}")

    # 计算实际点数（每个点32字节：x,y,z,intensity,normal_x,normal_y,normal_z,curvature 各4字节）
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
    print(f"\n写入文件: {output_file}")
    with open(output_file, 'wb') as f:
        for line in new_header:
            f.write((line + '\n').encode('ascii'))
        f.write(all_data)

    # 统计
    size_mb = os.path.getsize(output_file) / (1024**2)
    print(f"\n✅ 合并完成！")
    print(f"   文件: {output_file}")
    print(f"   大小: {size_mb:.1f} MB")
    print(f"   点数: {actual_points:,}")

    return output_file

if __name__ == '__main__':
    import sys

    pcd_dir = "/home/jgc/catkin_ws/src/FAST_LIO/PCD"

    # 从命令行参数获取要合并的文件数量,默认所有文件
    if len(sys.argv) > 1:
        num_files = int(sys.argv[1])
        output = f"/home/jgc/project_slam/merged_recent_{num_files}.pcd"
        print("=" * 60)
        print(f"合并最近{num_files}个PCD文件")
        print("=" * 60)
    else:
        # 默认合并所有文件
        num_files = 999999  # 大数字,表示全部
        output = "/home/jgc/project_slam/merged_all.pcd"
        print("=" * 60)
        print("合并所有PCD文件为一张完整地图")
        print("=" * 60)

    merge_recent_pcd(pcd_dir, output, num_files=num_files)
