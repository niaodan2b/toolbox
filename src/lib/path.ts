/**
 * 从文件路径中取出所在目录。
 *
 * 支持 Windows（`C:\dir\file.mp4`）、UNC（`\\server\share\file.mp4`）
 * 与 POSIX（`/dir/file.mp4`）路径。路径只有文件名、不含目录部分时返回 null。
 */
export function dirname(path: string): string | null {
  const normalized = path.replace(/[/\\]+$/, "");
  if (!normalized) return null;

  const separatorIndex = Math.max(
    normalized.lastIndexOf("/"),
    normalized.lastIndexOf("\\"),
  );
  if (separatorIndex < 0) return null;

  const parent = normalized.slice(0, separatorIndex);
  if (!parent) return "/";
  // Windows 盘符根目录：C:\file.mp4 → C:\
  if (/^[A-Za-z]:$/.test(parent)) return `${parent}\\`;
  return parent;
}
