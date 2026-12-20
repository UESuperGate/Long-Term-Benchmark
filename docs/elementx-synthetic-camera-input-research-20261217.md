# Element X 相机合成输入只读核对

状态：没有启动相机、没有采集物理环境、没有修改模拟器或 AVD，也没有执行模拟器命令或设备命令。

华为官方当前文档明确：虚拟相机从 **26.0.0** 开始提供，可在扩展面板上传图片，图片会裁剪为 720p；应用预览及拍照会使用上传的图片。工具栏文档也列出了对应面板。[模拟器更多功能](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-more-features/)、[工具栏](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/ide-emulator-toolbar/)。

这些页面直接读取时要求 JavaScript，本次详细信息来自官方页面的搜索索引内容；没有把其他版本的能力当作当前安装版已验证能力。

本机只读记录为 [`owned-emulator-camera-input-readonly-v1/report.json`](../audits/elementx_modern_20261216/owned-emulator-camera-input-readonly-v1/report.json)：

- `Emulator.exe` SHA-256：`b219d44915569fca8d072fcb087f98935332c922eed4a69dc736ba2f2710fe70`。
- 二进制中发现 `6.1.0.29`、`6.1.0.410`、`6.1.1.200` 字样；这不能代替产品 About/正式版本身份核验。
- 二进制有 `virtualscene` 字样；这不能证明存在受支持的相机输入开关。
- 已只读核对的 `emulator.json`、AVD `config.ini`、`hardware-qemu.ini`、`huawei-settings.cfg` 没有明确 camera/virtualscene 配置项。只记录摘要，不归档完整用户配置或读取 RAM/用户数据镜像。
- `installedProductVersionVerified=false`、`isolatedCameraInputConfirmedOnInstalledRuntime=false`、`cameraOpened=false`、`physicalEnvironmentCaptured=false`。

补充只读记录 [`owned-emulator-camera-manifest-readonly-v2/report.json`](../audits/elementx_modern_20261216/owned-emulator-camera-manifest-readonly-v2/report.json) 找到同一安装目录的 `sdk-pkg.json`：包声明版本为 **6.1.1.200 / Release**，manifest SHA-256 为 `431ccbbad22985165229e89d1f6be14fefd2b17a1729250fcdb53aaeaedf5406`。现在可以确认安装包元数据版本；v1 的二进制字符串调查保留原结论，不把安装元数据当作运行中进程版本或26.0.0功能适用性证明。

仅额外读取了总计约149KB的官方Qt翻译文件。其相机字符串包括 `WidgetCamera`、`Dummy camera`、`Back camera`、`Front camera` 及物理相机权限说明；这些是静态界面文案，不证明当前实际设备列表、默认来源、Dummy输入内容或图片上传能力。`cameraImageUploadCapabilityVerified=false`，不能因发现Dummy文案就打开应用相机。未运行模拟器、未执行设备命令、未改配置或读取用户镜像。

下一步只在明确空闲窗口核实安装版是否具备该官方入口。若不具备，需先规划隔离的新工具版本与原 AVD 保留/恢复，再决定后续执行，不能靠猜测参数启动相机或替换共享运行时。任何实际输入只能来自人工合成的测试 QR，先确认上传输入生效，再允许应用打开相机；不允许回退到环境摄像头。

本记录不增加相机设备通过、34 例任务或完整客户端通过。成员/权限候选继续独立推进。
