import { Scissors } from "lucide-react";
import type { ToolModule } from "../types";
import { VideoSplitterPanel } from "./VideoSplitterPanel";

const videoSplitterTool: ToolModule = {
  id: "video-splitter",
  name: "切片",
  description: "预览视频或音频并标记切割点，按时间点分割导出多个片段",
  category: "媒体",
  icon: Scissors,
  component: VideoSplitterPanel,
  keywords: ["video", "视频", "音频", "audio", "mp3", "wav", "分割", "split", "ffmpeg", "标记", "切割"],
  accepts: ["video", "audio"],
};

export default videoSplitterTool;
