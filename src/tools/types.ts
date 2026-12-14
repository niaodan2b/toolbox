import type { ComponentType } from "react";

import type { FileKind } from "@/lib/media";

export interface ToolIconProps {
  className?: string;
}

/** 首页拖入文件并选择工具后，由框架注入给工具组件的属性。 */
export interface ToolComponentProps {
  /** 需要工具加载的本地文件路径；工具加载后调用 onIncomingFileConsumed。 */
  incomingFile?: string | null;
  /** 工具已接收该文件，清除待带入状态。 */
  onIncomingFileConsumed?: () => void;
}

/** 首页选好工具后待带入的文件。 */
export interface IncomingFile {
  /** 目标工具 id */
  toolId: string;
  /** 本地文件路径 */
  path: string;
}

export interface ToolModule {
  /** 唯一 id，用于 hash 路由 */
  id: string;
  /** 工具显示名 */
  name: string;
  /** 简短描述 */
  description?: string;
  /** 分组（如：编解码、文本、网络） */
  category?: string;
  /** 侧边栏图标 */
  icon?: ComponentType<ToolIconProps>;
  /** 工具主 UI 组件 */
  component: ComponentType<ToolComponentProps>;
  /** 侧边栏搜索关键词 */
  keywords?: string[];
  /** 首页可接受的文件类型；未声明则首页不展示该工具 */
  accepts?: FileKind[];
}
