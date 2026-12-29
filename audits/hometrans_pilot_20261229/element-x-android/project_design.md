## 项目结构

```text
entry/  # HAP
└── src/
    └── main/
        ├── ets/
        │   ├── entryability/
        │   ├── pages/
        │   ├── components/
        │   ├── viewmodel/
        │   ├── identity/
        │   ├── trust/
        │   ├── synchronization/
        │   ├── directory/
        │   ├── membership/
        │   ├── conversation/
        │   ├── attachments/
        │   ├── calling/
        │   ├── delivery/
        │   ├── storage/
        │   ├── settings/
        │   └── diagnostics/
        └── resources/
```

## 模块语义

| 模块路径 | 模块功能 |
|---|---|
| entry/src/main/ets/entryability | 启动或返回应用时初始化依赖与窗口，解析快捷方式、分享请求、通知和深层链接，检查账户状态后恢复目标房间或进入登录流程。 |
| entry/src/main/ets/pages | 根据导航栈呈现登录、验证、会话列表、聊天和设置页面，订阅视图模型并显示加载结果、空列表和可重试的错误。 |
| entry/src/main/ets/components | 在房间、邀请和消息页面呈现头像、时间线条目、消息编辑器和权限提示，将用户操作交给所在页面。 |
| entry/src/main/ets/viewmodel | 将页面操作转换为账户、房间和消息请求，通过可观察状态同步列表、编辑内容和发送进度，页面离开时释放订阅。 |
| entry/src/main/ets/identity | 用户选择服务器后执行密码、二维码或浏览器授权登录，检查回调并关联设备，支持旧账户迁移、多账户切换、注销与停用。 |
| entry/src/main/ets/trust | 新设备登录或恢复会话时执行身份验证、密钥备份与恢复，按配置启用口令及生物识别锁，超过重试上限后退出账户。 |
| entry/src/main/ets/synchronization | 会话生效后连接 Matrix 服务，按账户同步房间状态、消息与回执，监测网络变化并在重连时恢复同步，退出后停止任务。 |
| entry/src/main/ets/directory | 打开首页时整合会话、空间、文件夹与未读计数，按搜索条件筛选房间和用户，支持创建会话、解析别名、申请加入和处理邀请。 |
| entry/src/main/ets/membership | 进入房间详情后读取成员和权限，按角色处理邀请、入群审批、成员管理、资料编辑、举报与退出，更新成员列表和可用操作。 |
| entry/src/main/ets/conversation | 进入会话时加载时间线，处理加密消息的收发、回复、编辑、转发、投票、表情和撤回，按用户偏好发送已读及输入状态，保留失败消息供重试。 |
| entry/src/main/ets/attachments | 用户选择文件、语音或位置时请求相应权限，执行内容检查、压缩、上传与预览，控制播放、下载、对外分享及实时位置到期停止。 |
| entry/src/main/ets/calling | 用户发起或接听房间通话时检查麦克风和相机权限，建立音视频连接，持续通话期间维护后台任务并在结束时释放资源。 |
| entry/src/main/ets/delivery | 按当前发行配置选择单一推送通道并注册设备，接收事件后按会话和事件去重、调度补取与重试，显示消息或来电通知并处理点击和快速回复。 |
| entry/src/main/ets/storage | 账户创建或切换时隔离会话数据与缓存，通过加密存储保护凭据和密钥，维护推送历史及待处理队列，按备份策略排除敏感文件并支持清理缓存。 |
| entry/src/main/ets/settings | 保存主题、隐私、媒体预览、提示音和开发选项，按应用或账户范围恢复偏好并刷新界面，展示公告、许可证及账户资料。 |
| entry/src/main/ets/diagnostics | 按用户授权和构建配置收集使用统计、崩溃与同步错误，安排后台提交，提供推送诊断和问题报告，拒绝授权后停止统计。 |
