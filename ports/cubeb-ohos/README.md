# RingRTC 2.50.3 的 OHAudio 适配

针对其固定 cubeb-sys 0.22.0 中的 libcubeb，新增独立 OHOS 后端；不替换依赖版本，不编译 Android OpenSL 后端。

迁移进行中，尚未通过设备或通话验收。优先覆盖 RingRTC 使用的独立输入/输出、48 kHz 单声道 S16、真实设备枚举和变更通知、启停/错误/排空、位置和音量。设备路由、双工重采样、蓝牙、会话焦点及中断仍须逐项完成原生回归。任何未支持请求应返回错误，不能降为虚假成功或模拟音频。


2026-12-10: the backend now builds in pinned cubeb-sys/RingRTC. A real OHOS application (`audits/native_dependency_migration_20261210/ringrtc-app-v1`) passed three factory/device enumeration/destruction cycles. Shell-process device service access failed and is retained separately. Playback/capture and route/lifecycle integration remain pending; this is not full audio or Signal parity.


Host capture diagnosis v1 retained empty Emulator `express_mic` device names. v2 confirmed the host dshow mic opens via Emulator FFmpeg, then `scripts/fix_emulator_host_mic.py` injects that real device URL into the running Emulator (placeholder get-mic-name + IAT rewrite). With that host path fixed, authorized `ringrtc-app-capture-v3c` passes continuous OHAudio/cubeb capture callbacks (`callbacks=26`, mute/unmute/stop/restart) without sim/file audio. Cubeb OHAudio itself did not need a logic change for `-62980096`; the guest capturer was starving. This is still not end-to-end Signal calling.
