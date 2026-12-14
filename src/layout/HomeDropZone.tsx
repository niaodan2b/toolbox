import { useCallback, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { Film, Music, Upload } from "lucide-react";
import { isTauri } from "@tauri-apps/api/core";
import { getCurrentWebview } from "@tauri-apps/api/webview";
import { open } from "@tauri-apps/plugin-dialog";

import { Button } from "@/components/ui/button";
import {
  getFileName,
  getMediaKind,
  MEDIA_EXTENSIONS,
  type FileKind,
} from "@/lib/media";
import { cn } from "@/lib/utils";
import { tools } from "@/tools/registry";

interface HomeDropZoneProps {
  /** 用户选好工具后，把文件带入该工具 */
  onPick: (toolId: string, path: string) => void;
}

interface StagedFile {
  path: string;
  kind: FileKind;
}

/** 首页：大面积文件接收框，按文件类型列出可用的工具。 */
export function HomeDropZone({ onPick }: HomeDropZoneProps) {
  const [staged, setStaged] = useState<StagedFile | null>(null);
  const [isDragOver, setIsDragOver] = useState(false);
  const zoneRef = useRef<HTMLDivElement>(null);
  const tauriEnv = isTauri();

  const stage = useCallback((path: string) => {
    const kind = getMediaKind(path);
    if (!kind) {
      toast.error("目前只支持视频或音频文件");
      return;
    }
    setStaged({ path, kind });
  }, []);

  const handleSelectFile = useCallback(async () => {
    if (!tauriEnv) return;

    const selected = await open({
      multiple: false,
      directory: false,
      filters: [
        {
          name: "媒体文件",
          extensions: MEDIA_EXTENSIONS,
        },
      ],
    });

    if (!selected || Array.isArray(selected)) return;

    stage(selected);
  }, [stage, tauriEnv]);

  useEffect(() => {
    if (!tauriEnv) return;

    let unlisten: (() => void) | undefined;
    let cancelled = false;

    const isPointInZone = (x: number, y: number) => {
      const rect = zoneRef.current?.getBoundingClientRect();
      if (!rect) return false;
      return x >= rect.left && x <= rect.right && y >= rect.top && y <= rect.bottom;
    };

    void getCurrentWebview()
      .onDragDropEvent((event) => {
        const payload = event.payload;

        if (payload.type === "over") {
          setIsDragOver(isPointInZone(payload.position.x, payload.position.y));
          return;
        }

        setIsDragOver(false);

        if (payload.type !== "drop") return;
        if (!isPointInZone(payload.position.x, payload.position.y)) return;

        if (payload.paths.length > 1) {
          toast.error("一次只能接收一个文件");
          return;
        }

        const path = payload.paths[0];
        if (path) stage(path);
      })
      .then((fn) => {
        if (cancelled) fn();
        else unlisten = fn;
      });

    return () => {
      cancelled = true;
      unlisten?.();
      setIsDragOver(false);
    };
  }, [stage, tauriEnv]);

  const candidates = staged
    ? tools.filter((tool) => tool.accepts?.includes(staged.kind))
    : [];

  return (
    <div
      className="flex h-full flex-col p-4 md:p-6"
      style={{ paddingBottom: "calc(1rem + env(safe-area-inset-bottom))" }}
    >
      <div
        ref={zoneRef}
        className={cn(
          "relative flex min-h-0 flex-1 flex-col rounded-xl border-2 border-dashed transition-colors",
          isDragOver && "border-primary bg-primary/5",
        )}
      >
        {isDragOver && (
          <div className="bg-primary/10 pointer-events-none absolute inset-0 z-10 flex items-center justify-center rounded-xl">
            <span className="text-primary text-sm font-medium">释放以接收文件</span>
          </div>
        )}

        {staged ? (
          <div className="flex flex-1 flex-col items-center justify-center gap-5 p-6">
            <div className="flex max-w-full min-w-0 items-center gap-2 text-sm">
              {staged.kind === "video" ? (
                <Film className="size-4 shrink-0" />
              ) : (
                <Music className="size-4 shrink-0" />
              )}
              <span className="truncate" title={staged.path}>
                {getFileName(staged.path)}
              </span>
              <span className="bg-secondary text-secondary-foreground shrink-0 rounded px-1.5 py-0.5 text-xs">
                {staged.kind === "video" ? "视频" : "音频"}
              </span>
            </div>

            <div className="flex flex-wrap items-center justify-center gap-2">
              {candidates.map((tool) => {
                const Icon = tool.icon;
                return (
                  <Button
                    key={tool.id}
                    variant="outline"
                    onClick={() => onPick(tool.id, staged.path)}
                  >
                    {Icon ? <Icon /> : null}
                    {tool.name}
                  </Button>
                );
              })}
            </div>

            <Button
              size="sm"
              variant="ghost"
              onClick={handleSelectFile}
              disabled={!tauriEnv}
            >
              换一个文件
            </Button>
          </div>
        ) : (
          <button
            type="button"
            onClick={handleSelectFile}
            disabled={!tauriEnv}
            className="flex flex-1 flex-col items-center justify-center gap-3 p-6 text-center disabled:cursor-default"
          >
            <Upload className="text-muted-foreground/60 size-12" />
            <span className="text-muted-foreground text-sm">
              拖入视频或音频文件
            </span>
            <span className="text-muted-foreground/70 text-xs">或点击选择</span>
          </button>
        )}
      </div>

      {!tauriEnv && (
        <p className="text-muted-foreground mt-3 text-center text-xs">
          此功能依赖桌面端能力，请在 Tauri 应用中运行。
        </p>
      )}
    </div>
  );
}
