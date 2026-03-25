# ContextDock

ContextDock 是一个用 SwiftUI + SwiftData 构建的 macOS 上下文切换助手。  
目标是帮助开发者在多项目切换时更快回到可执行状态。

## 核心功能（MVP）

- 工作区管理：按任务/项目组织 App、文件、链接、终端命令。
- 一键抓取：抓取前台上下文（App + 浏览器当前页面 URL）或运行中 App 到当前工作区。
- 快速切换：菜单栏与主窗口都可直接切换并按顺序启动资源。
- Context Capsule：切换前 10 秒记录下一步/阻塞点，恢复时直接看到。
- 权限可选增强：默认不需要敏感权限；开启辅助功能权限后可恢复窗口位置。
- 设置能力：开机启动、切换节流（ms）、JSON 导出。

## 运行

```bash
swift run ContextDock
```

如果在受限环境（例如沙箱）中，需要加：

```bash
swift run --disable-sandbox ContextDock
```

## 测试

```bash
swift test
```

## 关键目录

- `Sources/ContextDock/App`: 应用入口
- `Sources/ContextDock/Models`: SwiftData 模型与核心类型
- `Sources/ContextDock/Services`: 协议与服务实现（仓储、启动、快照、权限、导出）
- `Sources/ContextDock/Store`: 状态管理与业务编排
- `Sources/ContextDock/Views`: 主窗口、菜单栏、设置页、胶囊弹层
- `Tests`: 单元测试与流程测试
