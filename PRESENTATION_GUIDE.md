# Campus Market 演示讲稿（页面流程 × 代码）

> 适用：一边对着页面演示用户流程、一边讲解对应代码。
> 建议总时长：8–12 分钟（下面每节标注了可压缩/可跳过的部分）。
> 所有代码行号对应当前仓库版本，讲之前请再核对一遍。

---

## 0. 演示前 5 分钟检查清单

1. **启动服务**
   - 课程演示环境：Ubuntu VM + Apache，`http://192.168.125.128/`（部署目录 `/var/www/campus-market`，DocumentRoot 为 `public/`）。
   - 本地开发也可用 `php -S 127.0.0.1:8000 -t public public/router.php`；但 Flight 路由依赖 `public/api/index.php`，推荐统一用 Apache。
   - 浏览器打开门户页，点 "ENTER THE MARKET" 进入 `market.html`；每页底部固定条会显示 **Student IDs: 250718221 · 250220258**。
2. **准备两个登录态**：普通窗口登录 `alice@example.com / alice1234`，无痕窗口登录 `bob@example.com / bob1234`；再备一个 `admin@example.com / admin1234` 用来看后台。
3. **数据库备份**：演示会新增订单/商品，提前备份 `online_marketplace`（`mysqldump`）或确认可以随时重跑 `setup.sh`。
4. **提前打开代码文件**：`public/api/index.php`、`src/Api/Read.php`、`src/Api/Create.php`、`src/Api/Update.php`、`src/Models/Order.php`、`src/Auth/Auth.php`、`src/Support/Upload.php`、`public/assets/app.js`。
5. **浏览器提前登录并打开** `#/cart` 确认有数据、首页有商品、图片能加载（外链图片需联网，留意网络）。

---

## 1. 开场（约 1 分钟）

**讲什么**
- 一句话定位：校园二手交易平台，"What you no longer need, someone else does"。
- 技术栈：**PHP 8.3 + Flight PHP 3（Composer）+ MariaDB + 原生 JS SPA（无构建）**。
- 重构主线：原项目是 PHP 页面直连 MySQL，现改为 **Flight REST API + 哈希路由 SPA**，前后端通过统一的 JSON 信封通信；所有 API URL 都带学生 ID 前缀 `/api/250718221-250220258/v1`。

**可指的一页代码/图**
- 架构图可用 `docs/screenshots/10-architecture.png`（Flight + bearer token + MariaDB）。
- 先说清一条请求的完整链路（后面每个功能都套这个模板）：
  `页面交互 → app.js 的 api() → /api/250718221-250220258/v1/... → public/api/index.php 路由 → src/Api/*.php → Models（PDO）→ MariaDB`

**一句话总结设计**
- 后端：分区 `Http / Auth / Models / Api / Support`，统一异常与响应信封；前端：单文件 `app.js`，一个路由一个 view 函数。

---

## 2. 总览页：首页浏览、搜索、分页（约 1.5 分钟）

**页面操作**
- 打开首页，展示商品卡片、分类筛选、搜索框、分页；点一下分类/翻页/搜索。

**页面 → 代码对照**

| 页面/动作 | 前端 | API | 后端 | 数据表 |
|---|---|---|---|---|
| 首页列表 | `viewHome` `public/assets/app.js:240` | `GET /api/250718221-250220258/v1/products` | `listProducts` `src/Api/Read.php:62` | `products` + `categories` |
| 分类 / 统计 | 同上 | `GET /categories`、`GET /stats` | `listCategories` `Read.php:212`、`getStats` `Read.php:537` | `categories` |
| 分页渲染 | `renderPagination` `app.js:491` | 返回 `meta.pagination` | `api_pagination` `src/Api/helpers.php:21` | — |

**要讲的代码点（按顺序指）**
1. `parseHash()` `app.js:206`：用 `location.hash` 解析路由（`#/product/12`），刷新不 404，服务器不需要重写规则。
2. `api()` `app.js:138`：统一 `fetch` 封装；从 `localStorage` 读取 token，自动加 `Authorization: Bearer …`，成功拆 `{data, meta}`，失败抛出带 `status/code/details` 的 Error，401 时清 token。
3. `render()` `app.js:3300` + `VIEWS` `app.js:3281`：路由表 → 对应视图函数；`AUTH_REQUIRED` `app.js:3296` 做前端守卫，未登录跳登录并带 `next`。
4. 后端 `Read.php:62`：参数校验与筛选（category/search/price/status），**分页排序是 `ORDER BY created_at DESC, id DESC`**——这是修复过的缺陷：老代码只按 `created_at` 排，同一时间戳的记录在分页时会重叠、漏掉 29 条。
5. 所有动态插入 HTML 的地方都走 `esc()` `app.js:24`，防 XSS。

**话术**："首页是纯服务端分页，前端不自己过滤；URL 里保存筛选条件，所以刷新或分享链接后状态还在。"

---

## 3. 认证：注册 / 登录（约 1 分钟）

**页面操作**
- 用 alice 登录（或演示注册一个新账号）；展示登录后侧边栏出现"我的商品 / 购物车 / 订单"，管理员会多出 Admin 入口。

**对照**

| 动作 | 前端 | API | 后端 |
|---|---|---|---|
| 登录 | `viewLogin` `app.js:1426` | `POST /auth/login` | `login` `src/Api/Read.php:30` |
| 注册 | `viewRegister` `app.js:1593` | `POST /auth/register` | `registerUser` `src/Api/Create.php:29` |
| 会话恢复/导航同步 | `boot()` `app.js:3334`、`syncNav` `app.js:3234` | `GET /auth/me` | `me` `Read.php:52` |

**代码点**
- `Auth::login()` `src/Auth/Auth.php`：生成 64 位随机 bearer token，只把 SHA-256 哈希写入 `auth_tokens`（带 `expires_at`），明文 token 只在响应里返回一次；响应形状 `{user, token, token_type:"Bearer", expires_in}`。
- `Auth::user()` / `resolve()` `Auth.php`：解析 `Authorization: Bearer …`，查哈希、校验过期/撤销/用户启用状态；缺 token→`401 missing_token`，坏/撤销→`401 invalid_token`，过期→`401 token_expired`。
- `registerUser` `Create.php:29`：`Validate::make()->required()->username()->email()->stringLength()->confirmed()->validate()`，校验失败直接抛 422 并带字段级 `details`，**不会写入**（老版本校验是空操作，非法数据也会 INSERT）。密码用 `User::hashPassword()`（bcrypt）。
- 权限守卫在**后端每个写接口里**：`Auth::requireAuth() / requireAdmin() / requireOwner()`，例如 `Auth.php:106 / 126 / 135`；前端隐藏按钮只是体验，真正把关在后端。

---

## 4. 发布商品 + 上传图片（约 1.5 分钟）

**页面操作**
- `#/publish` 填写标题/价格/分类/状态/描述，上传一张图片，发布成功跳到商品详情。

**对照**

| 动作 | 前端 | API | 后端 |
|---|---|---|---|
| 发布表单 | `viewPublish` `app.js:1693` | `POST /products`（`multipart/form-data`） | `createProduct` `src/Api/Create.php:59` |
| 图片处理 | `FormData` | — | `Upload::storeImage` `src/Support/Upload.php` |

**代码点**
- `createProduct` `Create.php:59`：先 `Auth::requireAuth()`，再 `Validate` 校验 title/price/status/category；`category_id` 还用 `Category::exists()` 确认分类存在。
- 上传安全 `src/Support/Upload.php`：`finfo` 读真实 MIME（不信任客户端 Content-Type 和后缀）→ `getimagesize()` 二次校验 → 随机文件名 → `move_uploaded_file`；同时写入 `products.image_blob` / `image_mime`，旧数据回退到 `image_path` 文件。
- 模型层 `Model::$fillable` 白名单 `src/Models/Model.php`：请求体里的 `is_admin`、`seller_id` 这类字段进不来，防越权赋值。
- 前端 `showFieldErrors` `app.js:1679` 把 422 的 `error.details` 显示到对应输入框。

---

## 5. 商品详情：评论、评价、eBay 比价（约 1.5 分钟，可压缩）

**页面操作**
- 点开一个商品：展示图片、卖家信息、价格、eBay 参考价（未配 key 时不显示）、下方"Listing comments"和"Reviews"两块；发一条评论或看已有评论。

**对照**

| 功能 | 前端 | API | 后端 |
|---|---|---|---|
| 详情 | `viewProduct` `app.js:607` | `GET /products/{id}` | `readProduct` `Read.php:104` |
| 图片（BLOB/回退） | `productImgTag` `app.js:106` | `GET /products/{id}/image` | `readProductImage` `Read.php:149` |
| 评论列表/发表 | `renderProductComments` `app.js:988` | `GET/POST /products/{id}/comments` | `listProductComments` `Read.php:218`、`createProductComment` `Create.php:117` |
| 评价列表 | `renderProductReviews` `app.js:1119` | `GET /products/{id}/reviews` | `listProductReviews` `Read.php:305` |
| eBay 比价 | `loadEbayPrice` `app.js:961` | `GET /products/{id}/ebay-price` | `getEbayPrice` `Read.php:119` + `helpers.php` 的 token 缓存(2h) |
| 举报 | `openReportDialog` `app.js:692` | `POST /products/{id}/report` | `reportProduct` `Create.php:161` |

**设计点**
- **评论（comments）与交易评价（reviews）是两套东西**：评论是售前问答，不进入评分；评价只能由买家在订单完成后发，**挂在 order 而不是 product 上**（一笔交易一条评价，`UNIQUE KEY uniq_order`），同一件商品转卖两次可分别评价。

---

## 6. 核心流程：购物车 → 结算（约 2.5 分钟，重点）

**页面操作**
- alice 在商品详情页点"加入购物车" → `#/cart` 展示总额（含等级折扣）→ 点 Checkout → 弹出支付对话框（选付款方式/钱包支付）→ 生成 pending 订单。再用 bob 的窗口尝试购买同一商品，演示冲突提示。

**对照**

| 动作 | 前端 | API | 后端 |
|---|---|---|---|
| 加入购物车 | `renderDetailActions` `app.js:1200` | `POST /cart` | `addCartItem` `src/Api/Create.php:218` → `CartItem` |
| 购物车页 | `viewCart` `app.js:1878` | `GET /cart` | `listCart` `Read.php:350` |
| 结账 | `viewCart` 里调用 `api('/orders',{method:'POST'})` `app.js:1973` | `POST /orders` | `createOrder` `Create.php:237` → `Order::checkout` |
| 支付 | `openPaymentDialog` `app.js:1252` | `POST /orders/{id}/pay` | `payOrder` `src/Api/Update.php:322` → `Order::pay` |

**重点讲 `Order::checkout()` `src/Models/Order.php:84`（这是最值得展示的代码）**
1. 整个结账包在 `Database::transaction()` 里，任何一步异常全部回滚（`Order.php:86`）。
2. 读购物车，先过滤掉已被买走的（`is_sold=1`），全没了就 409 `Order.php:106-112`。
3. **乐观锁防超卖/并发**：对每件商品执行
   `UPDATE products SET is_sold = 1 WHERE id = ? AND is_sold = 0`
   （`Order.php:127`），`rowCount() !== 1` 说明被别人抢先，抛 409 并回滚（`Order.php:129-131`）。这解决了"两个用户同时下单同一件二手商品"的双卖问题。
4. 每件商品生成**一行订单**（`orders` 是"一商品一行"，`quantity` 固定 1）：`platform_fee = 10%`，`seller_income = 90%`，再按买家等级 `level` 算折扣 `1 - (level-1)*1%`（`Order.php:118-119, 134-137`）。
5. 订单初始 `status = pending`、`escrow_status = unpaid`；最后删除已结算的购物车行（`Order.php:165`）。
6. 抛异常时前端 `api()` 拿到 `409` 的 message 并 toast 出来（`app.js:170-177, 1976`）。

**支付/担保交易 escrow（时间够再讲）**
- `payOrder` `Update.php:322` 检查必须是买家本人、不能买自己的商品、订单还是 pending；`Order::pay` 在事务里 `SELECT ... FOR UPDATE` 锁行，扣买家钱包余额，进入 `escrow_status = held`。
- `confirmOrder` `Update.php:348` 只有买家能确认收货 → `Order::release` 把托管款打给卖家（扣平台费）；管理员可 `adminReleaseOrder` / `adminRefundOrder` `Update.php:526/538`。

---

## 7. 订单流转、取消与评价（约 1.5 分钟）

**页面操作**
- `#/orders` 查看订单列表（作为买家/卖家）；演示 pending 订单取消后商品重新上架；完成后评价；卖家对评价回复。
- 用 bob 窗口：卖家侧展示"卖出的"，mark complete / 回复评价。

**对照**

| 动作 | 前端 | API | 后端 |
|---|---|---|---|
| 订单列表 | `viewOrders` `app.js:1987` | `GET /orders` | `listOrders` `Read.php:357` |
| 状态变更/取消 | 同上 | `PATCH /orders/{id}` | `updateOrderStatus` `Update.php:365` |
| 确认收货 | 同上 | `POST /orders/{id}/confirm` | `confirmOrder` `Update.php:348` |
| 评价 | `openReviewDialog` `app.js:2088` | `POST /orders/{id}/review` | `createReview` `Create.php:194` |
| 回复评价 | 同上 | `POST /reviews/{id}/reply` | `replyToReview` `Update.php:289` |

**代码点**
- 状态机在 `updateOrderStatus` `Update.php:365-427`：只有 `pending` 且 `escrow_status=unpaid` 的订单能被**买家**取消；取消时在同一事务里把 `products.is_sold` 置回 0（`Update.php:423`）；状态更新用 `WHERE status = ? AND escrow_status = ?` + `rowCount()` 再次做乐观锁（`Update.php:410-425`）。
- 只能买家取消、只能买家确认收货，非法操作返回 403/409；重复操作幂等返回。
- 评价 `Create.php:194`：只有买家、订单必须 `completed`、每单只能评价一次（DB 唯一键兜底）。
- 权限判断直接用订单行里的 `buyer_id / seller_id` 与当前用户比较（`Update.php:374-379`）。

---

## 8. 个人主页 / 我的商品 / 账号设置（约 1 分钟，可压缩）

**页面操作**
- 点用户名进个人主页 `#/user/{id}`：在售/已售数量、评分、评价、留言板；`#/my-products` 编辑/删除自己的商品（已售不可编辑）；`#/account` 改资料/头像/密码。

**对照表**

| 页面 | 前端 | API | 后端 |
|---|---|---|---|
| 个人主页 | `viewSeller` `app.js:2144` | `GET /users/{id}`、`/reviews`、`/comments` | `readUser` `Read.php:330`、`listSellerReviews` `Read.php:269`、`listProfileComments` `Read.php:244` |
| 我的商品 | `viewMyProducts` `app.js:2643` | `GET /products/mine`、`PATCH/DELETE /products/{id}` | `listMyProducts` `Read.php:185`、`updateProduct` `Update.php:221`、`deleteProduct` `Delete.php:36` |
| 账号设置 | `viewAccount` `app.js:2385` | `PATCH /account`、`POST /account/password`、`/account/avatar` | `updateAccount` `Update.php:75`、`changePassword` `Update.php:161`、`updateAvatar` `Update.php:195` |
| 卖家等级/买家等级 | — | 列表/详情带 `level`、`seller_level` | 迁移 `006_user_levels.sql`、`007_seller_levels.sql` |

**代码点**
- 改邮箱/密码都要先验证 `current_password`；密码用 `password_hash()/password_verify()`，改密码后重新哈希。
- 已售商品只读（`updateProduct` 检查 `is_sold` `Update.php:232`）；有订单的商品不能删除（`deleteProduct` 检查订单，冲突返回 409）。
- 等级只升不降。

---

## 9. 管理后台（约 1 分钟）

**页面操作**
- 管理员登录 → 侧边栏 Admin → 展示 7 个 tab：用户（禁用/提升管理员）、商品（隐藏/删除）、担保订单（放款/退款）、举报、评价、商品评论、个人主页评论。

**对照**
- 前端 `viewAdmin` `app.js:2720`；API 全部挂在 `/api/250718221-250220258/v1/admin/*`（`public/api/index.php`），每个函数开头都是 `Auth::requireAdmin()`，例如 `adminUpdateUser` `Update.php:431`。
- 约束：不能禁用/降级自己；系统必须始终保留至少一个启用状态的 admin（否则 409）。

---

## 10. 收尾：工程质量与已知局限（约 1 分钟）

**值得点名的修复/设计（README "What This Refactor Changed" 有完整表）**
- 分页丢数据 → 复合排序 `created_at DESC, id DESC`；
- 注册校验空操作 → `Validate` 抛 422；
- 会话/认证 → PHP session 改为随机 bearer token（哈希存储、过期、撤销、角色守卫）；
- 错误信息泄露 → 500 只回通用信息，详情写 `error_log`，且 `bootstrap.php` 把 warning/notice 全部转成异常，避免"页面正常但数据已错"；
- SQL 注入/越权字段 → PDO 预处理 + `fillable` 白名单；
- 并发超卖 → 事务 + 条件更新 + `rowCount` 乐观锁；
- 上传伪装图片 → `finfo` + `getimagesize` + 随机文件名。

**主动说明局限（体现思考）**
- bearer token 存 `localStorage`，没有 refresh token；密码正确但无邮箱验证；
- 无速率限制（登录可被暴力尝试）；
- 商品数量固定为 1（二手单品，不支持库存）；
- 无审计日志；图片存本地文件系统；
- eBay 密钥不在仓库里，通过 `config.local.php` 或环境变量注入，未配置时比价接口返回 `{"data":null}`。

**未来可做**：refresh token、rate limiting、cursor 分页、对象存储、卖家给买家评价、审计日志。

---

## 11. 可能被问到的问题（Q&A 速答）

| 问题 | 回答要点 |
|---|---|
| 为什么用 Flight？ | 课程 brief 要求用 PHP 框架开发 REST API；Flight 够轻，路由交给框架，业务仍按 `Api → Models → PDO` 分层。 |
| 前后端怎么通信？ | 统一 JSON 信封 `{data, meta}` / `{error:{code,message,details}}`，状态码约定 200/201/204/400/401/403/404/409/422/500，见 `Response.php` 与 README。 |
| 怎么防注入？ | 全部 PDO 预处理并关闭模拟预处理（`EMULATE_PREPARES=false`），动态字段走 `fillable` 白名单。 |
| 怎么防 XSS？ | 前端每个动态值都经 `esc()` 再拼 `innerHTML`；后端返回 JSON。 |
| 怎么防超卖？ | `Order::checkout` 事务 + `UPDATE ... WHERE id=? AND is_sold=0` + 检查 `rowCount`；状态变更同样带条件更新。 |
| 为什么评价挂在订单上？ | 评价属于"一次交易"；同一商品二次转卖应分别评价，`UNIQUE(order_id)` 保证每单一条。 |
| 前端为什么不用框架？ | 页面数量有限，一个 view 函数 + 事件委托足够，无构建链、可直接改；`esc()` 统一防注入。 |
| 认证怎么工作？ | 登录返回 bearer token，前端存 `localStorage` 并在每次请求加 `Authorization: Bearer …`；后端只存 SHA-256 哈希，校验过期/撤销/启用状态与角色。 |
| 怎么防止改别人商品/订单？ | 每个写接口查资源后比较 `seller_id/buyer_id` 与 `Auth::id()`，或 `requireOwner()`。 |
| 数据库结构改动怎么管理？ | `migrations/001..023` 顺序脚本，新功能通过增量迁移加表/列（如 023 escrow）。 |
| 为什么要 escrow / 平台费？ | 平台托管资金，买家确认收货才打给卖家，平台抽 10%；管理员可放款或退款。 |

---

## 12. 一句话备选演示路线（时间很紧时，5 分钟版）

1. 首页浏览（讲哈希路由 + `api()` + `listProducts` 分页修复）→
2. 登录（讲 bearer token 签发 + 守卫）→
3. 发布商品带图（讲 `Validate` + `Upload`）→
4. alice 加购/结算，bob 同时买同一件触发 409（讲 `Order::checkout` 事务与乐观锁）→
5. bob 确认/取消 + 评价（讲状态机）→
6. admin 后台（`requireAdmin`）→ 工程亮点 + 局限收尾。

---

## 附：关键文件索引

| 文件 | 作用 |
|---|---|
| `public/api/index.php` | Flight 唯一 API 入口，声明所有路由（method+path → 函数名），处理 404/405 JSON |
| `src/bootstrap.php` | 配置读取、PSR-4 自动加载、错误/异常统一处理 |
| `src/Http/{Request,Response,ApiException}.php` | 请求解析、统一 JSON 响应、带状态码的异常 |
| `src/Auth/Auth.php` | bearer token 签发/校验/撤销、登录登出、三类守卫 |
| `src/Api/{Create,Read,Update,Delete}.php` | 按 HTTP 动作归类的业务入口函数 |
| `src/Models/*.php` | 数据访问与领域逻辑（Product / Order / User / Review / Comment / Report / Stats） |
| `src/Support/{Validate,Upload}.php` | 链式校验器、图片上传安全 |
| `src/Models/Order.php` | 结账事务、托管支付/放款、乐观锁——演示重点 |
| `public/assets/app.js` | 整个 SPA：工具函数、api()、hash 路由、12 个 view、事件委托 |
| `public/market.html` | SPA 外壳（顶栏/侧边栏/内容容器） |
| `public/index.html` | 门户/着陆页 |
| `docs/screenshots/10-architecture.png` | 当前系统架构图（Flight + bearer token + MariaDB） |
| `migrations/` | 24 个增量迁移脚本（024 为 `auth_tokens`） |
| `docs/STUDENT_ID_AND_BRIEF_CHECKLIST.md` | 与 brief 逐项对照及实现位置 |
| `tests/api_test.sh` | API 集成测试 |
