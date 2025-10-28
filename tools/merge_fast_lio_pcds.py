#!/usr/bin/env python3
"""
Merge FAST-LIO PCD files into single dense map with voxel downsampling

Usage:
    python3 merge_fast_lio_pcds.py --input /path/to/PCD --output map.pcd --voxel-size 0.1
"""

import open3d as o3d
import glob
import argparse
import sys
from pathlib import Path

def merge_pcds(input_dir, output_file, voxel_size=0.1, max_files=None):
    """
    Merge multiple FAST-LIO PCD files into single dense map

    Args:
        input_dir: Directory containing scans_*.pcd files
        output_file: Output PCD filename
        voxel_size: Voxel grid size for downsampling (meters)
        max_files: Optional limit on number of files to merge
    """

    # Find PCD files
    pcd_files = sorted(glob.glob(f"{input_dir}/scans_*.pcd"))

    if not pcd_files:
        print(f"❌ No PCD files found in {input_dir}")
        sys.exit(1)

    if max_files:
        pcd_files = pcd_files[:max_files]

    print(f"🔍 Found {len(pcd_files)} PCD files")
    print(f"📊 Voxel size: {voxel_size}m")
    print(f"📁 Output: {output_file}\n")

    # Merge point clouds
    pcd_combined = o3d.geometry.PointCloud()

    for i, file in enumerate(pcd_files):
        try:
            pcd = o3d.io.read_point_cloud(file)
            pcd_combined += pcd

            # Progress update every 100 files
            if (i + 1) % 100 == 0:
                points_count = len(pcd_combined.points)
                print(f"  ✓ Processed {i+1}/{len(pcd_files)} files, "
                      f"total points: {points_count:,}")

                # Intermediate downsample to prevent memory overflow
                if points_count > 50_000_000:
                    pcd_combined = pcd_combined.voxel_down_sample(voxel_size)
                    new_count = len(pcd_combined.points)
                    print(f"    ⚡ Intermediate downsample: {points_count:,} → {new_count:,} points")

        except Exception as e:
            print(f"  ⚠️  Error loading {Path(file).name}: {e}")

    total_before = len(pcd_combined.points)
    print(f"\n📈 Total points before final downsample: {total_before:,}")

    # Final voxel downsampling
    print(f"⚡ Applying voxel downsampling (voxel_size={voxel_size}m)...")
    pcd_final = pcd_combined.voxel_down_sample(voxel_size)
    total_after = len(pcd_final.points)

    reduction = (1 - total_after / total_before) * 100 if total_before > 0 else 0
    print(f"📉 Points after downsample: {total_after:,} ({reduction:.1f}% reduction)")

    # Save merged map
    print(f"\n💾 Saving to {output_file}...")
    o3d.io.write_point_cloud(output_file, pcd_final, write_ascii=False)

    # File size
    file_size_mb = Path(output_file).stat().st_size / (1024 * 1024)
    print(f"✅ Saved: {output_file} ({file_size_mb:.1f} MB)")
    print(f"✅ Final point count: {total_after:,} points")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Merge FAST-LIO PCD files into dense map",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  # Merge all files with 0.1m voxel size
  python3 merge_fast_lio_pcds.py --input ~/catkin_ws/src/FAST_LIO/PCD --output final_map.pcd

  # Merge first 100 files for testing
  python3 merge_fast_lio_pcds.py --max-files 100 --output test_map.pcd

  # Ultra-dense map (0.05m voxels)
  python3 merge_fast_lio_pcds.py --voxel-size 0.05 --output ultra_dense_map.pcd
        """
    )

    parser.add_argument("--input",
                       default="/home/jgc/catkin_ws/src/FAST_LIO/PCD",
                       help="Input directory containing scans_*.pcd files")

    parser.add_argument("--output",
                       default="merged_dense_map.pcd",
                       help="Output PCD filename")

    parser.add_argument("--voxel-size",
                       type=float,
                       default=0.1,
                       help="Voxel grid size for downsampling (meters, default: 0.1)")

    parser.add_argument("--max-files",
                       type=int,
                       default=None,
                       help="Limit number of files to merge (for testing)")

    args = parser.parse_args()

    # Validate voxel size
    if args.voxel_size <= 0:
        print("❌ Error: voxel-size must be positive")
        sys.exit(1)

    # Check Open3D availability
    try:
        o3d_version = o3d.__version__
        print(f"ℹ️  Open3D version: {o3d_version}\n")
    except Exception as e:
        print("❌ Error: Open3D not installed")
        print("   Install with: pip3 install open3d")
        sys.exit(1)

    merge_pcds(args.input, args.output, args.voxel_size, args.max_files)
