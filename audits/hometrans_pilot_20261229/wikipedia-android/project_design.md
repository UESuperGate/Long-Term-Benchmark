## 项目结构

```text
entry/  # HAP
└── src/
    └── main/
        ├── ets/
        │   ├── launch/
        │   ├── discovery/
        │   ├── lookup/
        │   ├── reader/
        │   ├── media/
        │   ├── collection/
        │   ├── activity/
        │   ├── games/
        │   ├── contributions/
        │   ├── community/
        │   ├── identity/
        │   ├── alerts/
        │   ├── configuration/
        │   ├── support/
        │   ├── storage/
        │   └── telemetry/
        └── resources/
```

## 模块语义

| 模块路径 | 模块功能 |
|---|---|
| entry/src/main/ets/launch | 首次启动时引导选择语言和兴趣，后续启动时恢复上次入口。解析外部链接、搜索请求及分享文本，按目标切换主导航或打开条目。 |
| entry/src/main/ets/discovery | 打开首页或刷新时按兴趣、语言、日期及隐藏设置（未设置时隐藏卡片与模块集合均为空）获取推荐、新闻、热门文章和历史上的今天。支持定制卡片、打开随机条目和按地点筛选附近内容。 |
| entry/src/main/ets/lookup | 输入关键字后联想条目并按语言搜索全文，展示摘要和图片，记录最近查询，选择结果后进入对应条目。 |
| entry/src/main/ets/reader | 从搜索、推荐或链接进入时加载指定语言和版本的条目，在标签页中维护阅读位置与返回历史。支持目录、页内搜索、脚注、语言切换、文本分享、朗读和版式调整。 |
| entry/src/main/ets/media | 点击条目图片或媒体链接后展示图库、分类、文件详情与授权信息，支持播放、下载和分享，关闭后回到原阅读位置。 |
| entry/src/main/ets/collection | 用户收藏或导入条目时管理阅读清单及推荐来源，按设置后台同步并保存离线内容，展示下载状态，允许重试、删除和导出。 |
| entry/src/main/ets/activity | 阅读和搜索后按时间整理历史记录，支持筛选与清除。按阅读活动生成挑战进度、桌面卡片和年度回顾，允许自定义活动页。 |
| entry/src/main/ets/games | 进入游戏中心时加载当天历史事件，按答题顺序计算结果，展示并持久化每日成绩，根据偏好发送提醒。 |
| entry/src/main/ets/contributions | 从条目或推荐任务进入时编辑章节、描述、图片说明及标签，支持插入模板与媒体、预览、填写摘要、校验令牌并提交，反馈保存或冲突结果。 |
| entry/src/main/ets/community | 查看修订、用户贡献、最近更改或监视列表时按条件筛选差异，处理巡查操作。打开讨论后加载话题和归档，支持新建话题、引用模板、回复及更新已读状态。 |
| entry/src/main/ets/identity | 登录、注册、重置密码或退出时验证凭据并更新会话，处理二次校验，向需要授权的操作提供账户身份。 |
| entry/src/main/ets/alerts | 收到推送或触发定时任务时按当前发行渠道选用可用的通知来源，去重入库并按偏好提醒。支持筛选、标记已读和定位相关条目或讨论。 |
| entry/src/main/ets/configuration | 用户调整主题、字体、语言、阅读工具栏、首页及隐私选项后持久化并刷新相关视图。提供关于、许可信息和按版本开放的开发设置。 |
| entry/src/main/ets/support | 满足捐赠提示条件时展示募捐信息，用户选择支持后按渠道可用性进入对应支付流程，记录确认或取消状态。 |
| entry/src/main/ets/storage | 业务请求到达时访问百科、共享资源与模型服务，根据网络状态选择缓存或远程内容。通过关系型存储和偏好存储维护记录、配置及离线索引，向调用方返回数据或错误。 |
| entry/src/main/ets/telemetry | 交互或会话变化时按隐私授权、实验配置及采样条件记录事件，网络恢复后发送符合条件的队列数据。 |
