import { useCallback, useEffect, useState } from "react";
import { Download, Home, Menu, Wrench, X } from "lucide-react";
import type { Update } from "@tauri-apps/plugin-updater";

import { useActiveTool } from "@/hooks/useActiveTool";
import { Sidebar } from "@/layout/Sidebar";
import { ToolHost } from "@/layout/ToolHost";
import { Toaster } from "@/components/ui/sonner";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { Progress } from "@/components/ui/progress";
import { findTool } from "@/tools/registry";
import type { IncomingFile } from "@/tools/types";
import { cn } from "@/lib/utils";
import {
  checkAppUpdate,
  getAppVersion,
  installAppUpdate,
  isTauri,
  updateProgressLabel,
  updateProgressValue,
  type UpdateProgress,
} from "@/lib/updater";

function App() {
  const { activeId, setActive, goHome } = useActiveTool();
  const [drawerOpen, setDrawerOpen] = useState(false);
  const activeTool = findTool(activeId);
  const [incoming, setIncoming] = useState<IncomingFile | null>(null);
  const [pendingUpdate, setPendingUpdate] = useState<Update | null>(null);
  const [updating, setUpdating] = useState(false);
  const [updateProgress, setUpdateProgress] = useState<UpdateProgress | null>(null);
  const [appVersion, setAppVersion] = useState("");
  const [checkingUpdate, setCheckingUpdate] = useState(isTauri);

  const closeDrawer = () => setDrawerOpen(false);

  /** 从首页带入文件并打开对应工具 */
  const handlePickFile = useCallback(
    (toolId: string, path: string) => {
      setIncoming({ toolId, path });
      setActive(toolId);
    },
    [setActive],
  );

  const handleIncomingFileConsumed = useCallback(() => setIncoming(null), []);

  /** 侧边栏直接选工具：丢弃首页还没带入的文件 */
  const handleSelectTool = useCallback(
    (id: string) => {
      setIncoming(null);
      setActive(id);
    },
    [setActive],
  );

  const handleGoHome = useCallback(() => {
    setIncoming(null);
    goHome();
  }, [goHome]);

  useEffect(() => {
    let cancelled = false;
    void (async () => {
      const version = await getAppVersion();
      if (!cancelled) setAppVersion(version);
      try {
        const update = await checkAppUpdate();
        if (!cancelled && update) setPendingUpdate(update);
      } finally {
        if (!cancelled) setCheckingUpdate(false);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  const handleInstallUpdate = async () => {
    if (!pendingUpdate) return;
    setUpdating(true);
    setUpdateProgress({ downloaded: 0, status: "downloading" });
    try {
      await installAppUpdate(pendingUpdate, setUpdateProgress);
    } catch {
      setUpdating(false);
      setUpdateProgress(null);
    }
  };

  return (
    <div className="flex h-screen w-screen flex-col overflow-hidden md:flex-row">
      {/* 移动端顶栏 */}
      <header
        className="bg-background flex shrink-0 items-center gap-2 border-b px-3 md:hidden"
        style={{
          paddingTop: "env(safe-area-inset-top)",
          paddingLeft: "max(0.75rem, env(safe-area-inset-left))",
          paddingRight: "max(0.75rem, env(safe-area-inset-right))",
          height: "calc(3.5rem + env(safe-area-inset-top))",
        }}
      >
        <button
          type="button"
          onClick={() => setDrawerOpen(true)}
          aria-label="打开菜单"
          className="hover:bg-accent inline-flex size-9 items-center justify-center rounded-md"
        >
          <Menu className="size-5" />
        </button>
        <Wrench className="size-5" />
        <span className="truncate text-base font-semibold">
          {activeTool?.name ?? "工具箱"}
        </span>
        {activeTool ? (
          <button
            type="button"
            onClick={handleGoHome}
            aria-label="返回首页"
            title="返回首页"
            className="hover:bg-accent ml-auto inline-flex size-9 shrink-0 items-center justify-center rounded-md"
          >
            <Home className="size-5" />
          </button>
        ) : null}
      </header>

      {/* 遵居侧边栏（桌面）与抽屉（移动） */}
      <Sidebar
        activeId={activeId}
        onSelect={handleSelectTool}
        onAfterSelect={closeDrawer}
        onHome={handleGoHome}
        appVersion={appVersion}
        checkingUpdate={checkingUpdate}
        style={{
          paddingTop: "env(safe-area-inset-top)",
          paddingBottom: "env(safe-area-inset-bottom)",
          paddingLeft: "env(safe-area-inset-left)",
        }}
        className={cn(
          "fixed inset-y-0 left-0 z-50 w-72 max-w-[85vw] transform shadow-xl transition-transform duration-200",
          drawerOpen ? "translate-x-0" : "-translate-x-full",
          "md:static md:z-auto md:w-64 md:max-w-none md:translate-x-0 md:shadow-none md:transition-none",
        )}
      />

      {/* 移动端遮罩 */}
      {drawerOpen && (
        <div
          className="fixed inset-0 z-40 bg-black/40 md:hidden"
          onClick={closeDrawer}
          aria-hidden
        />
      )}

      <main className="min-h-0 flex-1 overflow-hidden">
        <ToolHost
          activeId={activeId}
          incoming={incoming}
          onPickFile={handlePickFile}
          onIncomingFileConsumed={handleIncomingFileConsumed}
        />
      </main>
      <Toaster position="top-right" />

      <AlertDialog
        open={!!pendingUpdate}
        onOpenChange={(open) => {
          if (!open && !updating) {
            setPendingUpdate(null);
            setUpdateProgress(null);
          }
        }}
      >
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>{pendingUpdate?.version}</AlertDialogTitle>
          </AlertDialogHeader>
          {updating ? (
            <div className="grid gap-2">
              <Progress value={updateProgressValue(updateProgress) ?? 0} />
              <AlertDialogDescription className="tabular-nums">
                {updateProgressLabel(updateProgress ?? { downloaded: 0, status: "downloading" })}
              </AlertDialogDescription>
            </div>
          ) : null}
          <AlertDialogFooter>
            <AlertDialogCancel disabled={updating}>
              <X />
              取消
            </AlertDialogCancel>
            <AlertDialogAction
              disabled={updating}
              onClick={(e) => {
                e.preventDefault();
                void handleInstallUpdate();
              }}
            >
              <Download />
              更新
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}

export default App;
