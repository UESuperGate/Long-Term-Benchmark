# database_design

## 存储总览

| 数据库 | 用途 |
|---|---|
| AppDatabase | 管理阅读清单与离线资源、历史、搜索、兴趣推荐、通知、游戏和讨论记录。 |

## 数据库表

### `AppDatabase`

#### `Category`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| year | INTEGER | PK | NOT NULL |
| month | INTEGER | PK | NOT NULL |
| title | TEXT | PK | NOT NULL |
| lang | TEXT | PK | NOT NULL |
| count | INTEGER |  | NOT NULL |

#### `DailyGameHistory`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| gameName | INTEGER |  | NOT NULL |
| language | TEXT |  | NOT NULL |
| year | INTEGER |  | NOT NULL |
| month | INTEGER |  | NOT NULL |
| day | INTEGER |  | NOT NULL |
| score | INTEGER |  | NOT NULL |
| playType | INTEGER |  | NOT NULL |
| gameData | TEXT |  |  |
| status | INTEGER |  | NOT NULL |
| currentQuestionIndex | INTEGER |  | NOT NULL |

#### `EditSummary`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| summary | TEXT | PK | NOT NULL |
| lastUsed | INTEGER |  | NOT NULL |

#### `HistoryEntry`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| authority | TEXT |  | NOT NULL |
| lang | TEXT |  | NOT NULL |
| apiTitle | TEXT |  | NOT NULL |
| displayTitle | TEXT |  | NOT NULL |
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| namespace | TEXT |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| source | INTEGER |  | NOT NULL |
| prevId | INTEGER |  | NOT NULL |

#### `InterestArticle`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| apiTitle | TEXT | PK | NOT NULL |
| lang | TEXT | PK | NOT NULL |
| namespace | INTEGER | PK | NOT NULL |
| displayTitle | TEXT |  | NOT NULL |
| description | TEXT |  | NOT NULL |
| thumbUrl | TEXT |  | NOT NULL |

#### `InterestTopic`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| topicId | TEXT | PK | NOT NULL |

#### `Notification`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL |
| wiki | TEXT | PK | NOT NULL |
| read | TEXT |  |  |
| category | TEXT |  | NOT NULL |
| type | TEXT |  | NOT NULL |
| revid | INTEGER |  | NOT NULL |
| title | TEXT |  |  |
| agent | TEXT |  |  |
| timestamp | TEXT |  |  |
| contents | TEXT |  |  |

#### `OfflineObject`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| url | TEXT |  | NOT NULL |
| lang | TEXT |  | NOT NULL |
| path | TEXT |  | NOT NULL |
| status | INTEGER |  | NOT NULL |
| usedByStr | TEXT |  | NOT NULL |

#### `PageImage`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| lang | TEXT | PK | NOT NULL |
| namespace | TEXT | PK | NOT NULL |
| apiTitle | TEXT | PK | NOT NULL |
| imageName | TEXT |  |  |
| description | TEXT |  |  |
| timeSpentSec | INTEGER |  | NOT NULL |
| geoLat | REAL |  | NOT NULL |
| geoLon | REAL |  | NOT NULL |

#### `PageTopic`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| lang | TEXT | PK | NOT NULL |
| namespace | TEXT | PK | NOT NULL |
| apiTitle | TEXT | PK | NOT NULL |
| topic | TEXT | PK | NOT NULL |
| score | REAL |  | NOT NULL |

#### `ReadingList`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| listTitle | TEXT |  | NOT NULL |
| description | TEXT |  |  |
| mtime | INTEGER |  | NOT NULL |
| atime | INTEGER |  | NOT NULL |
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| sizeBytes | INTEGER |  | NOT NULL |
| dirty | INTEGER |  | NOT NULL |
| remoteId | INTEGER |  | NOT NULL |

#### `ReadingListPage`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| wiki | TEXT |  | NOT NULL |
| namespace | INTEGER |  | NOT NULL |
| displayTitle | TEXT |  | NOT NULL |
| apiTitle | TEXT |  | NOT NULL |
| description | TEXT |  |  |
| thumbUrl | TEXT |  |  |
| listId | INTEGER |  | NOT NULL |
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| mtime | INTEGER |  | NOT NULL |
| atime | INTEGER |  | NOT NULL |
| offline | INTEGER |  | NOT NULL |
| status | INTEGER |  | NOT NULL |
| sizeBytes | INTEGER |  | NOT NULL |
| lang | TEXT |  | NOT NULL |
| revId | INTEGER |  | NOT NULL |
| remoteId | INTEGER |  | NOT NULL |

#### `RecentSearch`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| text | TEXT | PK | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |

#### `RecommendedPage`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| wiki | TEXT |  | NOT NULL |
| lang | TEXT |  | NOT NULL |
| namespace | INTEGER |  | NOT NULL |
| timestamp | INTEGER |  | NOT NULL |
| apiTitle | TEXT |  | NOT NULL |
| displayTitle | TEXT |  | NOT NULL |
| description | TEXT |  |  |
| thumbUrl | TEXT |  |  |
| status | INTEGER |  | NOT NULL |
| extract | TEXT |  |  |

#### `TalkPageSeen`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| sha | TEXT | PK | NOT NULL |

#### `TalkTemplate`

| 字段 | 类型 | 键 | 约束 |
|---|---|---|---|
| id | INTEGER | PK | NOT NULL, AUTO_INCREMENT |
| type | INTEGER |  | NOT NULL |
| order | INTEGER |  | NOT NULL |
| title | TEXT |  | NOT NULL |
| subject | TEXT |  | NOT NULL |
| message | TEXT |  | NOT NULL |

