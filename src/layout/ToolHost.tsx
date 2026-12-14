import { findTool } from "@/tools/registry";
import type { IncomingFile } from "@/tools/types";

import { HomeDropZone } from "./HomeDropZone";

interface ToolHostProps {
  activeId: string | undefined;
  /** 首页选好工具后待带入的文件 */
  incoming: IncomingFile | null;
  /** 首页选定工具，把文件带入 */
  onPickFile: (toolId: string, path: string) => void;
  /** 工具已接收带入文件 */
  onIncomingFileConsumed: () => void;
}

export function ToolHost({
  activeId,
  incoming,
  onPickFile,
  onIncomingFileConsumed,
}: ToolHostProps) {
  const tool = findTool(activeId);

  if (!tool) {
    return <HomeDropZone onPick={onPickFile} />;
  }

  const Component = tool.component;
  const incomingFile =
    incoming && incoming.toolId === activeId ? incoming.path : null;

  return (
    <div className="flex h-full flex-col overflow-hidden">
      <Component
        incomingFile={incomingFile}
        onIncomingFileConsumed={onIncomingFileConsumed}
      />
    </div>
  );
}
