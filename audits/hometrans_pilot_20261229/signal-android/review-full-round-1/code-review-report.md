# 完整客户端代码审查报告

## 范围与口径

- 项目：`signal-harmony-hometrans`；无 commit ID，holistic review。规范：`.hometrans/tcg-full/all-SPEC.md` 的全部 108 个场景。
- 对照：同级 `Signal-Android` v8.34.0；另核查已存在七份规范（01–03、06–09）的 74 个旧场景与当前入口集成。
- 方法：沿 `Index → ClientShell → ChatPane/PeoplePane/ServicePane → ClientStore → ClientGateway` 静态追踪，检查状态、持久化、权限、导航与异常路径；核对旧版 Round 2 报告的 70/4 历史基线。根代理负责 SDK 23 编译与测试；本代理没有运行 hvigor 或设备/服务测试。
- **口径**：PASS 表示受控本地工作区中可见的端到端代码路径成立，不声称 Signal 服务、第二设备、系统通知、真实通话媒体或硬件行为已经实测。PARTIAL 是缺少可观察的用户步骤或外部链路。UNABLE TO VERIFY 仅用于没有静态判据的场景，本轮没有这种情况。
- 当前静态结论：**99 PASS / 9 PARTIAL / 0 FAIL / 0 UNABLE TO VERIFY = 108**。旧七份规范另计 **70 PASS / 4 PARTIAL = 74**（四项为旧 ID 52、58–60 的平台 WebAuthn/依赖方差距）。

## 逐场景结论

| ID | 场景概述 | 结论 | 代码证据（相对 `entry/src/main/ets/`） | 限制 |
|---:|---|---|---|---|
| 1 | 置顶较早的甲会话，甲排在未置顶会话之前。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 2 | 选择归档并打开归档夹，甲仅出现在归档夹。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 3 | 将甲移回聊天列表，甲重新出现且历史保留。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 4 | 启用未读筛选，仅显示未读会话。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 5 | 批量标为已读，两项未读标记清除，丙保持原状。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 6 | 批量静音并重新启动，仅甲乙仍显示静音。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 7 | 确认删除，甲及其消息不再可搜索，乙保留。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 8 | 返回列表并重新启动，甲的草稿预览显示明天见。 | PASS | ChatPane.ets:269–348; Chats.ts:294–338 | 受控本地流程有实现；外部边界见下文 |
| 9 | 发送购物清单，仅自己的会话显示该条记录。 | PASS | ChatPane.ets:57–94,330–350; Chats.ts:194–226 | 受控本地流程有实现；外部边界见下文 |
| 10 | 输入联系人与群名共有的春字，两类匹配结果突出显示春字。 | PASS | ChatPane.ets:57–94,330–350; Chats.ts:194–226 | 受控本地流程有实现；外部边界见下文 |
| 11 | 点选乙的车票消息，进入乙并定位到该条消息。 | PASS | ChatPane.ets:57–94,330–350; Chats.ts:194–226 | 受控本地流程有实现；外部边界见下文 |
| 12 | 让甲的结果最后返回，仍只展示乙的结果。 | PASS | ChatPane.ets:57–94,330–350; Chats.ts:194–226 | 受控本地流程有实现；外部边界见下文 |
| 13 | 重新启动并打开列表，看不到甲的草稿、历史或搜索结果。 | PASS | ChatPane.ets:57–94,330–350; Chats.ts:194–226 | 受控本地流程有实现；外部边界见下文 |
| 14 | 连续点击发送两次，只新增一条你好。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 15 | 引用回复收到，回复展示原文及发送者。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 16 | 转发给乙，乙收到独立副本，甲无新增。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 17 | 编辑并打开编辑历史，正文更新，历史保留旧文。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 18 | 添加笑脸并打开表情详情，笑脸下列出本人且不重复。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 19 | 取消自己的回应，其他人的回应保持不变。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 20 | 发送后等待时限结束再重启，新消息消失，乙不受影响。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 21 | 查看并关闭后再次点击，无法再次打开或转发。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 22 | 安排未来发送并重启，到期前保持待发，到期后只发送一次。 | PARTIAL | ChatPane.ets:360–585; Chats.ts:228–445 | 到期执行依赖前台解锁轮询 |
| 23 | 等待预览并发送，消息附带该地址的预览。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控路径已实现；未配置的外部服务仍待验证
| 24 | 接收对方已读回执，状态从送达变为已读。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 25 | 仅为自己删除，本地正文移除且不向对方发出撤回。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 26 | 为所有人删除，会话显示撤回标记且原文不可搜索。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 27 | 接受请求，可在该会话回复。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 28 | 删除请求，请求与对应会话消失。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 29 | 屏蔽发送者，后续消息被拒绝。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 30 | 选择面条并查看结果，面条增加本人一票。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 31 | 置顶后重新进入，顶部可定位该消息。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 32 | 加星后打开收藏，收藏中可找到原消息。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 33 | 选用已安装贴纸，贴纸进入当前会话。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 34 | 发送后打开媒体浏览器，可翻页查看本会话的编辑结果。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 35 | 预览波形后发送，当前会话可播放该语音。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 36 | 让提交失败后重启，原文及编辑历史保持原状。 | PASS | ChatPane.ets:360–585; Chats.ts:228–445 | 受控本地流程有实现；外部边界见下文 |
| 37 | 创建名为读书会的群，成员包含本人及甲乙，本人为管理员。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 38 | 添加丙，丙仅在该群出现一次。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 39 | 移除丙，丙不再有该群访问权。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 40 | 授予管理员权限，甲可管理成员。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 41 | 降为普通成员，其管理权限立即失效。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 42 | 让乙通过链接申请，乙进入待审核列表，尚未入群。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 43 | 批准乙的申请，乙成为成员且申请消失。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 44 | 拒绝加入，丙不在成员列表。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 45 | 重置链接后使用旧链接，旧链接无法提交申请。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 46 | 关闭邀请链接，已分享链接失效。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 47 | 普通成员尝试发送，发送被阻止且无新消息。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 48 | 查看共享媒体网格，只显示本群可见媒体。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 49 | 确认退群，无法继续在该群发言。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 50 | 屏蔽群组，后续群消息被拦截。 | PASS | PeoplePane.ets:243–350; People.ts:231–351 | 受控本地流程有实现；外部边界见下文 |
| 51 | 保存昵称和私人备注后重启，甲显示新昵称且备注仅本地可见。 | PASS | PeoplePane.ets:210–283; People.ts:244–291 | 受控本地流程有实现；外部边界见下文 |
| 52 | 扫描相符的二维码并确认，甲显示已验证。 | PASS | PeoplePane.ets:210–283; People.ts:244–291 | 受控本地流程有实现；外部边界见下文 |
| 53 | 扫描甲的二维码，提示不匹配且乙未验证。 | PASS | PeoplePane.ets:210–283; People.ts:244–291 | 受控本地流程有实现；外部边界见下文 |
| 54 | 解除甲的屏蔽，甲从名单移除。 | PASS | PeoplePane.ets:210–283; People.ts:244–291 | 受控本地流程有实现；外部边界见下文 |
| 55 | 发送名片到乙，乙的会话显示甲的名片且无私人备注。 | PASS | PeoplePane.ets:210–283; People.ts:244–291 | 受控本地流程有实现；外部边界见下文 |
| 56 | 发布文字早安，允许的联系人可见早安。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 57 | 选择照片并发布，仅该群成员可查看照片。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控路径已实现；未配置的外部服务仍待验证
| 58 | 发布文字，乙无法查看。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 59 | 暂停后继续播放，暂停时进度不变，继续后向前推进。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 60 | 发送文字回复，回复进入与甲的会话。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 61 | 发送爱心回应，该动态记录本人的回应。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 62 | 查看浏览名单，已记录的浏览者各出现一次。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 63 | 隐藏甲的动态，默认列表不再显示甲。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 64 | 静音乙，乙的新动态不再触发提醒。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 65 | 排除甲后发布新动态，甲无权查看新动态。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 66 | 重新进入动态列表，过期动态不可查看。 | PASS | PeoplePane.ets:330–411; People.ts:368–431 | 受控本地流程有实现；外部边界见下文 |
| 67 | 保存新名称与简介后重启，两项更改保留。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控本地流程有实现；外部边界见下文 |
| 68 | 选择颜色和字符后保存，资料展示所选彩色头像。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控本地流程有实现；外部边界见下文 |
| 69 | 选择本地照片并保存，照片替代原头像。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控路径已实现；未配置的外部服务仍待验证
| 70 | 更改全局壁纸和主题色，未单独设置的会话使用新外观。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控本地流程有实现；外部边界见下文 |
| 71 | 单独更换壁纸和颜色，甲使用独立样式且乙保持全局外观。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控本地流程有实现；外部边界见下文 |
| 72 | 启用徽章展示，资料显示已有徽章。 | PASS | PeoplePane.ets:412–451; People.ts:431–470 | 受控本地流程有实现；外部边界见下文 |
| 73 | 切换到未接筛选，只显示未接记录。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 74 | 打开一条通话详情，显示对应参与者、时间和结果。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 75 | 确认删除并重新启动，仅该记录消失。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 76 | 创建需批准的通话链接，生成可分享的独立链接。 | PARTIAL | ServicePane.ets:109–222; Calls.ts:87–223 | 本地链接不可跨设备使用；服务地址未配置 |
| 77 | 分享给甲，甲会话包含该链接。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 78 | 修改会议名称，原链接显示新名称。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 79 | 批准甲，仅甲获准加入。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 80 | 拒绝乙，乙无法进入通话。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 81 | 撤销后再次打开，无法通过旧链接入会。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 82 | 在准备页切换麦克风和视频，显示当前音视频开关状态。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 83 | 收到连接成功通知，进入对应群的通话中页面。 | PARTIAL | ServicePane.ets:109–222; Calls.ts:87–223 | 通话中状态可显示，媒体/信令服务未接入 |
| 84 | 切换扬声器，镜头方向与输出选择均更新。 | PARTIAL | ServicePane.ets:109–222; Calls.ts:87–223 | 仅更新镜头/扬声器状态位，未切换真实设备 |
| 85 | 随后收到旧连接成功通知，通话仍结束且只写入一条历史。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 86 | 尝试连接，提示不可用且未进入通话中。 | PASS | ServicePane.ets:109–222; Calls.ts:87–223 | 受控本地流程有实现；外部边界见下文 |
| 87 | 查看注册身份与验证选项，仅显示当前账户信息。 | PASS | ServicePane.ets:243–267; Settings.ts:102–124 | 受控本地流程有实现；外部边界见下文 |
| 88 | 扫描有效配对码并确认，新设备加入当前账户。 | PARTIAL | ServicePane.ets:243–267; Settings.ts:102–124 | 配对记录可保存，跨设备授权握手未接入 |
| 89 | 重命名并重新启动，设备名称保留。 | PASS | ServicePane.ets:243–267; Settings.ts:102–124 | 受控本地流程有实现；外部边界见下文 |
| 90 | 确认解除关联，设备从列表移除并失去授权。 | PARTIAL | ServicePane.ets:243–267; Settings.ts:102–124 | 本地解除关联可持久化，实际设备撤权未联通 |
| 91 | 关闭移动网络自动下载，移动网络下新媒体等待手动下载。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 92 | 选择提示音并静音，甲保留所选声音且静音期内不响铃。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控路径已实现；未配置的外部服务仍待验证
| 93 | 切到后台再返回，验证前不可查看聊天。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 94 | 进入最近任务，敏感内容被遮挡。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 95 | 阅读新消息，不发送已读状态。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 96 | 在会话输入文字，不向对方显示正在输入。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 97 | 限制来自陌生人的密封发送，新策略在重启后保留。 | PARTIAL | ServicePane.ets:267–303; Settings.ts:74–149 | 本地/服务策略动作存在，陌生远端执行缺端到端证明 |
| 98 | 限制号码可见性，未授权用户无法查看号码。 | PARTIAL | ServicePane.ets:267–303; Settings.ts:74–149 | 本地公开资料投影实现，远端号码访问策略未联通 |
| 99 | 验证旧口令并更换数字口令，仅新口令可通过验证。 | PASS | ServicePane.ets:267–303; Settings.ts:74–149 | 受控本地流程有实现；外部边界见下文 |
| 100 | 输入无效地址并保存，提示错误且保留原配置。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 101 | 保存有效地址并启用，后续连接使用已保存代理。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 102 | 清理选定会话的媒体，占用减少且其他会话不变。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 103 | 立即备份并等待完成，生成压缩加密的可恢复副本。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 104 | 到达计划时间，仅执行一次并记录完成时间。 | PARTIAL | ServicePane.ets:298–326; FullClient.ts:156–201 | 备份到期仅由前台解锁轮询触发 |
| 105 | 验证并恢复，重新启动后会话与备份一致。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 106 | 尝试恢复，报告失败且当前数据不变。 | PASS | ServicePane.ets:298–326; FullClient.ts:156–201 | 受控本地流程有实现；外部边界见下文 |
| 107 | 查看交易明细，收支记录及余额仅属于当前账户。 | PASS | ServicePane.ets:326–355; Settings.ts:151–175 | 受控本地流程有实现；外部边界见下文 |
| 108 | 预览脱敏内容并确认提交，显示提交结果且不含消息正文和口令。 | PASS | ServicePane.ets:326–355; Settings.ts:151–175 | 受控本地流程有实现；外部边界见下文 |

## 关键剩余问题

1. **到期任务依赖前台**（22、104）：`pages/ClientShell.ets:146–166` 的一秒计时器仅在 ready、未锁定且前台时执行待发消息和备份。冷重启后打开工作区可补跑，但关闭/后台时无法保证到点执行；需要系统后台任务或服务端计划任务。
2. **通话服务边界**（76、83、84）：`core/Calls.ts:113–125,167–223` 有链接、准备、连接、过期信号和单条历史状态机；`platform/ClientGateway.ets:140–185` 支持 HTTPS 预留及连接确认。默认 `CLIENT_ORIGIN` 为空，`components/ServicePane.ets:197–222` 的镜头和输出按钮只修改状态，未接 RingRTC/系统媒体路由。受控本地链接不是跨设备可用的 URL。
3. **设备关联服务边界**（88、90）：`platform/ClientQr.ets:8–50` 从用户选取的 QR 图片解码内容，`components/ServicePane.ets:38–51,245–253` 解析、确认配对；`core/Settings.ts:102–124` 的设备名/删除持久化。远端设备密钥注册、被撤销设备的令牌失效和第二设备观察尚无可运行后端证明。
4. **远端隐私策略**（97、98）：`core/Settings.ts:80–81` 保存开关，`core/People.ts:217–228` 对受控本地公开资料做号码投影，`platform/ClientGateway.ets:173–185` 将策略交给配置的 HTTPS 服务。未配置服务及外部账户，无法证明陌生发件人或未授权远端查询实际受约束。

## 已复核的修复与跨场景检查

- 网页预览现在通过 `components/ChatPane.ets:29–37,196–205` 异步请求 `platform/ClientGateway.ets:116–126` 的受控/HTTPS 元数据提供者，发送时绑定已返回标题。照片故事与头像在远端路径通过 `platform/ClientGateway.ets:133–170` 分块上传并以对象 ID 提交；本地路径保留可显示的私有媒体。`pages/ClientShell.ets:179–194,241–246` 发布系统通知，`components/ServicePane.ets:281–290` 可选择默认/静音并设静音期。上述代码路径已覆盖 23、57、69、92；没有设备与服务运行结果。

- 搜索结果已有 `Scroller.scrollToIndex`（`components/ChatPane.ets:51–59`）；远端事件通过 `platform/ClientGateway.ets:109–117` 获取后按 cursor 顺序进入 `core/FullClient.ts:61–87`，可更新收到的消息和回执。个人删除在 `ClientGateway.ets:130–135` 被限定为本地操作。
- 媒体自动下载关闭时，`core/Chats.ts:379–385,431–435` 保留待下载引用；手动下载与垃圾回收走 `platform/ChatFiles.ets:16–56`，按会话存储用量以真实文件字节计量（:59–67）。这是受控私有文件路径；远端附件获取仍需真实传输协议。
- 群共享媒体改为 `components/PeoplePane.ets:291–299` 的缩略图网格；`core/People.ts:188–215` 对群成员访问和故事可见性进行检查。安全码比较在 `components/PeoplePane.ets:268–275` 支持扫描 QR 图片或输入原文，号码可见性由当前账户号码传至 PeoplePane（`pages/ClientShell.ets:80–85,308`）。
- `entry/src/main/module.json5:13–28` 声明摄像头、麦克风、互联网及生物识别权限。`pages/ClientShell.ets:191–203` 在连接/启视频时请求运行时权限，`pages/ClientShell.ets:59–67,102–106` 应用锁与窗口隐私开关有路径。`pages/Index.ets:132–151` 进入客户端及旧功能；`pages/ClientShell.ets:296–312` 分配各视图。主要组件采用 V1 `@Component`/`@State`/`@Prop`。
- 快照在 `core/FullClient.ts:34–44,125–201` 校验账户、拷贝状态、经网关提交并写入私有记录；备份由 `platform/ClientArchive.ets:10–45,80–105` 压缩并用 AES-GCM 封装。仅恢复会话内容，未见恢复失败前覆写当前状态的路径。
- 根代理报告 SDK 23 build 2 已通过；本审查没有独立编译或运行验证，也不据此提升任何外部链路结论。

## 旧七份规范集成审查

旧 74 场景与完整客户端共用入口，但主要保持各自的数据路径。静态复核入口引用和关键持久化：`pages/Index.ets:132–151`、`pages/ClientShell.ets:296–312`、`components/MediaPanel.ets:33–85`、`components/MediaStudio.ets:61–91`、`components/VoicePanel.ets:98–145`、`components/IdentityPanel.ets:249–302`。未发现本轮完整客户端新增代码切断旧页面路由。历史 Round 2 的逐 ID 基线维持 **70 PASS / 4 PARTIAL**；旧 ID 52、58、59、60 的 P-256 受控凭据虽可持久化、轮换和撤销，但 `platform/AccountAuthority.ets:278–288,335–345,385–396` 仍不构成系统 WebAuthn 通行密钥或服务依赖方流程。此处为静态集成结论，并非重跑 74 个设备用例。

## 优先后续工作

1. 建立后台/服务端到期任务，完成 22、104。
2. 接入通话媒体路由和真实设备授权，完成 76、83、84、88、90。
3. 验证服务端隐私策略，完成 97、98。

**总体：PASS WITH ISSUES（受控工作区）。** 外部 Signal 互通仍受缺少服务配置、第二设备和 native 库集成限制。




