## 项目结构

```text
entry/  # HAP
└── src/
    └── main/
        ├── ets/
        │   ├── launch/
        │   ├── accounts/
        │   ├── sites/
        │   ├── siteSettings/
        │   ├── posts/
        │   ├── pages/
        │   ├── editor/
        │   ├── media/
        │   ├── comments/
        │   ├── reader/
        │   ├── notifications/
        │   ├── statistics/
        │   ├── people/
        │   ├── themes/
        │   ├── plugins/
        │   ├── sharing/
        │   ├── promotion/
        │   ├── activityHistory/
        │   ├── reminders/
        │   ├── support/
        │   ├── connectivity/
        │   └── persistence/
        └── resources/
```

## 模块语义

| 模块路径 | 模块功能 |
|---|---|
| entry/src/main/ets/launch | 应用启动或外部链接触发后恢复会话与站点状态，选择可用入口并展示相应内容。 |
| entry/src/main/ets/accounts | 登录、授权或退出操作触发账户凭据管理，更新会话并展示认证结果。 |
| entry/src/main/ets/sites | 用户选择、创建或管理站点时加载站点信息，处理站点操作并呈现最新站点状态。 |
| entry/src/main/ets/siteSettings | 用户调整站点域名、时间、隐私等设置时读取和保存远端配置，反馈保存结果。 |
| entry/src/main/ets/posts | 用户浏览、创建、编辑、发布或删除文章时协调草稿与远端发布，呈现文章状态。 |
| entry/src/main/ets/pages | 用户管理静态页面时读取、编辑和发布页面，呈现页面列表及发布结果。 |
| entry/src/main/ets/editor | 用户编辑正文或区块内容时管理编辑状态与媒体引用，保存可恢复草稿并反馈变更。 |
| entry/src/main/ets/media | 用户选择、拍摄、上传或管理媒体时处理本地文件与远端媒体记录，呈现上传和浏览结果。 |
| entry/src/main/ets/comments | 用户查看、回复或审核评论时同步讨论状态，呈现评论及审核结果。 |
| entry/src/main/ets/reader | 用户浏览订阅内容、搜索或参与讨论时请求阅读流并更新关注状态，呈现文章和互动结果。 |
| entry/src/main/ets/notifications | 推送到达、定时提醒或用户查看通知时处理通知状态，呈现未读消息及操作结果。 |
| entry/src/main/ets/statistics | 用户查看站点数据或桌面统计入口触发时加载分析数据，呈现访问量与互动指标。 |
| entry/src/main/ets/people | 用户管理关注者、订阅者或站点成员时同步人员信息，呈现人员及角色状态。 |
| entry/src/main/ets/themes | 用户浏览和切换主题时加载主题信息并提交变更，呈现预览与启用状态。 |
| entry/src/main/ets/plugins | 用户查看或管理扩展功能时查询插件状态并执行安装或配置，呈现处理结果。 |
| entry/src/main/ets/sharing | 用户连接社交渠道或分享内容时管理连接状态与分享请求，呈现发布结果。 |
| entry/src/main/ets/promotion | 用户创建或查看推广活动时加载活动资料、提交配置并呈现活动状态。 |
| entry/src/main/ets/activityHistory | 用户查看站点活动或恢复记录时加载时间线与备份状态，呈现历史变化。 |
| entry/src/main/ets/reminders | 用户设定写作提醒或待发布提醒时保存计划，触发时产生相应通知。 |
| entry/src/main/ets/support | 用户打开帮助、诊断或日志时加载支持资料并收集诊断信息，呈现支持内容。 |
| entry/src/main/ets/connectivity | 业务请求或后台同步触发时处理网络认证、请求调度和错误恢复，向调用能力交付结果。 |
| entry/src/main/ets/persistence | 站点、文章及偏好数据读写触发时维护本地数据库与键值状态，向调用能力返回一致的数据。 |
