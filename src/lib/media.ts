/**
 * 媒体文件类型判定。
 *
 * 首页投放框与各媒体工具共用这份扩展名清单，避免多处维护后漂移。
 */

export type FileKind = "video" | "audio";

export const VIDEO_EXTENSIONS = [
  "mp4",
  "mkv",
  "webm",
  "avi",
  "mov",
  "flv",
  "wmv",
  "m4v",
];

export const AUDIO_EXTENSIONS = ["mp3", "wav"];

export const MEDIA_EXTENSIONS = [...VIDEO_EXTENSIONS, ...AUDIO_EXTENSIONS];

/** 取路径中的文件名，兼容 `/` 与 `\` 分隔符。 */
export function getFileName(path: string): string {
  const index = Math.max(path.lastIndexOf("/"), path.lastIndexOf("\\"));
  return index >= 0 ? path.slice(index + 1) : path;
}

export function getMediaKind(path: string): FileKind | null {
  const name = getFileName(path).toLowerCase();
  const dotIndex = name.lastIndexOf(".");
  if (dotIndex <= 0) return null;

  const ext = name.slice(dotIndex + 1);
  if (VIDEO_EXTENSIONS.includes(ext)) return "video";
  if (AUDIO_EXTENSIONS.includes(ext)) return "audio";
  return null;
}

export function isVideoFile(path: string): boolean {
  return getMediaKind(path) === "video";
}
